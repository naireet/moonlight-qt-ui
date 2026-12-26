import QtQuick 2.15

import Theme 1.0

// One PC: covers of its games, its name and state, and the thing to do next.
// The card itself is the control; the label at the bottom only names what
// pressing it does.
Rectangle {
    id: card

    property string name
    property bool online: false
    property bool paired: false
    property bool wakeable: false
    property bool unknown: false
    property bool supported: true
    property string runningApp
    property var covers: []
    // With one PC there is room for all five covers
    property bool wide: false
    // Puts the action under the name, for narrow cards
    property bool stacked: false
    readonly property bool navTarget: true

    signal activated()
    signal optionsRequested()

    readonly property bool ready: online && paired && supported
    readonly property string stateText: unknown ? qsTr("Connecting")
                                      : !online ? qsTr("Offline")
                                      : !paired ? qsTr("Not paired")
                                      : !supported ? qsTr("Needs an update")
                                      : runningApp !== "" ? qsTr("Running %1").arg(runningApp)
                                      : qsTr("Online")
    readonly property string actionText: unknown ? ""
                                       : !online ? (wakeable ? qsTr("Wake") : qsTr("Options"))
                                       : !paired ? qsTr("Pair")
                                       : qsTr("Open")

    readonly property int coverCount: wide ? 5 : 3
    readonly property int coverWidth: Math.floor((width - Theme.s5 * 2 - (coverCount - 1) * Theme.s2) / coverCount)

    height: art.height + info.height + Theme.s5 * 3
    radius: Theme.radiusLarge
    color: mouse.containsMouse && Theme.showHover ? Theme.raised : Theme.surface
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.name: name + ", " + stateText

    Item {
        id: art
        x: Theme.s5
        y: Theme.s5
        width: parent.width - Theme.s5 * 2
        height: Math.round(card.coverWidth * 4 / 3)

        Row {
            spacing: Theme.s2
            opacity: card.ready ? 1 : 0.3

            Repeater {
                model: Math.min(card.covers.length, card.coverCount)

                GameTile {
                    width: card.coverWidth
                    height: art.height
                    cornerRadius: Theme.radiusSmall
                    name: card.covers[index].name
                    artUrl: card.covers[index].boxArt
                }
            }
        }

        // Nothing cached yet, like before pairing
        Rectangle {
            anchors.fill: parent
            visible: card.covers.length === 0
            radius: Theme.radiusSmall
            color: Theme.raised

            Icon {
                anchors.centerIn: parent
                name: card.online && !card.paired ? "lock" : "monitor"
                size: Theme.px(64)
                color: Theme.textSecondary
            }
        }
    }

    Item {
        id: info
        x: Theme.s5
        anchors.top: art.bottom
        anchors.topMargin: Theme.s5
        width: parent.width - Theme.s5 * 2
        height: card.stacked ? names.height + Theme.s4 + action.height : Math.max(names.height, action.height)

        Column {
            id: names
            y: card.stacked ? 0 : (parent.height - height) / 2
            width: parent.width - (action.visible && !card.stacked ? action.width + Theme.s4 : 0)
            spacing: Theme.s1

            Label {
                width: parent.width
                text: card.name
                font.pixelSize: Theme.fontTitle
                font.bold: true
            }

            Row {
                width: parent.width
                spacing: Theme.s2

                Rectangle {
                    id: dot
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.px(10)
                    height: width
                    radius: width / 2
                    color: card.unknown || !card.online ? Theme.textDisabled : card.ready ? Theme.good : Theme.warning
                }

                Label {
                    width: parent.width - dot.width - parent.spacing
                    text: card.stateText
                    color: Theme.textSecondary
                }
            }
        }

        // Only the PC in focus shows its action in the accent color
        Rectangle {
            id: action
            readonly property bool lit: card.activeFocus || !Theme.showFocus
            anchors.right: parent.right
            y: card.stacked ? parent.height - height : (parent.height - height) / 2
            visible: card.actionText !== ""
            width: card.stacked ? parent.width : actionLabel.width + Theme.s5 * 2
            height: Theme.target
            radius: Theme.radius
            color: lit ? Theme.accent : Theme.control

            Label {
                id: actionLabel
                anchors.centerIn: parent
                text: card.actionText
                font.bold: true
                color: action.lit ? Theme.onAccent : Theme.text
            }
        }
    }

    FocusRing {
        active: card.activeFocus
        cornerRadius: card.radius
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (event) => {
            card.forceActiveFocus()
            if (event.button === Qt.RightButton) {
                card.optionsRequested()
            }
            else {
                card.activated()
            }
        }
        onPressAndHold: {
            card.forceActiveFocus()
            card.optionsRequested()
        }
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            if (!event.isAutoRepeat) {
                card.activated()
            }
            event.accepted = true
        }
    }
}
