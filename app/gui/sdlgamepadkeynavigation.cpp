#include "sdlgamepadkeynavigation.h"

#include <QKeyEvent>
#include <QMouseEvent>
#include <QGuiApplication>
#include <QWindow>

#include <cstdlib>
#include <utility>

#include "settings/mappingmanager.h"

// How often gamepads are read while the UI has focus
#define POLL_INTERVAL_MS 16

// A held direction repeats after this long, then speeds up in two steps
#define REPEAT_DELAY_MS 350
#define REPEAT_INTERVAL_MS 110
#define REPEAT_INTERVAL_FAST_MS 70
#define REPEAT_INTERVAL_FASTEST_MS 40
#define REPEAT_FAST_AFTER_MS 900
#define REPEAT_FASTEST_AFTER_MS 1800

// The stick has to pass the first value to start moving and come back under
// the second one to stop, so it doesn't chatter around a single threshold
#define STICK_PRESS_THRESHOLD 18000
#define STICK_RELEASE_THRESHOLD 12000

// Ignore tiny pointer movement, like a trackpad being brushed
#define MOUSE_MOVE_THRESHOLD 6

SdlGamepadKeyNavigation::SdlGamepadKeyNavigation(StreamingPreferences* prefs)
    : m_Prefs(prefs),
      m_Enabled(false),
      m_FirstPoll(false),
      m_HasFocus(false),
      m_StickKey(Qt::Key_unknown),
      m_RepeatKey(Qt::Key_unknown),
      m_RepeatStartTime(0),
      m_NextRepeatTime(0),
      m_InputMode("mouse"),
      m_PadStyle("xbox"),
      m_HasLastMousePos(false)
{
    m_PollingTimer = new QTimer(this);
    m_PollingTimer->setTimerType(Qt::PreciseTimer);
    connect(m_PollingTimer, &QTimer::timeout, this, &SdlGamepadKeyNavigation::onPollingTimerFired);

    QGuiApplication::instance()->installEventFilter(this);
}

SdlGamepadKeyNavigation::~SdlGamepadKeyNavigation()
{
    disable();
}

void SdlGamepadKeyNavigation::enable()
{
    if (m_Enabled) {
        return;
    }

    // We have to initialize and uninitialize this in enable()/disable()
    // because we need to get out of the way of the Session class. If it
    // doesn't get to reinitialize the GC subsystem, it won't get initial
    // arrival events. Additionally, there's a race condition between
    // our QML objects being destroyed and SDL being deinitialized that
    // this solves too.
    if (SDL_InitSubSystem(SDL_INIT_GAMECONTROLLER) != 0) {
        SDL_LogError(SDL_LOG_CATEGORY_APPLICATION,
                     "SDL_InitSubSystem(SDL_INIT_GAMECONTROLLER) failed: %s",
                     SDL_GetError());
        return;
    }

    MappingManager mappingManager;
    mappingManager.applyMappings();

    // Drop all pending gamepad add events. SDL will generate these for us
    // on first init of the GC subsystem. We can't depend on them due to
    // overlapping lifetimes of SdlGamepadKeyNavigation instances, so we
    // will attach ourselves.
    pumpGamepadEvents();
    SDL_FlushEvent(SDL_CONTROLLERDEVICEADDED);

    // Open all currently attached game controllers
    int numJoysticks = SDL_NumJoysticks();
    for (int i = 0; i < numJoysticks; i++) {
        if (SDL_IsGameController(i)) {
            SDL_GameController* gc = SDL_GameControllerOpen(i);
            if (gc != nullptr) {
                m_Gamepads.append(gc);
            }
        }
    }

    m_Enabled = true;

    // With a pad connected, start out showing the focus ring and hints
    if (!m_Gamepads.isEmpty()) {
        updatePadStyle(m_Gamepads[0]);
        if (m_InputMode == "mouse") {
            setInputMode("pad");
        }
    }

    // Start the polling timer if the window is focused
    updateTimerState();
}

void SdlGamepadKeyNavigation::disable()
{
    if (!m_Enabled) {
        return;
    }

    m_Enabled = false;
    updateTimerState();
    Q_ASSERT(!m_PollingTimer->isActive());

    m_ActiveButtonKeys.clear();
    m_StickKey = Qt::Key_unknown;
    m_RepeatKey = Qt::Key_unknown;

    while (!m_Gamepads.isEmpty()) {
        SDL_GameControllerClose(m_Gamepads[0]);
        m_Gamepads.removeAt(0);
    }

    SDL_QuitSubSystem(SDL_INIT_GAMECONTROLLER);
}

void SdlGamepadKeyNavigation::notifyWindowFocus(bool hasFocus)
{
    m_HasFocus = hasFocus;
    updateTimerState();
}

