import QtQuick 2.15
import QtQuick.Controls 2.15

import StreamingPreferences 1.0
import SystemProperties 1.0
import Theme 1.0
import UiNavigator 1.0

import "components"

// Sections on the left, the chosen one on the right. Back goes from a setting
// to the sections and from there to the previous page.
NavScope {
    id: page

    readonly property bool isSettings: true
    readonly property string backdrop: "calm"

    // The name of the section to open
    property string section: "picture"

    readonly property var sections: [
        {name: "picture", title: qsTr("Picture"), icon: "monitor", file: "PictureSettings.qml"},
        {name: "audio", title: qsTr("Audio"), icon: "audio", file: "AudioSettings.qml"},
        {name: "controller", title: qsTr("Controller"), icon: "gamepad", file: "ControllerSettings.qml"},
        {name: "input", title: qsTr("Mouse, touch & keyboard"), icon: "mouse", file: "InputSettings.qml"},
        {name: "session", title: qsTr("Session"), icon: "clock", file: "SessionSettings.qml"},
        {name: "stats", title: qsTr("Stats & warnings"), icon: "gauge", file: "StatsSettings.qml"},
        {name: "appearance", title: qsTr("Appearance"), icon: "palette", file: "AppearanceSettings.qml"},
        {name: "profiles", title: qsTr("Profiles"), icon: "profile", file: "ProfileSettings.qml"}
    ]
    readonly property int sectionIndex: Math.max(0, sections.findIndex((entry) => entry.name === section))
    readonly property bool railHasFocus: {
        for (var item = window.activeFocusItem; item; item = item.parent) {
            if (item === railColumn) {
                return true
            }
        }
        return false
    }

    readonly property var hints: [
        {action: "profile", text: qsTr("Profile"), start: true},
        {action: "pages", text: qsTr("Section"), start: true},
        {action: "back", text: railHasFocus ? qsTr("Leave settings") : qsTr("Sections")},
        {action: "accept", text: railHasFocus ? qsTr("Open") : qsTr("Change")}
    ]

    focus: true

    function showSection(name) {
        section = name
        pane.item.focusFirst()
    }

    function focusRail() {
        rail.itemAt(sectionIndex).forceActiveFocus()
    }

    StackView.onActivated: pane.item.focusFirst()

    StackView.onDeactivating: {
        // Save the prefs so the Session can observe the changes
        StreamingPreferences.save()
    }

    Component.onDestruction: {
        // Also save preferences on destruction, since we won't get a
        // deactivating callback if the user just closes Moonlight
        StreamingPreferences.save()
    }

    onKeyPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Escape:
        case Qt.Key_Back:
            if (railHasFocus || header.containsFocus) {
                return
            }
            focusRail()
            break
        case Qt.Key_PageUp:
        case Qt.Key_PageDown:
            if (!event.isAutoRepeat) {
                var target = sectionIndex + (event.key === Qt.Key_PageUp ? -1 : 1)
                if (target >= 0 && target < sections.length) {
                    showSection(sections[target].name)
                }
            }
            break
        case Qt.Key_Left:
            // From a setting, left always means the section it is in
            if (railHasFocus || header.containsFocus) {
                return
            }
            var item = pane.item.leftOf ? pane.item.leftOf(window.activeFocusItem) : null
            if (item) {
                item.forceActiveFocus()
            }
            else {
                focusRail()
            }
            break
        case Qt.Key_Right:
            if (!railHasFocus) {
                return
            }
            showSection(sections[rail.focusedIndex].name)
            break
        case Qt.Key_Up:
        case Qt.Key_Down:
            if (header.containsFocus) {
                if (event.key === Qt.Key_Down) {
                    // To what is below: the sections or the settings
                    if (window.activeFocusItem.mapToItem(page, 0, 0).x < pane.x) {
                        focusRail()
                    }
                    else {
                        pane.item.focusFirst()
                    }
                }
                break
            }
            // Up and down stay in their own column, so the end of the settings
            // doesn't lead into the middle of the sections
            var next = UiNavigator.next(railHasFocus ? railColumn : pane.item, window.activeFocusItem, event.key)
            if (!next && event.key === Qt.Key_Up && !event.isAutoRepeat) {
                next = UiNavigator.next(header, window.activeFocusItem, event.key)
            }
            if (next) {
                next.forceActiveFocus()
            }
            break
        default:
            return
        }
        event.accepted = true
    }

    PageHeader {
        id: header
        width: parent.width
        title: qsTr("Settings")
        showSettings: false
    }

    Column {
        id: railColumn
        anchors.top: header.bottom
        x: Theme.margin
        width: Theme.px(306)
        spacing: Theme.s1

        Repeater {
            id: rail

            property int focusedIndex: 0

            model: page.sections

            Rectangle {
                id: railItem

                readonly property bool navTarget: true
                readonly property bool selected: index === page.sectionIndex

                // For railHasFocus
                parent: railColumn
                width: railColumn.width
                height: Theme.target
                radius: Theme.radius
                color: selected ? Theme.control : railMouse.containsMouse && Theme.showHover ? Theme.raised : "transparent"
                activeFocusOnTab: true
                onActiveFocusChanged: if (activeFocus) rail.focusedIndex = index

                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.title

                Icon {
                    id: railIcon
                    x: Theme.s4
                    anchors.verticalCenter: parent.verticalCenter
                    name: modelData.icon
                    color: railItem.selected || railItem.activeFocus ? Theme.text : Theme.textSecondary
                }

                Label {
                    anchors.left: railIcon.right
                    anchors.leftMargin: Theme.s3
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.s2
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.title
                    font.bold: railItem.selected
                    color: railItem.selected || railItem.activeFocus ? Theme.text : Theme.textSecondary
                }

                FocusRing {
                    active: railItem.activeFocus
                    cornerRadius: railItem.radius
                }

                MouseArea {
                    id: railMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: page.showSection(modelData.name)
                }

                Keys.onReturnPressed: page.showSection(modelData.name)
                Keys.onEnterPressed: page.showSection(modelData.name)
                Keys.onSpacePressed: page.showSection(modelData.name)
            }
        }
    }

    Label {
        x: Theme.margin + Theme.s4
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.hintHeight + Theme.s2
        text: qsTr("Moonlight %1").arg(SystemProperties.versionString)
        font.pixelSize: Theme.fontSmall
        color: Theme.textDisabled
    }

    Loader {
        id: pane
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.showFocus ? Theme.hintHeight : 0
        anchors.left: railColumn.right
        anchors.leftMargin: Theme.s6
        anchors.right: parent.right
        anchors.rightMargin: Theme.margin
        focus: true
        source: "qrc:/gui/settings/" + page.sections[page.sectionIndex].file
    }

    EdgeFade {
        anchors.top: pane.top
        anchors.left: pane.left
        anchors.right: pane.right
        atTop: true
        shown: pane.item !== null && !pane.item.atYBeginning
    }

    EdgeFade {
        anchors.bottom: pane.bottom
        anchors.left: pane.left
        anchors.right: pane.right
        shown: pane.item !== null && !pane.item.atYEnd
    }
}
