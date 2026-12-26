import QtQuick 2.15
import QtQuick.Controls 2.15

import ComputerModel 1.0
import ComputerManager 1.0
import StreamingPreferences 1.0
import SystemProperties 1.0
import Theme 1.0

import "components"

NavScope {
    id: page

    property ComputerModel computerModel: createModel()
    readonly property string backdrop: "hosts"

    property int currentIndex: 0
    property Item currentCard: null
    readonly property bool cardHasFocus: currentCard !== null && currentCard.activeFocus

    property var pairDialog: null
    property var testDialog: null

    readonly property var hints: {
        var hints = [{action: "settings", text: qsTr("Settings"), start: true},
                     {action: "profile", text: qsTr("Profile"), start: true}]
        if (cardHasFocus) {
            hints.push({action: "options", text: qsTr("Options")})
        }
        hints.push({action: "accept", text: cardHasFocus && currentCard.actionText !== "" ? currentCard.actionText : qsTr("Select")})
        return hints
    }

    focus: true

    // Note: Any initialization done here that is critical for streaming must
    // also be done in CliStartStreamSegue.qml, since this code does not run
    // for command-line initiated streams.
    StackView.onActivated: {
        ComputerManager.computerAddCompleted.connect(addComplete)
        computerModel.refreshCovers()
    }

    StackView.onDeactivating: {
        ComputerManager.computerAddCompleted.disconnect(addComplete)
    }

    function createModel() {
        var model = Qt.createQmlObject("import ComputerModel 1.0; ComputerModel {}", page, "")
        model.initialize(ComputerManager)
        model.pairingCompleted.connect(pairingComplete)
        model.connectionTestCompleted.connect(connectionTestComplete)
        return model
    }

    // PCs come and go while the page is open, so make sure the focus always
    // has somewhere to be
    function restoreFocus() {
        var item = window.activeFocusItem
        if (!activeFocus || item && item !== page && item.navTarget && item.visible) {
            return
        }
        if (cards.count > 0) {
            cards.itemAt(Math.max(0, Math.min(currentIndex, cards.count - 1))).forceActiveFocus()
        }
        else {
            emptyAdd.forceActiveFocus()
        }
    }

    onActiveFocusChanged: Qt.callLater(restoreFocus)

    function addPc() {
        window.ask({
            title: qsTr("Add a PC"),
            text: qsTr("Its IP address or name on the network"),
            field: {
                placeholder: "192.168.1.20",
                accept: function(text) {
                    ComputerManager.addNewHostManually(text)
                    window.showToast(qsTr("Looking for %1").arg(text))
                }
            },
            buttons: [{text: qsTr("Cancel")}, {text: qsTr("Add"), primary: true, submits: true}]
        })
    }

    function addComplete(success, detectedPortBlocking) {
        if (!success) {
            window.showError(qsTr("Couldn't connect to that PC"),
                             detectedPortBlocking ? qsTr("This PC's Internet connection is blocking Moonlight. Streaming over the Internet may not work while connected to this network.")
                                                  : qsTr("Check the address, and that Sunshine or GameStream is running there."),
                             "https://github.com/moonlight-stream/moonlight-docs/wiki/Setup-Guide")
        }
    }

    function openLibrary(pc, showHidden) {
        stackView.push("qrc:/gui/AppView.qml", {computerUuid: pc.uuid, hostName: pc.name, showHiddenGames: showHidden}, StackView.Immediate)
    }

    function activate(index, pc) {
        if (pc.unknown) {
            return
        }
        if (!pc.online) {
            if (pc.wakeable) {
                wake(index, pc)
            }
            else {
                openOptions(index, pc)
            }
        }
        else if (!pc.supported) {
            window.showError(qsTr("%1 needs an update").arg(pc.name),
                             qsTr("The version of GeForce Experience on %1 is not supported by this build of Moonlight. You must update Moonlight to stream from %1.").arg(pc.name))
        }
        else if (pc.paired) {
            openLibrary(pc, false)
        }
        else {
            pair(index, pc)
        }
    }

    function wake(index, pc) {
        computerModel.wakeComputer(index)
        window.showToast(qsTr("Waking %1. This can take a minute.").arg(pc.name))
    }

    function pair(index, pc) {
        var pin = computerModel.generatePinString()
        computerModel.pairComputer(index, pin)
        pairDialog = window.ask({
            title: qsTr("Pair with %1").arg(pc.name),
            text: qsTr("Enter this PIN on %1. With Sunshine, open its web page there and go to PIN.").arg(pc.name),
            code: pin,
            busy: true,
            buttons: [{text: qsTr("Cancel")}]
        })
        // FIXME: We should interrupt pairing here
        pairDialog.finished.connect(function() { pairDialog = null })
    }

    function pairingComplete(error) {
        // Ignore stale pairing completions if the dialog was already cancelled
        if (pairDialog === null) {
            return
        }
        pairDialog.finished()
        if (error !== undefined) {
            window.showError(qsTr("Pairing failed"), error)
        }
        else {
            window.showToast(qsTr("Paired"))
        }
    }

    function openOptions(index, pc) {
        var entries = []
        if (pc.online && pc.paired) {
            entries.push({text: qsTr("Open library"), icon: "library", run: () => openLibrary(pc, false)})
            entries.push({text: qsTr("Open with hidden games"), icon: "eye", run: () => openLibrary(pc, true)})
        }
        if (pc.online && !pc.paired) {
            entries.push({text: qsTr("Pair"), icon: "lock", run: () => pair(index, pc)})
        }
        if (!pc.online && pc.wakeable) {
            entries.push({text: qsTr("Wake"), icon: "power", run: () => wake(index, pc)})
        }
        if (pc.paired && computerModel.isGameModeAvailable()) {
            entries.push({
                text: qsTr("Add all games to Game Mode"),
                note: qsTr("Leaves out games that are already on Steam"),
                icon: "gamepad",
                run: () => window.showToast(qsTr("Sent %n game(s) to Game Mode", "", computerModel.addAllAppsToGameMode(index)))
            })
        }
        entries.push({text: qsTr("Rename"), icon: "pencil", run: () => rename(pc)})
        entries.push({text: qsTr("Details"), icon: "info", run: () => showDetails(pc)})
        entries.push({text: qsTr("Test network"), note: qsTr("Checks if this network blocks streaming over the Internet"), icon: "wifi", run: () => testConnection(index)})
        entries.push({text: qsTr("Remove"), icon: "trash", danger: true, run: () => remove(pc)})

        window.openSheet({title: pc.name, subtitle: pc.stateText, entries: entries})
    }

    function showDetails(pc) {
        // Leave out the addresses it doesn't have
        var lines = pc.details.split("\n").filter((line) => !/:\s*$/.test(line))
        window.ask({title: pc.name, text: lines.join("\n"), buttons: [{text: qsTr("Close")}]})
    }

    function rename(pc) {
        window.ask({
            title: qsTr("Rename %1").arg(pc.name),
            field: {
                value: pc.name,
                accept: (text) => computerModel.renameComputer(pc.uuid, text)
            },
            buttons: [{text: qsTr("Cancel")}, {text: qsTr("Rename"), primary: true, submits: true}]
        })
    }

    function remove(pc) {
        window.ask({
            title: qsTr("Remove %1?").arg(pc.name),
            text: qsTr("You'll have to pair again to stream from it."),
            buttons: [{text: qsTr("Cancel")}, {text: qsTr("Remove"), danger: true, run: () => computerModel.deleteComputer(pc.uuid)}]
        })
    }

    function testConnection(index) {
        testDialog = window.ask({
            title: qsTr("Testing your network"),
            text: qsTr("Checking if any required ports are blocked. This takes a few seconds."),
            busy: true,
            buttons: [{text: qsTr("Cancel")}]
        })
        testDialog.finished.connect(function() { testDialog = null })
        computerModel.testConnectionForComputer(index)
    }

    function connectionTestComplete(result, blockedPorts) {
        if (testDialog === null) {
            return
        }
        testDialog.busy = false
        testDialog.buttons = [{text: qsTr("OK")}]
        testDialog.iconName = result === 0 ? "ok" : "warning"
        testDialog.iconColor = result === 0 ? Theme.good : Theme.warning
        if (result === -1) {
            testDialog.title = qsTr("The test didn't run")
            testDialog.text = qsTr("None of Moonlight's test servers could be reached. Check your Internet connection or try again later.")
        }
        else if (result === 0) {
            testDialog.title = qsTr("This network looks fine")
            testDialog.text = qsTr("It doesn't block Moonlight. If you still can't connect, check the firewall on your gaming PC.")
        }
        else {
            testDialog.title = qsTr("This network blocks Moonlight")
            testDialog.text = qsTr("Streaming over the Internet may not work here. Blocked ports:") + "\n" + blockedPorts
        }
    }

    onKeyPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Menu:
        case Qt.Key_O:
            if (cardHasFocus) {
                openOptions(currentIndex, currentCard)
            }
            break
        case Qt.Key_Delete:
            if (cardHasFocus) {
                remove(currentCard)
            }
            break
        case Qt.Key_N:
            addPc()
            break
        case Qt.Key_Down:
            // Coming down from the header returns to the PC you were on
            if (!header.containsFocus || currentCard === null) {
                return
            }
            currentCard.forceActiveFocus()
            break
        default:
            return
        }
        event.accepted = true
    }

    PageHeader {
        id: header
        width: parent.width
        showBack: false

        Moon {
            anchors.verticalCenter: parent.verticalCenter
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: "Moonlight"
            font.pixelSize: Theme.fontTitle
            font.bold: true
        }

        actions: ActionButton {
            visible: window.updateVersion !== "" && SystemProperties.hasBrowser
            iconName: "download"
            text: qsTr("Update to %1").arg(window.updateVersion)
            onClicked: window.openUrl(window.updateUrl)
        }
    }

    Flickable {
        id: strip
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.hintHeight
        width: parent.width
        visible: cards.count > 0
        contentWidth: Math.max(width, row.width + Theme.margin * 2)
        contentHeight: height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick

        function show(item) {
            var left = row.x + item.x - Theme.margin
            var right = row.x + item.x + item.width + Theme.margin
            var target = left < contentX ? left : right > contentX + width ? right - width : contentX
            target = Math.max(0, Math.min(contentWidth - width, target))
            if (target !== contentX) {
                scroll.to = target
                scroll.restart()
            }
        }

        NumberAnimation {
            id: scroll
            target: strip
            property: "contentX"
            duration: Theme.normal
            easing.type: Easing.OutCubic
        }

        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -Theme.s4
            x: Math.max(Theme.margin, (strip.width - width) / 2)
            spacing: Theme.s5

            Repeater {
                id: cards
                model: page.computerModel

                onItemRemoved: Qt.callLater(page.restoreFocus)
                onItemAdded: Qt.callLater(page.restoreFocus)

                HostCard {
                    id: card

                    property string uuid: model.uuid
                    property string details: model.details

                    wide: cards.count === 1
                    stacked: cards.count > 2
                    width: wide ? Theme.px(760) : stacked ? Theme.px(328) : Theme.px(480)
                    name: model.name
                    online: model.online
                    paired: model.paired
                    wakeable: model.wakeable
                    unknown: model.statusUnknown
                    supported: model.serverSupported
                    runningApp: model.runningApp
                    covers: model.covers
                    onActivated: page.activate(index, card)
                    onOptionsRequested: page.openOptions(index, card)
                    onActiveFocusChanged: {
                        if (activeFocus) {
                            page.currentIndex = index
                            page.currentCard = card
                            strip.show(card)
                        }
                    }
                }
            }

            // Next to the last PC, where you'd look for it
            Rectangle {
                id: addTile
                readonly property bool navTarget: true
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.px(128)
                height: Theme.px(128)
                radius: Theme.radiusLarge
                color: addMouse.containsMouse && Theme.showHover ? Theme.raised : Theme.surface
                activeFocusOnTab: true
                onActiveFocusChanged: if (activeFocus) strip.show(addTile)

                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Add PC")

                Column {
                    anchors.centerIn: parent
                    spacing: Theme.s2

                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: "plus"
                        size: Theme.px(36)
                    }

                    Label {
                        text: qsTr("Add PC")
                        color: Theme.textSecondary
                    }
                }

                FocusRing {
                    active: addTile.activeFocus
                    cornerRadius: addTile.radius
                }

                MouseArea {
                    id: addMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        addTile.forceActiveFocus()
                        page.addPc()
                    }
                }

                Keys.onReturnPressed: page.addPc()
                Keys.onEnterPressed: page.addPc()
                Keys.onSpacePressed: page.addPc()
            }
        }
    }

    // No PCs yet
    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - Theme.margin * 2, Theme.px(660))
        spacing: Theme.s5
        visible: cards.count === 0

        Label {
            width: parent.width
            text: StreamingPreferences.enableMdns ? qsTr("Looking for PCs on your network") : qsTr("No PCs yet")
            font.pixelSize: Theme.fontDisplay
            font.bold: true
            wrapMode: Text.Wrap
        }

        Label {
            width: parent.width
            text: StreamingPreferences.enableMdns ? qsTr("Your gaming PC has to be on, with Sunshine or GameStream running. You can also add it by its address.")
                                                  : qsTr("Finding PCs automatically is turned off in the settings. Add yours by its address.")
            color: Theme.textSecondary
            wrapMode: Text.Wrap
        }

        Row {
            spacing: Theme.s5

            ActionButton {
                id: emptyAdd
                primary: true
                iconName: "plus"
                text: qsTr("Add PC")
                onClicked: page.addPc()
            }

            Spinner {
                anchors.verticalCenter: parent.verticalCenter
                visible: StreamingPreferences.enableMdns
            }
        }
    }
}
