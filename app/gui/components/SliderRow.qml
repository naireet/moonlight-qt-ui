import QtQuick 2.15

import Theme 1.0

// A setting on a scale. Left and right change it, in larger steps the longer
// they are held. Asks for changes through moved(value).
SettingRow {
    id: row

    property real value: 0
    property real from: 0
    property real to: 100
    property real step: 1
    property string valueText: "" + value

    signal moved(real value)

    property int repeats: 0

    function set(target) {
        var snapped = Math.max(from, Math.min(to, from + Math.round((target - from) / step) * step))
        if (snapped !== value) {
            moved(snapped)
        }
    }

    onKeyPressed: (event) => {
        if (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right) {
            return
        }
        repeats = event.isAutoRepeat ? repeats + 1 : 0
        // A long scale speeds up a lot, a short one hardly
        var range = (to - from) / step
        var steps = repeats < 6 ? 1 : Math.max(1, Math.round(range / (repeats < 16 ? 150 : 50)))
        set(value + (event.key === Qt.Key_Left ? -1 : 1) * steps * step)
        event.accepted = true
    }

    Accessible.role: Accessible.Slider

    Row {
        spacing: Theme.s4

        Item {
            id: track
            readonly property real fraction: (row.value - row.from) / Math.max(row.step, row.to - row.from)
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.px(280)
            height: Theme.px(44)

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: Theme.px(6)
                radius: height / 2
                color: Theme.controlHover
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: handle.x + handle.width / 2
                height: Theme.px(6)
                radius: height / 2
                color: row.enabled ? Theme.accent : Theme.textDisabled
            }

            Rectangle {
                id: handle
                anchors.verticalCenter: parent.verticalCenter
                x: track.fraction * (track.width - width)
                width: Theme.px(24)
                height: width
                radius: width / 2
                color: row.enabled ? Theme.text : Theme.textDisabled
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -Theme.s2
                preventStealing: true
                enabled: row.enabled
                function follow(x) {
                    row.set(row.from + (x - Theme.s2 - handle.width / 2) / (track.width - handle.width) * (row.to - row.from))
                }
                onPressed: (event) => {
                    row.forceActiveFocus()
                    follow(event.x)
                }
                onPositionChanged: (event) => follow(event.x)
            }
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.px(104)
            horizontalAlignment: Text.AlignRight
            text: row.valueText
            font.bold: true
            font.features: ({ "tnum": 1 })
        }
    }
}
