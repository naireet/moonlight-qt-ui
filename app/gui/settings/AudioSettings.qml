import QtQuick 2.15

import StreamingPreferences 1.0
import SystemProperties 1.0

import "../components"

SettingsPane {
    SettingGroup {
        title: qsTr("Sound")
        scope: "profile"

        ChoiceRow {
            label: qsTr("Channels")
            options: [{text: qsTr("Stereo"), value: StreamingPreferences.AC_STEREO},
                      {text: qsTr("5.1 surround"), value: StreamingPreferences.AC_51_SURROUND},
                      {text: qsTr("7.1 surround"), value: StreamingPreferences.AC_71_SURROUND}]
            value: StreamingPreferences.audioConfig
            onPicked: (value) => StreamingPreferences.audioConfig = value
        }

        SwitchRow {
            label: qsTr("Mute the PC's speakers")
            help: qsTr("Counts from the next time you start a game")
            checked: !StreamingPreferences.playAudioOnHost
            onToggled: (checked) => StreamingPreferences.playAudioOnHost = !checked
        }
    }

    SettingGroup {
        visible: SystemProperties.hasDesktopEnvironment
        title: qsTr("On this device")
        scope: "all"

        SwitchRow {
            label: qsTr("Mute in the background")
            help: qsTr("No sound while another window is in front of the stream")
            checked: StreamingPreferences.muteOnFocusLoss
            onToggled: (checked) => StreamingPreferences.muteOnFocusLoss = checked
        }
    }
}
