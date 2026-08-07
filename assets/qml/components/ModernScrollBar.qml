import QtQuick
import QtQuick.Controls
import Penguin.Core

/*
 * Slim, theme-aware overlay scrollbar thumb. Like Finder / macOS, the pill
 * floats over the content and stays invisible when there is nothing to scroll.
 * It fades in while scrolling or hovering its strip, holds briefly after
 * scrolling stops, then fades back out. The QtQuick.Controls ScrollBar
 * template positions the contentItem and drives its length, so only the
 * pill's look and fade logic need defining here.
 */
ScrollBar {
    id: root

    implicitWidth: 9
    implicitHeight: 9

    contentItem: Rectangle {
        implicitWidth: 9
        implicitHeight: 9
        radius: Math.max(1, Math.min(width, height) / 2 - 1)
        color: root.pressed
            ? Theme.iconColor
            : Qt.rgba(Theme.secondaryText.r, Theme.secondaryText.g, Theme.secondaryText.b, 0.5)
        opacity: 0

        states: State {
            name: "visible"
            when: root.policy === ScrollBar.AlwaysOn
                  || (root.size < 1.0 && (root.active || root.hovered || root.pressed))
            PropertyChanges { opacity: 0.9 }
        }

        transitions: [
            Transition {
                to: "visible"
                NumberAnimation { property: "opacity"; duration: 160; easing.type: Easing.OutCubic }
            },
            Transition {
                from: "visible"
                SequentialAnimation {
                    PauseAnimation { duration: 500 }
                    NumberAnimation { property: "opacity"; duration: 200; easing.type: Easing.InCubic }
                }
            }
        ]

        Behavior on color { ColorAnimation { duration: 120 } }
    }
}
