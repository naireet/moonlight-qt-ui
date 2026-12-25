import QtQuick 2.15

import StreamingProfileManager 1.0
import Theme 1.0

// The name of the selected game and, if there is any, what's special about it.
// One line next to the grid, two centered lines under the large covers.
Item {
    id: root

    property Item tile
    property var library
    property bool large: false

    // Read here so the text follows when a profile is renamed
    property string profile: ""

    readonly property var facts: {
        if (!tile) {
            return []
        }
        var facts = []
        if (library.moving) {
            return [qsTr("Move it with the arrows, then drop it")]
        }
        if (tile.running) {
            facts.push(qsTr("Running"))
        }
        if (tile.favorite) {
            facts.push(qsTr("Favorite"))
        }
        if (profile !== "") {
            facts.push(qsTr("Always uses %1").arg(profile))
        }
        return facts
    }

    function updateProfile() {
        profile = tile ? library.profileName(tile.profileId) : ""
    }

    onTileChanged: updateProfile()

    Connections {
        target: root.tile
        function onProfileIdChanged() { root.updateProfile() }
    }

    Connections {
        target: StreamingProfileManager
        function onProfileListChanged() { root.updateProfile() }
    }

    height: large ? name.height + factRow.height + Theme.s1 : Theme.px(48)

    Label {
        id: name
        text: root.tile ? root.tile.name : ""
        font.pixelSize: root.large ? Theme.fontDisplay : Theme.fontTitle
        font.bold: true
        width: root.large ? root.width : Math.min(implicitWidth, root.width - (factRow.visible ? factRow.width + Theme.s4 : 0))
        horizontalAlignment: root.large ? Text.AlignHCenter : Text.AlignLeft
        height: root.large ? implicitHeight : root.height
    }

    Row {
        id: factRow
        x: root.large ? (root.width - width) / 2 : name.width + Theme.s4
        y: root.large ? name.height + Theme.s1 : (root.height - height) / 2 + Theme.px(3)
        height: Theme.px(26)
        spacing: Theme.s2

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.tile !== null && root.tile.running && !root.library.moving
            width: Theme.px(10)
            height: width
            radius: width / 2
            color: Theme.good
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: root.facts.join("  ·  ")
            color: Theme.textSecondary
        }
    }
}
