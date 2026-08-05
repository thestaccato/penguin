import QtQuick
import QtQuick.Layouts
import Penguin.Core

/*
 * One tab's worth of browsing: owns a FileSystemModel and the file view.
 * The toolbar and status bar live in Main.qml and bind to the current
 * page's model, so every tab keeps independent state (path, view mode,
 * history, selection).
 */
Item {
    id: root

    property string path: App.homeDirectory
    property string viewMode: (typeof PenguinInitialMode === "string"
                              && PenguinInitialMode !== "") ? PenguinInitialMode : "grid"
    property int backCount: 0
    property int forwardCount: 0
    property real zoom: 100

    signal titleChanged(title: string)
    signal fileOpened(path: string)
    signal currentChanged(row: int)

    readonly property var backStack: []
    readonly property var forwardStack: []

    readonly property alias model: fsModel

    FileSystemModel {
        id: fsModel
        path: root.path
    }

    function navigate(destination) {
        let target = destination
        if (target === "~" || target.startsWith("~/"))
            target = App.homeDirectory + target.slice(1)

        const cleaned = App.cleanPath(target)
        if (cleaned === fsModel.path)
            return
        backStack.push(fsModel.path)
        forwardStack.length = 0
        backCount = backStack.length
        forwardCount = 0
        fsModel.path = cleaned
    }

    function goBack() {
        if (backStack.length === 0)
            return
        const target = backStack[backStack.length - 1]
        forwardStack.push(fsModel.path)
        backStack.pop()
        backCount = backStack.length
        forwardCount = forwardStack.length
        fsModel.path = target
    }

    function goForward() {
        if (forwardStack.length === 0)
            return
        backStack.push(fsModel.path)
        const target = forwardStack.pop()
        backCount = backStack.length
        forwardCount = forwardStack.length
        fsModel.path = target
    }

    function goUp() {
        fsModel.goUp()
    }

    function goHome() {
        navigate(App.homeDirectory)
    }

    function tabTitle() {
        if (fsModel.path === App.homeDirectory)
            return "Home"
        if (fsModel.path === "/")
            return "File System"
        const parts = fsModel.path.split("/")
        return parts[parts.length - 1] !== "" ? parts[parts.length - 1] : fsModel.path
    }

    Connections {
        target: fsModel
        function onPathChanged() {
            root.path = fsModel.path
            root.titleChanged(root.tabTitle())
        }
    }

    FileView {
        id: fileView
        anchors.fill: parent
        model: fsModel
        mode: root.viewMode
        cellWidth: root.zoom

        onFolderActivated: (path) => root.navigate(path)
        onFileActivated: (path) => App.openPath(path)
        onCurrentChanged: (row) => root.currentChanged(row)
    }

    function setZoom(size) {
        root.zoom = Math.max(56, Math.min(144, size))
    }

    function focusView() {
        fileView.focusView()
    }

    function focusAddressBar() {
        window.focusAddressBar()
    }
}
