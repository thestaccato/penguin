import QtQuick
import Penguin.Core

/*
 * Single entry point for every icon in the UI. Never hardcode SVG paths in
 * components - use this instead:
 *
 *     Icon { name: "folder"; size: 24; color: Theme.iconColor }
 *
 * - name resolves against the installed freedesktop icon theme
 *   (IconTheme.themeName, e.g. "Papirus"), then the bundled packs
 * - color tints bundled monochrome SVGs; system-theme icons keep their own
 *   colors, and "transparent" keeps the original colors everywhere
 * - rendering happens in the C++ IconImageProvider (QSvgRenderer + tint),
 *   cached in QPixmapCache and rendered at Screen.devicePixelRatio for HiDPI.
 */
Item {
    id: root

    property string name: ""
    property int size: 24
    property color color: "transparent"
    property color tint: color === "transparent" ? "transparent" : color
    property bool bundled: false

    readonly property real _dpr: Screen.devicePixelRatio

    implicitWidth: size
    implicitHeight: size

    Image {
        id: image
        anchors.fill: parent
        source: root.name === "" ? "" : IconTheme.url(root.name, root.size, root.tint, root._dpr, root.bundled)
        sourceSize: Qt.size(root.size * root._dpr, root.size * root._dpr)
        fillMode: Image.PreserveAspectFit
        smooth: true
        antialiasing: true
    }
}
