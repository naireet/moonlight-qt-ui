import QtQuick 2.15

import Theme 1.0

// The one focus mark in the UI: a light ring with a small gap. Put it inside
// the control and tell it the control's corner radius.
Rectangle {
    property bool active: false
    property real cornerRadius: Theme.radius

    anchors.fill: parent
    anchors.margins: -(Theme.focusGap + Theme.focusWidth)
    radius: cornerRadius + Theme.focusGap + Theme.focusWidth
    color: "transparent"
    border.width: Theme.focusWidth
    border.color: Theme.focus
    visible: active && Theme.showFocus
}