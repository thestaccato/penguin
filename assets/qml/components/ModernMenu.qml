import QtQuick
import QtQuick.Controls
import Penguin.Core

/*
 * Modern popup menu: floating surface with rounded corners, a hairline border
 * and generous padding, matching the app's flat design language. Use
 * ModernMenuItem / ModernMenuSeparator inside it.
 *
 * The popup's width is sized from the widest item, because the default menu
 * chrome derives its width from the background's implicitWidth and a custom
 * background has none.
 */
Menu {
    id: root

    padding: 5

    transformOrigin: Popup.TopLeft

    implicitWidth: Math.max(220, root.widestItem() + root.padding * 2)

    enter: Transition {
        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            duration: 150
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            property: "scale"
            from: 0.96
            to: 1
            duration: 150
            easing.type: Easing.OutCubic
        }
    }

    exit: Transition {
        NumberAnimation {
            property: "opacity"
            from: 1
            to: 0
            duration: 110
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            property: "scale"
            from: 1
            to: 0.97
            duration: 110
            easing.type: Easing.InCubic
        }
    }

    function widestItem() {
        let w = 0
        for (let i = 0; i < root.count; ++i) {
            const item = root.itemAt(i)
            if (item && item.implicitWidth > w)
                w = item.implicitWidth
        }
        return w
    }

    background: Rectangle {
        radius: 11
        color: Theme.surface
        border.width: 1
        border.color: Theme.border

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
    }
}
