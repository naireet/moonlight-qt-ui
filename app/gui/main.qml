import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15

import ComputerManager 1.0
import AutoUpdateChecker 1.0
import StreamingPreferences 1.0
import StreamingProfileManager 1.0
import SystemProperties 1.0
import SdlGamepadKeyNavigation 1.0
import Theme 1.0

import "components"

ApplicationWindow {
    id: window

    property bool pollingActive: false

    // Set by the language setting to make going back return to the first page.
    // The library stops working after a retranslate().
    property bool clearOnBack: false

    // Session pages (launching, reconnecting, quitting and the CLI pages) set
    // isSession. There is no navigation while one is up.
    readonly property bool navigationEnabled: !!stackView.currentItem && !stackView.currentItem.isSession

    // Set by the update checker
    property string updateVersion: ""
    property string updateUrl: ""

    width: 1280
    height: 800
    minimumWidth: 640
    minimumHeight: 480
    color: Theme.canvas

    // This function runs prior to creation of the initial StackView item
    function doEarlyInit() {
        SdlGamepadKeyNavigation.enable()
    }

    // A handheld and a TV both want the layout to fill the screen. In a desktop
    // window it only grows a little, since the user sits close to it.
    Binding {
        target: Theme
        property: "scale"
        value: {
            var fit = Math.min(window.width / 1280, window.height / 800)
            var desktop = SystemProperties.hasDesktopEnvironment && window.visibility !== Window.FullScreen
            return Math.max(0.8, Math.min(fit, desktop ? 1.25 : 4))
        }
    }

    Component.onCompleted: {
        // Show the window according to the user's preferences
        if (SystemProperties.hasDesktopEnvironment) {
            if (StreamingPreferences.uiDisplayMode == StreamingPreferences.UI_MAXIMIZED) {
                window.showMaximized()
            }
            else if (StreamingPreferences.uiDisplayMode == StreamingPreferences.UI_FULLSCREEN) {
                window.showFullScreen()
            }
            else {
                window.show()
            }
        } else {
            window.showFullScreen()
        }

        if (isGuiLaunch) {
            AutoUpdateChecker.onUpdateAvailable.connect(function(version, url) {
                updateVersion = version
                updateUrl = url
            })
            AutoUpdateChecker.start()

            // Display any modal dialogs for configuration warnings
            if (StreamingPreferences.configurationWarnings) {
                if (SystemProperties.isWow64) {
                    ask({
                        title: qsTr("Wrong version for this PC"),
                        text: qsTr("This version of Moonlight isn't optimized for your PC. Please download the '%1' version of Moonlight for the best streaming performance.").arg(SystemProperties.friendlyNativeArchName),
                        buttons: [{text: qsTr("Later")},
                                  {text: qsTr("Download"), primary: true, run: () => openUrl("https://github.com/moonlight-stream/moonlight-qt/releases")}]
                    })
                }

                // Hardware acceleration and unmapped gamepads are checked asynchronously
                SystemProperties.hasHardwareAccelerationChanged.connect(hasHardwareAccelerationChanged)
                SystemProperties.unmappedGamepadsChanged.connect(hasUnmappedGamepadsChanged)
            }

            // We still need to load the remaining properties even if config warnings are disabled,
            // since some of them are used by the SettingsView to enable/disable certain options.
            SystemProperties.startAsyncLoad()
        }
    }

    function hasHardwareAccelerationChanged() {
        if (!SystemProperties.hasHardwareAcceleration && StreamingPreferences.videoDecoderSelection !== StreamingPreferences.VDS_FORCE_SOFTWARE) {
            showError(qsTr("No hardware video decoder"),
                      qsTr("Moonlight couldn't find a working hardware decoder. Streams may stutter or lag."),
                      "https://github.com/moonlight-stream/moonlight-docs/wiki/Fixing-Hardware-Decoding-Problems")
        }
    }

    function hasUnmappedGamepadsChanged() {
        if (SystemProperties.unmappedGamepads) {
            showError(qsTr("Gamepad not recognized"),
                      qsTr("Moonlight has no button mapping for:") + "\n" + SystemProperties.unmappedGamepads,
                      "https://github.com/moonlight-stream/moonlight-docs/wiki/Gamepad-Mapping")
        }
    }

    // ---- For the pages ----

    function goBack() {
        if (!navigationEnabled) {
            return
        }

        if (stackView.depth <= 1) {
            ask({
                title: qsTr("Quit Moonlight?"),
                buttons: [{text: qsTr("Stay")}, {text: qsTr("Quit"), primary: true, run: () => Qt.quit()}]
            })
        }
        else if (clearOnBack) {
            // Pop all items except the first one
            clearOnBack = false
            stackView.pop(null, StackView.Immediate)
        }
        else {
            stackView.pop(StackView.Immediate)
        }
    }

    function openSettings(section) {
        if (!navigationEnabled || stackView.currentItem.isSettings) {
            return
        }
        stackView.push("qrc:/gui/SettingsView.qml", section ? {section: section} : {}, StackView.Immediate)
    }

    function openProfilePicker() {
        if (!navigationEnabled) {
            return
        }
        var ids = StreamingProfileManager.profileIds()
        var names = StreamingProfileManager.profileNames()
        var entries = ids.map((id, i) => ({
            text: names[i],
            checked: id === StreamingProfileManager.activeProfileId,
            run: () => StreamingProfileManager.setActiveProfile(id)
        }))
        if (!stackView.currentItem.isSettings) {
            entries.push({heading: " "})
            entries.push({text: qsTr("Manage profiles"), icon: "settings", run: () => openSettings("profiles")})
        }
        openSheet({
            title: qsTr("Streaming profile"),
            subtitle: qsTr("Picture, sound and session settings for your next stream"),
            entries: entries,
            startChecked: true
        })
    }

    function openSheet(properties) {
        return overlay.open(sheetComponent, properties)
    }

    function ask(properties) {
        return overlay.open(dialogComponent, properties)
    }

    // closed() is called however the message goes away
    function showError(title, text, helpUrl, closed) {
        var buttons = [{text: qsTr("OK"), run: closed}]
        if (helpUrl && SystemProperties.hasBrowser) {
            buttons.push({text: qsTr("Help"), run: function() {
                openUrl(helpUrl)
                if (closed) {
                    closed()
                }
            }})
        }
        var dialog = ask({title: title, text: text, iconName: "warning", iconColor: Theme.warning, buttons: buttons})
        if (closed) {
            dialog.cancelled.connect(closed)
        }
        return dialog
    }

    function closeOverlays() {
        overlay.closeAll()
    }

    function showToast(message) {
        toast.show(message)
    }

    function hideToast() {
        toast.open = false
    }

    // TODO need to make sure browser is brought to foreground.
    function openUrl(url) {
        Qt.openUrlExternally(url)
    }

    function focusPage() {
        if (stackView.currentItem) {
            stackView.currentItem.forceActiveFocus()
        }
    }

    // Box art cropped to a size and with rounded corners
    function tileUrl(url, width, height, radius, collectorGame) {
        if (!url) {
            return ""
        }
        var ratio = Screen.devicePixelRatio
        return "image://art/tile/" + Math.round(width * ratio) + "/" + Math.round(height * ratio) + "/" + Math.round(radius * ratio) +
               "/" + (collectorGame ? 1 : 0) + "/" + encodeURIComponent(url)
    }

    // ---- The scene ----

    Backdrop {
        anchors.fill: parent
        kind: stackView.currentItem && stackView.currentItem.backdrop || "calm"
        artUrl: stackView.currentItem && stackView.currentItem.backdropArt || ""
    }

    StackView {
        id: stackView
        anchors.fill: parent
        focus: true

        Component.onCompleted: {
            // Perform our early initialization before constructing
            // the initial view and pushing it to the StackView
            doEarlyInit()
            push(initialView, {}, StackView.Immediate)
        }

        onCurrentItemChanged: {
            if (!currentItem) {
                return
            }

            overlay.closeAll()
            focusPage()

            // Pages switch at once and take input right away. Only the picture
            // eases in. Session pages don't, since nothing may animate while
            // the decoder is being probed.
            pageEnter.stop()
            if (!currentItem.isSession && Theme.motion) {
                pageEnter.start()
            }
            else {
                stackView.opacity = 1
                pageShift.y = 0
            }
        }

        transform: Translate { id: pageShift }

        ParallelAnimation {
            id: pageEnter
            NumberAnimation { target: stackView; property: "opacity"; from: 0; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
            NumberAnimation { target: pageShift; property: "y"; from: Theme.px(14); to: 0; duration: Theme.normal; easing.type: Easing.OutCubic }
        }

        Keys.onPressed: (event) => {
            switch (event.key) {
            case Qt.Key_Escape:
            case Qt.Key_Back:
                if (!event.isAutoRepeat) {
                    goBack()
                }
                break
            case Qt.Key_Hangup:
            case Qt.Key_S:
                openSettings()
                break
            case Qt.Key_Call:
            case Qt.Key_P:
                openProfilePicker()
                break
            default:
                return
            }
            event.accepted = true
        }
    }

    HintBar {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: Theme.showFocus && overlay.topLayer === null
        hints: stackView.currentItem && stackView.currentItem.hints || []
    }

    OverlayHost {
        id: overlay
        anchors.fill: parent
    }

    HintBar {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: Theme.showFocus && overlay.topLayer !== null
        hints: overlay.hints
    }

    Toast {
        id: toast
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.hintHeight + Theme.s4
    }

    Component {
        id: sheetComponent
        Sheet {}
    }

    Component {
        id: dialogComponent
        MessageDialog {}
    }

    Shortcut {
        enabled: window.navigationEnabled && overlay.topLayer === null
        sequences: [StandardKey.Preferences]
        onActivated: openSettings()
    }

    Shortcut {
        enabled: window.navigationEnabled && SystemProperties.hasBrowser
        sequences: [StandardKey.HelpContents]
        onActivated: openUrl("https://github.com/moonlight-stream/moonlight-docs/wiki/Setup-Guide")
    }

    // ---- Polling ----

    // This timer keeps us polling for 5 minutes of inactivity
    // to allow the user to work with Moonlight on a second display
    // while dealing with configuration issues. This will ensure
    // machines come online even if the input focus isn't on Moonlight.
    Timer {
        id: inactivityTimer
        interval: 5 * 60000
        onTriggered: {
            if (!active && pollingActive) {
                ComputerManager.stopPollingAsync()
                pollingActive = false
            }
        }
    }

    onVisibleChanged: {
        // Polling is only managed from the window for a normal GUI launch;
        // CLI commands (stream/quit/pair) manage it via the ComputerSeeker.
        if (isGuiLaunch) {
            // When we become invisible while streaming is going on,
            // stop polling immediately.
            if (!visible) {
                inactivityTimer.stop()

                if (pollingActive) {
                    ComputerManager.stopPollingAsync()
                    pollingActive = false
                }
            }
            else if (active) {
                // When we become visible and active again, start polling
                inactivityTimer.stop()

                // Restart polling if it was stopped
                if (!pollingActive) {
                    ComputerManager.startPolling()
                    pollingActive = true
                }
            }
        }

        // Poll for gamepad input only when the window is in focus
        SdlGamepadKeyNavigation.notifyWindowFocus(visible && active)
    }

    onActiveChanged: {
        // Polling is only managed from the window for a normal GUI launch;
        // CLI commands (stream/quit/pair) manage it via the ComputerSeeker.
        if (isGuiLaunch) {
            if (active) {
                // Stop the inactivity timer
                inactivityTimer.stop()

                // Restart polling if it was stopped
                if (!pollingActive) {
                    ComputerManager.startPolling()
                    pollingActive = true
                }
            }
            else {
                // Start the inactivity timer to stop polling
                // if focus does not return within a few minutes.
                inactivityTimer.restart()
            }
        }

        // Poll for gamepad input only when the window is in focus
        SdlGamepadKeyNavigation.notifyWindowFocus(visible && active)
    }
}
