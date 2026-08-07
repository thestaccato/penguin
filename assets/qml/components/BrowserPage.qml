import QtQuick
import QtQuick.Layouts
import Penguin.Core

/*
 * One tab's worth of browsing: owns a FileSystemModel and the file view.
 * The toolbar, sidebar and status bar live in Main.qml and bind to the
 * current page's model, so every tab keeps independent state (path, view
 * mode, history, selection).
 */
Item {
    id: root

    property string path: App.homeDirectory
    property string viewMode: (typeof PenguinInitialMode === "string"
                              && PenguinInitialMode !== "") ? PenguinInitialMode : "grid"
    property int backCount: 0
    property int forwardCount: 0
    property real zoom: 100
    property bool renaming: false
    property int selectionCount: 0

    signal titleChanged(title: string)
    signal fileOpened(path: string)
    signal currentChanged(row: int)
    signal propertiesRequested(row: int)
    signal backgroundMenuRequested(x: real, y: real)
    signal messageRequested(text: string)

    readonly property var backStack: []
    readonly property var forwardStack: []

    readonly property alias model: fsModel

    property string pendingRenamePath: ""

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

    // ---- File operations (driven by the window-level shortcuts) ------------
    function createNewFolder() {
        if (FileOps.busy)
            return
        const created = FileOps.newFolder(fsModel.path)
        if (created === "") {
            root.messageRequested("Could not create a new folder")
            return
        }
        root.pendingRenamePath = created
        fsModel.reload()
    }

    function paste() {
        FileOps.pasteClipboard(root.path)
    }

    function copySelection() {
        fileView.copySelection()
    }

    function cutSelection() {
        fileView.cutSelection()
    }

    function deleteSelection() {
        fileView.trashSelection()
    }

    function renameSelected() {
        fileView.renameSelected()
    }

    function focusView() {
        fileView.focusView()
    }

    Connections {
        target: fsModel
        function onPathChanged() {
            root.path = fsModel.path
            root.titleChanged(root.tabTitle())
        }
        function onLoadingChanged() {
            if (!fsModel.loading && root.pendingRenamePath !== "") {
                const row = fsModel.indexOfPath(root.pendingRenamePath)
                if (row >= 0)
                    fileView.beginRename(row)
                root.pendingRenamePath = ""
            }
        }
    }

    // Reload this tab's listing whenever any file operation finishes, so a
    // copy/move/delete that touched the current directory shows up instantly.
    Connections {
        target: FileOps
        function onFinished() {
            fsModel.reload()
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
        onPropertiesRequested: (row) => root.propertiesRequested(row)
        onBackgroundMenuRequested: (x, y) => root.backgroundMenuRequested(x, y)
        onMessageRequested: (text) => root.messageRequested(text)
        onSelectionCountChanged: (count) => root.selectionCount = count
        onRenamingChanged: root.renaming = fileView.renaming
    }

    function setZoom(size) {
        root.zoom = Math.max(56, Math.min(256, size))
    }
}
