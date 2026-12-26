import QtQuick 2.15

import StreamingPreferences 1.0

import "../components"

SettingsPane {
    SettingGroup {
        title: qsTr("Stats on the stream")
        scope: "all"

        SwitchRow {
            label: qsTr("Show performance stats")
            help: qsTr("Select+L1+R1+X or Ctrl+Alt+Shift+S switches them while streaming. Not on Steam Link or Raspberry Pi.")
            checked: StreamingPreferences.showPerformanceOverlay
            onToggled: (checked) => StreamingPreferences.showPerformanceOverlay = checked
        }

        // These also count when the stats are turned on during a stream
        SwitchRow {
            label: qsTr("One line only")
            help: qsTr("Bitrate, latency, loss and frame rate")
            checked: StreamingPreferences.statsOverlayLite
            onToggled: (checked) => StreamingPreferences.statsOverlayLite = checked
        }

        ChoiceRow {
            label: qsTr("Font")
            options: [{text: qsTr("JetBrains Mono"), value: StreamingPreferences.SOF_JETBRAINS_MONO, note: qsTr("Clean")},
                      {text: qsTr("Mode Seven"), value: StreamingPreferences.SOF_MODESEVEN, note: qsTr("Retro")}]
            value: StreamingPreferences.statsOverlayFont
            onPicked: (value) => StreamingPreferences.statsOverlayFont = value
        }

        ChoiceRow {
            label: qsTr("Color")
            options: [{text: qsTr("Yellow"), value: StreamingPreferences.SOC_YELLOW},
                      {text: qsTr("White"), value: StreamingPreferences.SOC_WHITE},
                      {text: qsTr("Green"), value: StreamingPreferences.SOC_GREEN},
                      {text: qsTr("Cyan"), value: StreamingPreferences.SOC_CYAN}]
            value: StreamingPreferences.statsOverlayColor
            onPicked: (value) => StreamingPreferences.statsOverlayColor = value
        }
    }

    SettingGroup {
        title: qsTr("Warnings")
        scope: "all"

        SwitchRow {
            label: qsTr("Poor connection")
            help: qsTr("Says so on the stream when the network can't keep up")
            checked: StreamingPreferences.connectionWarnings
            onToggled: (checked) => StreamingPreferences.connectionWarnings = checked
        }

        SwitchRow {
            label: qsTr("Problems with this device's setup")
            help: qsTr("Like a missing hardware decoder or an unknown gamepad")
            checked: StreamingPreferences.configurationWarnings
            onToggled: (checked) => StreamingPreferences.configurationWarnings = checked
        }
    }
}
