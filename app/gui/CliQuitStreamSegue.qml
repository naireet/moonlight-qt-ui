import QtQuick 2.15
import QtQuick.Controls 2.15

import ComputerManager 1.0

import "components"

SessionScreen {
    stageText: qsTr("Connecting to the PC")
    cancelText: qsTr("Cancel")

    function showTarget() {
        var target = launcher.target()
        hostName = target.computer
        appName = target.app
        boxArtImageUrl = target.boxArt
    }

    function onSearchingComputer() {
        hostName = launcher.target().computer
    }

    function onQuittingApp() {
        // Too late to change your mind from here on
        cancelText = ""
        showTarget()
        stageText = qsTr("Quitting the game")
    }

    function onFailure(message) {
        busy = false
        cancelText = ""
        stageText = qsTr("Didn't quit")
        window.showError(qsTr("Couldn't quit the game"), message,
                         "https://github.com/moonlight-stream/moonlight-docs/wiki/Troubleshooting", function() { Qt.quit() })
    }

    onCancelRequested: Qt.quit()

    StackView.onActivated: {
        if (!launcher.isExecuted()) {
            launcher.searchingComputer.connect(onSearchingComputer)
            launcher.quittingApp.connect(onQuittingApp)
            launcher.failed.connect(onFailure)
            launcher.execute(ComputerManager)
        }
    }
}
