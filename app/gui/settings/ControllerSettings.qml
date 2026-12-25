import QtQuick 2.15

import StreamingPreferences 1.0
import SystemProperties 1.0

import "../components"

SettingsPane {
    SettingGroup {
        title: qsTr("Buttons")
        scope: "all"

        SwitchRow {
            label: qsTr("Swap A/B and X/Y")
            help: qsTr("Nintendo-style layout, in games and in these menus")
            checked: StreamingPreferences.swapFaceButtons
            onToggled: (checked) => StreamingPreferences.swapFaceButtons = checked
        }

        SwitchRow {
            label: qsTr("Steam overlay on Select+L1+R1+B")
            help: qsTr("Opens the PC's Steam overlay, since the Steam button stays on this device. Works in Steam games that have the overlay on.")
            checked: StreamingPreferences.gamepadGuideButtonChord
            onToggled: (checked) => StreamingPreferences.gamepadGuideButtonChord = checked
        }

        SwitchRow {
            label: qsTr("Hold Start to use the pad as a mouse")
            checked: StreamingPreferences.gamepadMouse
            onToggled: (checked) => StreamingPreferences.gamepadMouse = checked
        }

        SwitchRow {
            visible: SystemProperties.hasDesktopEnvironment
            label: qsTr("Keep the pad working in the background")
            help: qsTr("Sends its input to the PC even when Moonlight isn't the active window")
            checked: StreamingPreferences.backgroundGamepad
            onToggled: (checked) => StreamingPreferences.backgroundGamepad = checked
        }
    }

    SettingGroup {
        title: qsTr("Connection")
        scope: "profile"

        SwitchRow {
            label: qsTr("Gamepad 1 always connected")
            help: qsTr("For games that only look for a pad when they start")
            checked: !StreamingPreferences.multiController
            onToggled: (checked) => StreamingPreferences.multiController = !checked
        }
    }
}
