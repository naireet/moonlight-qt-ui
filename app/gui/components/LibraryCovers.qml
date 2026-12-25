import QtQuick 2.15

import Theme 1.0

// The library as one large cover with its neighbors on the sides. A PathView
// places and scales the covers natively, so scrolling runs no script.
FocusScope {
    id: root

    property var library

    focus: true

    readonly property alias currentItem: covers.currentItem
    readonly property alias currentIndex: covers.currentIndex
    readonly property alias count: covers.count
    readonly property int columns: 1

    function select(index) {
        covers.currentIndex = index
    }

    // The covers go round, so left and right never end
    function step(key) {
        if (key === Qt.Key_Left) {
            covers.decrementCurrentIndex()
        }
        else if (key === Qt.Key_Right) {
            covers.incrementCurrentIndex()
        }
        else {
            return false
        }
        return true
    }

    function turnPage(direction) {
        select(Math.max(0, Math.min(count - 1, currentIndex + direction * 5)))
    }

    PathView {
        id: covers

        readonly property real coverHeight: Math.min(Theme.px(480), height - Theme.s5 * 2)
        readonly property real coverWidth: Math.round(coverHeight * 3 / 4)
        readonly property real center: width / 2
        // How far apart two covers are along the path. With only a few games
        // the path gets shorter, so they stay as close as they are with many.
        readonly property real spacing: Math.min(0.45, 1 / Math.max(1, Math.min(count, pathItemCount)))
        readonly property real reach: coverWidth * (0.9 + 0.58 * (0.5 - spacing) / spacing)

        anchors.top: parent.top
        anchors.bottom: title.top
        width: parent.width
        focus: true
        pathItemCount: 7
        cacheItemCount: 4
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        highlightRangeMode: PathView.StrictlyEnforceRange
        highlightMoveDuration: Theme.normal
        snapMode: PathView.SnapOneItem
        model: root.library.appModel

        // As in LibraryGrid
        property bool ready: false

        function noteSelection() {
            if (ready && currentItem) {
                root.library.selectedAppId = currentItem.appId
            }
        }

        Component.onCompleted: {
            positionViewAtIndex(root.library.initialIndex(), PathView.SnapPosition)
            ready = true
            noteSelection()
        }
        onCurrentItemChanged: noteSelection()

        path: Path {
            startX: covers.center - covers.reach
            startY: covers.height / 2
            PathAttribute { name: "size"; value: 0.5 }
            PathAttribute { name: "shade"; value: 0.75 }
            PathAttribute { name: "layer"; value: 0 }
            PathLine { x: covers.center - covers.coverWidth * 0.9; relativeY: 0 }
            PathPercent { value: 0.5 - covers.spacing }
            PathAttribute { name: "size"; value: 0.66 }
            PathAttribute { name: "shade"; value: 0.45 }
            PathAttribute { name: "layer"; value: 5 }
            PathLine { x: covers.center; relativeY: 0 }
            PathPercent { value: 0.5 }
            PathAttribute { name: "size"; value: 1 }
            PathAttribute { name: "shade"; value: 0 }
            PathAttribute { name: "layer"; value: 10 }
            PathLine { x: covers.center + covers.coverWidth * 0.9; relativeY: 0 }
            PathPercent { value: 0.5 + covers.spacing }
            PathAttribute { name: "size"; value: 0.66 }
            PathAttribute { name: "shade"; value: 0.45 }
            PathAttribute { name: "layer"; value: 5 }
            PathLine { x: covers.center + covers.reach; relativeY: 0 }
            PathPercent { value: 1 }
            PathAttribute { name: "size"; value: 0.5 }
            PathAttribute { name: "shade"; value: 0.75 }
            PathAttribute { name: "layer"; value: 0 }
        }

        delegate: GameTile {
            id: tile

            readonly property int appId: model.appid
            readonly property string profileId: model.preferredProfileId

            width: covers.coverWidth
            height: covers.coverHeight
            z: PathView.layer || 0
            scale: PathView.size || 0
            visible: PathView.onPath
            cornerRadius: Theme.radiusLarge
            scaled: true
            shade: PathView.shade || 0
            name: model.name
            artUrl: model.boxart
            collectorGame: model.appCollectorGame
            running: model.running
            favorite: model.favorite
            pinned: profileId !== ""
            hiddenGame: model.hidden
            moving: root.library.movingAppId === appId
            focused: PathView.isCurrentItem && covers.activeFocus
            hovered: mouse.containsMouse

            Accessible.role: Accessible.Button
            Accessible.name: name

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (event) => {
                    if (event.button === Qt.RightButton) {
                        root.library.optionsClicked(index)
                    }
                    else if (tile.PathView.isCurrentItem || root.library.moving) {
                        root.library.clicked(index)
                    }
                    else {
                        // The first click brings a cover to the middle
                        root.select(index)
                    }
                }
                onPressAndHold: root.library.optionsClicked(index)
            }
        }
    }

    GameTitle {
        id: title
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.hintHeight + Theme.s4
        x: Theme.margin
        width: parent.width - Theme.margin * 2
        large: true
        tile: covers.currentItem
        library: root.library
    }
}