void SdlGamepadKeyNavigation::onPollingTimerFired()
{
    SDL_Event event;

    // Pump all gamepad events before processing
    pumpGamepadEvents();

    // Discard any pending button events on the first poll to avoid picking up
    // stale input data from the stream session (like the quit combo).
    if (m_FirstPoll) {
        SDL_FlushEvent(SDL_CONTROLLERBUTTONDOWN);
        SDL_FlushEvent(SDL_CONTROLLERBUTTONUP);
        m_ActiveButtonKeys.clear();
        m_StickKey = Qt::Key_unknown;
        m_RepeatKey = Qt::Key_unknown;
        m_FirstPoll = false;
    }

    // Peep events rather than polling to avoid calling SDL_PumpEvents(). A key
    // press can start a stream, which disables us, so check that every time.
    while (m_Enabled && SDL_PeepEvents(&event, 1, SDL_GETEVENT, SDL_FIRSTEVENT, SDL_LASTEVENT) == 1) {
        switch (event.type) {
        case SDL_QUIT:
            // SDL may send us a quit event since we initialize
            // the video subsystem on startup. If we get one,
            // forward it on for Qt to take care of.
            QCoreApplication::instance()->quit();
            break;
        case SDL_CONTROLLERBUTTONDOWN:
            handleButtonDown(event.cbutton.which, event.cbutton.button);
            break;
        case SDL_CONTROLLERBUTTONUP:
            handleButtonUp(event.cbutton.which, event.cbutton.button);
            break;
        case SDL_CONTROLLERDEVICEADDED:
        {
            SDL_GameController* gc = SDL_GameControllerOpen(event.cdevice.which);
            if (gc != nullptr) {
                // SDL_CONTROLLERDEVICEADDED can be reported multiple times for the same
                // gamepad in rare cases, because SDL doesn't fixup the device index in
                // the SDL_CONTROLLERDEVICEADDED event if an unopened gamepad disappears
                // before we've processed the add event.
                if (!m_Gamepads.contains(gc)) {
                    m_Gamepads.append(gc);
                }
                else {
                    // We already have this game controller open
                    SDL_GameControllerClose(gc);
                }
            }
            break;
        }
        case SDL_CONTROLLERDEVICEREMOVED:
        {
            const auto buttons = m_ActiveButtonKeys.keys();
            for (const auto& button : buttons) {
                if (button.first == event.cdevice.which) {
                    handleButtonUp(button.first, button.second);
                }
            }

            SDL_GameController* gc = SDL_GameControllerFromInstanceID(event.cdevice.which);
            if (gc != nullptr && m_Gamepads.removeOne(gc)) {
                SDL_GameControllerClose(gc);
            }
            break;
        }
        }
    }

    if (m_Enabled) {
        pollSticks();
    }
    if (m_Enabled) {
        serviceRepeat();
    }
}

void SdlGamepadKeyNavigation::handleButtonDown(SDL_JoystickID which, Uint8 rawButton)
{
    Uint8 mappedButton = rawButton;

    // Swap face buttons if needed
    if (m_Prefs->swapFaceButtons) {
        switch (mappedButton) {
        case SDL_CONTROLLER_BUTTON_A:
            mappedButton = SDL_CONTROLLER_BUTTON_B;
            break;
        case SDL_CONTROLLER_BUTTON_B:
            mappedButton = SDL_CONTROLLER_BUTTON_A;
            break;
        case SDL_CONTROLLER_BUTTON_X:
            mappedButton = SDL_CONTROLLER_BUTTON_Y;
            break;
        case SDL_CONTROLLER_BUTTON_Y:
            mappedButton = SDL_CONTROLLER_BUTTON_X;
            break;
        }
    }

    Qt::Key key = Qt::Key_unknown;
    bool repeats = false;

    switch (mappedButton) {
    case SDL_CONTROLLER_BUTTON_DPAD_UP:
        key = Qt::Key_Up;
        repeats = true;
        break;
    case SDL_CONTROLLER_BUTTON_DPAD_DOWN:
        key = Qt::Key_Down;
        repeats = true;
        break;
    case SDL_CONTROLLER_BUTTON_DPAD_LEFT:
        key = Qt::Key_Left;
        repeats = true;
        break;
    case SDL_CONTROLLER_BUTTON_DPAD_RIGHT:
        key = Qt::Key_Right;
        repeats = true;
        break;
    case SDL_CONTROLLER_BUTTON_LEFTSHOULDER:
        key = Qt::Key_PageUp;
        repeats = true;
        break;
    case SDL_CONTROLLER_BUTTON_RIGHTSHOULDER:
        key = Qt::Key_PageDown;
        repeats = true;
        break;
    case SDL_CONTROLLER_BUTTON_A:
        key = Qt::Key_Return;
        break;
    case SDL_CONTROLLER_BUTTON_B:
        key = Qt::Key_Escape;
        break;
    case SDL_CONTROLLER_BUTTON_X:
        key = Qt::Key_Menu;
        break;
    case SDL_CONTROLLER_BUTTON_Y:
        key = Qt::Key_Call;
        break;
    case SDL_CONTROLLER_BUTTON_START:
        key = Qt::Key_Hangup;
        break;
    case SDL_CONTROLLER_BUTTON_BACK:
        key = Qt::Key_Context1;
        break;
    default:
        return;
    }

    updatePadStyle(SDL_GameControllerFromInstanceID(which));
    setInputMode("pad");

    m_ActiveButtonKeys.insert(qMakePair(which, rawButton), key);
    if (repeats) {
        pressRepeating(key);
    }
    else {
        sendKey(QEvent::Type::KeyPress, key);
    }
}

