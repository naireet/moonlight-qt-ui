import QtQuick 2.15

import Theme 1.0

// Base for everything that opens above a page
FocusScope {
    id: layer

    property Item returnFocus
    property var hints: []
    property bool cancellable: true
    property bool dim: true
    // How far the layer has come in, from 0 to 1. Panels move and fade by it.
    property real shown: 0

    // Lets the layer handle a key first, by accepting the event
    signal keyPressed(var event)
    signal finished()
    signal cancelled()

    // Called once the layer is in place
    function start() {
        forceActiveFocus()
        shown = 1
    }

    function cancel() {
        if (cancellable) {
            finished()
            cancelled()
        }
    }

    // Input goes past us at once; only the picture takes a moment to go
    function leave() {
        enabled = false
        shown = 0
        destroy(Theme.normal + 50)
    }

    anchors.fill: parent

    Behavior on shown { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: layer.dim ? Theme.scrim : "transparent"
        opacity: layer.shown

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            hoverEnabled: true
            onClicked: layer.cancel()
            onWheel: (wheel) => { wheel.accepted = true }
        }
    }

    // Nothing gets past the top layer
    Keys.onPressed: (event) => {
        event.accepted = false
        keyPressed(event)
        if (!event.accepted && (event.key === Qt.Key_Escape || event.key === Qt.Key_Back)) {
            cancel()
        }
        event.accepted = true
    }
}