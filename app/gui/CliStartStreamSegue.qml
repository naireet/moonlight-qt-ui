import QtQuick 2.15
import QtQuick.Controls 2.15

import ComputerManager 1.0

import "components"

SessionScreen {
    stageText: qsTr("Connecting to the PC")
    cancelText: qsTr("Cancel")

    // Fills in the names and art once the launcher knows which PC and app it is
    function showTarget() {
        var target = launcher.target()
        hostName = target.computer
        appName = target.app
        boxArtImageUrl = target.boxArt
    }

    function onSearchingComputer() {
        showTarget()
    }

    function onSearchingApp() {
        showTarget()
        stageText = qsTr("Looking for the game")
    }

    function onSessionCreated(name, session) {
        showTarget()
        stackView.push("qrc:/gui/StreamSegue.qml", {
                           appName: name,
                           hostName: hostName,
                           session: session,
                           boxArtImageUrl: boxArtImageUrl,
                           quitAfter: true
                       }, StackView.Immediate)
    }

    function onLaunchFailed(message) {
        console.error(message)
        busy = false
        cancelText = ""
        stageText = qsTr("Didn't start")
        window.showError(qsTr("Couldn't start %1").arg(appName), message,
                         "https://github.com/moonlight-stream/moonlight-docs/wiki/Troubleshooting", function() { Qt.quit() })
    }

    function onAppQuitRequired(runningName) {
        showTarget()
        stageText = qsTr("Another game is running")
        busy = false
        var dialog = window.ask({
            title: qsTr("Quit %1?").arg(runningName),
            text: qsTr("It is still running on %1. Unsaved progress will be lost.").arg(hostName),
            buttons: [{text: qsTr("Cancel"), run: () => Qt.quit()},
                      {text: qsTr("Quit and play %1").arg(appName), danger: true, run: () => quitRunningApp(runningName)}]
        })
        dialog.cancelled.connect(function() { Qt.quit() })
    }

    function quitRunningApp(runningName) {
        stageText = qsTr("Quitting %1").arg(runningName)
        busy = true
        launcher.quitRunningApp()
    }

    onCancelRequested: Qt.quit()

    StackView.onActivated: {
        if (!launcher.isExecuted()) {
            launcher.searchingComputer.connect(onSearchingComputer)
            launcher.searchingApp.connect(onSearchingApp)
            launcher.sessionCreated.connect(onSessionCreated)
            launcher.failed.connect(onLaunchFailed)
            launcher.appQuitRequired.connect(onAppQuitRequired)
            launcher.execute(ComputerManager)
        }
    }
}
