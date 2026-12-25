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
    readonly property bool showing: current && status === Image.Ready && implicitWidth > 1

    function trySwap() {
        if (waiting && status === Image.Ready) {
            waiting = false
            z = other.z + 1
            current = true
            other.current = false
        }
    }

    anchors.fill: parent
    asynchronous: true
    fillMode: Image.PreserveAspectCrop
    onStatusChanged: trySwap()

    // The old image stays opaque below until the new one covers it
    opacity: shown && showing ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        enabled: !art.instant
        NumberAnimation { duration: Theme.slow }
    }
}