import QtQuick 2.15

import StreamingPreferences 1.0
import StreamingProfileManager 1.0
import Theme 1.0

import "../components"

SettingsPane {
    id: pane

    property var ids: StreamingProfileManager.profileIds()
    property var names: StreamingProfileManager.profileNames()
    readonly property string activeId: StreamingProfileManager.activeProfileId
    readonly property string activeName: StreamingProfileManager.activeProfileName

    Connections {
        target: StreamingProfileManager
        function onProfileListChanged() {
            pane.ids = StreamingProfileManager.profileIds()
            pane.names = StreamingProfileManager.profileNames()
        }
    }

    function isNameFree(name, exceptId) {
        var wanted = name.trim().toLowerCase()
        return wanted !== "" && !names.some((other, i) => ids[i] !== exceptId && other.trim().toLowerCase() === wanted)
    }

    function askName(title, text, value, exceptId, action, accept) {
        window.ask({
            title: title,
            text: text,
            field: {
                value: value,
                placeholder: qsTr("Profile name"),
                valid: (name) => isNameFree(name, exceptId),
                accept: accept
            },
            buttons: [{text: qsTr("Cancel")}, {text: action, primary: true, submits: true}]
        })
    }

    function create() {
        askName(qsTr("New profile"), qsTr("Starts with the settings you have now"), "", "", qsTr("Create"),
                (name) => StreamingProfileManager.createProfileFromCurrent(name))
    }

    function duplicate() {
        var id = activeId
        askName(qsTr("Duplicate %1").arg(activeName), "", qsTr("%1 Copy").arg(activeName), "", qsTr("Duplicate"),
                (name) => StreamingProfileManager.duplicateProfile(id, name))
    }

    function rename() {
        var id = activeId
        askName(qsTr("Rename %1").arg(activeName), "", activeName, id, qsTr("Rename"),
                (name) => StreamingProfileManager.renameProfile(id, name))
    }

    function reset() {
        var id = activeId
        window.ask({
            title: qsTr("Reset %1?").arg(activeName),
            text: qsTr("Its picture, sound and session settings go back to the defaults: 720p, 60 FPS, stereo, no HDR."),
            buttons: [{text: qsTr("Cancel")}, {text: qsTr("Reset"), danger: true, run: () => StreamingProfileManager.resetProfileToDefaults(id)}]
        })
    }

    function remove() {
        var id = activeId
        window.ask({
            title: qsTr("Delete %1?").arg(activeName),
            text: qsTr("Games that always use it go back to the current profile."),
            buttons: [{text: qsTr("Cancel")}, {text: qsTr("Delete"), danger: true, run: () => StreamingProfileManager.deleteProfile(id)}]
        })
    }

    Label {
        width: parent.width
        leftPadding: Theme.s4
        rightPadding: Theme.s4
        text: qsTr("A profile keeps your picture, sound and session settings together, like one for this screen and one for the TV. Everything else is the same in all of them.")
        color: Theme.textSecondary
        font.pixelSize: Theme.fontSmall
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }

    SettingGroup {
        title: qsTr("Active profile")

        Repeater {
            model: pane.names

            SettingRow {
                readonly property bool isActive: pane.ids[index] === pane.activeId

                label: modelData
                onActivated: StreamingProfileManager.setActiveProfile(pane.ids[index])

                Accessible.role: Accessible.RadioButton
                Accessible.checked: isActive

                Rectangle {
                    width: Theme.px(28)
                    height: width
                    radius: width / 2
                    color: isActive ? Theme.accent : "transparent"
                    border.width: isActive ? 0 : Math.max(2, Theme.px(2))
                    border.color: Theme.textDisabled

                    Icon {
                        anchors.centerIn: parent
                        visible: isActive
                        name: "check"
                        color: Theme.onAccent
                        size: Theme.px(18)
                    }
                }
            }
        }

        ButtonRow {
            label: qsTr("New profile")
            iconName: "plus"
            onActivated: pane.create()
        }
    }

    SettingGroup {
        title: pane.activeName

        ButtonRow {
            label: qsTr("Duplicate")
            iconName: "copy"
            onActivated: pane.duplicate()
        }

        ButtonRow {
            label: qsTr("Rename")
            iconName: "pencil"
            onActivated: pane.rename()
        }

        ButtonRow {
            label: qsTr("Reset to defaults")
            iconName: "reset"
            onActivated: pane.reset()
        }

        ButtonRow {
            label: qsTr("Delete")
            help: enabled ? "" : qsTr("There has to be at least one profile")
            iconName: "trash"
            danger: true
            enabled: pane.ids.length > 1
            onActivated: pane.remove()
        }
    }
}
