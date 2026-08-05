import QtQuick
import QtQuick.Controls
import Penguin.Core

/*
 * Curvy pill search field for filtering the current directory.
 *
 * Two-way bound to the caller's filter string:
 *   - set `text` to push a value in (e.g. when the tab changes)
 *   - `onTextEdited` fires while the user types
 *   - `onClearRequested` fires when the pill's clear button is clicked
 */
Item {
    id: root

    property string text: ""
    property string placeholderText: "Search this folder"

    signal textEdited(value: string)
    signal clearRequested()

    implicitWidth: 340
    implicitHeight: 34

    function clear() {
        root.text = ""
        root.clearRequested()
    }

    function focusSearch() {
        field.forceActiveFocus()
        field.selectAll()
    }

    Rectangle {
        id: pill
        anchors.fill: parent
        radius: height / 2
        color: field.activeFocus ? Qt.lighter(Theme.surfaceAlt, 1.08)
              : field.hovered ? Qt.lighter(Theme.surfaceAlt, 1.04)
                              : Theme.surfaceAlt
        border.width: field.activeFocus ? 1.5 : 1
        border.color: field.activeFocus ? Theme.accent
                    : field.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5)
                    : Theme.border
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }
    }

    Icon {
        id: searchIcon
        name: "search"
        size: 16
        color: Theme.secondaryText
        bundled: true
        anchors.left: parent.left
        anchors.leftMargin: 13
        anchors.verticalCenter: parent.verticalCenter
    }

    TextField {
        id: field
        anchors.left: searchIcon.right
        anchors.leftMargin: 8
        anchors.right: clearBtn.left
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
        placeholderText: root.placeholderText
        placeholderTextColor: Theme.secondaryText
        color: Theme.text
        font.pointSize: 11
        selectByMouse: true
        background: null
        padding: 0
        verticalAlignment: Text.AlignVCenter

        onTextEdited: {
            root.text = field.text
            root.textEdited(field.text)
        }

        Keys.onEscapePressed: {
            if (field.text.length > 0)
                root.clear()
            else
                field.focus = false
        }
    }

    Rectangle {
        id: clearBtn
        width: 18
        height: 18
        radius: 9
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        visible: root.text.length > 0
        color: clearMouse.containsMouse ? Theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: 90 } }

        Icon {
            name: "close"
            size: 10
            color: Theme.secondaryText
            bundled: true
            anchors.centerIn: parent
        }

        MouseArea {
            id: clearMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.clear()
        }
    }
}
