import QtQuick 2.15

import StreamingProfileManager 1.0
import Theme 1.0

// The same bar on every page: where you are on the left, what applies
// everywhere on the right.
Item {
    id: header

    property string title
    property bool showBack: true
    property bool showSettings: true
    property alias actions: actionRow.data
    default property alias titleExtra: extra.data

    readonly property bool containsFocus: {
        for (var item = window.activeFocusItem; item; item = item.parent) {
            if (item === header) {
                return true
            }
        }
        return false
    }

    height: Theme.headerHeight

    Row {
        anchors.left: parent.left
        anchors.leftMargin: header.showBack ? Theme.margin - Theme.s3 : Theme.margin
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.s2

        ActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: header.showBack
            quiet: true
            iconName: "back"
            Accessible.name: qsTr("Back")
            onClicked: window.goBack()
        }

        Row {
            id: extra
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.s3
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: header.title
            visible: text !== ""
            font.pixelSize: Theme.fontTitle
            font.bold: true
            width: Math.min(implicitWidth, header.width * 0.45)
        }
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: Theme.margin
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.s3

        Row {
            id: actionRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.s3
        }

        ActionButton {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "profile"
            text: StreamingProfileManager.activeProfileName
            onClicked: window.openProfilePicker()
        }

        ActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: header.showSettings
            iconName: "settings"
            Accessible.name: qsTr("Settings")
            onClicked: window.openSettings()
        }
    }
}