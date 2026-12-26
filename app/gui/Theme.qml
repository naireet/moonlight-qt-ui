pragma Singleton
import QtQuick 2.15

import SdlGamepadKeyNavigation 1.0
import StreamingPreferences 1.0

// Every color, size and duration in the UI comes from here.
QtObject {
    // main.qml sets this from the window size. Sizes below are for a 1280x800
    // screen, so a docked 4K TV shows the same layout, only larger.
    property real scale: 1

    function px(size) {
        return Math.round(size * scale)
    }

    // Surfaces are flat, each one step lighter than what it stands on.
    // uiimageprovider.cpp bakes the canvas color into the backdrops.
    readonly property color canvas: "#090a0d"
    readonly property color surface: "#14161b"
    readonly property color raised: "#1c1f26"
    readonly property color control: "#282c35"
    readonly property color controlHover: "#343944"
    readonly property color line: "#252931"
    readonly property color scrim: "#b8060709"

    readonly property color text: "#f3f4f6"
    readonly property color textSecondary: "#a9afbb"
    readonly property color textDisabled: "#6d7480"
    readonly property color focus: "#ffffff"

    readonly property color good: "#5fd49a"
    readonly property color warning: "#f0c052"
    readonly property color danger: "#ff8a78"
    readonly property color dangerFill: "#45201d"

    // The user's accent: primary actions, switches that are on, slider fills
    // and progress. Never for selection or headings.
    readonly property color accent: StreamingPreferences.accentColor
    readonly property color accentHover: Qt.lighter(accent, 1.12)
    readonly property color onAccent: 0.2126 * accent.r + 0.7152 * accent.g + 0.0722 * accent.b > 0.36 ? "#0b0c10" : "#ffffff"

    // Behind missing box art. All dark enough for white text.
    readonly property var artColors: ["#4a3a6b", "#2f4f6e", "#2b5a55", "#5b4a2c", "#663a42", "#3f5233", "#45475c", "#5c3a5e"]

    function artColor(name) {
        var hash = 7
        for (var i = 0; i < name.length; i++) {
            hash = (hash * 31 + name.charCodeAt(i)) % 65521
        }
        return artColors[hash % artColors.length]
    }

    readonly property int fontSmall: px(16)
    readonly property int fontBody: px(20)
    readonly property int fontTitle: px(28)
    readonly property int fontDisplay: px(44)

    readonly property int s1: px(4)
    readonly property int s2: px(8)
    readonly property int s3: px(12)
    readonly property int s4: px(16)
    readonly property int s5: px(24)
    readonly property int s6: px(32)
    readonly property int s7: px(48)

    readonly property int radiusSmall: px(8)
    readonly property int radius: px(12)
    readonly property int radiusLarge: px(18)

    readonly property int target: px(52)
    readonly property int headerHeight: px(80)
    readonly property int hintHeight: px(56)
    readonly property int margin: px(40)

    readonly property int focusWidth: Math.max(2, px(3))
    readonly property int focusGap: Math.max(2, px(3))

    readonly property bool motion: StreamingPreferences.backgroundMotionTier !== StreamingPreferences.MotionOff
    readonly property int fast: motion ? 120 : 0
    readonly property int normal: motion ? 180 : 0
    readonly property int slow: motion ? 420 : 0

    // Who owns the highlight: a pad or keyboard shows the focus ring and the
    // button hints, a mouse shows hover, a touchscreen shows neither.
    readonly property string inputMode: SdlGamepadKeyNavigation.inputMode
    readonly property bool showFocus: inputMode === "pad" || inputMode === "keyboard"
    readonly property bool showHover: inputMode === "mouse"

    function icon(name, color, size) {
        // Colors turn into "#rrggbb" strings here
        return "image://icon/" + name + "/" + ("" + color).slice(-6) + "/" + size
    }
}