void SdlGamepadKeyNavigation::handleButtonUp(SDL_JoystickID which, Uint8 rawButton)
{
    auto it = m_ActiveButtonKeys.find(qMakePair(which, rawButton));
    if (it == m_ActiveButtonKeys.end()) {
        return;
    }

    Qt::Key key = it.value();
    m_ActiveButtonKeys.erase(it);
    releaseRepeating(key);
    sendKey(QEvent::Type::KeyRelease, key);
}

void SdlGamepadKeyNavigation::pollSticks()
{
    // Take the stick that is pushed the furthest
    int x = 0, y = 0;
    SDL_GameController* source = nullptr;
    for (SDL_GameController* gc : std::as_const(m_Gamepads)) {
        int leftX = SDL_GameControllerGetAxis(gc, SDL_CONTROLLER_AXIS_LEFTX);
        int leftY = SDL_GameControllerGetAxis(gc, SDL_CONTROLLER_AXIS_LEFTY);
        if (qMax(std::abs(leftX), std::abs(leftY)) > qMax(std::abs(x), std::abs(y))) {
            x = leftX;
            y = leftY;
            source = gc;
        }
    }

    Qt::Key key;
    if (std::abs(x) > std::abs(y)) {
        key = x < 0 ? Qt::Key_Left : Qt::Key_Right;
    }
    else {
        key = y < 0 ? Qt::Key_Up : Qt::Key_Down;
    }

    int deflection = qMax(std::abs(x), std::abs(y));
    int threshold = key == m_StickKey ? STICK_RELEASE_THRESHOLD : STICK_PRESS_THRESHOLD;
    if (deflection < threshold) {
        // Keep the current direction until the stick is nearly centered, so
        // rolling through a diagonal doesn't stop and restart it
        if (m_StickKey != Qt::Key_unknown && deflection >= STICK_RELEASE_THRESHOLD) {
            return;
        }
        key = Qt::Key_unknown;
    }

    if (key == m_StickKey) {
        return;
    }

    if (m_StickKey != Qt::Key_unknown) {
        Qt::Key oldKey = m_StickKey;
        m_StickKey = Qt::Key_unknown;
        releaseRepeating(oldKey);
        sendKey(QEvent::Type::KeyRelease, oldKey);
    }

    if (key != Qt::Key_unknown) {
        m_StickKey = key;
        updatePadStyle(source);
        setInputMode("pad");
        pressRepeating(key);
    }
}

void SdlGamepadKeyNavigation::pressRepeating(Qt::Key key)
{
    m_RepeatKey = key;
    m_RepeatStartTime = SDL_GetTicks();
    m_NextRepeatTime = m_RepeatStartTime + REPEAT_DELAY_MS;
    sendKey(QEvent::Type::KeyPress, key);
}

void SdlGamepadKeyNavigation::releaseRepeating(Qt::Key key)
{
    if (m_RepeatKey == key) {
        m_RepeatKey = Qt::Key_unknown;
    }
}

void SdlGamepadKeyNavigation::serviceRepeat()
{
    if (m_RepeatKey == Qt::Key_unknown) {
        return;
    }

    Uint32 now = SDL_GetTicks();
    if (!SDL_TICKS_PASSED(now, m_NextRepeatTime)) {
        return;
    }

    Uint32 held = now - m_RepeatStartTime;
    m_NextRepeatTime = now + (held > REPEAT_FASTEST_AFTER_MS ? REPEAT_INTERVAL_FASTEST_MS :
                              held > REPEAT_FAST_AFTER_MS ? REPEAT_INTERVAL_FAST_MS :
                                                            REPEAT_INTERVAL_MS);
    sendKey(QEvent::Type::KeyPress, m_RepeatKey, true);
}

