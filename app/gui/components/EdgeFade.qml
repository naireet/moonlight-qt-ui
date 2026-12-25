import QtQuick 2.15

import Theme 1.0

// Lets a list run out softly instead of being cut through a line of text. It
// fades to the color of what the list stands on. With a solid part it also
// covers a bar at the edge, like the button hints.
Rectangle {
    id: fade

    property bool atTop: false
    property bool shown: false
    property color base: Theme.canvas
    property int solid: 0
    readonly property color clear: Qt.rgba(base.r, base.g, base.b, 0)
    readonly property real stop: height > 0 ? solid / height : 0

    height: solid + Theme.px(36)
    opacity: shown ? 1 : 0
    visible: opacity > 0

    Behavior on opacity { NumberAnimation { duration: Theme.fast } }

    gradient: Gradient {
        GradientStop { position: 0; color: fade.atTop ? fade.base : fade.clear }
        GradientStop { position: fade.atTop ? fade.stop : 1 - fade.stop; color: fade.base }
        GradientStop { position: 1; color: fade.atTop ? fade.clear : fade.base }
    }
}