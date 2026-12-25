import QtQuick 2.15

import Theme 1.0

// One of the two alternating images in Backdrop
Image {
    id: art

    property Item other
    property bool shown: false
    property bool instant: false
    property bool current: false
    property bool waiting: false
    readonly property bool usable: status === Image.Ready && implicitWidth > 1

    function trySwap() {
        if (waiting && status === Image.Ready) {
            waiting = false
            z = other.z + 1
            opacity = 0
            current = true
            fade.stop()
            if (instant || !Theme.motion) {
                finish()
            }
            else {
                fade.start()
            }
        }
    }

    function finish() {
        opacity = 1
        other.current = false
    }

    anchors.fill: parent
    asynchronous: true
    onStatusChanged: trySwap()
    visible: shown && usable && current

    // The old image stays below until this one covers it
    NumberAnimation {
        id: fade
        target: art
        property: "opacity"
        from: 0
        to: 1
        duration: Theme.slow
        onFinished: art.finish()
    }
}