import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Penguin.Core

/*
 * Dolphin-style file view. Two modes:
 *   - grid: icon grid, blue selection, zoomable cell size
 *   - list: details view with column headers (Name / Size / Modified)
 * Switching modes (or navigating) crossfades the view.
 */
Item {
    id: root

    required property var model
    property string mode: "grid" // "grid" | "list"
    property real cellWidth: 100

    readonly property real cellHeight: root.cellWidth + 18
    readonly property real detailIconSize: 18
    readonly property real sizeColWidth: 96
    readonly property real dateColWidth: 150

    signal fileActivated(path: string)
    signal folderActivated(path: string)
    signal currentChanged(row: int)

    // ---- Crossfading view container --------------------------------------
    Loader {
        id: viewLoader
        anchors.fill: parent
        opacity: 1
        Behavior on opacity {
            NumberAnimation { duration: 140; easing.type: Easing.InOutQuad }
        }
        onSourceComponentChanged: viewLoader.opacity = 1
        Component.onCompleted: viewLoader.sourceComponent =
            root.mode === "grid" ? gridComp : detailsComp
    }

    Timer {
        id: swapTimer
        interval: 140
        onTriggered: viewLoader.sourceComponent =
            root.mode === "grid" ? gridComp : detailsComp
    }

    Timer {
        id: focusTimer
        interval: 160
        onTriggered: root.focusView()
    }

    Connections {
        target: root
        function onModeChanged() {
            viewLoader.opacity = 0
            swapTimer.restart()
            focusTimer.restart()
        }
    }

    Connections {
        target: root.model
        function onPathChanged() {
            viewLoader.opacity = 0.15
            fadeInTimer.restart()
        }
        function onLoadingChanged() {
            if (!root.model.loading)
                viewLoader.opacity = 1
        }
    }

    Timer {
        id: fadeInTimer
        interval: 140
        onTriggered: viewLoader.opacity = 1
    }

    // ---- Busy overlay ------------------------------------------------------
    Rectangle {
        anchors.fill: parent
        visible: root.model && root.model.loading && root.model.count === 0
        color: Theme.background

        Column {
            anchors.centerIn: parent
            spacing: 10
            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                running: parent.visible
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Loading…"
                color: Theme.secondaryText
                font.pointSize: 10
            }
        }
    }

    // ========================================================================
    //  Grid mode
    // ========================================================================
    Component {
        id: gridComp
        Item {
            id: gridRoot

            GridView {
                id: gridView
                objectName: "fileGridView"
                property real pad: 12
                // The scrollbar is a sibling (not attached), so it must be
                // given its own column of space: otherwise it overlays the
                // last column and clips icons/labels on the right while the
                // scrollbar is visible (i.e. during scrolling).
                readonly property real scrollRoom: gridVScroll.size < 1.0 ? gridVScroll.width : 0
                readonly property real avail: parent.width - 2 * pad - scrollRoom
                property real leftover: Math.max(0, avail % root.cellWidth)
                x: pad + leftover / 2
                y: pad
                width: avail - leftover
                height: parent.height - pad
                model: root.model
                delegate: gridDelegate
                clip: true
                focus: true
                cellWidth: root.cellWidth
                cellHeight: root.cellHeight
                currentIndex: -1
                keyNavigationWraps: false

                Keys.onReturnPressed: root.activate(currentIndex)
                Keys.onEnterPressed: root.activate(currentIndex)
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Backspace)
                        root.model.goUp()
                    else if (event.key === Qt.Key_Up && (event.modifiers & Qt.ControlModifier))
                        root.model.goUp()
                    else if (event.key === Qt.Key_Down && (event.modifiers & Qt.ControlModifier))
                        root.model.goUp()
                }

                onCurrentIndexChanged: root.currentChanged(currentIndex)
            }

            ScrollBar {
                id: gridVScroll
                orientation: Qt.Vertical
                policy: ScrollBar.AsNeeded
                anchors.top: gridView.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.rightMargin: gridView.pad
                size: gridView.visibleArea.heightRatio
                position: gridView.visibleArea.yPosition
            }
        }
    }

    Component {
        id: gridDelegate
        Item {
            id: gridItem
            required property var model
            required property int index

            readonly property bool selected: GridView.view && GridView.view.currentIndex === index

            width: GridView.view ? GridView.view.cellWidth : root.cellWidth
            height: GridView.view ? GridView.view.cellHeight : root.cellHeight

            Rectangle {
                id: gridBg
                anchors.fill: parent
                anchors.margins: 3
                radius: 10
                color: gridItem.selected
                     ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                     : mouseArea.containsMouse
                       ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.06)
                       : "transparent"
                Behavior on color { ColorAnimation { duration: 100 } }
            }

            Column {
                anchors.centerIn: parent
                spacing: 5
                width: parent.width - 14

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(28, Math.min(120, root.cellWidth * 0.72))
                    height: Math.max(28, Math.min(120, root.cellWidth * 0.72))

                    Icon {
                        anchors.centerIn: parent
                        name: gridItem.model.iconName
                        size: parent.width
                        color: gridItem.model.isDir ? Theme.accent : Theme.iconColor
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    text: gridItem.model.name
                    color: Theme.text
                    elide: Text.ElideMiddle
                    horizontalAlignment: Text.AlignHCenter
                    font.pointSize: 10
                    maximumLineCount: 1
                }
            }

            MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: if (GridView.view) GridView.view.currentIndex = gridItem.index
                onDoubleClicked: root.activate(gridItem.index)
            }
        }
    }

    // ========================================================================
    //  Details (list) mode
    // ========================================================================
    Component {
        id: detailsComp
        Column {
            id: detailsRoot
            anchors.fill: parent
            spacing: 0

            Rectangle {
                id: headerRow
                width: detailsRoot.width
                height: 30
                color: Theme.surfaceAlt

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 40
                    anchors.rightMargin: 10
                    spacing: 0

                    Text {
                        text: "Name"
                        color: Theme.secondaryText
                        font.pointSize: 10
                        font.bold: true
                        Layout.fillWidth: true
                    }
                    Text {
                        text: "Size"
                        color: Theme.secondaryText
                        font.pointSize: 10
                        font.bold: true
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: root.sizeColWidth
                    }
                    Text {
                        text: "Modified"
                        color: Theme.secondaryText
                        font.pointSize: 10
                        font.bold: true
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: root.dateColWidth
                    }
                }
            }

            ListView {
                id: listView
                objectName: "fileListView"
                width: detailsRoot.width
                height: detailsRoot.height - headerRow.height
                model: root.model
                delegate: listDelegate
                clip: true
                focus: true
                currentIndex: -1
                keyNavigationWraps: false
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}

                Keys.onReturnPressed: root.activate(currentIndex)
                Keys.onEnterPressed: root.activate(currentIndex)
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Backspace)
                        root.model.goUp()
                    else if (event.key === Qt.Key_Down && (event.modifiers & Qt.ControlModifier))
                        root.model.goUp()
                }

                onCurrentIndexChanged: root.currentChanged(currentIndex)
            }
        }
    }

    Component {
        id: listDelegate
        Item {
            id: listItem
            required property var model
            required property int index

            readonly property bool selected: ListView.view && ListView.view.currentIndex === index

            width: ListView.view ? ListView.view.width : 0
            height: 32

            Rectangle {
                id: listBg
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                radius: 6
                color: listItem.selected
                     ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                     : mouseArea.containsMouse
                       ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.06)
                       : "transparent"
                Behavior on color { ColorAnimation { duration: 90 } }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 10
                spacing: 0

                Icon {
                    name: listItem.model.iconName
                    size: 18
                    color: listItem.model.isDir ? Theme.accent : Theme.iconColor
                    Layout.rightMargin: 10
                }

                Text {
                    text: listItem.model.name
                    color: Theme.text
                    elide: Text.ElideRight
                    font.pointSize: 11
                    Layout.fillWidth: true
                }

                Text {
                    text: listItem.model.isDir ? "—" : App.formatSize(listItem.model.size)
                    color: Theme.secondaryText
                    font.pointSize: 10
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: root.sizeColWidth
                }

                Text {
                    text: Qt.formatDateTime(listItem.model.modified, Qt.DefaultLocaleShortDate)
                    color: Theme.secondaryText
                    font.pointSize: 10
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: root.dateColWidth
                }
            }

            MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: if (ListView.view) ListView.view.currentIndex = listItem.index
                onDoubleClicked: root.activate(listItem.index)
            }
        }
    }

    // ========================================================================
    //  API
    // ========================================================================
    function setZoom(size) {
        root.cellWidth = Math.max(56, Math.min(144, size))
    }

    function activate(row) {
        if (row < 0)
            return
        if (root.model.isDirectoryAt(row))
            root.folderActivated(root.model.filePathAt(row))
        else
            root.fileActivated(root.model.filePathAt(row))
    }

    function focusView() {
        if (viewLoader.item)
            viewLoader.item.forceActiveFocus()
    }
}
