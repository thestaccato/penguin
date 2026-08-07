import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Penguin.Core

/*
 * Dolphin-style file view. Two modes:
 *   - grid: icon grid, zoomable cell size
 *   - list: details view with column headers (Name / Size / Modified)
 *
 * Also owns the file-level behavior of a real file manager:
 *   - multi-select (Ctrl-click, Shift-click range)
 *   - drag & drop (move within a device, copy across; cut flag forces move)
 *   - inline rename (F2)
 *   - right-click context menu (open, cut/copy/paste, rename, trash,
 *     delete, properties)
 */
Item {
    id: root

    required property var model
    property string mode: "grid" // "grid" | "list"
    property real cellWidth: 100
    property real zoomDuration: 240

    // ---- Fluid grid geometry (computed once per zoom so every cell can
    //      glide toward its target in lockstep; the cellSize/zoomDuration
    //      Behaviors turn a snapped cellWidth change into one continuous morph)
    property real gridPad: 12
    readonly property real gridAvail: Math.max(0, root.width - 2 * root.gridPad)
    readonly property int gridColumns: Math.max(1, Math.floor(root.gridAvail / root.cellWidth))
    readonly property real gridLeftover: Math.max(0, root.gridAvail - root.gridColumns * root.cellWidth)
    readonly property real gridRows: Math.max(1, Math.ceil((root.model ? root.model.count : 0) / root.gridColumns))
    readonly property real gridContentHeight: root.gridRows * root.cellHeight + 2 * root.gridPad

    readonly property real cellHeight: root.cellWidth + 18
    readonly property real detailIconSize: 18
    readonly property real sizeColWidth: 96
    readonly property real dateColWidth: 150

    // ---- Selection ---------------------------------------------------------
    property var selectedIndices: []
    property int anchorIndex: -1
    property int selectionCount: 0

    // ---- Rename ------------------------------------------------------------
    property int renameRow: -1
    property bool renaming: false

    // ---- Drag & drop -------------------------------------------------------
    property string dropTargetPath: ""

    signal fileActivated(path: string)
    signal folderActivated(path: string)
    signal currentChanged(row: int)
    signal propertiesRequested(row: int)
    signal backgroundMenuRequested(x: real, y: real)
    signal messageRequested(text: string)

    // ========================================================================
    //  Selection
    // ========================================================================
    function isSelected(i) {
        return root.selectedIndices.indexOf(i) >= 0
    }

    function hasSelection() {
        return root.selectedIndices.length > 0
    }

    function selectionPaths() {
        return root.selectedIndices
            .map(i => root.model.filePathAt(i))
            .filter(p => p !== "")
    }

    function viewItem() {
        const item = viewLoader.item
        return item ? item.view : null
    }

    function syncCurrent(i) {
        const view = root.viewItem()
        if (view)
            view.currentIndex = i
        root.currentChanged(i)
    }

    function selectOnly(i) {
        root.selectedIndices = [i]
        root.anchorIndex = i
        root.syncCurrent(i)
    }

    function clearSelection() {
        root.selectedIndices = []
        root.anchorIndex = -1
        root.syncCurrent(-1)
    }

    function handleClick(index, mouse) {
        const ctrl = (mouse.modifiers & Qt.ControlModifier) !== 0
        const shift = (mouse.modifiers & Qt.ShiftModifier) !== 0
        let sel
        if (ctrl) {
            sel = root.selectedIndices.slice()
            const pos = sel.indexOf(index)
            if (pos >= 0)
                sel.splice(pos, 1)
            else
                sel.push(index)
            root.anchorIndex = index
        } else if (shift && root.anchorIndex >= 0) {
            sel = []
            const a = Math.min(root.anchorIndex, index)
            const b = Math.max(root.anchorIndex, index)
            for (let i = a; i <= b; ++i)
                sel.push(i)
        } else {
            sel = [index]
            root.anchorIndex = index
        }
        root.selectedIndices = sel
        root.syncCurrent(index)
    }

    onSelectedIndicesChanged: {
        root.selectionCount = root.selectedIndices.length
    }

    onRenameRowChanged: {
        root.renaming = root.renameRow >= 0
        if (root.renameRow >= 0) {
            const view = root.viewItem()
            if (view) {
                view.currentIndex = root.renameRow
                view.positionViewAtIndex(root.renameRow, GridView.Contain)
            }
        }
    }

    // ========================================================================
    //  Drag & drop helpers
    // ========================================================================
    function isCutForDrag(index) {
        if (!FileOps.clipboardCut)
            return false
        const idxs = root.isSelected(index) ? root.selectedIndices : [index]
        return idxs.every(i => FileOps.clipboardContains(root.model.filePathAt(i)))
    }

    function fileUrl(path) {
        return "file://" + encodeURIComponent(path).replace(/%2F/g, "/")
    }

    function uriListFor(index) {
        const idxs = root.isSelected(index) ? root.selectedIndices : [index]
        return idxs.map(i => root.fileUrl(root.model.filePathAt(i))).join("\r\n")
    }

    function handleDrop(drop) {
        const target = root.dropTargetPath !== "" ? root.dropTargetPath : root.model.path
        root.dropTargetPath = ""
        let paths = []
        let cut = false
        const src = drop.source
        if (src && src.dragPaths && src.dragPaths.length) {
            paths = src.dragPaths
            cut = src.dragCut === true
        } else {
            for (const url of drop.urls) {
                const p = url.toLocalFile()
                if (p)
                    paths.push(p)
            }
            cut = drop.getDataAsString("application/x-penguin-cut") === "1"
        }
        if (paths.length === 0)
            return
        if (cut)
            FileOps.move(paths, target)
        else
            FileOps.copyOrMove(paths, target)
    }

    // ========================================================================
    //  File operations
    // ========================================================================
    function copySelection() {
        const p = root.selectionPaths()
        if (p.length)
            FileOps.copyToClipboard(p, false)
    }

    function cutSelection() {
        const p = root.selectionPaths()
        if (p.length)
            FileOps.copyToClipboard(p, true)
    }

    function pasteClipboard() {
        if (root.model)
            FileOps.pasteClipboard(root.model.path)
    }

    function copyPaths() {
        const p = root.selectionPaths()
        if (p.length)
            FileOps.copyTextToClipboard(p.join("\n"))
    }

    function trashSelection() {
        const p = root.selectionPaths()
        if (p.length)
            FileOps.trash(p)
    }

    function deletePermanent() {
        const p = root.selectionPaths()
        if (p.length)
            FileOps.deletePermanently(p)
    }

    function beginRename(row) {
        root.renameRow = row
        Qt.callLater(() => root.focusView())
    }

    function renameSelected() {
        if (root.selectedIndices.length === 1)
            root.beginRename(root.selectedIndices[0])
    }

    function commitRename(row, newName) {
        const path = root.model.filePathAt(row)
        const oldName = root.model.fileNameAt(row)
        root.renameRow = -1
        if (newName.trim() !== "" && newName.trim() !== oldName) {
            if (FileOps.rename(path, newName.trim()))
                root.model.reload()
            else
                root.messageRequested("Could not rename \"" + oldName + "\"")
        }
    }

    function cancelRename() {
        root.renameRow = -1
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
        const view = root.viewItem()
        if (view)
            view.forceActiveFocus()
    }

    // ========================================================================
    //  Crossfading view container
    // ========================================================================
    Loader {
        id: viewLoader
        anchors.fill: parent
        opacity: 1
        Behavior on opacity {
            NumberAnimation { duration: 150; easing.type: Easing.InOutCubic }
        }
        onSourceComponentChanged: viewLoader.opacity = 1
        Component.onCompleted: viewLoader.sourceComponent =
            root.mode === "grid" ? gridComp : detailsComp
    }

    Timer {
        id: swapTimer
        interval: 150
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
            viewLoader.opacity = 0.2
            fadeInTimer.restart()
            root.dropTargetPath = ""
            root.renameRow = -1
            root.clearSelection()
        }
        function onLoadingChanged() {
            if (!root.model.loading)
                viewLoader.opacity = 1
        }
    }

    Timer {
        id: fadeInTimer
        interval: 150
        onTriggered: viewLoader.opacity = 1
    }

    // ---- Background right-click (empty area) -------------------------------
    MouseArea {
        anchors.fill: parent
        z: -2
        acceptedButtons: Qt.RightButton
        onClicked: (event) => root.backgroundMenuRequested(event.x, event.y)
    }

    // ---- Drop into the current directory -----------------------------------
    DropArea {
        anchors.fill: parent
        z: -1
        onEntered: (drag) => { drag.accepted = true }
        onDropped: (drop) => root.handleDrop(drop)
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
            property alias view: grid

            Flickable {
                id: grid
                objectName: "fileGridView"
                property int currentIndex: -1
                readonly property real cellWidth: root.cellWidth
                readonly property real cellHeight: root.cellHeight

                anchors.fill: parent
                contentWidth: width
                contentHeight: root.gridContentHeight
                Behavior on contentHeight {
                    NumberAnimation { duration: root.zoomDuration; easing.type: Easing.InOutCubic }
                }
                clip: true
                focus: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ModernScrollBar {}

                Repeater {
                    model: root.model
                    delegate: gridDelegate
                }

                function moveTo(i) {
                    if (i < 0 || i >= root.model.count || i === grid.currentIndex)
                        return
                    grid.currentIndex = i
                    root.syncCurrent(i)
                    grid.ensureVisible(i)
                }

                function moveRows(dRows) {
                    grid.moveTo(grid.currentIndex + dRows * root.gridColumns)
                }

                function moveCols(dCols) {
                    const row = Math.floor(grid.currentIndex / root.gridColumns)
                    const col = Math.min(root.gridColumns - 1,
                                         Math.max(0, grid.currentIndex % root.gridColumns + dCols))
                    grid.moveTo(row * root.gridColumns + col)
                }

                function pageRows(dPages) {
                    const visible = Math.max(1, Math.floor(grid.height / grid.cellHeight))
                    grid.moveTo(grid.currentIndex + dPages * visible * root.gridColumns)
                }

                function ensureVisible(i) {
                    const row = Math.floor(i / root.gridColumns)
                    const y = root.gridPad + row * grid.cellHeight
                    const top = grid.contentY
                    const bottom = top + grid.height
                    if (y < top)
                        grid.contentY = Math.max(0, y - root.gridPad)
                    else if (y + grid.cellHeight > bottom)
                        grid.contentY = Math.max(0, y + grid.cellHeight - grid.height + root.gridPad)
                }

                function positionViewAtIndex(i, mode) {
                    grid.currentIndex = i
                    grid.ensureVisible(i)
                }

                Keys.onReturnPressed: root.activate(grid.currentIndex)
                Keys.onEnterPressed: root.activate(grid.currentIndex)
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Backspace)
                        root.model.goUp()
                    else if (event.key === Qt.Key_Left)
                        grid.moveCols(-1)
                    else if (event.key === Qt.Key_Right)
                        grid.moveCols(1)
                    else if (event.key === Qt.Key_Up && (event.modifiers & Qt.ControlModifier))
                        root.model.goUp()
                    else if (event.key === Qt.Key_Up)
                        grid.moveRows(-1)
                    else if (event.key === Qt.Key_Down && (event.modifiers & Qt.ControlModifier))
                        root.model.goUp()
                    else if (event.key === Qt.Key_Down)
                        grid.moveRows(1)
                    else if (event.key === Qt.Key_PageDown)
                        grid.pageRows(1)
                    else if (event.key === Qt.Key_PageUp)
                        grid.pageRows(-1)
                    else if (event.key === Qt.Key_Home)
                        grid.moveTo(0)
                    else if (event.key === Qt.Key_End)
                        grid.moveTo(root.model.count - 1)
                }

                onCurrentIndexChanged: root.currentChanged(grid.currentIndex)
            }
        }
    }

    Component {
        id: gridDelegate
        Item {
            id: gridItem
            required property var model
            required property int index

            readonly property bool selected: root.isSelected(index)
            readonly property bool dragging: dragMouse.drag.active

            // Payload the drag carries to drop targets. The Qt Quick Drag object
            // does not deliver mimeData for internal drags, so the paths travel
            // on the source item instead.
            property var dragPaths: []
            property bool dragCut: false
            // Force the x/y bindings to re-evaluate when a drag ends, gliding
            // the cell back into its grid slot (dragFinished is never emitted
            // for internal drags, so the reset happens in onReleased).
            property real dragEndTick: 0

            readonly property int col: index % root.gridColumns
            readonly property int row: Math.floor(index / root.gridColumns)

            width: root.cellWidth
            height: root.cellHeight
            x: root.gridPad + root.gridLeftover / 2 + col * root.cellWidth + gridItem.dragEndTick
            y: root.gridPad + row * root.cellHeight + gridItem.dragEndTick

            Behavior on x {
                enabled: !gridItem.dragging
                NumberAnimation { duration: root.zoomDuration; easing.type: Easing.InOutCubic }
            }
            Behavior on y {
                enabled: !gridItem.dragging
                NumberAnimation { duration: root.zoomDuration; easing.type: Easing.InOutCubic }
            }
            Behavior on width {
                NumberAnimation { duration: root.zoomDuration; easing.type: Easing.InOutCubic }
            }
            Behavior on height {
                NumberAnimation { duration: root.zoomDuration; easing.type: Easing.InOutCubic }
            }

            // ---- Drag & drop source ---------------------------------------
            Drag.source: gridItem
            Drag.hotSpot.x: width / 2
            Drag.hotSpot.y: height / 2
            Drag.active: dragMouse.drag.active
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction

            z: dragMouse.drag.active ? 10 : 0

            Rectangle {
                id: gridBg
                anchors.fill: parent
                anchors.margins: 3
                radius: 10
                color: gridItem.selected
                     ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                     : dragMouse.containsMouse
                       ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.06)
                       : (root.dropTargetPath === gridItem.model.path
                          ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                          : "transparent")
                border.width: root.dropTargetPath === gridItem.model.path ? 1.5 : 0
                border.color: Theme.accent
                Behavior on color { ColorAnimation { duration: 100 } }
            }

            Column {
                anchors.centerIn: parent
                spacing: 5
                width: parent.width - 14

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(28, Math.min(200, gridItem.width * 0.72))
                    height: Math.max(28, Math.min(200, gridItem.width * 0.72))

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

            // ---- Inline rename --------------------------------------------
            TextField {
                id: renameField
                visible: root.renameRow === gridItem.index
                z: 5
                width: Math.min(200, gridItem.width - 8)
                height: 28
                anchors.centerIn: parent
                text: gridItem.model.name
                color: Theme.text
                font.pointSize: 10
                selectByMouse: true
                horizontalAlignment: Text.AlignHCenter
                background: Rectangle {
                    radius: 6
                    color: Theme.background
                    border.width: 1.5
                    border.color: Theme.accent
                }
                onVisibleChanged: {
                    if (visible) {
                        forceActiveFocus()
                        selectAll()
                    }
                }
                onAccepted: root.commitRename(gridItem.index, text)
                Keys.onEscapePressed: root.cancelRename()
            }

            MouseArea {
                id: dragMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                drag.target: gridItem
                drag.threshold: 12
                onPressed: (mouse) => {
                    const idxs = root.isSelected(gridItem.index)
                        ? root.selectedIndices : [gridItem.index]
                    gridItem.dragPaths = idxs
                        .map(i => root.model.filePathAt(i))
                        .filter(p => p !== "")
                    gridItem.dragCut = root.isCutForDrag(gridItem.index)
                    gridItem.Drag.mimeData = {
                        "text/uri-list": root.uriListFor(gridItem.index),
                        "application/x-penguin-cut": root.isCutForDrag(gridItem.index) ? "1" : "0"
                    }
                    root.focusView()
                }
                onReleased: {
                    gridItem.Drag.drop()
                    gridItem.dragEndTick = 1
                    gridItem.dragEndTick = 0
                }
                onCanceled: {
                    gridItem.Drag.cancel()
                    gridItem.dragEndTick = 1
                    gridItem.dragEndTick = 0
                }
                onClicked: (event) => {
                    if (event.button === Qt.RightButton) {
                        root.selectOnly(gridItem.index)
                        itemMenu.row = gridItem.index
                        itemMenu.popup()
                    } else {
                        root.handleClick(gridItem.index, event)
                    }
                }
                onDoubleClicked: root.activate(gridItem.index)
            }

            // ---- Drop onto a folder ---------------------------------------
            DropArea {
                anchors.fill: parent
                enabled: !dragMouse.drag.active && gridItem.model.isDir
                onEntered: (drag) => {
                    drag.accepted = true
                    if (drag.source)
                        root.dropTargetPath = gridItem.model.path
                }
                onExited: {
                    if (root.dropTargetPath === gridItem.model.path)
                        root.dropTargetPath = ""
                }
                onDropped: (drop) => root.handleDrop(drop)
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
            property alias view: listView
            anchors.fill: parent
            spacing: 0

            Rectangle {
                id: headerRow
                width: detailsRoot.width
                height: 34
                color: "transparent"

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: 4
                    anchors.bottomMargin: 4
                    anchors.leftMargin: 4
                    anchors.rightMargin: 4
                    radius: 8
                    color: Theme.surfaceAlt
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.topMargin: 4
                    anchors.bottomMargin: 4
                    anchors.leftMargin: 40
                    anchors.rightMargin: 10
                    spacing: 0

                    Text {
                        text: "NAME"
                        color: Theme.secondaryText
                        font.pointSize: 9
                        font.bold: true
                        font.letterSpacing: 0.8
                        verticalAlignment: Text.AlignVCenter
                        Layout.fillWidth: true
                    }
                    Text {
                        text: "SIZE"
                        color: Theme.secondaryText
                        font.pointSize: 9
                        font.bold: true
                        font.letterSpacing: 0.8
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                        Layout.preferredWidth: root.sizeColWidth
                    }
                    Text {
                        text: "MODIFIED"
                        color: Theme.secondaryText
                        font.pointSize: 9
                        font.bold: true
                        font.letterSpacing: 0.8
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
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
                ScrollBar.vertical: ModernScrollBar {}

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

            readonly property bool selected: root.isSelected(index)

            // Payload the drag carries to drop targets (see gridDelegate).
            property var dragPaths: []
            property bool dragCut: false

            width: ListView.view ? ListView.view.width : 0
            height: 32

            // ---- Drag & drop source ---------------------------------------
            Drag.source: listItem
            Drag.hotSpot.x: width / 2
            Drag.hotSpot.y: height / 2
            Drag.active: dragMouse.drag.active
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction

            z: dragMouse.drag.active ? 10 : 0

            Rectangle {
                id: listBg
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                radius: 6
                color: listItem.selected
                     ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                     : dragMouse.containsMouse
                       ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.06)
                       : (root.dropTargetPath === listItem.model.path
                          ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                          : "transparent")
                border.width: root.dropTargetPath === listItem.model.path ? 1.5 : 0
                border.color: Theme.accent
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

            // ---- Inline rename --------------------------------------------
            TextField {
                id: renameField
                visible: root.renameRow === listItem.index
                z: 5
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 8
                anchors.topMargin: 2
                anchors.bottomMargin: 2
                text: listItem.model.name
                color: Theme.text
                font.pointSize: 11
                selectByMouse: true
                background: Rectangle {
                    radius: 6
                    color: Theme.background
                    border.width: 1.5
                    border.color: Theme.accent
                }
                onVisibleChanged: {
                    if (visible) {
                        forceActiveFocus()
                        selectAll()
                    }
                }
                onAccepted: root.commitRename(listItem.index, text)
                Keys.onEscapePressed: root.cancelRename()
            }

            MouseArea {
                id: dragMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                drag.target: listItem
                drag.threshold: 12
                onPressed: (mouse) => {
                    const idxs = root.isSelected(listItem.index)
                        ? root.selectedIndices : [listItem.index]
                    listItem.dragPaths = idxs
                        .map(i => root.model.filePathAt(i))
                        .filter(p => p !== "")
                    listItem.dragCut = root.isCutForDrag(listItem.index)
                    listItem.Drag.mimeData = {
                        "text/uri-list": root.uriListFor(listItem.index),
                        "application/x-penguin-cut": root.isCutForDrag(listItem.index) ? "1" : "0"
                    }
                }
                onReleased: {
                    listItem.Drag.drop()
                    listItem.x = 0
                    listItem.y = listItem.index * listItem.height
                }
                onCanceled: {
                    listItem.Drag.cancel()
                    listItem.x = 0
                    listItem.y = listItem.index * listItem.height
                }
                onClicked: (event) => {
                    if (event.button === Qt.RightButton) {
                        root.selectOnly(listItem.index)
                        itemMenu.row = listItem.index
                        itemMenu.popup()
                    } else {
                        root.handleClick(listItem.index, event)
                    }
                }
                onDoubleClicked: root.activate(listItem.index)
            }

            // ---- Drop onto a folder ---------------------------------------
            DropArea {
                anchors.fill: parent
                enabled: !dragMouse.drag.active && listItem.model.isDir
                onEntered: (drag) => {
                    drag.accepted = true
                    if (drag.source)
                        root.dropTargetPath = listItem.model.path
                }
                onExited: {
                    if (root.dropTargetPath === listItem.model.path)
                        root.dropTargetPath = ""
                }
                onDropped: (drop) => root.handleDrop(drop)
            }
        }
    }

    // ========================================================================
    //  Item context menu
    // ========================================================================
    ModernMenu {
        id: itemMenu
        property int row: -1

        onAboutToShow: {
            if (itemMenu.row >= 0 && !root.isSelected(itemMenu.row))
                root.selectOnly(itemMenu.row)
            else
                root.currentChanged(itemMenu.row)
        }

        ModernMenuItem {
            text: qsTr("Open")
            iconName: "open"
            shortcutHint: qsTr("Return")
            enabled: itemMenu.row >= 0
            onTriggered: root.activate(itemMenu.row)
        }
        ModernMenuSeparator {}

        ModernMenuItem {
            text: root.selectedIndices.length > 1
                ? qsTr("Cut %1 items").arg(root.selectedIndices.length) : qsTr("Cut")
            iconName: "cut"
            shortcutHint: qsTr("Ctrl+X")
            enabled: root.hasSelection()
            onTriggered: root.cutSelection()
        }
        ModernMenuItem {
            text: root.selectedIndices.length > 1
                ? qsTr("Copy %1 items").arg(root.selectedIndices.length) : qsTr("Copy")
            iconName: "copy"
            shortcutHint: qsTr("Ctrl+C")
            enabled: root.hasSelection()
            onTriggered: root.copySelection()
        }
        ModernMenuItem {
            text: itemMenu.row >= 0 && root.model && root.model.isDirectoryAt(itemMenu.row)
                ? qsTr("Paste into Folder") : qsTr("Paste")
            iconName: "paste"
            shortcutHint: qsTr("Ctrl+V")
            enabled: FileOps.clipboardCount > 0
            onTriggered: {
                if (itemMenu.row >= 0 && root.model && root.model.isDirectoryAt(itemMenu.row))
                    FileOps.pasteClipboard(root.model.filePathAt(itemMenu.row))
                else
                    root.pasteClipboard()
            }
        }
        ModernMenuItem {
            text: qsTr("Rename")
            iconName: "rename"
            shortcutHint: qsTr("F2")
            enabled: root.selectedIndices.length === 1
            onTriggered: root.renameSelected()
        }
        ModernMenuItem {
            text: qsTr("Copy Path")
            iconName: "link"
            enabled: root.hasSelection()
            onTriggered: root.copyPaths()
        }
        ModernMenuSeparator {}

        ModernMenuItem {
            text: root.selectedIndices.length > 1
                ? qsTr("Move %1 items to Trash").arg(root.selectedIndices.length)
                : qsTr("Move to Trash")
            iconName: "trash"
            shortcutHint: qsTr("Del")
            enabled: root.hasSelection()
            onTriggered: root.trashSelection()
        }
        ModernMenuItem {
            text: qsTr("Delete Permanently\u2026")
            iconName: "trash"
            danger: true
            enabled: root.hasSelection()
            onTriggered: deleteConfirm.open()
        }
        ModernMenuSeparator {}

        ModernMenuItem {
            text: qsTr("Properties")
            iconName: "info"
            enabled: itemMenu.row >= 0
            onTriggered: root.propertiesRequested(itemMenu.row)
        }
    }

    // ---- Permanent-delete confirmation -------------------------------------
    Dialog {
        id: deleteConfirm
        modal: true
        anchors.centerIn: Overlay.overlay
        title: qsTr("Delete permanently?")
        width: 380
        standardButtons: Dialog.NoButton

        enter: Transition {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: 160
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                property: "scale"
                from: 0.96
                to: 1
                duration: 160
                easing.type: Easing.OutCubic
            }
        }

        exit: Transition {
            NumberAnimation {
                property: "opacity"
                from: 1
                to: 0
                duration: 120
                easing.type: Easing.InCubic
            }
            NumberAnimation {
                property: "scale"
                from: 1
                to: 0.97
                duration: 120
                easing.type: Easing.InCubic
            }
        }

        contentItem: Text {
            text: qsTr("The selected items will be deleted permanently and cannot be recovered.")
            color: Theme.secondaryText
            font.pointSize: 11
            wrapMode: Text.WordWrap
        }

        footer: RowLayout {
            Item { Layout.fillWidth: true }

            Button {
                text: qsTr("Cancel")
                onClicked: deleteConfirm.close()
                background: Rectangle {
                    radius: 7
                    color: parent.hovered ? Theme.hover : Theme.surfaceAlt
                    Behavior on color { ColorAnimation { duration: 90 } }
                }
                contentItem: Text {
                    text: parent.text
                    color: Theme.text
                    font.pointSize: 11
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Button {
                text: qsTr("Delete")
                onClicked: {
                    root.deletePermanent()
                    deleteConfirm.close()
                }
                background: Rectangle {
                    radius: 7
                    color: parent.hovered ? "#c53029" : "#d3382f"
                    Behavior on color { ColorAnimation { duration: 90 } }
                }
                contentItem: Text {
                    text: parent.text
                    color: "#ffffff"
                    font.pointSize: 11
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }

    // ========================================================================
    //  API
    // ========================================================================
    function setZoom(size) {
        root.cellWidth = Math.max(56, Math.min(256, size))
    }
}
