import QtQuick 2.15

import SdlGamepadKeyNavigation 1.0
import StreamingPreferences 1.0
import Theme 1.0

// The button or key for an action, drawn the way it is printed on the pad:
// accept, back, options, profile, settings, view, pages or arrows
Row {
    id: glyph

    property string action
    readonly property bool keyboard: Theme.inputMode === "keyboard"

    spacing: Theme.s1

    // Where a face button sits: 0 bottom, 1 right, 2 left, 3 top. The setting
    // swaps bottom with right and left with top.
    readonly property int position: {
        var base = ["accept", "back", "options", "profile"].indexOf(action)
        if (base < 0) {
            return -1
        }
        return StreamingPreferences.swapFaceButtons ? [1, 0, 3, 2][base] : base
    }

    readonly property var parts: {
        if (keyboard) {
            switch (action) {
            case "accept": return [qsTr("Enter")]
            case "back": return [qsTr("Esc")]
            case "options": return [qsTr("O")]
            case "profile": return [qsTr("P")]
            case "settings": return [qsTr("S")]
            case "view": return [qsTr("V")]
            case "pages": return [qsTr("PgUp"), qsTr("PgDn")]
            default: return ["←", "↑", "↓", "→"]
            }
        }
        switch (action) {
        case "settings": return ["icon:menu"]
        case "view": return ["icon:copy"]
        case "pages": return SdlGamepadKeyNavigation.padStyle === "playstation" ? ["L1", "R1"] : ["LB", "RB"]
        case "arrows": return ["icon:dpad"]
        }
        switch (SdlGamepadKeyNavigation.padStyle) {
        case "playstation": return ["icon:" + ["cross", "circle", "square", "triangle"][position]]
        case "nintendo": return [["B", "A", "Y", "X"][position]]
        default: return [["A", "B", "X", "Y"][position]]
        }
    }

    Repeater {
        model: glyph.parts

        Rectangle {
            readonly property bool isIcon: modelData.indexOf("icon:") === 0
            readonly property bool round: glyph.position >= 0 && !glyph.keyboard

            height: Theme.px(28)
            width: round ? height : Math.max(height, letter.implicitWidth + Theme.s4)
            radius: round ? height / 2 : Theme.radiusSmall
            color: Theme.control

            Label {
                id: letter
                anchors.centerIn: parent
                visible: !parent.isIcon
                text: parent.isIcon ? "" : modelData
                font.pixelSize: Theme.fontSmall
                font.bold: true
            }

            Icon {
                anchors.centerIn: parent
                visible: parent.isIcon
                name: parent.isIcon ? modelData.slice(5) : ""
                size: Theme.px(16)
            }
        }
    }
}