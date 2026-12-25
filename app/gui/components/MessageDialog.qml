import QtQuick 2.15

import Theme 1.0

// A question or message in the middle of the screen, optionally with a text
// field. Buttons: {text, primary, danger, run, keepOpen}, the safe one first:
// it has the focus at the start.
Layer {
    id: dialog

    property string title
    property string text
    property string iconName
    property color iconColor: Theme.text
    property bool busy: false
    property var buttons: [{text: qsTr("OK")}]

    readonly property string backText: buttons.length > 1 || field ? qsTr("Cancel") : qsTr("Close")

    // Large text to read across the room, like a PIN
    property string code

    // A text field appears when this is set: {value, placeholder, digits,
    // accept(text), valid(text)}
    property var field: null
    readonly property alias typedText: entry.text
    readonly property bool usesKeypad: field !== null && Theme.inputMode === "pad"
    readonly property bool fieldValid: field === null || (field.valid ? field.valid(typedText) : typedText.trim() !== "")

    hints: usesKeypad ? [{action: "accept", text: qsTr("Type")}, {action: "options", text: qsTr("Delete")},
                         {action: "settings", text: qsTr("Done")}, {action: "back", text: backText}]
                      : [{action: "accept", text: qsTr("Select")}].concat(cancellable ? [{action: "back", text: backText}] : [])

    function press(button) {
        if (!button.keepOpen) {
            finished()
        }
        if (button.run) {
            button.run()
        }
    }

    function submit() {
        if (field && fieldValid) {
            var value = typedText.trim()
            finished()
            field.accept(value)
        }
    }

    function focusStart() {
        if (field === null) {
            scope.focusFirst()
        }
        else if (usesKeypad) {
            keypadLoader.item.focusFirst()
        }
        else {
            entry.input.forceActiveFocus()
        }
    }

    function start() {
        forceActiveFocus()
        if (field) {
            entry.text = field.value || ""
            entry.input.selectAll()
        }
        focusStart()
        shown = 1
    }

    onButtonsChanged: if (shown > 0) Qt.callLater(focusStart)
    onUsesKeypadChanged: if (shown > 0) Qt.callLater(focusStart)

    onKeyPressed: (event) => {
        if (field && event.key === Qt.Key_Hangup) {
            submit()
            event.accepted = true
        }
        else if (field && event.key === Qt.Key_Menu) {
            entry.backspace()
            event.accepted = true
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - Theme.margin * 2, dialog.usesKeypad ? Theme.px(800) : Theme.px(620))
        height: Math.min(parent.height - Theme.s5 * 2, content.height + Theme.s6 * 2)
        radius: Theme.radiusLarge
        color: Theme.surface
        opacity: dialog.shown
        scale: 0.96 + 0.04 * dialog.shown

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        NavScope {
            id: scope
            anchors.fill: parent
            focus: true

            Column {
                id: content
                x: Theme.s6
                y: Theme.s6
                width: parent.width - Theme.s6 * 2
                spacing: Theme.s5

                Column {
                    width: parent.width
                    spacing: Theme.s3

                    Row {
                        width: parent.width
                        spacing: Theme.s3
                        visible: dialog.title !== ""

                        Icon {
                            id: titleIcon
                            visible: name !== ""
                            name: dialog.iconName
                            color: dialog.iconColor
                            size: Theme.px(30)
                            y: Theme.px(4)
                        }

                        Label {
                            width: parent.width - (titleIcon.visible ? titleIcon.width + parent.spacing : 0)
                            text: dialog.title
                            font.pixelSize: Theme.fontTitle
                            font.bold: true
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                        }
                    }

                    Flickable {
                        width: parent.width
                        height: Math.min(contentHeight, dialog.height * 0.5)
                        contentHeight: message.height
                        clip: true
                        visible: message.text !== ""
                        boundsBehavior: Flickable.StopAtBounds

                        Label {
                            id: message
                            width: parent.width
                            text: dialog.text
                            color: Theme.textSecondary
                            wrapMode: Text.Wrap
                            lineHeight: 1.15
                            elide: Text.ElideNone
                        }
                    }
                }

                Label {
                    visible: dialog.code !== ""
                    text: dialog.code
                    font.pixelSize: Theme.px(76)
                    font.bold: true
                    font.letterSpacing: Theme.px(14)
                    width: parent.width
                }

                Spinner {
                    visible: dialog.busy
                }

                TextEntry {
                    id: entry
                    width: parent.width
                    visible: dialog.field !== null
                    placeholder: dialog.field && dialog.field.placeholder || ""
                    digits: !!(dialog.field && dialog.field.digits)
                    showCaret: dialog.usesKeypad
                    onAccepted: dialog.submit()
                }

                Loader {
                    id: keypadLoader
                    width: parent.width
                    active: dialog.usesKeypad
                    visible: active
                    sourceComponent: Keypad {
                        digits: !!(dialog.field && dialog.field.digits)
                        onTyped: (text) => entry.insert(text)
                        onBackspace: entry.backspace()
                    }
                }

                Row {
                    anchors.right: parent.right
                    spacing: Theme.s3
                    layoutDirection: Qt.LeftToRight

                    Repeater {
                        model: dialog.buttons

                        ActionButton {
                            text: modelData.text
                            primary: !!modelData.primary
                            danger: !!modelData.danger
                            enabled: !modelData.submits || dialog.fieldValid
                            onClicked: modelData.submits ? dialog.submit() : dialog.press(modelData)
                        }
                    }
                }
            }
        }
    }
}