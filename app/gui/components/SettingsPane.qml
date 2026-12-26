import QtQuick 2.15
import QtQuick.Controls 2.15

import Theme 1.0
import UiNavigator 1.0

// One section of the settings: groups in a column that scrolls to follow the
// focus
Flickable {
    id: pane

    default property alias groups: column.data

    function focusFirst() {
        contentY = 0
        var item = UiNavigator.first(column)
        if (item) {
            item.forceActiveFocus()
        }
        return item !== null
    }

    function follow(item) {
        for (var parent = item; parent && parent !== column; parent = parent.parent) {}
        if (!item || parent !== column) {
            return
        }
        var top = item.mapToItem(column, 0, 0).y + column.y
        var bottom = top + item.height
        var margin = Theme.px(90)
        var target = contentY
        if (top - margin < contentY) {
            target = top - margin
        }
        else if (bottom + margin > contentY + height) {
            target = bottom + margin - height
        }
        target = Math.max(0, Math.min(contentHeight - height, target))
        if (target !== contentY) {
            scroll.to = target
            scroll.restart()
        }
    }

    contentWidth: width
    contentHeight: Math.max(height, column.height + Theme.s6)
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    NumberAnimation {
        id: scroll
        target: pane
        property: "contentY"
        duration: Theme.normal
        easing.type: Easing.OutCubic
    }

    Connections {
        target: window
        function onActiveFocusItemChanged() {
            if (Theme.showFocus) {
                pane.follow(window.activeFocusItem)
            }
        }
    }

    Column {
        id: column
        width: Math.min(parent.width, Theme.px(920))
        spacing: Theme.s5
    }

    ScrollBar.vertical: SlimScrollBar {}
}
