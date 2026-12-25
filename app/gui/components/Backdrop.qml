import QtQuick 2.15
import QtQuick.Window 2.15

import StreamingPreferences 1.0
import Theme 1.0

// The one backdrop behind every page. Pages say which kind they want:
//   "hosts"    the drifting colors
//   "library"  the focused game's art, or the colors if that is the setting
//   "session"  the game's art, still
//   "calm"     plain canvas
// The art and colors are finished textures (see uiimageprovider.cpp), so all
// this does at runtime is move or fade them.
Rectangle {
    id: backdrop

    property string kind: "calm"
    property string artUrl: ""

    readonly property bool allowColors: StreamingPreferences.backgroundStyle !== StreamingPreferences.BackgroundSolid
    readonly property bool wantsArt: artUrl !== "" &&
                                     (kind === "session" ||
                                      kind === "library" && StreamingPreferences.backgroundStyle === StreamingPreferences.BackgroundAppArt)
    readonly property bool showColors: allowColors && !artShown && (kind === "hosts" || kind === "library")
    readonly property bool artShown: wantsArt && (artA.showing || artB.showing)
    readonly property bool drifting: showColors && Theme.motion && window.active &&
                                     StreamingPreferences.backgroundMotionTier === StreamingPreferences.MotionSubtle

    // Larger than this gains nothing, since there is no detail in them
    readonly property int textureWidth: Math.min(1920, width * Screen.devicePixelRatio)
    readonly property int textureHeight: Math.min(1200, height * Screen.devicePixelRatio)

    color: Theme.canvas
    clip: true

    onArtUrlChanged: artTimer.restart()
    onWantsArtChanged: artTimer.restart()

    // Wait until the focus rests before loading anything
    Timer {
        id: artTimer
        interval: backdrop.kind === "session" ? 0 : 220
        onTriggered: {
            if (!backdrop.wantsArt) {
                return
            }
            var url = "image://art/backdrop/" + backdrop.textureWidth + "/" + backdrop.textureHeight +
                      "/" + encodeURIComponent(backdrop.artUrl)
            var current = artB.current ? artB : artA
            var other = artB.current ? artA : artB
            if ("" + current.source === url && current.current) {
                return
            }
            other.source = url
            other.waiting = true
            other.trySwap()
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
            source: backdrop.allowColors && colors.visible ? "image://art/aurora/back/" + backdrop.textureWidth + "/" + backdrop.textureHeight : ""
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
            id: front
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
        shown: backdrop.wantsArt
        instant: backdrop.kind === "session"
    }

    BackdropArt {
        id: artB
        other: artA
        shown: backdrop.wantsArt
        instant: backdrop.kind === "session"
    }
}