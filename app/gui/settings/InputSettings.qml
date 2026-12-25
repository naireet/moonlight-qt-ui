import QtQuick 2.15

import StreamingPreferences 1.0
import SystemProperties 1.0

import "../components"

SettingsPane {
    SettingGroup {
        title: qsTr("Touch")
        scope: "all"

        SwitchRow {
            label: qsTr("Use the touchscreen as a trackpad")
            help: qsTr("Off: you touch the picture directly")
            checked: !StreamingPreferences.absoluteTouchMode
            onToggled: (checked) => StreamingPreferences.absoluteTouchMode = !checked
        }
    }

    SettingGroup {
        title: qsTr("Mouse")
        scope: "all"

        SwitchRow {
            label: qsTr("Mouse for desktop use")
            help: qsTr("The pointer moves in and out of the stream freely. Doesn't work in most games. Ctrl+Alt+Shift+M switches while streaming.")
            checked: StreamingPreferences.absoluteMouseMode
            onToggled: (checked) => StreamingPreferences.absoluteMouseMode = checked
        }

        SwitchRow {
            label: qsTr("Swap left and right buttons")
            checked: StreamingPreferences.swapMouseButtons
            onToggled: (checked) => StreamingPreferences.swapMouseButtons = checked
        }

        SwitchRow {
            label: qsTr("Reverse scrolling")
            checked: StreamingPreferences.reverseScrollDirection
            onToggled: (checked) => StreamingPreferences.reverseScrollDirection = checked
        }
    }

    // Without a desktop there are no system shortcuts to capture
    SettingGroup {
        visible: SystemProperties.hasDesktopEnvironment
        title: qsTr("Keyboard")
        scope: "all"

        ChoiceRow {
            label: qsTr("Send system shortcuts to the PC")
            help: qsTr("Like Alt+Tab. Ctrl+Alt+Del can't be sent.")
            options: [{text: qsTr("Off"), value: StreamingPreferences.CSK_OFF},
                      {text: qsTr("In fullscreen"), value: StreamingPreferences.CSK_FULLSCREEN},
                      {text: qsTr("Always"), value: StreamingPreferences.CSK_ALWAYS}]
            value: StreamingPreferences.captureSysKeysMode
            onPicked: (value) => StreamingPreferences.captureSysKeysMode = value
        }
    }
}
