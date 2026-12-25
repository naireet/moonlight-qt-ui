import QtQuick 2.15
import QtQuick.Window 2.15

import Theme 1.0

Image {
    property string name
    property color color: Theme.text
    property int size: Theme.px(24)

    width: size
    height: size
    source: name !== "" ? Theme.icon(name, color, Math.ceil(size * Screen.devicePixelRatio)) : ""
}