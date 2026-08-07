import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Penguin.Core

/*
 * A modern menu item: leading icon, label, shortcut hint on the right and a
 * pill-style checkmark for checkable entries. Destructive items can opt into
 * a danger tint (icon + label + hover). Hovered / keyboard-highlighted items
 * get a soft accent pill.
 */
MenuItem {
    id: root

    property string iconName: ""
    property string shortcutHint: ""
    property bool danger: false

    readonly property color dangerColor: Theme.dark ? "#ff6b60" : "#d3382f"

    implicitWidth: Math.max(200, contentItem.implicitWidth + 16)
    implicitHeight: 30

    contentItem: Item {
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight

        RowLayout {
            id: row
            anchors.fill: parent
            anchors.leftMargin: 9
            anchors.rightMargin: 9
            spacing: 10

            Icon {
                name: root.iconName
                size: 16
                color: root.enabled
                    ? (root.danger ? root.dangerColor : Theme.iconColor)
                    : Theme.secondaryText
                bundled: true
                visible: root.iconName !== ""
                opacity: root.enabled ? 1 : 0.5
                Layout.preferredWidth: root.iconName !== "" ? 16 : 0
                Layout.preferredHeight: 16
            }

            Text {
                text: root.text
                color: root.enabled
                    ? (root.danger ? root.dangerColor : Theme.text)
                    : Theme.secondaryText
                font.pointSize: 11
                opacity: root.enabled ? 1 : 0.55
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Text {
                text: root.shortcutHint
                color: Theme.secondaryText
                font.pointSize: 10
                visible: root.shortcutHint !== ""
                opacity: root.enabled ? 1 : 0.4
            }

            Rectangle {
                width: 16
                height: 16
                radius: 5
                visible: root.checkable
                color: root.checked
                    ? (root.danger ? root.dangerColor : Theme.accent)
                    : Theme.surfaceAlt

                Icon {
                    name: "check"
                    size: 12
                    color: "white"
                    bundled: true
                    visible: root.checked
                    anchors.centerIn: parent
                }
            }

            Text {
                text: "\u203A"
                color: Theme.secondaryText
                font.pointSize: 13
                visible: root.arrow
            }
        }
    }

    background: Rectangle {
        radius: 7
        color: !root.enabled ? "transparent"
            : root.highlighted
              ? (root.danger
                 ? Qt.rgba(0.83, 0.24, 0.2, 0.14)
                 : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14))
              : (root.hovered ? Theme.hover : "transparent")
        Behavior on color { ColorAnimation { duration: 90 } }
    }
}
