import QtQuick 2.15

import Theme 1.0

// On-screen keys for a pad, so a name or address can be typed without Steam's
// keyboard. A real keyboard types straight into the field instead.
Column {
    id: keypad

    property bool digits: false
    property bool upper: false

    signal typed(string text)
    signal backspace()

    readonly property var rows: digits ? ["123", "456", "789", "x0"]
                                       : ["1234567890", "qwertyuiop", "asdfghjkl-", "zxcvbnm.:_"]
    readonly property int columns: rows[0].length

    function focusFirst() {
        keyRows.itemAt(0).firstKey().forceActiveFocus()
    }

    spacing: Theme.s2
    width: digits ? Theme.px(320) : parent.width

    Repeater {
        id: keyRows
        model: keypad.rows

        Row {
            readonly property string letters: modelData
            function firstKey() { return keys.itemAt(0) }
            spacing: Theme.s2

            Repeater {
                id: keys
                model: letters.length

                ActionButton {
                    text: keypad.upper ? letters[index].toUpperCase() : letters[index]
                    width: (keypad.width - (keypad.columns - 1) * Theme.s2) / keypad.columns
                    height: Theme.px(48)
                    color: hovered ? Theme.controlHover : Theme.raised
                    onClicked: keypad.typed(text)
                }
            }
        }
    }

    Row {
        spacing: Theme.s2

        ActionButton {
            visible: !keypad.digits
            width: Theme.px(110)
            height: Theme.px(48)
            iconName: "shift"
            primary: keypad.upper
            onClicked: keypad.upper = !keypad.upper
        }

        ActionButton {
            visible: !keypad.digits
            width: keypad.width - Theme.px(110) * 2 - Theme.s2 * 2
            height: Theme.px(48)
            iconName: "space"
            onClicked: keypad.typed(" ")
        }

        ActionButton {
            width: keypad.digits ? keypad.width : Theme.px(110)
            height: Theme.px(48)
            iconName: "backspace"
            onClicked: keypad.backspace()
        }
    }
}