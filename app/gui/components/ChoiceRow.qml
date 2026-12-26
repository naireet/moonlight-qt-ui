import QtQuick 2.15

import Theme 1.0

// A setting with a list of values. Options are {text, value, note}; picking one
// calls picked(value).
SettingRow {
    id: row

    property var options: []
    property var value
    // Shown when the value isn't among the options
    property string otherText

    signal picked(var value)

    readonly property string valueText: {
        for (var i = 0; i < options.length; i++) {
            if (options[i].value === value) {
                return options[i].text
            }
        }
        return otherText
    }

    onActivated: window.openSheet({
        anchorItem: box,
        entries: options.map((option) => ({
            text: option.text,
            note: option.note || "",
            checked: option.value === value,
            run: () => row.picked(option.value)
        }))
    })

    Accessible.role: Accessible.ComboBox

    Rectangle {
        id: box
        width: Theme.px(300)
        height: Theme.px(44)
        radius: Theme.radiusSmall
        color: Theme.control

        Label {
            anchors.left: parent.left
            anchors.leftMargin: Theme.s4
            anchors.right: chevron.left
            anchors.rightMargin: Theme.s2
            anchors.verticalCenter: parent.verticalCenter
            text: row.valueText
            color: row.enabled ? Theme.text : Theme.textDisabled
        }

        Icon {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: Theme.s3
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron-down"
            size: Theme.px(20)
            color: Theme.textSecondary
        }
    }
}
