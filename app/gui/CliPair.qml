import QtQuick 2.15
import QtQuick.Controls 2.15

import ComputerManager 1.0

import "components"

SessionScreen {
    stageText: qsTr("Connecting to the PC")
    cancelText: qsTr("Cancel")

    function onSearchingComputer() {
        stageText = qsTr("Connecting to the PC")
    }

    function onPairing(pcName, pin) {
        hostName = pcName
        code = pin
        stageText = qsTr("Enter this PIN on %1. With Sunshine, open its web page there and go to PIN.").arg(pcName)
    }

    function onFailed(message) {
        busy = false
        code = ""
        cancelText = ""
        stageText = qsTr("Not paired")
        window.showError(qsTr("Pairing failed"), message,
                         "https://github.com/moonlight-stream/moonlight-docs/wiki/Troubleshooting", function() { Qt.quit() })
    }

    function onSuccess() {
        busy = false
        code = ""
        cancelText = ""
        stageText = qsTr("Paired")
        var dialog = window.ask({
            title: qsTr("Paired"),
            text: qsTr("You can stream from %1 now.").arg(hostName),
            iconName: "ok",
            buttons: [{text: qsTr("OK"), run: () => Qt.quit()}]
        })
        dialog.cancelled.connect(function() { Qt.quit() })
    }

    // Allow user to back out of pairing
    onCancelRequested: Qt.quit()

    StackView.onActivated: {
        if (!launcher.isExecuted()) {
            launcher.searchingComputer.connect(onSearchingComputer)
            launcher.pairing.connect(onPairing)
            launcher.failed.connect(onFailed)
            launcher.success.connect(onSuccess)
            launcher.execute(ComputerManager)
        }
    }
}
