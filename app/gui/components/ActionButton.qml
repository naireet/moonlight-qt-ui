import QtQuick 2.15

import Theme 1.0

// A button with text, an icon or both. Neutral unless it is the primary action
// or destroys something.
Rectangle {
    id: button

    property string text
    property string iconName
    property bool primary: false
    property bool danger: false
    // No fill until hovered, for quiet actions on a backdrop
    property bool quiet: false
    readonly property bool navTarget: true
    readonly property bool hovered: mouse.containsMouse && Theme.showHover

    signal clicked()

    readonly property color contentColor: !enabled ? Theme.textDisabled : primary ? Theme.onAccent : danger ? Theme.danger : Theme.text

    implicitWidth: text !== "" ? content.width + Theme.s5 * 2 : height
    implicitHeight: Theme.target
    radius: Theme.radius
    activeFocusOnTab: true
    scale: mouse.pressed ? 0.97 : 1
    color: !enabled ? Theme.raised
         : primary ? (hovered ? Theme.accentHover : Theme.accent)
         : danger ? Theme.dangerFill
         : hovered ? Theme.controlHover
         : quiet ? "transparent" : Theme.control

    Behavior on scale { NumberAnimation { duration: Theme.fast } }

    Accessible.role: Accessible.Button
    Accessible.name: text

    Row {
        id: content
        anchors.centerIn: parent
        spacing: Theme.s2

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: name !== ""
            name: button.iconName
            color: button.contentColor
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: button.text
            color: button.contentColor
            font.bold: true
            width: Math.min(implicitWidth, Theme.px(420))
        }
    }

    FocusRing {
        active: button.activeFocus
        cornerRadius: button.radius
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            button.forceActiveFocus()
            button.clicked()
        }
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            if (!event.isAutoRepeat) {
                button.clicked()
            }
            event.accepted = true
        }
    }
}