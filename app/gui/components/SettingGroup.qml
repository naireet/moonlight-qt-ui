import QtQuick 2.15

import StreamingProfileManager 1.0
import Theme 1.0

// Settings that belong together, on one surface. The line above says whether
// they are part of the active profile or count for all of them.
Column {
    id: group

    property string title
    // "profile", "all" or nothing
    property string scope
    default property alias rows: rowColumn.data

    width: parent ? parent.width : 0
    spacing: Theme.s2

    Item {
        width: parent.width
        height: visible ? Theme.px(28) : 0
        visible: group.title !== "" || group.scope !== ""

        Label {
            anchors.left: parent.left
            anchors.leftMargin: Theme.s4
            anchors.verticalCenter: parent.verticalCenter
            text: group.title
            font.pixelSize: Theme.fontSmall
            font.bold: true
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: Theme.s4
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.s1
            visible: group.scope !== ""

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: group.scope === "profile"
                name: "profile"
                size: Theme.px(16)
                color: Theme.textSecondary
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: group.scope === "profile" ? qsTr("Saved in profile %1").arg(StreamingProfileManager.activeProfileName)
                                                : qsTr("Same for all profiles")
                font.pixelSize: Theme.fontSmall
                color: Theme.textSecondary
            }
        }
    }

    Rectangle {
        width: parent.width
        height: rowColumn.height + Theme.s2 * 2
        radius: Theme.radiusLarge
        color: Theme.surface

        Column {
            id: rowColumn
            x: Theme.s2
            y: Theme.s2
            width: parent.width - Theme.s2 * 2
        }
    }
}
