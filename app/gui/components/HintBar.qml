import QtQuick 2.15

import Theme 1.0

// What the buttons do right now. Takes [{action: "accept", text: "Play"}, ...]
// and stands on the right, with the ones marked "start" on the left.
Item {
    id: bar

    property var hints: []

    height: Theme.hintHeight

    Repeater {
        model: 2

        Row {
            readonly property bool start: index === 0

            anchors.left: start ? parent.left : undefined
            anchors.right: start ? undefined : parent.right
            anchors.leftMargin: Theme.margin
            anchors.rightMargin: Theme.margin
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.s5

            Repeater {
                model: bar.hints.filter((hint) => !!hint.start === start)

                Row {
                    spacing: Theme.s2

                    ButtonGlyph {
                        anchors.verticalCenter: parent.verticalCenter
                        action: modelData.action
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.text
                        font.pixelSize: Theme.fontSmall
                        color: Theme.textSecondary
                    }
                }
            }
        }
    }
}