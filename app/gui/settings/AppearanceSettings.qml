import QtQuick 2.15

import StreamingPreferences 1.0
import SystemProperties 1.0
import Theme 1.0
import UiNavigator 1.0

import "../components"

SettingsPane {
    id: pane

    readonly property var accents: ["#b366ff", "#9b5de0", "#8a8ae8", "#3a7fe8", "#2fb6d9", "#2fa98f", "#4caf50", "#7cb342", "#f5c518",
                                    "#f58220", "#e0501b", "#f5455c", "#f13b90", "#c93bd6", "#c23b6d", "#b47fe0", "#a8afc0", "#6b7280"]

    // Lets left move between the colors before it leaves for the sections
    function leftOf(item) {
        return item && item.isSwatch && item.x > 0 ? UiNavigator.next(swatches, item, Qt.Key_Left) : null
    }

    SettingGroup {
        title: qsTr("Look")
        scope: "all"

        ChoiceRow {
            label: qsTr("Library background")
            options: [{text: qsTr("Box art"), value: StreamingPreferences.BackgroundAppArt, note: qsTr("Follows the selected game")},
                      {text: qsTr("Colors"), value: StreamingPreferences.BackgroundGradient},
                      {text: qsTr("Plain"), value: StreamingPreferences.BackgroundSolid, note: qsTr("On all pages")}]
            value: StreamingPreferences.backgroundStyle
            onPicked: (value) => StreamingPreferences.backgroundStyle = value
        }

        ChoiceRow {
            label: qsTr("Motion")
            options: [{text: qsTr("Moving background"), value: StreamingPreferences.MotionSubtle},
                      {text: qsTr("Still background"), value: StreamingPreferences.MotionStatic},
                      {text: qsTr("No animations"), value: StreamingPreferences.MotionOff}]
            value: StreamingPreferences.backgroundMotionTier
            onPicked: (value) => StreamingPreferences.backgroundMotionTier = value
        }

        Item {
            width: parent.width
            height: accentLabel.height + swatches.height + Theme.s4 * 2 + Theme.s3

            Label {
                id: accentLabel
                x: Theme.s4
                y: Theme.s4
                text: qsTr("Accent color")
            }

            Grid {
                id: swatches
                x: Theme.s4
                anchors.top: accentLabel.bottom
                anchors.topMargin: Theme.s3
                columns: 9
                spacing: Theme.s4

                Repeater {
                    model: pane.accents

                    Rectangle {
                        id: swatch

                        readonly property bool navTarget: true
                        readonly property bool isSwatch: true
                        readonly property bool selected: StreamingPreferences.accentColor.toLowerCase() === modelData

                        function choose() {
                            StreamingPreferences.accentColor = modelData
                        }

                        width: Theme.px(56)
                        height: Theme.px(48)
                        radius: Theme.radius
                        color: modelData
                        activeFocusOnTab: true

                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData
                        Accessible.checked: selected

                        Icon {
                            anchors.centerIn: parent
                            visible: swatch.selected
                            name: "check"
                            color: Theme.onAccent
                        }

                        FocusRing {
                            active: swatch.activeFocus
                            cornerRadius: swatch.radius
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                swatch.forceActiveFocus()
                                swatch.choose()
                            }
                        }

                        Keys.onReturnPressed: choose()
                        Keys.onEnterPressed: choose()
                        Keys.onSpacePressed: choose()
                    }
                }
            }
        }
    }

    SettingGroup {
        title: qsTr("Library grid")
        scope: "all"

        SliderRow {
            label: qsTr("Tile size")
            from: 60
            to: 100
            step: 5
            value: StreamingPreferences.appGridTileScale
            valueText: qsTr("%1%").arg(StreamingPreferences.appGridTileScale)
            onMoved: (value) => StreamingPreferences.appGridTileScale = value
        }

        SliderRow {
            label: qsTr("Space between tiles")
            from: 0
            to: 24
            step: 1
            value: StreamingPreferences.appGridTileGap
            valueText: qsTr("%1 px").arg(StreamingPreferences.appGridTileGap)
            onMoved: (value) => StreamingPreferences.appGridTileGap = value
        }
    }

    SettingGroup {
        title: qsTr("App")
        scope: "all"

        ChoiceRow {
            visible: SystemProperties.hasDesktopEnvironment
            label: qsTr("Moonlight's window")
            help: qsTr("How it opens the next time")
            options: [{text: qsTr("Windowed"), value: StreamingPreferences.UI_WINDOWED},
                      {text: qsTr("Maximized"), value: StreamingPreferences.UI_MAXIMIZED},
                      {text: qsTr("Fullscreen"), value: StreamingPreferences.UI_FULLSCREEN}]
            value: StreamingPreferences.uiDisplayMode
            onPicked: (value) => StreamingPreferences.uiDisplayMode = value
        }

        ChoiceRow {
            label: qsTr("Language")
            options: [
                {text: qsTr("Automatic"), value: StreamingPreferences.LANG_AUTO},
                {text: "Deutsch", value: StreamingPreferences.LANG_DE},
                {text: "English", value: StreamingPreferences.LANG_EN},
                {text: "Français", value: StreamingPreferences.LANG_FR},
                {text: "简体中文", value: StreamingPreferences.LANG_ZH_CN},
                {text: "Norwegian Bokmål", value: StreamingPreferences.LANG_NB_NO},
                {text: "русский", value: StreamingPreferences.LANG_RU},
                {text: "Español", value: StreamingPreferences.LANG_ES},
                {text: "日本語", value: StreamingPreferences.LANG_JA},
                {text: "Tiếng Việt", value: StreamingPreferences.LANG_VI},
                {text: "ภาษาไทย", value: StreamingPreferences.LANG_TH},
                {text: "한국어", value: StreamingPreferences.LANG_KO},
                {text: "Magyar", value: StreamingPreferences.LANG_HU},
                {text: "Nederlands", value: StreamingPreferences.LANG_NL},
                {text: "Svenska", value: StreamingPreferences.LANG_SV},
                {text: "Türkçe", value: StreamingPreferences.LANG_TR},
                {text: "繁體中文", value: StreamingPreferences.LANG_ZH_TW},
                {text: "Português", value: StreamingPreferences.LANG_PT},
                {text: "Português do Brasil", value: StreamingPreferences.LANG_PT_BR},
                {text: "Ελληνικά", value: StreamingPreferences.LANG_EL},
                {text: "Italiano", value: StreamingPreferences.LANG_IT},
                {text: "Język polski", value: StreamingPreferences.LANG_PL},
                {text: "Čeština", value: StreamingPreferences.LANG_CS},
                {text: "Български", value: StreamingPreferences.LANG_BG},
                {text: "தமிழ்", value: StreamingPreferences.LANG_TA}
            ]
            value: StreamingPreferences.language
            onPicked: (value) => {
                // Retranslating is expensive, so only do it if the language actually changed
                if (StreamingPreferences.language === value) {
                    return
                }
                StreamingPreferences.language = value
                if (!StreamingPreferences.retranslate()) {
                    window.showToast(qsTr("You must restart Moonlight for this change to take effect"))
                }
                else {
                    // Force the back operation to pop any AppView pages that exist.
                    // The AppView stops working after retranslate() for some reason.
                    window.clearOnBack = true
                }
            }
        }

        SwitchRow {
            visible: SystemProperties.hasDiscordIntegration
            label: qsTr("Show my game on Discord")
            checked: StreamingPreferences.richPresence
            onToggled: (checked) => StreamingPreferences.richPresence = checked
        }
    }

    // All of these open a browser
    SettingGroup {
        visible: SystemProperties.hasBrowser
        title: qsTr("About")

        ButtonRow {
            visible: window.updateVersion !== ""
            label: qsTr("Update to %1").arg(window.updateVersion)
            iconName: "download"
            onActivated: window.openUrl(window.updateUrl)
        }

        ButtonRow {
            label: qsTr("Setup guide")
            onActivated: window.openUrl("https://github.com/moonlight-stream/moonlight-docs/wiki/Setup-Guide")
        }

        ButtonRow {
            label: qsTr("Community on Discord")
            iconName: "chat"
            onActivated: window.openUrl("https://moonlight-stream.org/discord")
        }
    }
}
