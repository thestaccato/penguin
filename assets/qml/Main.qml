import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Penguin.Core
import "components"

/*
 * Penguin, minimal mode: no menu bar, no toolbar, no sidebar. Just a tab
 * bar, the file view and a status bar. All actions live in the right-click
 * context menu and keyboard shortcuts:
 *
 *   Ctrl+T new tab | Ctrl+W close tab | Ctrl+Q quit | Ctrl+L path
 *   F1 dark mode  | F5 reload | Ctrl+1 icons | Ctrl+2 details
 *   Backspace / Ctrl+Up go up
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

    // ---- Tabs ---------------------------------------------------------------
    ListModel { id: tabsModel }

    property int currentTabIndex: 0

    function pageAt(index) {
        if (index < 0 || index >= pagesRepeater.count)
            return null
        return pagesRepeater.itemAt(index)
    }

    property var currentPage: null

    function refreshCurrentPage() {
        currentPage = pageAt(currentTabIndex)
    }

    function currentTitle() {
        const page = currentPage
        return page ? page.tabTitle() : "File Manager"
    }

    function openTab() {
        tabsModel.append({ "title": "Home" })
        tabBar.currentIndex = tabsModel.count - 1
    }

    function closeTab(index) {
        if (tabsModel.count <= 1) {
            openTab()
            tabsModel.remove(0)
            return
        }
        tabsModel.remove(index)
        tabBar.currentIndex = Math.min(tabBar.currentIndex, tabsModel.count - 1)
    }

    function focusAddressBar() {
        pathInput.text = window.currentPage ? window.currentPage.path : ""
        pathDialog.open()
        pathInput.forceActiveFocus()
        pathInput.selectAll()
    }

    // ---- Layout -------------------------------------------------------------
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // ---- Tab bar --------------------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            height: 38
            spacing: 0

            TabBar {
                id: tabBar
                Layout.fillWidth: true
                height: 38

                onCurrentIndexChanged: {
                    window.currentTabIndex = tabBar.currentIndex
                    window.refreshCurrentPage()
                }

                background: Rectangle {
                    color: Theme.surface
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Theme.border
                    }
                }

                Repeater {
                    model: tabsModel
                    delegate: TabButton {
                        id: tabButton
                        height: 30
                        width: Math.max(140, Math.min(210, implicitWidth))

                        background: Rectangle {
                            radius: 8
                            color: tabButton.checked ? Theme.background
                                  : tabButton.hovered ? Theme.hover : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 1
                                radius: 8
                                color: "transparent"
                                border.width: tabButton.checked ? 1 : 0
                                border.color: Theme.border
                            }
                        }

                        contentItem: Row {
                            spacing: 7
                            leftPadding: 12
                            anchors.verticalCenter: parent.verticalCenter

                            Icon {
                                name: "folder"
                                size: 17
                                color: Theme.accent
                                bundled: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: model.title
                                color: tabButton.checked ? Theme.text : Theme.secondaryText
                                elide: Text.ElideMiddle
                                font.pointSize: 12
                                font.bold: tabButton.checked
                                width: Math.min(implicitWidth, tabButton.width - 46)
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 9
                                color: tabButton.hovered ? Theme.surfaceAlt : "transparent"
                                anchors.verticalCenter: parent.verticalCenter

                                Icon {
                                    name: "close"
                                    size: 10
                                    color: Theme.secondaryText
                                    bundled: true
                                    anchors.centerIn: parent
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: (event) => {
                                        event.accepted = true
                                        closeTab(index)
                                    }
                                }
                            }
                        }

                        onClicked: tabBar.currentIndex = index
                    }
                }
            }

            ToolButton {
                width: 30
                height: 30
                onClicked: openTab()
                Layout.rightMargin: 8
                ToolTip.text: "New tab (Ctrl+T)"
                ToolTip.visible: hovered

                background: Rectangle {
                    radius: 8
                    color: parent.hovered ? Theme.hover : "transparent"
                    Behavior on color { ColorAnimation { duration: 90 } }
                }
                contentItem: Icon {
                    name: "add"
                    size: 16
                    color: Theme.accent
                    bundled: true
                }
            }
        }

        // ---- Search bar ------------------------------------------------------
        Item {
            Layout.fillWidth: true
            height: 48

            SearchBar {
                id: searchBar
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                width: Math.min(460, parent.width - 48)
                text: window.currentPage ? window.currentPage.model.filter : ""
                onTextEdited: (value) => {
                    if (window.currentPage)
                        window.currentPage.model.filter = value
                }
                onClearRequested: {
                    if (window.currentPage)
                        window.currentPage.model.filter = ""
                }
            }
        }

        // ---- File view area -------------------------------------------------
        Item {
            id: pageArea
            Layout.fillWidth: true
            Layout.fillHeight: true

            Behavior on opacity { NumberAnimation { duration: 140 } }

            function animateSwitch() {
                pageArea.opacity = 0
                pageFadeTimer.restart()
            }

            StackLayout {
                id: pages
                anchors.fill: parent
                currentIndex: tabBar.currentIndex

                Repeater {
                    id: pagesRepeater
                    model: tabsModel

                    onItemAdded: Qt.callLater(window.refreshCurrentPage)
                    onItemRemoved: Qt.callLater(window.refreshCurrentPage)

                    BrowserPage {
                        id: page
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        onTitleChanged: (title) => {
                            tabsModel.setProperty(index, "title", title)
                            window.title = "Penguin — " + title
                        }

                        onCurrentChanged: (row) => {
                            statusBar.selectionInfo = row >= 0
                                ? (page.model.fileNameAt(row) + " — " + App.formatSize(page.model.sizeAt(row)))
                                : ""
                        }

                        Component.onCompleted: page.focusView()
                    }
                }
            }

            // Right-click context menu over the view area.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: ctxMenu.popup(pageArea, event.x, event.y)
            }
        }

        // ---- Status bar -----------------------------------------------------
        StatusBar {
            id: statusBar
            Layout.fillWidth: true
            model: window.currentPage ? window.currentPage.model : null
            canGoBack: window.currentPage ? window.currentPage.backCount > 0 : false
            canGoForward: window.currentPage ? window.currentPage.forwardCount > 0 : false

            onBackRequested: {
                if (window.currentPage)
                    window.currentPage.goBack()
            }
            onForwardRequested: {
                if (window.currentPage)
                    window.currentPage.goForward()
            }
        }
    }

    // ---- Context menu -------------------------------------------------------
    Menu {
        id: ctxMenu

        MenuItem {
            text: "New Tab"
            onTriggered: window.openTab()
        }
        MenuItem {
            text: "Close Tab"
            onTriggered: window.closeTab(window.currentTabIndex)
        }
        MenuSeparator {}

        MenuItem {
            text: "Icons View"
            checkable: true
            checked: window.currentPage ? window.currentPage.viewMode === "grid" : false
            onTriggered: if (window.currentPage) window.currentPage.viewMode = "grid"
        }
        MenuItem {
            text: "Details View"
            checkable: true
            checked: window.currentPage ? window.currentPage.viewMode === "list" : false
            onTriggered: if (window.currentPage) window.currentPage.viewMode = "list"
        }
        MenuSeparator {}

        MenuItem {
            text: "Home"
            onTriggered: if (window.currentPage) window.currentPage.goHome()
        }
        MenuItem {
            text: "Up"
            onTriggered: if (window.currentPage) window.currentPage.goUp()
        }
        MenuItem {
            text: "Back"
            enabled: window.currentPage ? window.currentPage.backCount > 0 : false
            onTriggered: if (window.currentPage) window.currentPage.goBack()
        }
        MenuItem {
            text: "Forward"
            enabled: window.currentPage ? window.currentPage.forwardCount > 0 : false
            onTriggered: if (window.currentPage) window.currentPage.goForward()
        }
        MenuSeparator {}

        MenuItem {
            text: "Toggle Dark Mode"
            onTriggered: Theme.toggleDark()
        }
        MenuItem {
            text: "About Penguin"
            onTriggered: aboutDialog.open()
        }
        MenuSeparator {}

        MenuItem {
            text: "Quit"
            onTriggered: window.close()
        }
    }

    Timer {
        id: pageFadeTimer
        interval: 140
        onTriggered: pageArea.opacity = 1
    }

    // ---- Startup ------------------------------------------------------------
    Component.onCompleted: openTab()

    onCurrentTabIndexChanged: pageArea.animateSwitch()

    // Shortcuts
    Shortcut { sequence: "Ctrl+T"; onActivated: openTab() }
    Shortcut { sequence: "Ctrl+W"; onActivated: closeTab(tabBar.currentIndex) }
    Shortcut { sequence: "Ctrl+Q"; onActivated: window.close() }
    Shortcut { sequence: "Ctrl+L"; onActivated: window.focusAddressBar() }
    Shortcut { sequence: "Ctrl+F"; onActivated: searchBar.focusSearch() }
    Shortcut { sequence: "F1"; onActivated: Theme.toggleDark() }
    Shortcut { sequence: "F5"; onActivated: if (window.currentPage) window.currentPage.model.reload() }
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

    // ---- Path dialog (Ctrl+L) ----------------------------------------------
    Dialog {
        id: pathDialog
        modal: true
        anchors.centerIn: parent
        title: "Go to folder"
        standardButtons: Dialog.Ok | Dialog.Cancel

        ColumnLayout {
            spacing: 8

            Text {
                text: "Path"
                color: Theme.secondaryText
                font.pointSize: 10
            }

            TextField {
                id: pathInput
                Layout.preferredWidth: 360
                color: Theme.text
                font.pointSize: 12
                selectByMouse: true
                onAccepted: pathDialog.accept()
            }
        }

        onAccepted: {
            if (window.currentPage && pathInput.text.length > 0)
                window.currentPage.navigate(pathInput.text)
        }
    }

    // ---- About dialog -------------------------------------------------------
    Dialog {
        id: aboutDialog
        modal: true
        anchors.centerIn: parent
        standardButtons: Dialog.Ok
        title: "About Penguin"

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
}
