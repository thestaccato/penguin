import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Penguin.Core

Rectangle {
    id: root

    property var model: null
    property string selectionInfo: ""
    property bool canGoBack: false
    property bool canGoForward: false

    signal backRequested()
    signal forwardRequested()

    height: 30
    color: Theme.background

    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: 1
        color: Theme.border
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 14

        Text {
            text: {
                const n = root.model ? root.model.count : 0
                return n + (n === 1 ? " item" : " items")
            }
            color: Theme.secondaryText
            font.pointSize: 10
        }

        Text {
            text: root.selectionInfo
            color: Theme.secondaryText
            font.pointSize: 10
            visible: root.selectionInfo !== ""
            Layout.maximumWidth: 340
            elide: Text.ElideMiddle
        }

        Item { Layout.fillWidth: true }

        BusyIndicator {
            visible: root.model ? root.model.loading : false
            width: 14
            height: 14
            running: visible
        }

        Text {
            text: root.model ? root.model.path : ""
            color: Theme.secondaryText
            font.pointSize: 10
            elide: Text.ElideMiddle
            Layout.maximumWidth: 300
        }
    }

    // Navigation arrows, centered on the status bar.
    Row {
        anchors.centerIn: parent
        spacing: 2

        ToolButton {
            width: 24
            height: 24
            enabled: root.canGoBack
            onClicked: root.backRequested()
            ToolTip.text: "Back"
            ToolTip.visible: hovered

            background: Rectangle {
                radius: 6
                color: parent.hovered ? Theme.hover : "transparent"
            }
            contentItem: Icon {
                name: "back"
                size: 14
                color: Theme.secondaryText
                bundled: true
                anchors.centerIn: parent
                opacity: parent.enabled ? 1 : 0.35
            }
        }

        ToolButton {
            width: 24
            height: 24
            enabled: root.canGoForward
            onClicked: root.forwardRequested()
            ToolTip.text: "Forward"
            ToolTip.visible: hovered

            background: Rectangle {
                radius: 6
                color: parent.hovered ? Theme.hover : "transparent"
            }
            contentItem: Icon {
                name: "forward"
                size: 14
                color: Theme.secondaryText
                bundled: true
                anchors.centerIn: parent
                opacity: parent.enabled ? 1 : 0.35
            }
        }
    }
}
