import QtQuick 2.15

import ComputerManager 1.0
import StreamingPreferences 1.0

import "../components"

SettingsPane {
    SettingGroup {
        title: qsTr("While streaming")
        scope: "all"

        ChoiceRow {
            label: qsTr("Reconnect automatically")
            help: qsTr("How long to keep trying after the connection drops")
            options: [{text: qsTr("Off"), value: 0},
                      {text: qsTr("30 seconds"), value: 30},
                      {text: qsTr("1 minute"), value: 60},
                      {text: qsTr("2 minutes"), value: 120},
                      {text: qsTr("5 minutes"), value: 300}]
            value: StreamingPreferences.autoReconnectTimeout
            otherText: qsTr("%1 seconds").arg(StreamingPreferences.autoReconnectTimeout)
            onPicked: (value) => StreamingPreferences.autoReconnectTimeout = value
        }

        SwitchRow {
            label: qsTr("Keep the screen awake")
            checked: StreamingPreferences.keepAwake
            onToggled: (checked) => StreamingPreferences.keepAwake = checked
        }

        SwitchRow {
            label: qsTr("Let the PC adjust game settings")
            help: qsTr("Matches supported games to the stream's resolution and frame rate")
            checked: StreamingPreferences.gameOptimizations
            onToggled: (checked) => StreamingPreferences.gameOptimizations = checked
        }
    }

    SettingGroup {
        title: qsTr("After streaming")
        scope: "profile"

        SwitchRow {
            label: qsTr("Quit the game when the stream ends")
            help: qsTr("Unsaved progress is lost")
            checked: StreamingPreferences.quitAppAfter
            onToggled: (checked) => StreamingPreferences.quitAppAfter = checked
        }
    }

    SettingGroup {
        title: qsTr("Network")
        scope: "all"

        SwitchRow {
            label: qsTr("Find PCs automatically")
            help: qsTr("Looks for them on your local network")
            checked: StreamingPreferences.enableMdns
            onToggled: (checked) => {
                StreamingPreferences.enableMdns = checked

                // Restart polling so the mDNS change takes effect
                if (window.pollingActive) {
                    ComputerManager.stopPollingAsync()
                    ComputerManager.startPolling()
                }
            }
        }

        SwitchRow {
            label: qsTr("Detect blocked connections")
            help: qsTr("After a failed connection, checks if your network is the reason")
            checked: StreamingPreferences.detectNetworkBlocking
            onToggled: (checked) => StreamingPreferences.detectNetworkBlocking = checked
        }
    }
}
