import QtQuick 2.15

import Theme 1.0

// The one screen for everything around a stream: launching, reconnecting,
// quitting, pairing and all of it from the command line. It shows the game, the
// PC and what is happening. Pages built on it only fill in the words.
FocusScope {
    id: screen

    readonly property bool isSession: true
    readonly property string backdrop: "session"
    readonly property string backdropArt: boxArtImageUrl

    property string appName
    property string hostName
    property string boxArtImageUrl
    // What is happening right now, in one line
    property string stageText
    property bool busy: true
    // Seconds left and in total, for a countdown
    property int secondsLeft: 0
    property int secondsTotal: 0
    // A PIN to type in on the PC
    property string code
    property var warnings: []
    // Turned off just before the screen makes way for the stream
    property bool contentVisible: true
    // What B does, or empty if it can't be stopped now
    property string cancelText
    // Offers to quit the game on the PC with Y, if set
    property string quitText
    property string tip

    readonly property var hints: (quitText !== "" ? [{action: "profile", text: quitText}] : [])
                                 .concat(cancelText !== "" ? [{action: "back", text: cancelText}] : [])

    signal cancelRequested()
    signal quitRequested()

    focus: true

    // Nothing gets past this screen to the pages underneath
    Keys.onPressed: (event) => {
        event.accepted = true
        if (event.isAutoRepeat) {
            return
        }
        switch (event.key) {
        case Qt.Key_Escape:
        case Qt.Key_Back:
        case Qt.Key_Cancel:
            if (cancelText !== "") {
                cancelRequested()
            }
            break
        case Qt.Key_Call:
        case Qt.Key_P:
        case Qt.Key_Y:
            // Gamepad Y arrives as Key_Call (see SdlGamepadKeyNavigation)
            if (quitText !== "") {
                quitRequested()
            }
            break
        }
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: Theme.s7
        visible: screen.contentVisible

        GameTile {
            anchors.verticalCenter: parent.verticalCenter
            visible: screen.appName !== ""
            width: Theme.px(276)
            height: Theme.px(368)
            cornerRadius: Theme.radiusLarge
            name: screen.appName
            artUrl: screen.boxArtImageUrl
            collectorGame: true
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(Theme.px(620), screen.width - Theme.margin * 2 - (screen.appName !== "" ? Theme.px(276) + content.spacing : 0))
            spacing: Theme.s4

            Column {
                width: parent.width
                spacing: Theme.s1

                Label {
                    width: parent.width
                    visible: text !== ""
                    text: screen.appName !== "" ? screen.appName : screen.hostName
                    font.pixelSize: Theme.fontDisplay
                    font.bold: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    lineHeight: 0.95
                }

                Label {
                    width: parent.width
                    visible: screen.appName !== "" && text !== ""
                    text: screen.hostName
                    color: Theme.textSecondary
                }
            }

            Label {
                visible: screen.code !== ""
                text: screen.code
                font.pixelSize: Theme.px(76)
                font.bold: true
                font.letterSpacing: Theme.px(14)
            }

            Label {
                width: parent.width
                text: screen.stageText
                font.pixelSize: Theme.px(24)
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }

            // One or the other, in the same place
            Item {
                width: parent.width
                height: Theme.px(40)

                Spinner {
                    visible: screen.busy && screen.secondsTotal === 0
                }

                Label {
                    visible: screen.secondsTotal > 0
                    anchors.bottom: parent.bottom
                    text: qsTr("%1 left").arg(Math.floor(screen.secondsLeft / 60) + ":" + ("0" + screen.secondsLeft % 60).slice(-2))
                    font.pixelSize: Theme.fontSmall
                    color: Theme.textSecondary
                }

                Rectangle {
                    visible: screen.secondsTotal > 0
                    width: parent.width
                    height: Theme.px(6)
                    radius: height / 2
                    color: Theme.control

                    Rectangle {
                        width: screen.secondsTotal > 0 ? parent.width * Math.min(1, screen.secondsLeft / screen.secondsTotal) : 0
                        height: parent.height
                        radius: height / 2
                        color: Theme.accent
                    }
                }
            }

            Repeater {
                model: screen.warnings

                Row {
                    width: parent.width
                    spacing: Theme.s2

                    Icon {
                        name: "warning"
                        color: Theme.warning
                        size: Theme.px(20)
                    }

                    Label {
                        width: parent.width - Theme.px(20) - parent.spacing
                        text: modelData
                        font.pixelSize: Theme.fontSmall
                        color: Theme.textSecondary
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                }
            }
        }
    }

    Label {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.leftMargin: Theme.margin
        height: Theme.hintHeight
        visible: screen.contentVisible && text !== ""
        text: screen.tip
        font.pixelSize: Theme.fontSmall
        color: Theme.textSecondary
    }

    // The hint bar is hidden for a mouse or touchscreen, so give them buttons
    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Theme.s5
        spacing: Theme.s3
        visible: screen.contentVisible && !Theme.showFocus

        ActionButton {
            visible: screen.quitText !== ""
            danger: true
            text: screen.quitText
            onClicked: screen.quitRequested()
        }

        ActionButton {
            visible: screen.cancelText !== ""
            text: screen.cancelText
            onClicked: screen.cancelRequested()
        }
    }
}
