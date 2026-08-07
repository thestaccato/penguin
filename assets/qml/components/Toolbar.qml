import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Penguin.Core

/*
 * Top toolbar: back/forward/up/home navigation, a clickable breadcrumb that
 * doubles as an editable address bar (Ctrl+L), sidebar toggle, inline search,
 * reload, grid/list view toggle and the main menu button.
 */
Rectangle {
    id: root
    height: 48
    color: Theme.surface
    radius: 12
    border.width: 1
    border.color: Theme.border
    clip: true

    property var page: null
    property bool sidebarVisible: true

    signal toggleSidebarRequested()
    signal menuRequested()

    readonly property bool searchEditing: searchField.activeFocus
    readonly property bool addressEditing: addressField.visible

    function editPath() {
        crumbBar.visible = false
        addressField.visible = true
        addressField.text = root.page ? root.page.path : ""
        addressField.forceActiveFocus()
        addressField.selectAll()
    }

    function cancelPathEdit() {
        addressField.visible = false
        crumbBar.visible = true
        root.focusView()
    }

    function focusSearch() {
        searchField.focusSearch()
    }

    function focusView() {
        if (root.page)
            root.page.focusView()
    }

    // ---- Rounded-corner top highlight (like the sidebar) -------------------
    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: -1
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.right: parent.right
        anchors.rightMargin: 8
        height: 1
        color: Qt.rgba(1, 1, 1, 0.5)
        visible: !Theme.dark
    }

    RowLayout {
        anchors.fill: parent
        spacing: 2
        anchors.leftMargin: 8
        anchors.rightMargin: 8

        // ---- Navigation ----------------------------------------------------
        TIconButton {
            iconName: "back"
            enabled: root.page ? root.page.backCount > 0 : false
            onClicked: if (root.page) root.page.goBack()
            ToolTip.text: "Back"
            ToolTip.visible: hovered
        }
        TIconButton {
            iconName: "forward"
            enabled: root.page ? root.page.forwardCount > 0 : false
            onClicked: if (root.page) root.page.goForward()
            ToolTip.text: "Forward"
            ToolTip.visible: hovered
        }
        TIconButton {
            iconName: "up"
            enabled: root.page ? root.page.model.canGoUp : false
            onClicked: if (root.page) root.page.goUp()
            ToolTip.text: "Up"
            ToolTip.visible: hovered
        }
        TIconButton {
            iconName: "home"
            onClicked: if (root.page) root.page.goHome()
            ToolTip.text: "Home"
            ToolTip.visible: hovered
        }

        Rectangle {
            width: 1
            height: 22
            color: Theme.border
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            Layout.alignment: Qt.AlignVCenter
        }

        // ---- Breadcrumb / editable path ------------------------------------
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Item {
                id: crumbBar
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 28

                ListModel { id: crumbModel }

                ListView {
                    id: crumbList
                    anchors.fill: parent
                    orientation: Qt.Horizontal
                    model: crumbModel
                    clip: true
                    interactive: false
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: crumbDelegate

                    onWidthChanged: Qt.callLater(() => positionViewAtEnd())
                }

                Component {
                    id: crumbDelegate
                    Item {
                        height: crumbBar.height
                        width: chevron.width + pill.width

                        Row {
                            anchors.fill: parent
                            spacing: 0

                            Text {
                                id: chevron
                                text: "›"
                                width: model.index > 0 ? 20 : 0
                                visible: model.index > 0
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.pointSize: 14
                                color: Theme.secondaryText
                            }

                            Item {
                                id: pill
                                height: crumbBar.height
                                width: label.implicitWidth + 12

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 7
                                    color: mouse.containsMouse ? Theme.hover : "transparent"
                                    Behavior on color { ColorAnimation { duration: 90 } }
                                }

                                Text {
                                    id: label
                                    anchors.centerIn: parent
                                    text: model.label
                                    color: crumbBar.currentPath === model.path ? Theme.accent : Theme.text
                                    font.pointSize: 11
                                    font.bold: crumbBar.currentPath === model.path
                                    elide: Text.ElideMiddle
                                }

                                MouseArea {
                                    id: mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: crumbBar.segmentClicked(model.path)
                                }
                            }
                        }
                    }
                }

                property string currentPath: root.page ? root.page.path : ""
                signal segmentClicked(path: string)

                function rebuild(path) {
                    crumbModel.clear()
                    if (!path)
                        return
                    if (path === "/") {
                        crumbModel.append({ "label": "File System", "path": "/" })
                        Qt.callLater(() => crumbList.positionViewAtEnd())
                        return
                    }
                    crumbModel.append({ "label": "File System", "path": "/" })
                    let acc = ""
                    for (const part of path.split("/")) {
                        if (!part)
                            continue
                        acc += "/" + part
                        crumbModel.append({ "label": part, "path": acc })
                    }
                    Qt.callLater(() => crumbList.positionViewAtEnd())
                }

                onCurrentPathChanged: rebuild(currentPath)
                onSegmentClicked: (path) => { if (root.page) root.page.navigate(path) }
                Component.onCompleted: rebuild(crumbBar.currentPath)
            }

            TextField {
                id: addressField
                visible: false
                anchors.fill: parent
                placeholderText: "Path"
                color: Theme.text
                font.pointSize: 11
                selectByMouse: true
                verticalAlignment: Text.AlignVCenter
                background: Rectangle {
                    radius: 8
                    color: Theme.surfaceAlt
                    border.width: 1.5
                    border.color: Theme.accent
                }
                onAccepted: {
                    if (root.page && text.length > 0)
                        root.page.navigate(text)
                    root.cancelPathEdit()
                }
                onEditingFinished: root.cancelPathEdit()
                Keys.onEscapePressed: root.cancelPathEdit()
            }
        }

        // ---- Right side ----------------------------------------------------
        TIconButton {
            iconName: "sidepanel"
            checkable: true
            checked: root.sidebarVisible
            onClicked: root.toggleSidebarRequested()
            ToolTip.text: "Toggle sidebar (Ctrl+B)"
            ToolTip.visible: hovered
        }

        SearchBar {
            id: searchField
            Layout.preferredWidth: 170
            Layout.alignment: Qt.AlignVCenter
            text: root.page ? root.page.model.filter : ""
            onTextEdited: (value) => { if (root.page) root.page.model.filter = value }
            onClearRequested: { if (root.page) root.page.model.filter = "" }
        }

        TIconButton {
            iconName: "reload"
            onClicked: if (root.page) root.page.model.reload()
            ToolTip.text: "Reload (F5)"
            ToolTip.visible: hovered
        }

        Rectangle {
            width: 1
            height: 22
            color: Theme.border
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            Layout.alignment: Qt.AlignVCenter
        }

        TIconButton {
            iconName: "grid"
            checkable: true
            checked: root.page ? root.page.viewMode === "grid" : false
            onClicked: if (root.page) root.page.viewMode = "grid"
            ToolTip.text: "Icon view (Ctrl+1)"
            ToolTip.visible: hovered
        }
        TIconButton {
            iconName: "list"
            checkable: true
            checked: root.page ? root.page.viewMode === "list" : false
            onClicked: if (root.page) root.page.viewMode = "list"
            ToolTip.text: "Details view (Ctrl+2)"
            ToolTip.visible: hovered
        }

        TIconButton {
            iconName: "menu"
            onClicked: root.menuRequested()
            ToolTip.text: "Menu"
            ToolTip.visible: hovered
        }
    }
}
