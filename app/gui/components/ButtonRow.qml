import QtQuick 2.15

import Theme 1.0

// A setting that opens or does something
SettingRow {
    id: row

    property string iconName: "chevron-right"
    property string valueText
    property bool danger: false

    Accessible.role: Accessible.Button

    Row {
        spacing: Theme.s2
        height: Theme.px(32)

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: row.valueText
            color: Theme.textSecondary
        }

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: row.iconName
            color: !row.enabled ? Theme.textDisabled : row.danger ? Theme.danger : Theme.textSecondary
        }
    }
}
