import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Penguin.Core

/*
 * Properties sheet for a single file or folder: name, kind, location, size,
 * modification date and permission bits.
 */
Dialog {
    id: root
    modal: true
    title: root.entryName === "" ? "Properties" : root.entryName + " — Properties"
    width: 400
    padding: 20
    standardButtons: Dialog.Close

    enter: Transition {
        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            duration: 160
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            property: "scale"
            from: 0.96
            to: 1
            duration: 160
            easing.type: Easing.OutCubic
        }
    }

    exit: Transition {
        NumberAnimation {
            property: "opacity"
            from: 1
            to: 0
            duration: 120
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            property: "scale"
            from: 1
            to: 0.97
            duration: 120
            easing.type: Easing.InCubic
        }
    }

    property var model: null
    property int row: -1
    property string entryName: root.model && root.row >= 0 ? root.model.fileNameAt(root.row) : ""
    property bool entryIsDir: root.model ? root.model.isDirectoryAt(root.row) : false
    property string entryPath: root.model ? root.model.filePathAt(root.row) : ""

    ListModel { id: rowsModel }

    function openFor(m, r) {
        root.model = m
        root.row = r
        root.entryName = m ? m.fileNameAt(r) : ""
        root.refresh()
        root.open()
    }

    function refresh() {
        rowsModel.clear()
        rowsModel.append({ "label": "Location", "value": root.entryPath, "path": true })
        if (root.entryIsDir) {
            rowsModel.append({ "label": "Size", "value": "—", "path": false })
        } else if (root.model && root.row >= 0) {
            rowsModel.append({ "label": "Size", "value": App.formatSize(root.model.sizeAt(root.row)), "path": false })
        }
        if (root.model && root.row >= 0) {
            rowsModel.append({ "label": "Modified",
                               "value": String(root.roleValue(FileSystemModel.ModifiedRole)), "path": false })
            rowsModel.append({ "label": "Permissions",
                               "value": String(root.roleValue(FileSystemModel.PermissionsRole)), "path": false })
        }
    }

    function roleValue(roleName) {
        if (!root.model || root.row < 0)
            return ""
        const idx = root.model.index(root.row, 0)
        return root.model.data(idx, roleName)
    }

    ColumnLayout {
        spacing: 14

        Row {
            spacing: 12

            Rectangle {
                width: 46
                height: 46
                radius: 12
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)

                Icon {
                    anchors.centerIn: parent
                    name: root.entryIsDir ? "folder" : "file"
                    size: 26
                    color: root.entryIsDir ? Theme.accent : Theme.iconColor
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Text {
                    text: root.entryName
                    color: Theme.text
                    font.pointSize: 14
                    font.bold: true
                    elide: Text.ElideMiddle
                    width: 290
                }
                Text {
                    text: root.entryIsDir ? "Folder" : "File"
                    color: Theme.secondaryText
                    font.pointSize: 10
                }
            }
        }

        Item { width: 1; height: 1 }

        Repeater {
            model: rowsModel

            delegate: Row {
                width: parent.width
                spacing: 10
                property bool isPath: model.path

                Text {
                    text: model.label
                    width: 86
                    color: Theme.secondaryText
                    font.pointSize: 10
                }
                Text {
                    text: model.value
                    color: Theme.text
                    font.pointSize: 10
                    elide: isPath ? Text.ElideMiddle : Text.ElideRight
                    width: parent.width - 96
                    wrapMode: isPath ? Text.WrapAnywhere : Text.NoWrap
                    font.family: isPath ? "monospace" : ""
                }
            }
        }
    }
}
