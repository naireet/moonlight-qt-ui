#pragma once

#include <QTimer>
#include <QEvent>
#include <QHash>
#include <QPair>
#include <QPointF>

#include "SDL_compat.h"

#include "settings/streamingpreferences.h"

// Turns gamepad input into key presses for the QML UI and tracks which kind of
// input the user touched last, so the UI can show a focus ring and button hints
// for a pad or keyboard and hide them for a mouse or touchscreen.
//
//   D-pad, left stick   arrow keys, repeating while held
//   A / B               Key_Return / Key_Escape
//   X                   Key_Menu       (options)
//   Y                   Key_Call       (streaming profile)
//   Start               Key_Hangup     (settings)
//   Select              Key_Context1   (switch view)
//   LB / RB             Key_PageUp / Key_PageDown
class SdlGamepadKeyNavigation : public QObject
{
    Q_OBJECT

    // "pad", "keyboard", "mouse" or "touch"
    Q_PROPERTY(QString inputMode READ inputMode NOTIFY inputModeChanged)

    // "xbox", "playstation" or "nintendo", for drawing the right button labels
    Q_PROPERTY(QString padStyle READ padStyle NOTIFY padStyleChanged)

public:
    SdlGamepadKeyNavigation(StreamingPreferences* prefs);

    ~SdlGamepadKeyNavigation();

    Q_INVOKABLE void enable();

    Q_INVOKABLE void disable();

    Q_INVOKABLE void notifyWindowFocus(bool hasFocus);

    Q_INVOKABLE int getConnectedGamepads();

    QString inputMode() const { return m_InputMode; }

    QString padStyle() const { return m_PadStyle; }

    bool eventFilter(QObject* watched, QEvent* event) override;

signals:
    void inputModeChanged();
    void padStyleChanged();

private:
    void sendKey(QEvent::Type type, Qt::Key key, bool autoRepeat = false);

    void updateTimerState();

    void pumpGamepadEvents();

    void setInputMode(const QString& mode);

    void updatePadStyle(SDL_GameController* gc);

    void handleButtonDown(SDL_JoystickID which, Uint8 rawButton);

    void handleButtonUp(SDL_JoystickID which, Uint8 rawButton);

    void pollSticks();

    // Presses a key and repeats it until it is released
    void pressRepeating(Qt::Key key);

    void releaseRepeating(Qt::Key key);

    void serviceRepeat();

private slots:
    void onPollingTimerFired();

private:
    StreamingPreferences* m_Prefs;
    QTimer* m_PollingTimer;
    QList<SDL_GameController*> m_Gamepads;
    QHash<QPair<SDL_JoystickID, Uint8>, Qt::Key> m_ActiveButtonKeys;
    bool m_Enabled;
    bool m_FirstPoll;
    bool m_HasFocus;
    Qt::Key m_StickKey;
    Qt::Key m_RepeatKey;
    Uint32 m_RepeatStartTime;
    Uint32 m_NextRepeatTime;
    QString m_InputMode;
    QString m_PadStyle;
    QPointF m_LastMousePos;
    bool m_HasLastMousePos;
};
