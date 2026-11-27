/*
 * SPDX-FileCopyrightText: Copyright (C) 2025 kalaksi@users.noreply.github.com
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.qmlmodels
import QtQml.Models

Item {
    id: root

    required property string directorySeparator
    required property string rootPath

    property var columnWidthProvider: null
    property int indentWidth: 20
    property int rowHeight: 28
    property int arrowWidth: 20
    property bool hideFiles: false
    property bool hideDirectories: false
    property bool enableDirectoryNavigation: false
    property bool suppressDirectoryExpandedOnSelect: false
    /// When set, used as Image source for directory rows. When empty, a generic folder symbol is shown.
    property string directoryIconSource: ""
    /// Meant for read-only access.
    property var selectedPaths: []
    property bool singleSelection: false
    /// Paths to show with reduced opacity (e.g. rows marked for move).
    property var dimmedPaths: []
    /// Case-insensitive substring filter on entry names; empty shows all entries.
    property string nameFilter: ""
    /// Shows the filter bar at the bottom; clears the filter when hidden.
    property bool showFilterBar: false
    property int tooltipDelay: 800

    property var _cache: ({})
    property var _expandedDirs: ({})
    // Performance optimization: mirror of tableModel.rows, since reading tableModel.rows
    // converts the whole list on every access.
    property var _rowsMirror: []
    property int _maxColumns: 8
    property int sortColumnIndex: 0
    property bool sortAscending: true
    // For multi-selection.
    property int _anchorRow: -1
    // Need to store multiple rows because of timing issues with single value.
    property var _hoveredRows: []
    property int hoveredRow: -1
    property int hoveredColumn: -1
    // Path to re-select after the next model rebuild (e.g. a renamed entry).
    property string _pendingSelectPath: ""

    /// null: default ScrollBar; else Component.createObject(tableView) for ScrollBar.vertical.
    property Component verticalScrollBar: null

    signal directoryExpanded(string path, bool is_cached)
    /// Emitted immediately before directoryExpanded when expansion was caused by row selection.
    signal fileListNavigationRequested(string path)
    signal directoryActivated(string path)
    signal selectionChanged(var paths)
    // Handler must do the rename and then call refreshView() to re-list the directory.
    // The renamed entry is then automatically re-selected and scrolled into view.
    signal renamed(string fullPath, string newName)

    property alias tableView: tableView
    property Menu contextMenu: null

    onRootPathChanged: refreshView()
    onHideDirectoriesChanged: refreshView()
    onHideFilesChanged: refreshView()
    onSortColumnIndexChanged: refreshView()
    onSortAscendingChanged: refreshView()
    onNameFilterChanged: refreshView()

    readonly property real filterBarHeight: root.rowHeight + 12
    property real filterBarOffset: root.showFilterBar ? 0 : filterBarHeight

    Behavior on filterBarOffset {
        NumberAnimation {
            id: filterBarSlide
            duration: 200
            easing.type: Easing.OutCubic
            onRunningChanged: {
                if (!running && !root.showFilterBar) {
                    root.releaseFilterFocus()
                }
            }
        }
    }

    Component {
        id: defaultVerticalScrollBar
        ScrollBar {
            active: true
        }
    }

    TableView {
        id: tableView
        anchors.fill: parent
        focus: true
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        onWidthChanged: forceLayout()
        columnWidthProvider: root.columnWidthProvider
            ? (column) => root.columnWidthProvider(column, tableView.width)
            : undefined
        rowHeightProvider: function(row) {
            return root.rowHeight
        }
        selectionBehavior: TableView.SelectRows
        selectionMode: root.singleSelection ? TableView.SingleSelection : TableView.ExtendedSelection
        editTriggers: TableView.NoEditTriggers

        model: TableModel {
            id: tableModel

            TableModelColumn { display: "name" }
            TableModelColumn { display: "column-0" }
            TableModelColumn { display: "column-1" }
            TableModelColumn { display: "column-2" }
            TableModelColumn { display: "column-3" }
            TableModelColumn { display: "column-4" }
            TableModelColumn { display: "column-5" }
            TableModelColumn { display: "column-6" }
            TableModelColumn { display: "column-7" }
        }

        selectionModel: ItemSelectionModel {
            onSelectionChanged: {
                root.selectedPaths = root.getSelectedPaths()
                if (!root.suppressDirectoryExpandedOnSelect
                    && root.enableDirectoryNavigation
                    && root.selectedPaths.length === 1
                    && root.selectedPaths[0].endsWith(root.directorySeparator)) {

                    let isCached = root._cache[root.selectedPaths[0]] !== undefined
                    root.fileListNavigationRequested(root.selectedPaths[0])
                    root.directoryExpanded(root.selectedPaths[0], isCached)
                }
                root.selectionChanged(root.selectedPaths)
            }
        }

        Component.onCompleted: {
            let customComp = root.verticalScrollBar
            let comp = customComp !== null ? customComp : defaultVerticalScrollBar
            let bar = comp.createObject(tableView)
            tableView.ScrollBar.vertical = bar
        }

        delegate: TableViewDelegate {
            id: viewDelegate

            opacity: root.dimmedPaths.indexOf(viewDelegate.fullPath) >= 0 ? 0.55 : 1

            property var rowData: viewDelegate.row >= 0 ? root._rowsMirror[viewDelegate.row] : undefined
            property string fullPath: viewDelegate.rowData?.fullPath ?? ""
            property string name: viewDelegate.rowData?.name ?? ""
            property string linkTarget: viewDelegate.rowData?.linkTarget ?? ""
            property string fileType: viewDelegate.rowData?.fileType ?? ""
            property string columnValue: viewDelegate.column > 0
                ? String(viewDelegate.rowData?.["column-" + (viewDelegate.column - 1)] ?? "")
                : ""

            // To override default background that sometimes leaves a extraneous border after unselecting.
            background: Rectangle {
                color: viewDelegate.selected ? viewDelegate.palette.highlight
                    : (viewDelegate.row % 2 === 0 ? viewDelegate.palette.base
                                                   : viewDelegate.palette.alternateBase)
                border.width: 0
            }

            contentItem: Item {
                anchors.fill: parent

                Rectangle {
                    visible: root._hoveredRows.indexOf(viewDelegate.row) >= 0
                    anchors.fill: parent
                    color: "#15ffffff"
                }

                Row {
                    id: nameColumn
                    z: 1
                    visible: viewDelegate.column === 0
                    height: parent.height
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 4

                    Item {
                        id: arrowIndentArea
                        z: 1
                        property int depth: root.enableDirectoryNavigation ?
                            (viewDelegate.fullPath.split(root.directorySeparator).length - 1) : 0

                        width: root.arrowWidth + (arrowIndentArea.depth * root.indentWidth)
                        height: parent.height

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: (arrowIndentArea.depth * root.indentWidth)
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.arrowWidth
                            visible: viewDelegate.fileType === "d" && root.enableDirectoryNavigation
                            text: root._expandedDirs[viewDelegate.fullPath] === true ? "▼" : "▶"
                            color: viewDelegate.selected ? viewDelegate.palette.highlightedText : viewDelegate.palette.buttonText
                            verticalAlignment: Text.AlignVCenter

                            MouseArea {
                                anchors.fill: parent
                                propagateComposedEvents: false
                                acceptedButtons: Qt.LeftButton
                                onClicked: root.toggleDirectory(viewDelegate.fullPath)
                            }
                        }
                    }


                    Button {
                        id: directoryIconButton
                        anchors.verticalCenter: parent.verticalCenter
                        visible: viewDelegate.fileType === "d"
                        width: 22
                        height: 22
                        flat: true
                        display: AbstractButton.IconOnly
                        icon.source: root.directoryIconSource !== "" ? root.directoryIconSource : ""
                        icon.name: root.directoryIconSource !== "" ? "" : "folder"
                        icon.width: 22
                        icon.height: 22
                    }

                    Label {
                        id: nameLabel
                        width: parent.width - arrowIndentArea.width - parent.spacing
                            - (directoryIconButton.visible ? directoryIconButton.width + parent.spacing : 0)
                        height: parent.height
                        text: viewDelegate.linkTarget
                            ? (viewDelegate.name + " -> " + viewDelegate.linkTarget)
                            : viewDelegate.name
                        elide: Text.ElideRight
                        color: viewDelegate.selected ? viewDelegate.palette.highlightedText : viewDelegate.palette.buttonText
                        verticalAlignment: Text.AlignVCenter

                        MouseArea {
                            id: nameHoverArea
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            hoverEnabled: true
                        }

                        ToolTip.visible: nameHoverArea.containsMouse && nameLabel.truncated
                        ToolTip.delay: root.tooltipDelay
                        ToolTip.text: viewDelegate.name
                    }
                }

                Label {
                    id: columnValueLabel
                    visible: viewDelegate.column > 0
                    anchors.fill: parent
                    text: viewDelegate.columnValue
                    elide: Text.ElideRight
                    color: viewDelegate.selected ? viewDelegate.palette.highlightedText : viewDelegate.palette.buttonText

                    ToolTip.visible: root.hoveredRow === viewDelegate.row
                        && root.hoveredColumn === viewDelegate.column
                        && columnValueLabel.truncated
                    ToolTip.delay: root.tooltipDelay
                    ToolTip.text: viewDelegate.columnValue
                }

                // TableView doesn't seem to update ItemSelectionModel properly with custom delegate,
                // so have to implement selection manually.
                MouseArea {
                    id: cellMouseArea
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    hoverEnabled: true
                    onEntered: {
                        root.hoveredRow = viewDelegate.row
                        root.hoveredColumn = viewDelegate.column
                        if (root._hoveredRows.indexOf(viewDelegate.row) < 0)
                            root._hoveredRows = root._hoveredRows.concat(viewDelegate.row)
                    }
                    onExited: {
                        root.hoveredRow = -1
                        root.hoveredColumn = -1
                        root._hoveredRows = root._hoveredRows.filter(function(r) { return r !== viewDelegate.row })
                    }
                    onClicked: function(mouse) {
                        if (mouse.button === Qt.RightButton) {
                            if (root.contextMenu) root.contextMenu.popup()
                            return
                        }
                        tableView.forceActiveFocus()
                        let rowIndex = tableView.model.index(viewDelegate.row, 0)
                        if (root.singleSelection) {
                            tableView.selectionModel.select(
                                rowIndex,
                                ItemSelectionModel.ClearAndSelect | ItemSelectionModel.Current |
                                    ItemSelectionModel.Rows
                            )
                        }
                        else {
                            if (mouse.modifiers & Qt.ShiftModifier) {
                                let anchor = root._anchorRow >= 0 ? root._anchorRow : viewDelegate.row
                                let top = Math.min(anchor, viewDelegate.row)
                                let bottom = Math.max(anchor, viewDelegate.row)
                                tableView.selectionModel.clearSelection()
                                for (let r = top; r <= bottom; r++) {
                                    tableView.selectionModel.select(
                                        tableView.model.index(r, 0),
                                        ItemSelectionModel.Select | ItemSelectionModel.Rows
                                    )
                                }
                                tableView.selectionModel.setCurrentIndex(
                                    rowIndex, ItemSelectionModel.Current
                                )
                            }
                            else if (mouse.modifiers & Qt.ControlModifier) {
                                tableView.selectionModel.select(
                                    rowIndex,
                                    ItemSelectionModel.Toggle | ItemSelectionModel.Rows
                                )
                                tableView.selectionModel.setCurrentIndex(
                                    rowIndex, ItemSelectionModel.Current
                                )
                                root._anchorRow = viewDelegate.row
                            }
                            else {
                                if (viewDelegate.selected && tableView.selectionModel.selectedRows(0).length === 1) {
                                    tableView.selectionModel.clearSelection()
                                }
                                else {
                                    tableView.selectionModel.select(
                                        rowIndex,
                                        ItemSelectionModel.ClearAndSelect | ItemSelectionModel.Current |
                                            ItemSelectionModel.Rows
                                    )
                                    root._anchorRow = viewDelegate.row
                                }
                            }
                        }
                    }
                    onDoubleClicked: function(mouse) {
                        if (mouse.button === Qt.LeftButton && !root.enableDirectoryNavigation
                            && viewDelegate.fileType === "d") {
                            root.directoryActivated(viewDelegate.fullPath)
                        }
                    }
                }
            }

            TableView.editDelegate: TextField {
                anchors.fill: parent
                text: viewDelegate.name
                color: palette.text
                verticalAlignment: Text.AlignVCenter

                Component.onCompleted: selectAll()

                TableView.onCommit: {
                    let newName = text.trim()
                    if (newName.length > 0 && newName.indexOf(root.directorySeparator) === -1) {
                        let oldFullPath = root.getPathAtRow(viewDelegate.row)
                        // Preserve the trailing separator that marks directory paths.
                        let isDir = oldFullPath.endsWith(root.directorySeparator)
                        let trimmed = isDir ? oldFullPath.slice(0, -1) : oldFullPath
                        let parentDir = trimmed.substring(0, trimmed.lastIndexOf(root.directorySeparator) + 1)
                        // Re-select the renamed entry on the refresh the handler is expected to trigger.
                        root._pendingSelectPath = parentDir + newName + (isDir ? root.directorySeparator : "")
                        root.renamed(oldFullPath, newName)
                    }
                    TableView.view.closeEditor()
                }

                Keys.onEscapePressed: TableView.view.closeEditor()

                onActiveFocusChanged: {
                    if (!activeFocus) {
                        TableView.view.closeEditor()
                    }
                }
            }
        }
    }

    Item {
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: if (root.contextMenu) root.contextMenu.popup()
        }
    }

    Item {
        id: filterBarHost
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: root.filterBarHeight
        clip: true
        visible: root.showFilterBar || filterBarSlide.running
        z: 1

        Rectangle {
            id: filterBar
            width: parent.width
            height: root.filterBarHeight
            y: root.filterBarOffset
            color: palette.base
            border.width: 1
            border.color: palette.mid

            RowLayout {
                anchors.fill: parent
                anchors.margins: 5
                spacing: 4

                TextField {
                    id: filterField
                    placeholderText: "Filter"
                    Layout.fillWidth: true
                    text: root.nameFilter
                    onTextChanged: root.nameFilter = text

                    // Claim Escape so window-level Esc shortcuts don't swallow it before onEscapePressed.
                    Keys.onShortcutOverride: function(event) {
                        if (event.key === Qt.Key_Escape) {
                            event.accepted = true
                        }
                    }

                    Keys.onEscapePressed: function(event) {
                        root.showFilterBar = false
                        event.accepted = true
                    }
                }

                ToolButton {
                    flat: true
                    display: AbstractButton.IconOnly
                    icon.name: "window-close"
                    onClicked: root.showFilterBar = false
                }
            }
        }
    }

    function releaseFilterFocus() {
        root.nameFilter = ""
        filterField.focus = false
        Qt.callLater(function() {
            tableView.forceActiveFocus()
        })
    }

    function focusFilterField() {
        if (!root.showFilterBar) {
            return
        }
        Qt.callLater(function() {
            filterField.selectAll()
            filterField.forceActiveFocus()
        })
    }

    function startRename() {
        let selected = tableView.selectionModel.selectedRows(0)
        if (selected.length === 1) {
            let row = selected[0].row
            tableView.selectionModel.setCurrentIndex(tableView.model.index(row, 0), ItemSelectionModel.Current)
            tableView.edit(tableView.index(row, 0))
        }
    }

    function refreshView() {
        tableView.closeEditor()

        let oldSelectedPath = ""
        if (root.enableDirectoryNavigation) {
            let selected = root.getSelectedPaths()
            if (selected.length > 0) {
                oldSelectedPath = selected[0]
            }
        }

        // Full model reset clears TableView scroll. Keep the directory-tree viewport stable
        // across expand/collapse; file-list navigations should still start at the top.
        let oldContentY = root.enableDirectoryNavigation ? tableView.contentY : 0

        tableView.selectionModel.clearSelection()
        root._anchorRow = -1
        root._hoveredRows = []
        root.hoveredRow = -1
        root.hoveredColumn = -1
        root._rowsMirror = root._buildFlatList(root.rootPath)
        tableModel.rows = root._rowsMirror

        if (root.enableDirectoryNavigation && oldSelectedPath !== ""
            && !root.suppressDirectoryExpandedOnSelect) {

            // Do not scroll here; contentY is restored below.
            root.selectPath(oldSelectedPath, false)
        }

        if (root.enableDirectoryNavigation) {
            // Fixed row heights make content height predictable without waiting for layout.
            // Restore after selectPath in case setting Current moved the view.
            let maxY = Math.max(0, root._rowsMirror.length * root.rowHeight - tableView.height)
            tableView.contentY = Math.min(oldContentY, maxY)
        }

        // Re-select a pending path (e.g. a renamed entry) once it appears in the rebuilt list.
        // Deferred because a single refresh can rebuild this view several times synchronously
        // (the directory tree's selectionChanged re-triggers refreshView), and a synchronous
        // select here would be cleared by a later rebuild. Running after the cascade settles,
        // the guard makes repeated scheduling idempotent (later runs find nothing pending) and
        // selectPath() is a no-op for an absent path, so a failed rename clears harmlessly.
        if (root._pendingSelectPath !== "") {
            Qt.callLater(() => {
                if (root._pendingSelectPath === "") {
                    return
                }
                root.selectPath(root._pendingSelectPath)
                root._pendingSelectPath = ""
            })
        }
    }

    function getSelectedPaths() {
        return tableView.selectionModel
            .selectedRows(0)
            .map(row => root.getPathAtRow(row.row))
    }

    function toggleDirectory(normalizedPath) {
        let isCurrentlyExpanded = root._expandedDirs[normalizedPath] === true
        let isCached = root._cache[normalizedPath] !== undefined

        if (isCurrentlyExpanded) {
            root._expandedDirs[normalizedPath] = false
            root.suppressDirectoryExpandedOnSelect = true
            root.refreshView()
            root.suppressDirectoryExpandedOnSelect = false
        }
        else {
            root._expandedDirs[normalizedPath] = true
            root.directoryExpanded(normalizedPath, isCached)
            if (isCached) {
                root.refreshView()
            }
        }
    }

    function getPathAtRow(row) {
        // If row is invalid, intentionally fail hard instead of returning empty string.
        return root._rowsMirror[row].fullPath;
    }

    function getCellValue(rowIndex, columnIndex) {
        if (rowIndex < 0 || rowIndex >= root._rowsMirror.length || columnIndex < 0 || columnIndex > root._maxColumns) {
            return undefined
        }

        let row = root._rowsMirror[rowIndex]
        return columnIndex === 0 ? row.name : row["column-" + (columnIndex - 1)]
    }

    function selectPath(normalizedPath, scrollIntoView) {
        if (scrollIntoView === undefined) {
            scrollIntoView = true
        }
        for (let r = 0; r < tableModel.rowCount; r++) {
            if (root.getPathAtRow(r) === normalizedPath) {
                tableView.selectionModel.select(
                    tableView.model.index(r, 0),
                    ItemSelectionModel.ClearAndSelect | ItemSelectionModel.Current | ItemSelectionModel.Rows
                )
                if (scrollIntoView) {
                    // Scroll the row into view only when it is not already visible.
                    tableView.positionViewAtRow(r, TableView.Contain)
                }
                return
            }
        }
    }

    /// Inserts new directory contents into the flat row list.
    /// Uses a full model rows assignment rather than TableModel.insertRow: incremental
    /// inserts leave visible TableView delegates on stale _rowsMirror indices until scroll
    /// recycles them. Selection is restored afterwards.
    function insertDirectoryContent(dirPath, fileEntries) {
        let rowIndex = -1

        if (dirPath === root.rootPath) {
            rowIndex = 0
        }
        else {
            let normalizedPath = root._normalizeDirectoryPath(dirPath)
            for (let r = 0; r < tableModel.rowCount; r++) {
                if (root.getPathAtRow(r) === normalizedPath) {
                    rowIndex = r + 1
                    break
                }
            }
        }

        if (rowIndex < 0) {
            console.error(`Row index not found for path ${dirPath}`)
            return
        }

        let sortedEntries = root._sortEntries(fileEntries)
        let newMirror = root._rowsMirror.slice()
        let inserted = 0
        for (let entry of sortedEntries) {
            if (root.hideFiles && entry.fileType !== "d") {
                continue
            }
            if (root.hideDirectories && entry.fileType === "d") {
                continue
            }
            if (!root._entryMatchesNameFilter(entry)) {
                continue
            }

            newMirror.splice(rowIndex + inserted, 0, entry)
            inserted++
        }

        if (inserted === 0) {
            return
        }

        let selectedPaths = root.getSelectedPaths()
        let oldContentY = tableView.contentY
        root._rowsMirror = newMirror
        tableModel.rows = newMirror

        let maxY = Math.max(0, newMirror.length * root.rowHeight - tableView.height)
        tableView.contentY = Math.min(oldContentY, maxY)

        for (let path of selectedPaths) {
            for (let r = 0; r < tableModel.rowCount; r++) {
                if (root.getPathAtRow(r) === path) {
                    tableView.selectionModel.select(
                        tableView.model.index(r, 0),
                        ItemSelectionModel.Select | ItemSelectionModel.Rows
                    )
                    break
                }
            }
        }
    }

    function _sortEntries(entries) {
        let key = root.sortColumnIndex === 0 ? "name" : "column-" + (root.sortColumnIndex - 1)
        return [...entries].sort(function(a, b) {
            if (a.fileType === "d" && b.fileType !== "d") {
                return -1
            }
            else if (a.fileType !== "d" && b.fileType === "d") {
                return 1
            }
            let aVal = a[key] !== undefined ? String(a[key]) : ""
            let bVal = b[key] !== undefined ? String(b[key]) : ""
            // Size and similar columns use spaces as thousand separators; compare numerically.
            let aNum = Number(aVal.replace(/ /g, ""))
            let bNum = Number(bVal.replace(/ /g, ""))
            if (aVal !== "" && bVal !== "" && Number.isFinite(aNum) && Number.isFinite(bNum)) {
                return root.sortAscending ? aNum - bNum : bNum - aNum
            }
            return root.sortAscending ? aVal.localeCompare(bVal) : bVal.localeCompare(aVal)
        })
    }

    function _buildFlatList(normalizedDirPath, depth = 0) {
        let result = []
        let entries = root._cache[normalizedDirPath]
        if (!entries) {
            return result
        }
        let sortedEntries = root._sortEntries(entries)

        for (let entry of sortedEntries) {
            if (root.hideFiles && entry.fileType !== "d") {
                continue
            }
            if (root.hideDirectories && entry.fileType === "d") {
                continue
            }
            if (!root._entryMatchesNameFilter(entry)) {
                continue
            }

            result.push(entry)

            let isExpanded = root._expandedDirs[entry.fullPath] === true
            if (entry.fileType === "d" && isExpanded) {
                let children = root._buildFlatList(entry.fullPath, depth + 1)
                result.push(...children)
            }
        }

        return result
    }

    function _normalizeDirectoryPath(path) {
        if (!path.endsWith(root.directorySeparator) && path !== root.directorySeparator) {
            path = path + root.directorySeparator
        }
        return path
    }

    function _entryMatchesNameFilter(entry) {
        if (root.nameFilter === "") {
            return true
        }
        return entry.name.toLowerCase().includes(root.nameFilter.toLowerCase())
    }
}

