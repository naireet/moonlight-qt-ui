import QtQuick 2.15

import UiNavigator 1.0

// A part of the screen where the arrow keys move the focus to the control that
// is visually there. Presses that lead nowhere stop here and emit edge().
FocusScope {
    id: scope

    // Lets the page handle a key first, by accepting the event
    signal keyPressed(var event)
    signal edge(int key)

    function focusFirst() {
        var item = UiNavigator.first(scope)
        if (item) {
            item.forceActiveFocus()
        }
        return item !== null
    }

    function move(key) {
        var item = UiNavigator.next(scope, window.activeFocusItem, key)
        if (item) {
            item.forceActiveFocus()
        }
        else {
            edge(key)
        }
    }

    Keys.onPressed: (event) => {
        event.accepted = false
        keyPressed(event)
        if (event.accepted) {
            return
        }
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down ||
                event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            move(event.key)
            event.accepted = true
        }
    }
}