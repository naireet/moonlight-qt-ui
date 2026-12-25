import QtQuick 2.15

import Theme 1.0

Text {
    color: Theme.text
    font.family: Qt.application.font.family
    font.pixelSize: Theme.fontBody
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}