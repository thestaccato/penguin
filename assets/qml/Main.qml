import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Penguin.Core
import "components"

/*
 * Penguin. Chrome: toolbar, sidebar, file view and status bar.
 *
 *   Ctrl+Q quit | Ctrl+L path | Ctrl+F search
 *   Ctrl+B sidebar | Ctrl+Shift+N new folder | Ctrl+R / F5 reload
 *   F1 dark mode | Ctrl+1 icons | Ctrl+2 details | Ctrl+<+|-> zoom
 *   Ctrl+C / Ctrl+X / Ctrl+V / Del / F2 file operations (when the view
 *   has focus and no text field is being edited)
 */
ApplicationWindow {
    id: window
    visible: true
    width: 1280
    height: 800
    minimumWidth: 760
    minimumHeight: 480
    color: Theme.background
    title: "Penguin — " + currentTitle()

    // ---- Single page -------------------------------------------------------
    property var currentPage: page

    function currentTitle() {
        const page = currentPage
        return page ? page.tabTitle() : "File Manager"
    }

    function showError(text) {
        errorDialog.errorText = text
        errorDialog.open()
    }

    // ---- Sidebar collapse --------------------------------------------------
    property bool sidebarVisible: true
    property real sidebarWidth: 200

    NumberAnimation {
        id: sidebarAnim
        target: window
        property: "sidebarWidth"
        duration: 180
        easing.type: Easing.InOutCubic
    }

    onSidebarVisibleChanged: {
        sidebarAnim.stop()
        sidebarAnim.to = window.sidebarVisible ? sideBar.layoutWidth : 0
        sidebarAnim.start()
    }

    // ---- Shortcut gating ---------------------------------------------------
    property bool renaming: window.currentPage ? window.currentPage.renaming : false
    readonly property bool textInputActive: toolBar.searchEditing || toolBar.addressEditing
    readonly property bool fileKeysEnabled: window.currentPage && !window.renaming && !window.textInputActive

    // ---- Layout -------------------------------------------------------------
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ---- Toolbar --------------------------------------------------------
        Toolbar {
            id: toolBar
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 8
            page: window.currentPage
            sidebarVisible: window.sidebarVisible
            onToggleSidebarRequested: window.sidebarVisible = !window.sidebarVisible
            onMenuRequested: window.openMainMenu()
        }

        // ---- Main area ------------------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            SideBar {
                id: sideBar
                Layout.fillHeight: true
                Layout.preferredWidth: window.sidebarWidth
                Layout.leftMargin: 8
                Layout.topMargin: 8
                Layout.bottomMargin: 8
                page: window.currentPage

                onLayoutWidthChanged: {
                    if (!window.sidebarVisible)
                        return
                    sidebarAnim.stop()
                    sidebarAnim.to = sideBar.layoutWidth
                    sidebarAnim.start()
                }
            }

            BrowserPage {
                id: page
                Layout.fillWidth: true
                Layout.fillHeight: true

                onTitleChanged: (title) => {
                    window.title = "Penguin — " + title
                }

                onCurrentChanged: (row) => {
                    if (!window.currentPage) {
                        statusBar.selectionInfo = ""
                        return
                    }
                    const n = window.currentPage.selectionCount
                    statusBar.selectionInfo = n > 1
                        ? n + " items selected"
                        : (n === 1 && row >= 0
                           ? (window.currentPage.model.fileNameAt(row)
                              + " — " + App.formatSize(window.currentPage.model.sizeAt(row)))
                           : "")
                }

                onBackgroundMenuRequested: (x, y) => ctxMenu.popup(page, x, y)
                onPropertiesRequested: (row) => propsDialog.openFor(page.model, row)
                onMessageRequested: (text) => window.showError(text)

                Component.onCompleted: page.focusView()
            }
        }

        // ---- Status bar -----------------------------------------------------
        StatusBar {
            id: statusBar
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 8
            Layout.bottomMargin: 8
            model: window.currentPage ? window.currentPage.model : null
        }
    }

    // ---- Main context menu (background right-click / hamburger) -------------
    ModernMenu {
        id: ctxMenu

        ModernMenuItem {
            text: "New Folder"
            iconName: "newfolder"
            shortcutHint: "Ctrl+Shift+N"
            onTriggered: if (window.currentPage) window.currentPage.createNewFolder()
        }
        ModernMenuItem {
            text: "Paste"
            iconName: "paste"
            shortcutHint: "Ctrl+V"
            enabled: FileOps.clipboardCount > 0
            onTriggered: if (window.currentPage) window.currentPage.paste()
        }
        ModernMenuSeparator {}

        ModernMenuItem {
            text: "Icons View"
            iconName: "grid"
            shortcutHint: "Ctrl+1"
            checkable: true
            checked: window.currentPage ? window.currentPage.viewMode === "grid" : false
            onTriggered: if (window.currentPage) window.currentPage.viewMode = "grid"
        }
        ModernMenuItem {
            text: "Details View"
            iconName: "list"
            shortcutHint: "Ctrl+2"
            checkable: true
            checked: window.currentPage ? window.currentPage.viewMode === "list" : false
            onTriggered: if (window.currentPage) window.currentPage.viewMode = "list"
        }
        ModernMenuSeparator {}

        ModernMenuItem {
            text: "Home"
            iconName: "home"
            onTriggered: if (window.currentPage) window.currentPage.goHome()
        }
        ModernMenuItem {
            text: "Up"
            iconName: "up"
            onTriggered: if (window.currentPage) window.currentPage.goUp()
        }
        ModernMenuItem {
            text: "Back"
            iconName: "back"
            enabled: window.currentPage ? window.currentPage.backCount > 0 : false
            onTriggered: if (window.currentPage) window.currentPage.goBack()
        }
        ModernMenuItem {
            text: "Forward"
            iconName: "forward"
            enabled: window.currentPage ? window.currentPage.forwardCount > 0 : false
            onTriggered: if (window.currentPage) window.currentPage.goForward()
        }
        ModernMenuSeparator {}

        ModernMenuItem {
            text: "Reload"
            iconName: "reload"
            shortcutHint: "F5"
            onTriggered: if (window.currentPage) window.currentPage.model.reload()
        }
        ModernMenuItem {
            text: "Zoom In"
            iconName: "add"
            shortcutHint: "Ctrl+="
            onTriggered: if (window.currentPage) window.currentPage.setZoom(window.currentPage.zoom + 8)
        }
        ModernMenuItem {
            text: "Zoom Out"
            iconName: "minus"
            shortcutHint: "Ctrl+-"
            onTriggered: if (window.currentPage) window.currentPage.setZoom(window.currentPage.zoom - 8)
        }
        ModernMenuItem {
            text: "Reset Zoom"
            iconName: "preview"
            shortcutHint: "Ctrl+0"
            onTriggered: if (window.currentPage) window.currentPage.setZoom(100)
        }
        ModernMenuSeparator {}

        ModernMenuItem {
            text: "Toggle Sidebar"
            iconName: "sidepanel"
            shortcutHint: "Ctrl+B"
            checkable: true
            checked: window.sidebarVisible
            onTriggered: window.sidebarVisible = !window.sidebarVisible
        }
        ModernMenuItem {
            text: "Toggle Dark Mode"
            iconName: Theme.dark ? "sun" : "moon"
            shortcutHint: "F1"
            onTriggered: Theme.toggleDark()
        }
        ModernMenuItem {
            text: "About Penguin"
            iconName: "info"
            onTriggered: aboutDialog.open()
        }
        ModernMenuSeparator {}

        ModernMenuItem {
            text: "Quit"
            iconName: "close"
            shortcutHint: "Ctrl+Q"
            onTriggered: window.close()
        }
    }

    function openMainMenu() {
        ctxMenu.popup(toolBar, toolBar.width - 160, toolBar.height - 4)
    }

    // ---- Error dialog -------------------------------------------------------
    Dialog {
        id: errorDialog
        modal: true
        anchors.centerIn: Overlay.overlay
        title: "Penguin"
        standardButtons: Dialog.Ok
        property string errorText: ""

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 160; easing.type: Easing.OutCubic }
        }

        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; from: 1; to: 0.97; duration: 120; easing.type: Easing.InCubic }
        }

        contentItem: Text {
            text: errorDialog.errorText
            color: Theme.text
            font.pointSize: 11
            wrapMode: Text.WordWrap
            width: 340
        }
    }

    // ---- Properties dialog --------------------------------------------------
    PropertiesDialog {
        id: propsDialog
        anchors.centerIn: Overlay.overlay
    }

    // ---- About dialog -------------------------------------------------------
    Dialog {
        id: aboutDialog
        modal: true
        anchors.centerIn: Overlay.overlay
        standardButtons: Dialog.Ok
        title: "About Penguin"

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 160; easing.type: Easing.OutCubic }
        }

        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120; easing.type: Easing.InCubic }
            NumberAnimation { property: "scale"; from: 1; to: 0.97; duration: 120; easing.type: Easing.InCubic }
        }

        Column {
            spacing: 8
            Text {
                text: "Penguin"
                font.pointSize: 14
                font.bold: true
                color: Theme.text
            }
            Text {
                text: "A native file manager for Linux and BSD."
                color: Theme.secondaryText
                font.pointSize: 9
            }
            Text {
                text: "Version " + App.applicationVersion
                color: Theme.secondaryText
                font.pointSize: 9
            }
        }
    }

    // ---- Shortcuts ----------------------------------------------------------
    Connections {
        target: FileOps
        function onFailed(message) {
            window.showError(message)
        }
    }

    Shortcut { sequence: "Ctrl+Q"; onActivated: window.close() }
    Shortcut { sequence: "Ctrl+L"; onActivated: toolBar.editPath() }
    Shortcut { sequence: "Ctrl+F"; onActivated: toolBar.focusSearch() }
    Shortcut { sequence: "Ctrl+B"; onActivated: window.sidebarVisible = !window.sidebarVisible }
    Shortcut { sequence: "Ctrl+Shift+N"; onActivated: if (window.currentPage) window.currentPage.createNewFolder() }
    Shortcut { sequence: "F1"; onActivated: Theme.toggleDark() }
    Shortcut { sequence: "F5"; onActivated: if (window.currentPage) window.currentPage.model.reload() }
    Shortcut { sequence: "Ctrl+R"; onActivated: if (window.currentPage) window.currentPage.model.reload() }
    Shortcut {
        sequence: "Ctrl+1"
        onActivated: if (window.currentPage) window.currentPage.viewMode = "grid"
    }
    Shortcut {
        sequence: "Ctrl+2"
        onActivated: if (window.currentPage) window.currentPage.viewMode = "list"
    }
    Shortcut {
        sequence: "Ctrl++"
        onActivated: if (window.currentPage) window.currentPage.setZoom(window.currentPage.zoom + 8)
    }
    Shortcut {
        sequence: "Ctrl+="
        onActivated: if (window.currentPage) window.currentPage.setZoom(window.currentPage.zoom + 8)
    }
    Shortcut {
        sequence: "Ctrl+-"
        onActivated: if (window.currentPage) window.currentPage.setZoom(window.currentPage.zoom - 8)
    }
    Shortcut {
        sequence: "Ctrl+0"
        onActivated: if (window.currentPage) window.currentPage.setZoom(100)
    }

    // File operations (disabled while a text field is being edited).
    Shortcut {
        sequence: "Ctrl+C"
        enabled: window.fileKeysEnabled
        onActivated: if (window.currentPage) window.currentPage.copySelection()
    }
    Shortcut {
        sequence: "Ctrl+X"
        enabled: window.fileKeysEnabled
        onActivated: if (window.currentPage) window.currentPage.cutSelection()
    }
    Shortcut {
        sequence: "Ctrl+V"
        enabled: window.fileKeysEnabled
        onActivated: if (window.currentPage) window.currentPage.paste()
    }
    Shortcut {
        sequence: "Delete"
        enabled: window.fileKeysEnabled
        onActivated: if (window.currentPage) window.currentPage.deleteSelection()
    }
    Shortcut {
        sequence: "F2"
        enabled: window.fileKeysEnabled
        onActivated: if (window.currentPage) window.currentPage.renameSelected()
    }
}
