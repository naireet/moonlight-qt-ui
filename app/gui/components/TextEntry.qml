import QtQuick 2.15

import Theme 1.0

Rectangle {
    id: field

    property alias text: input.text
    property alias input: input
    property string placeholder
    property bool digits: false
    // The caret stays while the on-screen keys have the focus
    property bool showCaret: false
    readonly property bool navTarget: !showCaret

    signal accepted()

    function insert(text) {
        if (input.selectedText !== "") {
            input.remove(input.selectionStart, input.selectionEnd)
        }
        input.insert(input.cursorPosition, text)
    }

    function backspace() {
        if (input.selectedText !== "") {
            input.remove(input.selectionStart, input.selectionEnd)
        }
        else if (input.cursorPosition > 0) {
            input.remove(input.cursorPosition - 1, input.cursorPosition)
        }
    }

    implicitHeight: Theme.px(60)
    radius: Theme.radius
    color: Theme.control

    onActiveFocusChanged: if (activeFocus) input.forceActiveFocus()

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: Theme.s4
        anchors.rightMargin: Theme.s4
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.text
        font.family: Qt.application.font.family
        font.pixelSize: Theme.px(24)
        clip: true
        activeFocusOnTab: true
        selectByMouse: true
        selectionColor: Theme.accent
        selectedTextColor: Theme.onAccent
        maximumLength: 128
        inputMethodHints: field.digits ? Qt.ImhPreferNumbers | Qt.ImhNoAutoUppercase : Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
        cursorVisible: activeFocus || field.showCaret
        onAccepted: field.accepted()
        // Focusing the field on the pad's behalf must not hide the caret again
        onActiveFocusChanged: cursorVisible = Qt.binding(() => input.activeFocus || field.showCaret)
        cursorDelegate: Rectangle {
            visible: input.cursorVisible
            width: Math.max(2, Theme.px(2))
            color: Theme.text
        }
    }

    Label {
        anchors.fill: input
        visible: input.text === ""
        text: field.placeholder
        font.pixelSize: Theme.px(24)
        color: Theme.textDisabled
    }

    FocusRing {
        active: input.activeFocus
        cornerRadius: field.radius
    }
}