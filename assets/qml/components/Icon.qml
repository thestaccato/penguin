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
 * - the requested size is rounded up to whole pixels, so the SVG is always
 *   rasterized on an integer pixel grid (fractional sizes render slightly
 *   blurred on GPU)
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
    readonly property int snapSize: Math.max(1, Math.round(root.size))

    implicitWidth: root.snapSize
    implicitHeight: root.snapSize

    Image {
        id: image
        anchors.fill: parent
        source: root.name === "" ? "" : IconTheme.url(root.name, root.snapSize, root.tint, root._dpr, root.bundled)
        sourceSize: Qt.size(root.snapSize * root._dpr, root.snapSize * root._dpr)
        fillMode: Image.PreserveAspectFit
        smooth: true
        antialiasing: true
    }
}
