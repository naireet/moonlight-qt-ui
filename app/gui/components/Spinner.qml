import QtQuick 2.15

import Theme 1.0

// Three dots taking turns. Cheap to draw and quiet next to large art.
Row {
    id: spinner

    property bool running: visible
    property int step: 0

    spacing: Theme.s2

    Timer {
        running: spinner.running
        interval: 260
        repeat: true
        onTriggered: spinner.step = (spinner.step + 1) % 4
    }

    Repeater {
        model: 3

        Rectangle {
            width: Theme.px(8)
            height: width
            radius: width / 2
            color: Theme.text
            opacity: spinner.step === index ? 1 : 0.28
        }
    }
}