import QtQuick
import QtQuick.Controls
import Penguin.Core

/*
 * Compact, consistently-styled toolbar icon button with hover/checked states
 * and a tinted bundled icon.
 */
ToolButton {
    id: root

    property string iconName: ""
    property color iconColor: Theme.secondaryText
    property color iconColorChecked: Theme.text
    property int iconSize: 16

    width: 30
    height: 30
    implicitWidth: 30
    implicitHeight: 30

    scale: root.pressed && root.enabled ? 0.88 : 1
    Behavior on scale {
        NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
    }

    background: Rectangle {
        radius: 7
        color: root.hovered ? Theme.hover
             : root.checked ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
             : "transparent"
        Behavior on color { ColorAnimation { duration: 90 } }
    }

    contentItem: Icon {
        name: root.iconName
        size: root.iconSize
        color: !root.enabled ? Qt.rgba(root.iconColor.r, root.iconColor.g, root.iconColor.b, 0.4)
             : root.checked ? root.iconColorChecked : root.iconColor
        bundled: true
        anchors.centerIn: parent
    }
}
