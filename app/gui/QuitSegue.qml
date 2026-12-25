import QtQuick 2.15
import QtQuick.Controls 2.15

import ComputerManager 1.0
import Session 1.0

import "components"

SessionScreen {
    property var quitRunningAppFn
    property Session nextSession : null
    property string nextAppName : ""
    property string nextBoxArtImageUrl : ""

    stageText: qsTr("Quitting the game")
    // The PC finishes quitting by itself, so there is no need to wait for it
    cancelText: nextSession !== null ? qsTr("Don't start the next game") : qsTr("Back to the library")

    function quitAppCompleted(error)
    {
        // Display a failed dialog if we got an error, and wait for it to close before popping
        if (error !== undefined) {
            nextSession = null
            busy = false
            console.error(error)
            window.showError(qsTr("Couldn't quit %1").arg(appName), error, "", function() {
                stackView.pop(StackView.Immediate)
            })
            return
        }

        // If we're supposed to launch another game after this, do so now
        if (nextSession !== null) {
            var sessionToStart = nextSession
            nextSession = null
            stackView.replace(stackView.currentItem, "qrc:/gui/StreamSegue.qml", {
                                  appName: nextAppName,
                                  hostName: hostName,
                                  session: sessionToStart,
                                  boxArtImageUrl: nextBoxArtImageUrl
                              }, StackView.Immediate)
        }
        else {
            // Exit this view
            stackView.pop(StackView.Immediate)
        }
    }

    onCancelRequested: {
        nextSession = null
        stackView.pop(StackView.Immediate)
    }

    StackView.onActivated: {
        // Connect the quit completion signal
        ComputerManager.quitAppCompleted.connect(quitAppCompleted)

        // Start the quit operation if requested
        if (quitRunningAppFn) {
            quitRunningAppFn()
        }
    }

    StackView.onDeactivating: {
        // Disconnect the signal
        ComputerManager.quitAppCompleted.disconnect(quitAppCompleted)
    }
}
