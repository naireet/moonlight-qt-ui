import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15

import SdlGamepadKeyNavigation 1.0
import Session 1.0
import StreamingPreferences 1.0
import SystemProperties 1.0

import "components"

SessionScreen {
    property Session session
    property bool isResume : false
    property bool quitAfter : false

    // The error to show once the stream is over
    property string errorText : ""

    // Auto-reconnect state. When a stream that was actually working drops
    // (see Session::isConnectionLost()), this segue stays on screen in a
    // "reconnecting" mode driven by a StreamReconnector, then swaps in a
    // fresh Session and runs the normal start path again to resume.
    // reconnectDeadline is non-zero from the drop until a resumed stream has
    // stayed up for healthyStreamTime, so attempts that fail in
    // between (host hasn't dropped the old session yet, no video, etc.) keep
    // retrying against the same deadline instead of restarting it.
    property bool reconnecting : false
    property bool reconnectQuitting : false
    property var reconnector : null
    property double reconnectDeadline : 0
    property string lostErrorText : ""
    property bool connected : false
    property double connectedTime : 0

    // Only a stream that stayed up this long counts as having worked.
    // Comfortably past moonlight-common-c's initial no-video timeouts.
    readonly property int healthyStreamTime : 15000

    stageText: isResume ? qsTr("Resuming") : qsTr("Starting")
    busy: false
    cancelText: reconnecting && !reconnectQuitting ? qsTr("Stop trying") : ""
    quitText: reconnecting && !reconnectQuitting ? qsTr("Quit game") : ""

    function stageStarting(stage)
    {
        // The exact stage is for the log. moonlight-common-c names them.
        console.info("Starting " + stage)

        if (/^video/.test(stage)) {
            stageText = qsTr("Starting the picture")
        }
        else if (/^audio/.test(stage)) {
            stageText = qsTr("Starting the sound")
        }
        else if (/^input/.test(stage)) {
            stageText = qsTr("Connecting the controls")
        }
        else if (/^(platform|name)/.test(stage)) {
            stageText = qsTr("Connecting to the PC")
        }
        else {
            stageText = qsTr("Setting up the stream")
        }
    }

    function stageFailed(stage, errorCode, failingPorts)
    {
        // Display the error dialog after Session::exec() returns
        errorText = qsTr("Starting %1 failed: Error %2").arg(stage).arg(errorCode)

        if (failingPorts) {
            errorText += "\n\n" + qsTr("Check your firewall and port forwarding rules for port(s): %1").arg(failingPorts)
        }
    }

    function connectionStarted()
    {
        // Only a stream that stays up past the initial video timeouts counts
        // as working (see healthyStreamTime)
        connected = true
        connectedTime = Date.now()

        // Hide the UI contents so the user doesn't
        // see them briefly when we pop off the StackView
        contentVisible = false

        // Keep a mapped surface under gamescope so focus doesn't fall back to Steam
        // between destruction of the SDL window and sessionFinished().
        if (SystemProperties.hasDesktopEnvironment) {
            window.visible = false
        }
    }

    function displayLaunchError(text)
    {
        // Display the error dialog after Session::exec() returns
        errorText = text
        console.error(text)
    }

    function quitStarting()
    {
        // Reuse this segue view so we stay alive until sessionFinished() fires
        stageText = qsTr("Quitting the game")
        tip = ""
        busy = true
        contentVisible = true

        // Show the Qt window again to show quit status
        window.visible = true
    }

    function sessionFinished(portTestResult)
    {
        if (tryStartReconnect()) {
            return
        }

        finishStream(portTestResult)
    }

    function finishStream(portTestResult)
    {
        if (portTestResult !== 0 && portTestResult !== -1 && errorText) {
            errorText += "\n\n" + qsTr("This PC's Internet connection is blocking Moonlight. Streaming over the Internet may not work while connected to this network.")
        }

        // Re-enable GUI gamepad usage now
        SdlGamepadKeyNavigation.enable()

        // These outlive this page, which may be gone once we leave the stack
        var error = errorText
        var name = appName
        var quit = quitAfter
        errorText = ""

        // Pop the StreamSegue off the stack if this is a GUI-based app launch
        if (!quit) {
            stackView.pop(StackView.Immediate)
        }

        if (quit && !error) {
            // If this was a CLI launch without errors, exit now
            Qt.quit()
        }
        else {
            // Show the Qt window again after streaming
            window.visible = true

            // Display any launch errors. We do this after
            // the Qt UI is visible again to prevent losing
            // focus on the dialog which would impact gamepad
            // users.
            if (error) {
                if (quit) {
                    stageText = qsTr("Stopped")
                    busy = false
                    tip = ""
                    contentVisible = true
                }
                window.showError(name, error, "https://github.com/moonlight-stream/moonlight-docs/wiki/Troubleshooting",
                                 quit ? function() { Qt.quit() } : undefined)
            }
        }
    }

    function connectSession()
    {
        session.stageStarting.connect(stageStarting)
        session.stageFailed.connect(stageFailed)
        session.connectionStarted.connect(connectionStarted)
        session.displayLaunchError.connect(displayLaunchError)
        session.quitStarting.connect(quitStarting)
        session.sessionFinished.connect(sessionFinished)
    }

    function disconnectSession()
    {
        session.stageStarting.disconnect(stageStarting)
        session.stageFailed.disconnect(stageFailed)
        session.connectionStarted.disconnect(connectionStarted)
        session.displayLaunchError.disconnect(displayLaunchError)
        session.quitStarting.disconnect(quitStarting)
        session.sessionFinished.disconnect(sessionFinished)
    }

    function startSession()
    {
        // Hook up our signals
        connectSession()
        connected = false
        connectedTime = 0

        // Ensure the SystemProperties async thread is finished,
        // since it may currently be using the SDL video subsystem
        SystemProperties.waitForAsyncLoad()

        // Kick off the stream. Toggling the loader re-runs onLoaded
        // for a reconnect attempt. The spinner is hidden until onLoaded
        // has finished session.initialize() (see the comment there).
        busy = false
        streamLoader.active = false
        streamLoader.active = true
    }

    function updateReconnectCountdown()
    {
        secondsLeft = Math.max(0, Math.ceil((reconnectDeadline - Date.now()) / 1000))
        if (secondsLeft <= 0) {
            giveUpReconnect()
        }
    }

    // Called from sessionFinished(). Returns true if we entered (or stayed
    // in) reconnect mode instead of finishing the stream.
    function tryStartReconnect()
    {
        // Use the clock rather than a Timer, since Qt's event loop is blocked
        // for the duration of the stream
        var wasHealthy = connected && Date.now() - connectedTime >= healthyStreamTime
        if (wasHealthy) {
            reconnectDeadline = 0
        }

        if (!session || StreamingPreferences.autoReconnectTimeout <= 0) {
            return false
        }

        if (reconnectDeadline <= 0) {
            // Only a network drop of a stream that was actually working
            // starts reconnecting. Failures right after starting (e.g. no
            // video because of a firewall) show their error as before.
            if (!wasHealthy || !session.isConnectionLost()) {
                return false
            }

            // Keep the error to show if we end up giving up
            lostErrorText = errorText
            reconnectDeadline = Date.now() + StreamingPreferences.autoReconnectTimeout * 1000
        }
        else if (connected && !session.isConnectionLost()) {
            // A resume attempt was ended on purpose (disconnect combo)
            reconnectDeadline = 0
            return false
        }
        else if (Date.now() >= reconnectDeadline) {
            // A resume attempt failed after the countdown ran out
            reconnectDeadline = 0
            errorText = lostErrorText
            return false
        }

        // Null if we're exiting (e.g. SIGTERM from Steam's "Exit game")
        var r = session.createReconnector()
        if (!r) {
            reconnectDeadline = 0
            return false
        }

        // Stop listening to the finished session. It is owned by C++ from
        // here on and deletes itself once its cleanup is done.
        disconnectSession()
        session = null

        reconnector = r
        hostName = r.hostName()
        reconnectQuitting = false
        reconnecting = true
        if (boxArtImageUrl === "") {
            boxArtImageUrl = r.boxArtUrl()
        }
        r.hostReady.connect(reconnectHostReady)
        r.appNotRunning.connect(reconnectAppNotRunning)
        r.quitFinished.connect(reconnectQuitFinished)
        r.start()

        // Errors from failed attempts are not interesting while retrying
        errorText = ""

        stageText = qsTr("Connection lost. Trying to get back in.")
        tip = ""
        warnings = []
        secondsTotal = StreamingPreferences.autoReconnectTimeout
        contentVisible = true
        updateReconnectCountdown()
        reconnectTimer.start()

        // Show the Qt window again and take input for B/Y
        SdlGamepadKeyNavigation.enable()
        window.visible = true
        forceActiveFocus()
        return true
    }

    function endReconnect()
    {
        reconnectTimer.stop()
        reconnecting = false
        reconnectQuitting = false
        reconnectDeadline = 0
        secondsTotal = 0
        window.closeOverlays()
        if (reconnector) {
            reconnector.stop()
            reconnector.hostReady.disconnect(reconnectHostReady)
            reconnector.appNotRunning.disconnect(reconnectAppNotRunning)
            reconnector.quitFinished.disconnect(reconnectQuitFinished)
            reconnector = null
        }
    }

    function reconnectHostReady()
    {
        // Resume through the normal start path with a fresh Session, keeping
        // the countdown running in case this attempt fails too
        reconnectTimer.stop()
        reconnecting = false
        secondsTotal = 0
        window.closeOverlays()
        session = reconnector.createSession()
        reconnector.hostReady.disconnect(reconnectHostReady)
        reconnector.appNotRunning.disconnect(reconnectAppNotRunning)
        reconnector.quitFinished.disconnect(reconnectQuitFinished)
        reconnector = null

        isResume = true
        stageText = qsTr("Resuming")
        startSession()
    }

    function reconnectAppNotRunning()
    {
        endReconnect()
        errorText = qsTr("%1 is no longer running on %2.").arg(appName).arg(hostName)
        finishStream(0)
    }

    // B / Esc: stop trying and leave like a normal disconnect (the app
    // keeps running on the host)
    function stopReconnect()
    {
        endReconnect()
        errorText = ""
        finishStream(0)
    }

    function giveUpReconnect()
    {
        endReconnect()
        errorText = lostErrorText
        finishStream(0)
    }

    function confirmQuitFromReconnect()
    {
        window.ask({
            title: qsTr("Quit %1?").arg(appName),
            text: qsTr("It is still running on %1. Unsaved progress will be lost.").arg(hostName),
            buttons: [{text: qsTr("Keep trying")}, {text: qsTr("Quit game"), danger: true, run: quitFromReconnect}]
        })
    }

    // Quit the game on the host, then leave
    function quitFromReconnect()
    {
        if (!reconnector) {
            return
        }
        reconnectQuitting = true
        reconnectTimer.stop()
        secondsTotal = 0
        busy = true
        stageText = qsTr("Quitting the game")
        reconnector.quitHostApp()
    }

    function reconnectQuitFinished(error)
    {
        endReconnect()
        errorText = error
        finishStream(0)
    }

    onCancelRequested: stopReconnect()
    onQuitRequested: confirmQuitFromReconnect()

    Timer {
        id: reconnectTimer
        interval: 1000
        repeat: true
        onTriggered: updateReconnectCountdown()
    }

    StackView.onDeactivating: {
        // Re-enable GUI gamepad usage now
        SdlGamepadKeyNavigation.enable()

        // Disconnect signals from the Session object
        if (session) {
            disconnectSession()
        }
    }

    StackView.onActivated: {
        // Only start once, in case this segue is ever re-activated
        if (!streamLoader.active) {
            startSession()
        }
    }

    Timer {
        id: startSessionTimer
        interval: 0
        onTriggered: {
            // Garbage collect QML stuff before we start streaming,
            // since we'll probably be streaming for a while and we
            // won't be able to GC during the stream.
            gc()

            // Run the streaming session to completion
            session.start()
        }
    }

    Loader {
        id: streamLoader
        active: false
        asynchronous: true

        onLoaded: {
            // Set the hint text. We do this here rather than
            // in the hintText control itself to synchronize
            // with Session.exec() which requires no concurrent
            // gamepad usage.
            tip = qsTr("%1 leaves the stream").arg(SdlGamepadKeyNavigation.getConnectedGamepads() > 0 ?
                                                       qsTr("Start+Select+L1+R1") : qsTr("Ctrl+Alt+Shift+Q"))

            // Stop GUI gamepad usage now
            SdlGamepadKeyNavigation.disable()

            // Initialize the session and probe for host/client capabilities
            if (!session.initialize(window)) {
                sessionFinished(0);
                return;
            }

            // This spinner is shown only after session.initialize() has completed
            // to prevent active animations from running during decoder probing,
            // which causes re-entrant event loop livelocks with libdecor-gtk.
            busy = true

            // Warnings stay up while the connection is made. They don't hold it up.
            for (var i = 0; i < session.launchWarnings.length; i++) {
                console.warn(session.launchWarnings[i])
            }
            warnings = session.launchWarnings

            startSessionTimer.start()
        }

        sourceComponent: Item {}
    }
}
