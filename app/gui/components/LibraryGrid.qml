import QtQuick 2.15
import QtQuick.Controls 2.15

import StreamingPreferences 1.0
import Theme 1.0

// The library as a wall of box art. The name of the game in focus stands above
// it in full, so the art doesn't need labels.
FocusScope {
    id: root

    property var library
    // How far the page header above covers us
    property int headerHeight: 0

    focus: true

    readonly property alias currentItem: grid.currentItem
    readonly property alias currentIndex: grid.currentIndex
    readonly property alias count: grid.count
    readonly property alias columns: grid.columns

    function select(index) {
        grid.currentIndex = index
    }

    // Returns false if there is nothing that way
    function step(key) {
        var index = grid.currentIndex
        switch (key) {
        case Qt.Key_Left:
            if (index % columns === 0) {
                return false
            }
            index--
            break
        case Qt.Key_Right:
            if (index % columns === columns - 1 || index === count - 1) {
                return false
            }
            index++
            break
        case Qt.Key_Up:
            if (index < columns) {
                return false
            }
            index -= columns
            break
        case Qt.Key_Down:
            if (Math.floor(index / columns) === Math.floor((count - 1) / columns)) {
                return false
            }
            // The last row may be too short to go straight down
            index = Math.min(index + columns, count - 1)
            break
        }
        select(index)
        return true
    }

    function turnPage(direction) {
        var rows = Math.max(1, Math.floor((grid.height - grid.topEdge - grid.bottomEdge) / grid.cellHeight))
        var index = grid.currentIndex + direction * rows * columns
        if (index < 0) {
            index = grid.currentIndex % columns
        }
        else if (index >= count) {
            index = count - 1
        }
        select(index)
    }

    // Above the wall and its faded edges
    GameTitle {
        id: title
        z: 1
        x: Theme.margin
        width: parent.width - Theme.margin * 2
        tile: grid.currentItem
        library: root.library
    }

    GridView {
        id: grid

        readonly property int gap: Theme.px(StreamingPreferences.appGridTileGap)
        readonly property int columns: Math.max(2, Math.round((root.width - Theme.margin * 2 + gap) /
                                                              (Theme.px(200) * StreamingPreferences.appGridTileScale / 100 + gap)))
        readonly property int tileWidth: Math.floor((root.width - Theme.margin * 2 - (columns - 1) * gap) / columns)
        // Room for the focus ring and the slight growth of the tile in focus
        readonly property int edge: Theme.px(24)

        // The wall runs on under the header and the button hints, where the
        // backdrop on top takes it out of sight
        readonly property int topEdge: root.headerHeight + title.height + edge
        readonly property int bottomEdge: (Theme.showFocus ? Theme.hintHeight : 0) + edge

        anchors.fill: parent
        anchors.topMargin: -root.headerHeight
        leftMargin: Theme.margin
        topMargin: topEdge
        bottomMargin: bottomEdge
        focus: true
        cellWidth: tileWidth + gap
        cellHeight: Math.round(tileWidth * 4 / 3) + gap
        cacheBuffer: cellHeight * 2
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        highlightMoveDuration: Theme.normal
        highlightRangeMode: GridView.ApplyRange
        preferredHighlightBegin: topEdge + Math.min(cellHeight * 0.3, Math.max(0, height - topEdge - bottomEdge - cellHeight) / 2)
        preferredHighlightEnd: Math.max(height - bottomEdge - cellHeight * 0.3, preferredHighlightBegin + cellHeight)

        model: root.library.appModel

        // The view selects the first game by itself before we can say which
        // one it should be. Don't take that for the user's choice.
        property bool ready: false

        function noteSelection() {
            if (ready && currentItem) {
                root.library.selectedAppId = currentItem.appId
            }
        }

        Component.onCompleted: {
            currentIndex = root.library.initialIndex()
            // Not positionViewAtIndex(), which knows nothing of the covered edges
            var row = Math.floor(currentIndex / columns)
            var lowest = Math.max(-topEdge, contentHeight - height + bottomEdge)
            contentY = row === 0 ? -topEdge : Math.min(lowest, row * cellHeight - preferredHighlightBegin)
            ready = true
            noteSelection()
        }

        onCountChanged: if (currentIndex < 0 && count > 0) currentIndex = 0
        onCurrentItemChanged: noteSelection()

        delegate: Item {
            id: cell

            readonly property int appId: model.appid
            readonly property string name: model.name
            readonly property string artUrl: model.boxart
            readonly property bool running: model.running
            readonly property bool favorite: model.favorite
            readonly property string profileId: model.preferredProfileId
            readonly property bool hasArt: tile.hasArt
            readonly property bool focused: GridView.isCurrentItem && grid.activeFocus

            width: grid.cellWidth
            height: grid.cellHeight
            z: focused ? 1 : 0

            GameTile {
                id: tile
                width: grid.tileWidth
                height: grid.cellHeight - grid.gap
                name: cell.name
                artUrl: cell.artUrl
                collectorGame: model.appCollectorGame
                running: cell.running
                favorite: cell.favorite
                pinned: cell.profileId !== ""
                hiddenGame: model.hidden
                moving: root.library.movingAppId === cell.appId
                focused: cell.focused
                hovered: mouse.containsMouse
                scale: mouse.pressed ? 0.98 : cell.focused && Theme.showFocus ? 1.04 : 1

                Behavior on scale { NumberAnimation { duration: Theme.fast } }

                Accessible.role: Accessible.Button
                Accessible.name: cell.name

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: (event) => {
                        if (event.button === Qt.RightButton) {
                            root.library.optionsClicked(index)
                        }
                        else {
                            root.library.clicked(index)
                        }
                    }
                    onPressAndHold: root.library.optionsClicked(index)
                }
            }
        }

        ScrollBar.vertical: SlimScrollBar {
            topPadding: grid.topEdge
            bottomPadding: grid.bottomEdge
        }
    }

    Backdrop {
        anchors.fill: grid
        kind: root.library.backdrop
        artUrl: root.library.backdropArt
        edges: true
        topSolid: grid.topEdge - grid.edge - Theme.s3
        topFade: Theme.s5
        bottomSolid: Theme.showFocus ? Theme.hintHeight - Theme.s3 : 0
        bottomFade: Theme.showFocus ? Theme.px(36) : 0
    }
}