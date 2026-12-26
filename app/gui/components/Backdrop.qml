import QtQuick 2.15
import QtQuick.Window 2.15

import StreamingPreferences 1.0
import Theme 1.0

// The one backdrop behind every page. Pages say which kind they want:
//   "hosts"    the drifting colors
//   "library"  the focused game's art, or still colors if that is the setting
//   "session"  the game's art, still
//   "calm"     plain canvas
// The art and colors are finished textures (see uiimageprovider.cpp), so all
// this does at runtime is move or fade them.
//
// A second one with "edges" set goes on top of a scrolling page. It has the same
// picture with a hole in it, so what scrolls fades into the backdrop.
Rectangle {
    id: backdrop

    property string kind: "calm"
    property string artUrl: ""

    property bool edges: false
    // The covered part at each end and the length of the fade that follows it
    property int topSolid: 0
    property int topFade: 0
    property int bottomSolid: 0
    property int bottomFade: 0

    readonly property int style: StreamingPreferences.backgroundStyle
    readonly property bool colorful: style !== StreamingPreferences.BackgroundSolid
    readonly property bool showColors: kind === "hosts" && colorful
    readonly property bool drifting: showColors && Theme.motion && window.active &&
                                     StreamingPreferences.backgroundMotionTier === StreamingPreferences.MotionSubtle

    // Larger than this gains nothing, since there is no detail in them
    readonly property real textureScale: Math.min(Screen.devicePixelRatio, 1920 / Math.max(1, width), 1200 / Math.max(1, height))
    readonly property int textureWidth: Math.round(width * textureScale)
    readonly property int textureHeight: Math.round(height * textureScale)

    readonly property string picture: {
        if (kind !== "library" && kind !== "session" || width <= 0 || height <= 0) {
            return ""
        }
        var useArt = artUrl !== "" && (kind === "session" || style === StreamingPreferences.BackgroundAppArt)
        if (!useArt && !colorful && !edges) {
            return ""
        }
        var holes = edges ? [topSolid, topFade, bottomSolid, bottomFade].map((length) => Math.round(length * textureScale)).join(",") : "none"
        return "image://art/" + (useArt ? "backdrop" : colorful ? "colors" : "plain") + "/" + textureWidth + "/" + textureHeight +
               "/" + holes + "/" + (useArt ? encodeURIComponent(artUrl) : "-")
    }

    color: edges ? "transparent" : Theme.canvas
    clip: true

    onPictureChanged: {
        // Wait until the focus rests before loading anything, except when
        // there is nothing to show yet
        pictureTimer.interval = kind === "session" || !artA.current && !artB.current ? 0 : 220
        pictureTimer.restart()
    }

    Timer {
        id: pictureTimer
        onTriggered: {
            var current = artB.current ? artB : artA
            var other = artB.current ? artA : artB
            if (backdrop.picture === "") {
                artA.current = false
                artB.current = false
            }
            else if (!current.current || "" + current.source !== backdrop.picture) {
                other.source = backdrop.picture
                other.waiting = true
                other.trySwap()
            }
        }
    }

    Item {
        id: colors
        anchors.fill: parent
        opacity: backdrop.showColors ? 1 : 0
        visible: opacity > 0

        Behavior on opacity { NumberAnimation { duration: Theme.slow } }

        Image {
            id: back
            property real drift: 0
            width: parent.width * 1.2
            height: parent.height * 1.2
            x: -parent.width * (0.1 + 0.09 * drift)
            y: -parent.height * (0.1 - 0.06 * drift)
            source: backdrop.colorful && colors.visible ? "image://art/aurora/back/" + backdrop.textureWidth + "/" + backdrop.textureHeight : ""
            asynchronous: true
            smooth: true

            SequentialAnimation on drift {
                running: backdrop.drifting
                loops: Animation.Infinite
                NumberAnimation { to: 1; duration: 26000; easing.type: Easing.InOutSine }
                NumberAnimation { to: -1; duration: 52000; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: 26000; easing.type: Easing.InOutSine }
            }
        }

        Image {
            property real drift: 0
            width: parent.width * 1.3
            height: parent.height * 1.2
            x: -parent.width * (0.15 - 0.14 * drift)
            y: -parent.height * (0.1 + 0.05 * drift)
            source: back.source != "" ? "image://art/aurora/front/" + backdrop.textureWidth + "/" + backdrop.textureHeight : ""
            asynchronous: true
            smooth: true

            SequentialAnimation on drift {
                running: backdrop.drifting
                loops: Animation.Infinite
                NumberAnimation { to: 1; duration: 19000; easing.type: Easing.InOutSine }
                NumberAnimation { to: -1; duration: 38000; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: 19000; easing.type: Easing.InOutSine }
            }
        }
    }

    // Two images take turns, the new one fading in over the old one
    BackdropArt {
        id: artA
        other: artB
        shown: backdrop.picture !== ""
        instant: backdrop.kind === "session"
    }

    BackdropArt {
        id: artB
        other: artA
        shown: backdrop.picture !== ""
        instant: backdrop.kind === "session"
    }
}