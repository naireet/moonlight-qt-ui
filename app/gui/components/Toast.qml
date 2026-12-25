import QtQuick 2.15

import Theme 1.0

// A short message that goes away by itself
Rectangle {
    id: toast

    property bool open: false

    function show(message) {
        label.text = message
        open = true
        timer.restart()
    }

    width: label.width + Theme.s5 * 2
    height: label.height + Theme.s4 * 2
    radius: Theme.radius
    color: Theme.control
    opacity: open ? 1 : 0
    visible: opacity > 0

    Behavior on opacity { NumberAnimation { duration: Theme.normal } }

    Label {
        id: label
        anchors.centerIn: parent
        width: Math.min(implicitWidth, Theme.px(640))
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
    }

    Timer {
        id: timer
        interval: 3500
        onTriggered: toast.open = false
    }
}