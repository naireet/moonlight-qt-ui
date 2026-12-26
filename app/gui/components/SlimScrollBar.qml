import QtQuick 2.15
import QtQuick.Controls 2.15

import Theme 1.0

ScrollBar {
    id: bar

    padding: Theme.s1
    minimumSize: 0.08

    contentItem: Rectangle {
        implicitWidth: Theme.px(6)
        implicitHeight: Theme.px(6)
        radius: width / 2
        color: bar.pressed || bar.hovered ? Theme.textSecondary : Theme.controlHover
        opacity: bar.size < 1 && (bar.active || bar.policy === ScrollBar.AlwaysOn) ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
    }
}
