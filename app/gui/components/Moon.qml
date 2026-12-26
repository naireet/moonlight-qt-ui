import QtQuick 2.15

import Theme 1.0

// The wordmark's moon, slowly turning
Item {
    id: moon

    property int size: Theme.px(30)

    width: size
    height: size

    Image {
        anchors.fill: parent
        source: Theme.icon("moon", Theme.text, moon.size * 2)
        smooth: true

        RotationAnimation on rotation {
            running: Theme.motion && moon.visible
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: 24000
        }
    }
}