void SdlGamepadKeyNavigation::sendKey(QEvent::Type type, Qt::Key key, bool autoRepeat)
{
    QGuiApplication* app = static_cast<QGuiApplication*>(QGuiApplication::instance());
    QWindow* focusWindow = app->focusWindow();
    if (focusWindow != nullptr) {
        QKeyEvent keyEvent(type, key, Qt::NoModifier, QString(), autoRepeat);
        app->sendEvent(focusWindow, &keyEvent);
    }
}

bool SdlGamepadKeyNavigation::eventFilter(QObject* watched, QEvent* event)
{
    // Only look at events as they enter a window, not at each item they visit
    if (watched->isWindowType()) {
        switch (event->type()) {
        case QEvent::KeyPress:
            // Our own key presses are not spontaneous
            if (event->spontaneous()) {
                setInputMode("keyboard");
            }
            break;
        case QEvent::TouchBegin:
            setInputMode("touch");
            break;
        case QEvent::MouseButtonPress:
            if (static_cast<QMouseEvent*>(event)->source() == Qt::MouseEventNotSynthesized) {
                setInputMode("mouse");
            }
            break;
        case QEvent::MouseMove:
        {
            QMouseEvent* mouseEvent = static_cast<QMouseEvent*>(event);
            if (mouseEvent->source() != Qt::MouseEventNotSynthesized) {
                break;
            }
#if QT_VERSION >= QT_VERSION_CHECK(6, 0, 0)
            QPointF pos = mouseEvent->scenePosition();
#else
            QPointF pos = mouseEvent->windowPos();
#endif
            if (!m_HasLastMousePos) {
                m_HasLastMousePos = true;
                m_LastMousePos = pos;
            }
            else if ((pos - m_LastMousePos).manhattanLength() >= MOUSE_MOVE_THRESHOLD) {
                m_LastMousePos = pos;
                setInputMode("mouse");
            }
            break;
        }
        default:
            break;
        }
    }

    return QObject::eventFilter(watched, event);
}

void SdlGamepadKeyNavigation::setInputMode(const QString& mode)
{
    if (mode != "mouse") {
        m_HasLastMousePos = false;
    }

    if (m_InputMode != mode) {
        m_InputMode = mode;
        emit inputModeChanged();
    }
}

void SdlGamepadKeyNavigation::updatePadStyle(SDL_GameController* gc)
{
    QString style = "xbox";
#if SDL_VERSION_ATLEAST(2, 0, 12)
    if (gc != nullptr) {
        switch (SDL_GameControllerGetType(gc)) {
        case SDL_CONTROLLER_TYPE_PS3:
        case SDL_CONTROLLER_TYPE_PS4:
#if SDL_VERSION_ATLEAST(2, 0, 14)
        case SDL_CONTROLLER_TYPE_PS5:
#endif
            style = "playstation";
            break;
        case SDL_CONTROLLER_TYPE_NINTENDO_SWITCH_PRO:
            style = "nintendo";
            break;
        default:
            break;
        }
    }
#else
    Q_UNUSED(gc);
#endif

    if (m_PadStyle != style) {
        m_PadStyle = style;
        emit padStyleChanged();
    }
}

void SdlGamepadKeyNavigation::updateTimerState()
{
    if (m_PollingTimer->isActive() && (!m_HasFocus || !m_Enabled)) {
        m_PollingTimer->stop();
    }
    else if (!m_PollingTimer->isActive() && m_HasFocus && m_Enabled) {
        // Flush events on the first poll
        m_FirstPoll = true;

        m_PollingTimer->start(POLL_INTERVAL_MS);
    }
}

void SdlGamepadKeyNavigation::pumpGamepadEvents()
{
#if !defined(STEAM_LINK) && !defined(Q_OS_WIN32)
    // We avoid using SDL_PumpEvents() when the video subsystem is initialized,
    // because the SystemPropertyQueryThread might post a queued callback to
    // shut down the video subsystem. If that runs inside SDL_PumpEvents(),
    // it can cause a crash. This can happen with libdecor-gtk, which pumps
    // the same Glib main loop that Qt uses for queued connections.
    //
    // NB: We exempt Steam Link and Windows because both platforms keep the
    // video subsystem initialized all the time, so the race cannot happen.
    if (SDL_WasInit(SDL_INIT_VIDEO)) {
        SDL_JoystickUpdate();
    }
    else
#endif
    {
        SDL_PumpEvents();
    }
}

int SdlGamepadKeyNavigation::getConnectedGamepads()
{
    Q_ASSERT(m_Enabled);

    int count = 0;
    int numJoysticks = SDL_NumJoysticks();
    for (int i = 0; i < numJoysticks; i++) {
        if (SDL_IsGameController(i)) {
            count++;
        }
    }

    return count;
}
