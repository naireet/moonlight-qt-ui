import QtQuick 2.15
import QtQuick.Controls 2.15

import AppModel 1.0
import ComputerManager 1.0
import StreamingPreferences 1.0
import StreamingProfileManager 1.0
import Theme 1.0
import UiNavigator 1.0

import "components"

// A PC's games, as a grid or as large covers. Both views share this page's
// model, selection, options and actions.
NavScope {
    id: page

    property string computerUuid
    property string hostName
    property bool showHiddenGames: false
    property bool showGames: false
    property AppModel appModel: createModel()

    // The view in use: LibraryGrid or LibraryCovers
    readonly property Item view: viewLoader.item
    readonly property Item current: view ? view.currentItem : null
    readonly property bool viewHasFocus: view !== null && view.activeFocus

    // Kept by ID, since switching views and changes to the list move things
    property int selectedAppId: 0

    // The favorite that follows the arrow keys right now, if any
    property int movingAppId: 0
    readonly property bool moving: movingAppId !== 0

    readonly property string backdrop: "library"
    readonly property string backdropArt: current && current.hasArt ? current.artUrl : ""

    readonly property var hints: {
        if (moving) {
            return [{action: "arrows", text: qsTr("Move")}, {action: "back", text: qsTr("Cancel")}, {action: "accept", text: qsTr("Drop")}]
        }
        var hints = [{action: "settings", text: qsTr("Settings"), start: true},
                     {action: "profile", text: qsTr("Profile"), start: true},
                     {action: "view", text: StreamingPreferences.appViewCoverflow ? qsTr("Grid") : qsTr("Covers"), start: true}]
        if (viewHasFocus && current) {
            hints.push({action: "pages", text: qsTr("Page")})
            hints.push({action: "options", text: qsTr("Options")})
        }
        hints.push({action: "back", text: qsTr("PCs")})
        hints.push({action: "accept", text: !viewHasFocus || !current ? qsTr("Select") : current.running ? qsTr("Resume") : qsTr("Play")})
        return hints
    }

    focus: true

    function createModel() {
        var model = Qt.createQmlObject("import AppModel 1.0; AppModel {}", page, "")
        model.initialize(ComputerManager, computerUuid, showHiddenGames)
        return model
    }

    function computerLost() {
        // Go back to the PC view on PC loss
        window.showToast(qsTr("%1 went offline").arg(hostName))
        stackView.pop(StackView.Immediate)
    }

    StackView.onActivated: {
        appModel.computerLost.connect(computerLost)

        if (!showGames && !showHiddenGames) {
            // Set showGames so we will not loop when the stream ends
            showGames = true

            // Start the direct launch app if there is one and nothing else is running
            var index = appModel.getDirectLaunchAppIndex()
            if (index >= 0) {
                view.select(index)
                launch(appModel.get(index), false)
            }
        }
    }

    StackView.onDeactivating: {
        cancelMove()
        appModel.computerLost.disconnect(computerLost)
    }

    // The game to start on: the one you were on, else the running one
    function initialIndex() {
        var index = appModel.indexOfApp(selectedAppId)
        if (index < 0) {
            index = appModel.indexOfApp(appModel.getRunningAppId())
        }
        return Math.max(0, index)
    }

    // ---- Launching and quitting ----

    function artFor(app) {
        return current && current.appId === app.appid && !current.hasArt ? "" : "" + app.boxart
    }

    function launch(app, mayQuitOther) {
        if (StackView.status !== StackView.Active) {
            return
        }

        var runningId = appModel.getRunningAppId()
        if (runningId !== 0 && runningId !== app.appid) {
            if (mayQuitOther) {
                var runningName = appModel.getRunningAppName()
                window.ask({
                    title: qsTr("Quit %1?").arg(runningName),
                    text: qsTr("It is still running on %1. Unsaved progress will be lost.").arg(hostName),
                    buttons: [{text: qsTr("Cancel")},
                              {text: qsTr("Quit and play %1").arg(app.name), danger: true, run: () => quit(runningName, app)}]
                })
            }
            return
        }

        stackView.push("qrc:/gui/StreamSegue.qml", {
                           appName: app.name,
                           hostName: hostName,
                           session: appModel.createSessionForApp(app.appid),
                           boxArtImageUrl: artFor(app),
                           isResume: runningId === app.appid
                       }, StackView.Immediate)
    }

    function confirmQuit() {
        var runningName = appModel.getRunningAppName()
        window.ask({
            title: qsTr("Quit %1?").arg(runningName),
            text: qsTr("Unsaved progress will be lost."),
            buttons: [{text: qsTr("Cancel")}, {text: qsTr("Quit game"), danger: true, run: () => quit(runningName, null)}]
        })
    }

    // Quits the running game, then starts another one if given
    function quit(runningName, nextApp) {
        var runningIndex = appModel.indexOfApp(appModel.getRunningAppId())
        var params = {
            appName: runningName,
            hostName: hostName,
            boxArtImageUrl: runningIndex >= 0 ? "" + appModel.get(runningIndex).boxart : "",
            quitRunningAppFn: function() { appModel.quitRunningApp() }
        }
        if (nextApp) {
            params.nextSession = appModel.createSessionForApp(nextApp.appid)
            params.nextAppName = nextApp.name
            params.nextBoxArtImageUrl = artFor(nextApp)
        }
        stackView.push("qrc:/gui/QuitSegue.qml", params, StackView.Immediate)
    }

    // ---- Options ----

    function openOptions(index) {
        var app = appModel.get(index)
        if (app.appid === undefined) {
            return
        }

        var entries = [{
            text: app.running ? qsTr("Resume") : qsTr("Play"),
            icon: "play",
            run: () => launch(app, true)
        }]
        if (app.running) {
            entries.push({text: qsTr("Quit game"), icon: "square", danger: true, run: confirmQuit})
        }
        entries.push({
            text: app.favorite ? qsTr("Remove from favorites") : qsTr("Add to favorites"),
            icon: "star",
            run: () => appModel.setAppFavorite(appModel.indexOfApp(app.appid), !app.favorite)
        })
        if (app.favorite) {
            entries.push({text: qsTr("Move"), icon: "move", run: () => beginMove(app.appid)})
        }

        var profiles = profileEntries(app)
        if (profiles.length > 2) {
            var pinned = profiles.filter((entry) => entry.checked)[0]
            entries.push({
                text: qsTr("Profile for this game"),
                note: pinned.text,
                icon: "profile",
                submenu: {title: qsTr("Profile for this game"), entries: profiles}
            })
        }
        if (appModel.isGameModeAvailable()) {
            entries.push({
                text: qsTr("Add to Game Mode"),
                icon: "gamepad",
                run: () => window.showToast(qsTr("Sent %n game(s) to Game Mode", "", appModel.addAppToGameMode(appModel.indexOfApp(app.appid))))
            })
        }
        entries.push({
            text: qsTr("Start automatically"),
            note: qsTr("Launch this as soon as you open %1").arg(hostName),
            icon: "zap",
            checked: app.directLaunch,
            enabled: !app.hidden,
            run: () => appModel.setAppDirectLaunch(appModel.indexOfApp(app.appid), !app.directLaunch)
        })
        entries.push({
            text: app.hidden ? qsTr("Stop hiding") : qsTr("Hide"),
            note: app.hidden ? "" : qsTr("Hidden games are in the PC's options"),
            icon: app.hidden ? "eye" : "eye-off",
            enabled: app.hidden || !app.running && !app.directLaunch,
            run: () => appModel.setAppHidden(appModel.indexOfApp(app.appid), !app.hidden)
        })

        window.openSheet({
            title: app.name,
            subtitle: app.running ? qsTr("Running on %1").arg(hostName) : hostName,
            artUrl: artFor(app),
            entries: entries
        })
    }

    function profileEntries(app) {
        var ids = StreamingProfileManager.profileIds()
        var names = StreamingProfileManager.profileNames()
        // A pinned profile that was deleted counts as none
        var pinned = ids.indexOf(app.preferredProfileId) >= 0 ? app.preferredProfileId : ""

        function pin(id) {
            appModel.setAppPreferredProfile(appModel.indexOfApp(app.appid), id)
            window.showToast(id === "" ? qsTr("%1 uses the current profile").arg(app.name)
                                       : qsTr("%1 always uses %2").arg(app.name).arg(names[ids.indexOf(id)]))
        }

        return [{
            text: qsTr("Use current profile"),
            note: qsTr("Now %1").arg(StreamingProfileManager.activeProfileName),
            checked: pinned === "",
            run: () => pin("")
        }].concat(ids.map((id, i) => ({
            text: qsTr("Always use %1").arg(names[i]),
            checked: id === pinned,
            run: () => pin(id)
        })))
    }

    function profileName(id) {
        var index = StreamingProfileManager.profileIds().indexOf(id)
        return index >= 0 ? StreamingProfileManager.profileNames()[index] : ""
    }

    // ---- Moving a favorite ----

    function beginMove(appId) {
        appModel.beginFavoriteMove()
        movingAppId = appId
    }

    function dropMove() {
        appModel.commitFavoriteOrder()
        movingAppId = 0
    }

    function cancelMove() {
        if (moving) {
            appModel.cancelFavoriteMove()
            movingAppId = 0
        }
    }

    // Up and down go to the row above or below, if there are favorites there
    function moveRow(direction) {
        var favorites = 0
        while (appModel.get(favorites).favorite) {
            favorites++
        }
        var from = appModel.indexOfApp(movingAppId)
        var to = from + direction * view.columns
        if (direction > 0 && Math.floor(from / view.columns) < Math.floor((favorites - 1) / view.columns)) {
            to = Math.min(to, favorites - 1)
        }
        if (to >= 0 && to < favorites) {
            moveBy(to - from)
        }
    }

    function moveBy(steps) {
        for (var i = 0; i < Math.abs(steps); i++) {
            appModel.moveFavorite(appModel.indexOfApp(movingAppId), steps < 0 ? -1 : 1)
        }
    }

    // ---- Input ----

    // A click or tap on a game
    function clicked(index) {
        if (moving) {
            var from = appModel.indexOfApp(movingAppId)
            if (from === index) {
                dropMove()
            }
            else {
                moveBy(index - from)
            }
            return
        }
        view.forceActiveFocus()
        view.select(index)
        launch(appModel.get(index), true)
    }

    function optionsClicked(index) {
        if (!moving) {
            view.forceActiveFocus()
            view.select(index)
            openOptions(index)
        }
    }

    function switchView() {
        cancelMove()
        StreamingPreferences.appViewCoverflow = !StreamingPreferences.appViewCoverflow
        StreamingPreferences.save()
        view.forceActiveFocus()
    }

    onKeyPressed: (event) => {
        if (moving) {
            switch (event.key) {
            case Qt.Key_Left:
                moveBy(-1)
                break
            case Qt.Key_Right:
                moveBy(1)
                break
            case Qt.Key_Up:
                moveRow(-1)
                break
            case Qt.Key_Down:
                moveRow(1)
                break
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                dropMove()
                break
            case Qt.Key_Escape:
            case Qt.Key_Back:
                cancelMove()
                break
            }
            // Nothing else until it is dropped
            event.accepted = true
            return
        }

        switch (event.key) {
        case Qt.Key_Context1:
        case Qt.Key_V:
            if (!event.isAutoRepeat) {
                switchView()
            }
            event.accepted = true
            return
        }

        if (!viewHasFocus) {
            if (event.key === Qt.Key_Down && view.count > 0) {
                view.forceActiveFocus()
                event.accepted = true
            }
            return
        }

        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_Right:
        case Qt.Key_Down:
            view.step(event.key)
            break
        case Qt.Key_Up:
            if (!view.step(event.key) && !event.isAutoRepeat) {
                var item = UiNavigator.next(page, current || view, Qt.Key_Up)
                if (item) {
                    item.forceActiveFocus()
                }
            }
            break
        case Qt.Key_PageUp:
            view.turnPage(-1)
            break
        case Qt.Key_PageDown:
            view.turnPage(1)
            break
        case Qt.Key_Home:
            view.select(0)
            break
        case Qt.Key_End:
            view.select(view.count - 1)
            break
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (!event.isAutoRepeat && current) {
                launch(appModel.get(view.currentIndex), true)
            }
            break
        case Qt.Key_Menu:
        case Qt.Key_O:
            openOptions(view.currentIndex)
            break
        default:
            return
        }
        event.accepted = true
    }

    PageHeader {
        id: header
        z: 1
        width: parent.width
        title: page.hostName

        actions: ActionButton {
            iconName: StreamingPreferences.appViewCoverflow ? "grid" : "coverflow"
            Accessible.name: StreamingPreferences.appViewCoverflow ? qsTr("Show as grid") : qsTr("Show as covers")
            onClicked: page.switchView()
        }
    }

    Loader {
        id: viewLoader
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        width: parent.width
        focus: true
        visible: item !== null && item.count > 0
        sourceComponent: StreamingPreferences.appViewCoverflow ? covers : grid
    }

    Component {
        id: grid
        LibraryGrid {
            library: page
            headerHeight: header.height
        }
    }

    Component {
        id: covers
        LibraryCovers { library: page }
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - Theme.margin * 2, Theme.px(660))
        spacing: Theme.s4
        visible: !viewLoader.visible

        Label {
            width: parent.width
            text: qsTr("No games here")
            font.pixelSize: Theme.fontDisplay
            font.bold: true
        }

        Label {
            width: parent.width
            text: qsTr("%1 has no games to show, or they are all hidden. Hidden games are in the PC's options.").arg(page.hostName)
            color: Theme.textSecondary
            wrapMode: Text.Wrap
        }
    }
}
