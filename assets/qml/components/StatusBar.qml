import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Penguin.Core

/*
 * Bottom status card: item count, live selection info, loading spinner and
 * the current directory. Styled as a floating card to match the toolbar and
 * sidebar.
 */
Rectangle {
    id: root

    property var model: null
    property string selectionInfo: ""

    height: 34
    color: Theme.surface
    radius: 12
    border.width: 1
    border.color: Theme.border
    clip: true

    // ---- Rounded-corner top highlight (like the sidebar/toolbar) -----------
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
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 10

        // ---- Item count pill -----------------------------------------------
        Rectangle {
            height: 22
            radius: 11
            color: Theme.surfaceAlt
            visible: root.model !== null
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: countLabel.implicitWidth + 20

            Text {
                id: countLabel
                text: {
                    const n = root.model ? root.model.count : 0
                    return n + (n === 1 ? " item" : " items")
                }
                color: Theme.secondaryText
                font.pointSize: 9
                font.bold: true
                anchors.centerIn: parent
            }
        }

        // ---- Selection info (accent) ---------------------------------------
        Text {
            text: root.selectionInfo
            color: Theme.accent
            font.pointSize: 9
            font.bold: true
            visible: root.selectionInfo !== ""
            Layout.maximumWidth: 340
            elide: Text.ElideMiddle
            Layout.alignment: Qt.AlignVCenter
        }

        Item { Layout.fillWidth: true }

        // ---- Loading spinner ------------------------------------------------
        BusyIndicator {
            visible: root.model ? root.model.loading : false
            width: 14
            height: 14
            running: visible
            Layout.alignment: Qt.AlignVCenter
        }

        // ---- Current directory ----------------------------------------------
        Icon {
            name: "folder"
            size: 13
            color: Theme.secondaryText
            bundled: true
            visible: root.model !== null
            Layout.alignment: Qt.AlignVCenter
        }

        Text {
            text: root.model ? root.model.path : ""
            color: Theme.secondaryText
            font.pointSize: 9
            elide: Text.ElideMiddle
            visible: root.model !== null
            Layout.alignment: Qt.AlignVCenter
            Layout.maximumWidth: 340
            Layout.minimumWidth: 0
        }
    }
}
