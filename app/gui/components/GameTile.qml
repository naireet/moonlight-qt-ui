import QtQuick 2.15
import QtQuick.Window 2.15

import Theme 1.0

// A game's box art, or a plain colored tile with its name when there is none
Item {
    id: tile

    property string name
    property string artUrl
    property bool collectorGame: false
    property bool running: false
    property bool favorite: false
    property bool pinned: false
    property bool hiddenGame: false
    property bool moving: false
    property bool focused: false
    property bool hovered: false
    property real cornerRadius: Theme.radius
    // Set when the tile is drawn smaller than its size
    property bool scaled: false
    // Darkens the tile, from 0 to 1
    property real shade: 0

    readonly property int ringSpace: Theme.focusGap + Theme.focusWidth

    readonly property bool hasArt: art.status === Image.Ready && art.implicitWidth > 1
    readonly property bool noArt: artUrl === "" || art.status === Image.Error || art.status === Image.Ready && art.implicitWidth <= 1

    // Sets the focus ring off from the tiles around it, however close they are
    Rectangle {
        anchors.fill: parent
        anchors.margins: -tile.ringSpace - Theme.focusGap
        radius: tile.cornerRadius - anchors.margins
        color: Theme.canvas
        visible: tile.focused && Theme.showFocus
    }

    Rectangle {
        anchors.fill: parent
        radius: tile.cornerRadius
        color: tile.noArt ? Theme.artColor(tile.name) : Theme.surface
        visible: !tile.hasArt
        opacity: tile.hiddenGame ? 0.4 : 1

        Icon {
            visible: tile.noArt
            x: Math.round(tile.width * 0.09)
            y: x
            name: "gamepad"
            size: Math.round(tile.width * 0.2)
            opacity: 0.6
        }

        Label {
            visible: tile.noArt
            anchors.fill: parent
            anchors.margins: Math.round(tile.width * 0.09)
            anchors.bottomMargin: tile.running ? strip.height + Theme.s2 : anchors.margins
            verticalAlignment: Text.AlignBottom
            text: tile.name
            font.pixelSize: Math.max(Theme.fontSmall, Math.round(tile.width * 0.115))
            font.bold: true
            wrapMode: Text.Wrap
            maximumLineCount: 5
            lineHeight: 1.05
        }
    }

    Image {
        id: art
        anchors.fill: parent
        asynchronous: true
        source: tile.width > 0 ? window.tileUrl(tile.artUrl, tile.width, tile.height, tile.cornerRadius, tile.collectorGame) : ""
        opacity: tile.hiddenGame ? 0.4 : 1
        visible: tile.hasArt
        smooth: true
        mipmap: tile.scaled
    }

    // The bottom strip has the tile's own corners
    Rectangle {
        id: strip
        visible: tile.running
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Theme.s2
        height: Theme.px(34)
        radius: Theme.radiusSmall
        color: "#e6090a0d"

        Row {
            anchors.centerIn: parent
            spacing: Theme.s2

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.px(9)
                height: width
                radius: width / 2
                color: Theme.good
            }

            Label {
                text: qsTr("Running")
                font.pixelSize: Theme.fontSmall
                font.bold: true
            }
        }
    }

    // Quiet marks in the top corner
    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Theme.s2
        spacing: Theme.s1

        Repeater {
            model: [tile.hiddenGame ? "eye-off" : "", tile.pinned ? "profile" : "", tile.favorite ? "star" : ""].filter((name) => name !== "")

            Rectangle {
                width: Theme.px(28)
                height: width
                radius: Theme.radiusSmall
                color: "#cc090a0d"

                Icon {
                    anchors.centerIn: parent
                    name: modelData
                    size: Theme.px(16)
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: tile.cornerRadius
        color: Theme.canvas
        opacity: tile.shade
        visible: opacity > 0
    }

    // Shows that the tile follows the arrows now
    Rectangle {
        anchors.centerIn: parent
        visible: tile.moving
        width: Theme.px(64)
        height: width
        radius: width / 2
        color: Theme.accent

        Icon {
            anchors.centerIn: parent
            name: "move"
            color: Theme.onAccent
            size: Theme.px(32)
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: tile.cornerRadius
        color: "transparent"
        border.width: Math.max(2, Theme.px(2))
        border.color: Theme.text
        opacity: 0.5
        visible: tile.hovered && Theme.showHover
    }

    FocusRing {
        active: tile.focused
        cornerRadius: tile.cornerRadius
    }
}