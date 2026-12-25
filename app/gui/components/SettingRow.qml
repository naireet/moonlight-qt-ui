import QtQuick 2.15

import Theme 1.0

// One setting: its name, an explanation if the name isn't enough, and the
// control on the right. The whole row takes the focus and the click.
Rectangle {
    id: row

    property string label
    property string help
    default property alias control: controlSlot.data
    readonly property bool navTarget: true

    signal activated()
    // Lets the row handle a key first, by accepting the event
    signal keyPressed(var event)

    width: parent ? parent.width : 0
    implicitHeight: Math.max(Theme.px(68), texts.height + Theme.s4 * 2, controlSlot.height + Theme.s3 * 2)
    radius: Theme.radius
    color: mouse.containsMouse && Theme.showHover && enabled ? Theme.raised : "transparent"
    activeFocusOnTab: true

    Accessible.name: label
    Accessible.description: help

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            row.forceActiveFocus()
            row.activated()
        }
    }

    Column {
        id: texts
        anchors.left: parent.left
        anchors.leftMargin: Theme.s4
        anchors.right: controlSlot.left
        anchors.rightMargin: Theme.s5
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.px(2)

        Label {
            width: parent.width
            text: row.label
            color: row.enabled ? Theme.text : Theme.textDisabled
            wrapMode: Text.Wrap
        }

        Label {
            width: parent.width
            visible: text !== ""
            text: row.help
            font.pixelSize: Theme.fontSmall
            color: row.enabled ? Theme.textSecondary : Theme.textDisabled
            wrapMode: Text.Wrap
        }
    }

    Item {
        id: controlSlot
        anchors.right: parent.right
        anchors.rightMargin: Theme.s4
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }

    FocusRing {
        // Inside the group's edge, so neighbors stay readable
        anchors.margins: 0
        active: row.activeFocus
        radius: row.radius
    }

    Keys.onPressed: (event) => {
        event.accepted = false
        keyPressed(event)
        if (event.accepted) {
            return
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            if (!event.isAutoRepeat) {
                row.activated()
            }
            event.accepted = true
        }
    }
}
