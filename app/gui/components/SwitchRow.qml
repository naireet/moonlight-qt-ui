import QtQuick 2.15

import Theme 1.0

// A setting that is on or off. It shows the value it is given and asks for a
// change through toggled(), so bindings to the preferences stay intact.
SettingRow {
    id: row

    property bool checked: false

    signal toggled(bool checked)

    onActivated: toggled(!checked)

    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked

    Rectangle {
        width: Theme.px(56)
        height: Theme.px(32)
        radius: height / 2
        color: !row.checked ? Theme.controlHover : row.enabled ? Theme.accent : Theme.control

        Behavior on color { ColorAnimation { duration: Theme.fast } }

        Rectangle {
            width: Theme.px(24)
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: row.checked ? parent.width - width - Theme.s1 : Theme.s1
            color: !row.enabled ? Theme.textDisabled : row.checked ? Theme.onAccent : Theme.text

            Behavior on x { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        }
    }
}
