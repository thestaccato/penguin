import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Penguin.Core

/*
 * Dolphin-style sidebar: quick-access Places and mounted Devices with capacity
 * bars. Colored theme icons (Papirus) at native sizes, pill highlights on
 * hover/selection, drag & drop targets, and a hairline resize handle on the
 * right edge.
 */
Rectangle {
    id: root
    color: Theme.surface
    radius: 12
    border.width: 1
    border.color: Theme.border
    clip: true

    // Fade the whole panel out as it collapses below ~140px so the right edge
    // never clips abruptly while the width animates to zero.
    opacity: Math.max(0, Math.min(1, root.width / 140))

    property var page: null
    property real layoutWidth: 200

    ListModel { id: placesModel }
    ListModel { id: drivesModel }

    function rebuild() {
        placesModel.clear()
        for (const place of App.standardDirectories())
            placesModel.append({
                "name": place.name,
                "path": place.path,
                "icon": root.iconForPlace(place.name)
            })
        drivesModel.clear()
        for (const drive of App.drives())
            drivesModel.append({
                "name": drive.name,
                "path": drive.path,
                "bytesTotal": drive.bytesTotal,
                "bytesFree": drive.bytesFree,
                "icon": root.iconForDrive(drive.path, drive.removable)
            })
    }

    function iconForPlace(name) {
        switch (name) {
        case "Home": return "folder-home"
        case "Desktop": return "folder-desktop"
        case "Documents": return "folder-documents"
        case "Downloads": return "folder-downloads"
        case "Pictures": return "folder-pictures"
        case "Music": return "folder-music"
        case "Videos": return "folder-videos"
        case "Trash": return "trash"
        default: return "folder"
        }
    }

    function iconForDrive(path, removable) {
        if (path === "/")
            return "drive-harddisk-root"
        return removable ? "drive-removable-media" : "drive-harddisk"
    }

    function isActive(path) {
        if (!root.page)
            return false
        const current = root.page.path
        if (path === current)
            return true
        return path !== "/" && current.startsWith(path + "/")
    }

    function handleDrop(drop, targetDir) {
        let paths = []
        let cut = false
        const src = drop.source
        if (src && src.dragPaths && src.dragPaths.length) {
            paths = src.dragPaths
            cut = src.dragCut === true
        } else {
            for (const url of drop.urls) {
                const p = url.toLocalFile()
                if (p)
                    paths.push(p)
            }
            cut = drop.getDataAsString("application/x-penguin-cut") === "1"
        }
        if (paths.length === 0)
            return
        if (cut)
            FileOps.move(paths, targetDir)
        else
            FileOps.copyOrMove(paths, targetDir)
    }

    Component.onCompleted: rebuild()

    // ---- Rounded-corner top highlight (like the context menu) --------------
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

    // ---- Resize handle -----------------------------------------------------
    // A hairline on the card's right edge that glows accent while hovering or
    // dragging, so the border doubles as a grab handle.
    Rectangle {
        id: divider
        anchors.top: parent.top
        anchors.topMargin: 6
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 6
        anchors.right: parent.right
        width: 1
        color: dragHandle.containsMouse || dragHandle.dragging ? Theme.accent : "transparent"
        Behavior on color { ColorAnimation { duration: 90 } }
    }

    MouseArea {
        id: dragHandle
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: 7
        cursorShape: Qt.SplitHCursor
        hoverEnabled: true

        property bool dragging: false
        property real startX: 0
        property real startWidth: 0

        onPressed: {
            dragging = true
            startX = mouse.x
            startWidth = root.layoutWidth
        }
        onReleased: dragging = false
        onCanceled: dragging = false
        onPositionChanged: (mouse) => {
            if (pressed)
                root.layoutWidth = Math.max(160, Math.min(320, startWidth + (mouse.x - startX)))
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.leftMargin: 7
        anchors.rightMargin: 7
        anchors.topMargin: 10
        anchors.bottomMargin: 8
        contentHeight: col.implicitHeight
        clip: true

        Column {
            id: col
            width: flick.width
            spacing: 2

            // ---- PLACES ----
            Text {
                text: "PLACES"
                color: Theme.secondaryText
                font.pointSize: 9
                font.bold: true
                font.letterSpacing: 0.8
                topPadding: 4
                bottomPadding: 6
                leftPadding: 8
            }

            Repeater {
                model: placesModel
                delegate: placeDelegate
            }

            // ---- DEVICES ----
            Text {
                text: "DEVICES"
                visible: drivesModel.count > 0
                color: Theme.secondaryText
                font.pointSize: 9
                font.bold: true
                font.letterSpacing: 0.8
                topPadding: 14
                bottomPadding: 6
                leftPadding: 8
            }

            Repeater {
                model: drivesModel
                delegate: driveDelegate
            }
        }

        ScrollBar.vertical: ModernScrollBar {}
    }

    // ========================================================================
    //  Place entry
    // ========================================================================
    Component {
        id: placeDelegate
        Item {
            id: placeItem
            width: col.width
            height: 30

            readonly property bool active: root.isActive(model.path)

            Rectangle {
                id: bg
                anchors.fill: parent
                radius: 8
                color: placeItem.active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                       : mouse.containsMouse ? Theme.hover : "transparent"
                border.width: dropTarget.containsDrag ? 2 : 0
                border.color: Theme.accent
                Behavior on color { ColorAnimation { duration: 90 } }
            }

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 9

                Icon {
                    name: model.icon
                    size: 22
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: model.name
                    color: Theme.text
                    font.pointSize: 11
                    font.bold: placeItem.active
                    elide: Text.ElideRight
                    width: placeItem.width - 52
                    verticalAlignment: Text.AlignVCenter
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (event) => {
                    if (event.button === Qt.RightButton) {
                        if (root.page)
                            root.page.navigate(model.path)
                    } else if (root.page) {
                        root.page.navigate(model.path)
                    }
                }
            }

            DropArea {
                id: dropTarget
                anchors.fill: parent
                onEntered: (drag) => { drag.accepted = true }
                onDropped: (drop) => root.handleDrop(drop, model.path)
            }
        }
    }

    // ========================================================================
    //  Device entry
    // ========================================================================
    Component {
        id: driveDelegate
        Item {
            id: driveItem
            width: col.width
            height: 44

            readonly property bool active: root.isActive(model.path)
            readonly property real used: model.bytesTotal > 0
                                          ? Math.max(0, Math.min(1, 1 - model.bytesFree / model.bytesTotal))
                                          : 0

            Rectangle {
                id: dbg
                anchors.fill: parent
                radius: 8
                color: driveItem.active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                       : dmouse.containsMouse ? Theme.hover : "transparent"
                border.width: ddrop.containsDrag ? 2 : 0
                border.color: Theme.accent
                Behavior on color { ColorAnimation { duration: 90 } }
            }

            Column {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                width: driveItem.width - 24

                Row {
                    spacing: 9

                    Icon {
                        name: model.icon
                        size: 22
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: model.name
                        color: Theme.text
                        font.pointSize: 11
                        font.bold: driveItem.active
                        elide: Text.ElideRight
                        width: driveItem.width - 52
                        verticalAlignment: Text.AlignVCenter
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 31
                    spacing: 8
                    width: driveItem.width - 44

                    Rectangle {
                        id: track
                        width: parent.width - 72
                        height: 3
                        radius: 1.5
                        color: Theme.surfaceAlt
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            width: Math.max(track.radius * 2, track.width * driveItem.used)
                            height: parent.height
                            radius: 1.5
                            color: driveItem.used > 0.9 ? "#e8493d" : Theme.accent
                        }
                    }

                    Text {
                        text: App.formatSize(model.bytesFree) + " free"
                        color: Theme.secondaryText
                        font.pointSize: 9
                        elide: Text.ElideRight
                        width: 64
                    }
                }
            }

            MouseArea {
                id: dmouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (event) => {
                    if (event.button === Qt.RightButton) {
                        if (root.page)
                            root.page.navigate(model.path)
                    } else if (root.page) {
                        root.page.navigate(model.path)
                    }
                }
            }

            DropArea {
                id: ddrop
                anchors.fill: parent
                onEntered: (drag) => { drag.accepted = true }
                onDropped: (drop) => root.handleDrop(drop, model.path)
            }
        }
    }
}
