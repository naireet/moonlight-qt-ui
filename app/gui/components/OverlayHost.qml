import QtQuick 2.15

import Theme 1.0

// Menus and dialogs live here, above the pages, and nowhere else. The top layer
// has the focus; closing it gives the focus back to what had it before.
Item {
    id: host

    property var layers: []
    readonly property Item topLayer: layers.length > 0 ? layers[layers.length - 1] : null
    readonly property var hints: topLayer ? topLayer.hints : []

    function open(component, properties) {
        var layer = component.createObject(host, properties)
        layer.returnFocus = window.activeFocusItem
        layer.finished.connect(function() { remove(layer) })
        layers = layers.concat([layer])
        window.hideToast()
        layer.start()
        return layer
    }

    function remove(layer) {
        if (layers.indexOf(layer) < 0) {
            return
        }
        var hadFocus = topLayer === layer
        layers = layers.filter((other) => other !== layer)
        if (hadFocus) {
            if (layer.returnFocus && layer.returnFocus.visible) {
                layer.returnFocus.forceActiveFocus()
            }
            else if (topLayer) {
                topLayer.forceActiveFocus()
            }
            else {
                window.focusPage()
            }
        }
        layer.leave()
    }

    function closeAll() {
        while (topLayer) {
            remove(topLayer)
        }
    }
}