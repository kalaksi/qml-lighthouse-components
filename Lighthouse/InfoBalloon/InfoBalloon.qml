/*
 * SPDX-FileCopyrightText: Copyright (C) 2026 kalaksi@users.noreply.github.com
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes


/// Popover for longer help text. Call open()/close()/toggle() to show it.
Popup {
    id: root
    property Item anchor: null
    property string text: ""
    property real maximumWidth: 320
    property real arrowSize: 8
    property color backgroundColor: "#2c2e33"
    property color borderColor: "#555555"
    property color textColor: "#fcfcfc"
    property real contentPadding: 12
    property real edgeMargin: 8
    property real placementGap: 4
    property int fontPointSize: 10
    property bool _placeBelow: false

    padding: 0
    modal: false
    focus: true
    // Parent is the anchor so pressing the button does not count as "outside".
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

    background: Item {}

    contentItem: Item {
        id: body
        implicitWidth: bubble.width
        // Arrow overlaps the bubble border so the join is not a hard cut.
        implicitHeight: bubble.height + root.arrowSize - bubble.border.width

        Rectangle {
            id: bubble
            anchors.horizontalCenter: parent.horizontalCenter
            y: root._placeBelow ? root.arrowSize - border.width : 0
            width: balloonText.width + root.contentPadding * 2
            height: balloonText.height + root.contentPadding * 2
            color: root.backgroundColor
            border.color: root.borderColor
            border.width: 1
            radius: 6

            Text {
                id: balloonText
                x: root.contentPadding
                y: root.contentPadding
                width: Math.min(implicitWidth, root.maximumWidth - root.contentPadding * 2)
                text: root.text
                wrapMode: Text.WordWrap
                color: root.textColor
                font.pointSize: root.fontPointSize
            }
        }

        // Pointer overlaps the bubble edge; outer triangle is border, inner is fill.
        Item {
            id: arrow
            anchors.horizontalCenter: bubble.horizontalCenter
            width: root.arrowSize * 2
            height: root.arrowSize + bubble.border.width
            y: root._placeBelow ? 0 : bubble.height - bubble.border.width

            Shape {
                anchors.fill: parent

                ShapePath {
                    strokeWidth: 0
                    fillColor: root.borderColor
                    startX: 0
                    startY: root._placeBelow ? arrow.height : 0

                    PathLine {
                        x: arrow.width / 2
                        y: root._placeBelow ? 0 : arrow.height
                    }

                    PathLine {
                        x: arrow.width
                        y: root._placeBelow ? arrow.height : 0
                    }
                }

                ShapePath {
                    strokeWidth: 0
                    fillColor: root.backgroundColor
                    startX: 1
                    startY: root._placeBelow ? arrow.height : 0

                    PathLine {
                        x: arrow.width / 2
                        y: root._placeBelow ? 1 : arrow.height - 1
                    }

                    PathLine {
                        x: arrow.width - 1
                        y: root._placeBelow ? arrow.height : 0
                    }
                }
            }
        }
    }

    onAboutToShow: root.reposition()
    onOpened: root.reposition()
    onWidthChanged: if (root.visible) root.reposition()
    onHeightChanged: if (root.visible) root.reposition()

    function toggle() {
        if (root.visible) {
            root.close()
        }
        else {
            root.open()
        }
    }

    function reposition() {
        if (!root.anchor) {
            return
        }
        root.parent = root.anchor

        let windowItem = Overlay.overlay
        let anchorTop = root.anchor.mapToItem(windowItem, 0, 0)
        let spaceAbove = anchorTop.y
        let spaceBelow = windowItem.height - (anchorTop.y + root.anchor.height)
        root._placeBelow = spaceAbove < root.height + root.edgeMargin && spaceBelow > spaceAbove

        root.x = Math.round((root.anchor.width - root.width) / 2)
        if (root._placeBelow) {
            root.y = Math.round(root.anchor.height + root.placementGap)
        }
        else {
            root.y = Math.round(-root.height - root.placementGap)
        }

        let globalLeft = root.anchor.mapToItem(windowItem, root.x, 0).x
        if (globalLeft < root.edgeMargin) {
            root.x += Math.round(root.edgeMargin - globalLeft)
        }
        let globalRight = root.anchor.mapToItem(windowItem, root.x + root.width, 0).x
        if (globalRight > windowItem.width - root.edgeMargin) {
            root.x -= Math.round(globalRight - (windowItem.width - root.edgeMargin))
        }
    }
}
