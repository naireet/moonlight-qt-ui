import QtQuick 2.15

import Theme 1.0

// A list of choices. Without an anchor it is a panel on the right with a title
// (the options of a game or PC); with one it drops down from that control.
//
// Entries: {text, note, icon, checked, enabled, danger, run, submenu} or
// {heading}. "submenu" is a function that returns a title and entries, opened
// in place; back returns to the previous list.
Layer {
    id: sheet

    property string title
    property string subtitle
    property string artUrl
    property var entries: []
    property Item anchorItem
    // Start on the checked entry instead of the first one
    property bool startChecked: dropdown

    property var levels: []
    readonly property var level: levels.length > 0 ? levels[levels.length - 1] : null
    readonly property var currentEntries: level ? level.entries : entries
    readonly property bool dropdown: anchorItem !== null
    readonly property alias currentIndex: list.currentIndex

    // A dropdown doesn't need the page dimmed, you know where it came from
    dim: !dropdown

    hints: [{action: "accept", text: qsTr("Select")}, {action: "back", text: level ? qsTr("Back") : qsTr("Close")}]

    function isUsable(index) {
        var entry = currentEntries[index]
        return entry !== undefined && !entry.heading && entry.enabled !== false
    }

    // Moves to the next usable entry, or stays put at the end
    function step(delta, repeat) {
        for (var i = list.currentIndex + delta; i >= 0 && i < list.count; i += delta) {
            if (isUsable(i)) {
                list.currentIndex = i
                return
            }
        }
        if (delta < 0) {
            list.positionViewAtBeginning()
        }
    }

    function selectInitial() {
        var initial = -1
        for (var i = 0; i < currentEntries.length; i++) {
            if (isUsable(i) && (initial < 0 || currentEntries[i].checked && (startChecked || level))) {
                initial = i
                if (currentEntries[i].checked) {
                    break
                }
            }
        }
        list.currentIndex = initial
        list.positionViewAtIndex(Math.max(0, initial), ListView.Contain)
    }

    function choose(index) {
        if (!isUsable(index)) {
            return
        }
        var entry = currentEntries[index]
        if (entry.submenu) {
            levels = levels.concat([{title: entry.submenu.title, entries: entry.submenu.entries, from: index}])
            selectInitial()
            return
        }
        // Close first, so whatever the entry opens returns the focus properly
        finished()
        if (entry.run) {
            entry.run()
        }
    }

    function back() {
        if (level) {
            var from = level.from
            levels = levels.slice(0, -1)
            list.currentIndex = from
        }
        else {
            cancel()
        }
    }

    Component.onCompleted: selectInitial()

    onKeyPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            step(-1)
            break
        case Qt.Key_Down:
            step(1)
            break
        case Qt.Key_PageUp:
            for (var i = 0; i < 6; i++) {
                step(-1)
            }
            break
        case Qt.Key_PageDown:
            for (var j = 0; j < 6; j++) {
                step(1)
            }
            break
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (!event.isAutoRepeat) {
                choose(list.currentIndex)
            }
            break
        case Qt.Key_Left:
            if (level) {
                back()
            }
            break
        case Qt.Key_Right:
            if (currentEntries[list.currentIndex] && currentEntries[list.currentIndex].submenu) {
                choose(list.currentIndex)
            }
            break
        case Qt.Key_Escape:
        case Qt.Key_Back:
            back()
            break
        }
        event.accepted = true
    }

    Rectangle {
        id: panel

        readonly property point anchorPos: sheet.dropdown ? sheet.anchorItem.mapToItem(sheet, 0, 0) : Qt.point(0, 0)
        readonly property real below: sheet.dropdown ? sheet.height - anchorPos.y - sheet.anchorItem.height - Theme.s5 : 0
        readonly property real above: sheet.dropdown ? anchorPos.y - Theme.s5 : 0
        readonly property real wanted: list.contentHeight + Theme.s3 * 2
        readonly property bool dropsUp: wanted > below && above > below

        width: sheet.dropdown ? Math.max(sheet.anchorItem.width, Theme.px(320)) : Theme.px(460)
        height: sheet.dropdown ? Math.min(wanted, dropsUp ? above : below) : sheet.height
        x: sheet.dropdown ? anchorPos.x + sheet.anchorItem.width - width
                          : sheet.width - width + (1 - sheet.shown) * Theme.px(48)
        y: !sheet.dropdown ? 0
         : dropsUp ? anchorPos.y - height - Theme.s2
                   : anchorPos.y + sheet.anchorItem.height + Theme.s2
        radius: sheet.dropdown ? Theme.radiusLarge : 0
        color: sheet.dropdown ? Theme.raised : Theme.surface
        border.width: sheet.dropdown ? 1 : 0
        border.color: Theme.controlHover
        opacity: sheet.shown

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Item {
            id: head
            visible: !sheet.dropdown
            x: Theme.s5
            width: parent.width - Theme.s5 * 2
            height: visible ? Math.max(art.visible ? art.height : 0, titles.height) + Theme.s5 * 2 : 0

            Image {
                id: art
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.px(72)
                height: Theme.px(96)
                visible: implicitWidth > 1
                asynchronous: true
                source: window.tileUrl(sheet.artUrl, width, height, Theme.radiusSmall, false)
            }

            Column {
                id: titles
                anchors.left: art.visible ? art.right : parent.left
                anchors.leftMargin: art.visible ? Theme.s4 : 0
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.s1

                Label {
                    width: parent.width
                    text: sheet.level ? sheet.level.title : sheet.title
                    font.pixelSize: Theme.fontTitle
                    font.bold: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }

                Label {
                    width: parent.width
                    visible: text !== ""
                    text: sheet.level ? sheet.title : sheet.subtitle
                    color: Theme.textSecondary
                    font.pixelSize: Theme.fontSmall
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
            }
        }

        ListView {
            id: list
            anchors.top: head.bottom
            anchors.bottom: parent.bottom
            anchors.bottomMargin: sheet.dropdown ? 0 : Theme.hintHeight
            anchors.left: parent.left
            anchors.right: parent.right
            topMargin: Theme.s3
            bottomMargin: Theme.s3
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: false
            highlightMoveDuration: Theme.fast
            // Keep a little of the neighbors in view, and room for the ring
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: Theme.s6
            preferredHighlightEnd: height - Theme.s6
            model: sheet.currentEntries

            delegate: MenuRow {
                width: list.width
                entry: modelData
                current: ListView.isCurrentItem
                onPointed: list.currentIndex = index
                onChosen: sheet.choose(index)
            }
        }

        EdgeFade {
            anchors.top: list.top
            x: panel.border.width
            width: parent.width - x * 2
            atTop: true
            base: panel.color
            shown: !sheet.dropdown && !list.atYBeginning
        }

        EdgeFade {
            anchors.bottom: list.bottom
            x: panel.border.width
            width: parent.width - x * 2
            base: panel.color
            shown: !sheet.dropdown && !list.atYEnd
        }
    }
}