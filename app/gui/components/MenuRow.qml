import QtQuick 2.15

import Theme 1.0

// One entry of a Sheet
Item {
    id: row

    property var entry: ({})
    property bool current: false

    signal chosen()
    signal pointed()

    readonly property bool usable: entry.enabled !== false
    readonly property color contentColor: !usable ? Theme.textDisabled : entry.danger ? Theme.danger : Theme.text

    implicitHeight: entry.heading ? Theme.px(44) : Math.max(Theme.px(56), texts.height + Theme.s4)

    Item {
        anchors.fill: parent
        anchors.leftMargin: Theme.s4
        anchors.rightMargin: Theme.s4

        Label {
            visible: !!row.entry.heading
            text: row.entry.heading || ""
            anchors.left: parent.left
            anchors.leftMargin: Theme.s4
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.s2
            font.pixelSize: Theme.fontSmall
            font.bold: true
            color: Theme.textSecondary
        }

        Rectangle {
            visible: !row.entry.heading
            anchors.fill: parent
            radius: Theme.radius
            color: row.current && Theme.showFocus || mouse.containsMouse && Theme.showHover && row.usable ? Theme.control : "transparent"

            FocusRing {
                // Inside the row, so it keeps clear of the panel's edges
                anchors.margins: 0
                radius: Theme.radius
                active: row.current
            }
        }

        Icon {
            id: icon
            anchors.left: parent.left
            anchors.leftMargin: Theme.s4
            anchors.verticalCenter: parent.verticalCenter
            name: row.entry.icon || ""
            visible: name !== ""
            color: row.contentColor
        }

        Column {
            id: texts
            anchors.left: icon.visible ? icon.right : parent.left
            anchors.leftMargin: icon.visible ? Theme.s3 : Theme.s4
            anchors.right: mark.visible ? mark.left : parent.right
            anchors.rightMargin: Theme.s3
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            visible: !row.entry.heading

            Label {
                width: parent.width
                text: row.entry.text || ""
                color: row.contentColor
            }

            Label {
                width: parent.width
                visible: text !== ""
                text: row.entry.note || ""
                color: Theme.textSecondary
                font.pixelSize: Theme.fontSmall
                wrapMode: Text.Wrap
                maximumLineCount: 3
            }
        }

        Icon {
            id: mark
            anchors.right: parent.right
            anchors.rightMargin: Theme.s4
            anchors.verticalCenter: parent.verticalCenter
            visible: !!row.entry.checked || !!row.entry.submenu
            name: row.entry.submenu ? "chevron-right" : "check"
            color: row.entry.submenu ? Theme.textSecondary : Theme.text
            size: Theme.px(22)
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: !row.entry.heading
            onClicked: {
                row.pointed()
                row.chosen()
            }
        }
    }
}
