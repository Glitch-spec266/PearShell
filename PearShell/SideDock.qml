import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: win
    required property var host
    required property var cellsModel
    required property var modelData
    screen: modelData
    visible: win.host.monitor === "" || win.host.monitor === modelData.name
    readonly property bool left: win.host.dockPosition === "left"
    anchors { top: true; bottom: true; left: win.left; right: !win.left }
    implicitWidth: Math.min(modelData.width, win.host.windowHeight)
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: win.host.hideMode === "never" ? win.host.bgHeight + win.host.margin : 0
    WlrLayershell.namespace: "macdock"
    readonly property var space: {
        var monitor = Hyprland.monitorFor(modelData);
        return monitor ? monitor.activeWorkspace : null;
    }
    WlrLayershell.layer: space && space.hasFullscreen && win.host.hideMode === "always" ? WlrLayer.Overlay : WlrLayer.Top
    mask: Region { item: hit; Region { item: menu.visible ? menu : null } }
    HyprlandFocusGrab { windows: [win]; active: menu.visible; onCleared: ui.closeMenu() }
    Shortcut { sequence: "Escape"; enabled: menu.visible; onActivated: ui.closeMenu() }

    Item {
        id: ui
        anchors.fill: parent
        readonly property bool wantsHide: win.host.hideMode === "always" && (!win.space || win.host.anyWindow(win.space))
        readonly property bool tucked: wantsHide && !hover.hovered && !revealed && !menu.visible
        readonly property real size: Math.max(16, Math.min(win.host.iconSize,
            (height - 80 - win.host.spacing * Math.max(0, rep.count - 1)) / Math.max(1, rep.count)))
        property bool revealed: false
        property var hoveredCell: null
        property bool trashArmed: false
        property var menuRows: []
        property real menuY: 0
        property string armed: ""
        function closeMenu() { menuRows = []; armed = ""; }
        function openMenu(cell, rows) {
            menuY = cell.mapToItem(ui, 0, 0).y;
            armed = "";
            menuRows = rows;
        }
        function cellFor(address) {
            for (var i = 0; i < rep.count; i++) {
                var cell = rep.itemAt(i);
                if (!cell) continue;
                if (address === "" && cell.dataItem.special === "trash") return cell;
                if (cell.dataItem.kind === "win" && win.host.addrOfTl(cell.dataItem.tl) === address) return cell;
            }
            return null;
        }
        function screenPoint(cell) {
            var p = cell.mapToItem(ui, 0, 0);
            if (ui.tucked) p.x += win.left ? strip.width + win.host.margin : -strip.width - win.host.margin;
            return Qt.point(p.x + (win.left ? 0 : win.modelData.width - win.width), p.y);
        }
        function windowSlot(address) {
            if (!win.visible) return null;
            var c = cellFor(address), trash = c || cellFor("");
            if (!trash) return null;
            var p = screenPoint(trash);
            return { x: p.x, y: p.y - (c ? 0 : size + win.host.spacing), width: size, height: size };
        }
        function trashCenter() {
            var c = cellFor("");
            if (!c) return null;
            var p = screenPoint(c);
            return Qt.point(p.x + c.width / 2, p.y + c.height / 2);
        }
        function trashHit(x, y) {
            var p = trashCenter();
            return !tucked && p && Math.abs(x - p.x) <= size / 2 + 18 && Math.abs(y - p.y) <= size / 2 + 18;
        }
        function dragReveal(on) { if (on) { hideTimer.stop(); revealed = true; } else hideTimer.restart(); }
        Component.onCompleted: {
            var m = win.host.trashProbes;
            m[win.modelData.name] = ui;
            win.host.trashProbes = m;
        }
        Component.onDestruction: {
            var m = win.host.trashProbes;
            if (m[win.modelData.name] === ui) delete m[win.modelData.name];
            win.host.trashProbes = m;
        }
        Connections { target: win.host; function onCloseMenus() { ui.closeMenu(); } }

        Item {
            id: hit
            width: ui.tucked ? 3 : win.host.bgHeight + win.host.margin + ui.size * (win.host.effMag - 1)
            height: ui.tucked ? parent.height : strip.height
            x: win.left ? 0 : parent.width - width
            y: ui.tucked ? 0 : strip.y
        }
        HoverHandler {
            id: hover
            parent: hit
            onHoveredChanged: {
                if (hovered) { hideTimer.stop(); ui.revealed = true; }
                else hideTimer.restart();
            }
        }
        Timer { id: hideTimer; interval: win.host.hideDelay; onTriggered: ui.revealed = false }
        Rectangle {
            id: strip
            width: ui.size + win.host.topPad + win.host.bottomPad
            height: cells.height + win.host.hPad * 2
            y: Math.max(36, (parent.height - height) / 2)
            x: win.left ? (ui.tucked ? -width : win.host.margin)
                        : (ui.tucked ? parent.width : parent.width - width - win.host.margin)
            Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            radius: Math.min(win.host.cornerRadius, width / 2)
            color: win.host.dockDark ? "#99303034" : "#99e5e5e9"
            border.width: 1
            border.color: "#55ffffff"
            Column {
                id: cells
                anchors.centerIn: parent
                spacing: win.host.spacing
                Repeater {
                    id: rep
                    model: win.cellsModel
                    delegate: Item {
                        id: cell
                        Component.onDestruction: if (ui.hoveredCell === cell) ui.hoveredCell = null
                        required property string key
                        required property int index
                        readonly property var dataItem: win.host.itemMap[key] || ({ kind: "sep" })
                        readonly property bool separator: dataItem.kind === "sep"
                        width: ui.size
                        height: separator ? win.host.sepWidth : ui.size
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.85; height: 1
                            visible: cell.separator
                            color: win.host.dockDark ? "#55ffffff" : "#55000000"
                        }
                        AppIcon {
                            anchors.centerIn: parent
                            width: parent.width; height: width
                            visible: !cell.separator && !preview.visible
                            source: win.host.cellIconSrc(cell.dataItem)
                            iconName: cell.dataItem.icon || ""
                            appId: cell.dataItem.appId || ""
                            style: cell.dataItem.kind === "app" && !["apps", "trash", "downloads"].includes(cell.dataItem.special) ? win.host.iconStyle : "default"
                            tintColor: win.host.iconTintColor
                            shadow: true
                            pressed: mouse.pressed || (ui.trashArmed && cell.dataItem.special === "trash")
                            scale: mouse.containsMouse ? win.host.effMag : 1
                            transformOrigin: win.left ? Item.Left : Item.Right
                            Behavior on scale { NumberAnimation { duration: 140 } }
                        }
                        SafeCapture {
                            id: preview
                            anchors.centerIn: parent
                            readonly property real aspect: implicitWidth > 0 && implicitHeight > 0 ? implicitWidth / implicitHeight : 1
                            width: Math.min(parent.width, parent.height * aspect)
                            height: width / aspect
                            want: cell.dataItem.kind === "win" && win.host.windowCapture && (!win.host.hub || win.host.hub.windowCapture) ? cell.dataItem.tl : null
                            wantLive: false
                            visible: want !== null && hasContent
                        }
                        Rectangle {
                            visible: win.host.showIndicators && !!cell.dataItem.running
                            width: 4; height: 4; radius: 2
                            x: win.left ? -5 : parent.width + 1
                            anchors.verticalCenter: parent.verticalCenter
                            color: win.host.dockDark ? "white" : "#202024"
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onContainsMouseChanged: {
                                if (containsMouse && !cell.separator) ui.hoveredCell = cell;
                                else if (ui.hoveredCell === cell) ui.hoveredCell = null;
                            }
                            property real startY: 0
                            property bool moved: false
                            onPressed: event => { startY = event.y; moved = false; }
                            onPositionChanged: event => {
                                if (pressedButtons & Qt.LeftButton && Math.abs(event.y - startY) > 8) moved = true;
                            }
                            onReleased: event => {
                                if (!moved || !cell.dataItem.pinned || cell.dataItem.special === "finder") return;
                                var point = mapToItem(cells, event.x, event.y);
                                var target = 0;
                                for (var i = 0; i < rep.count; i++) {
                                    var other = rep.itemAt(i);
                                    if (!other || other === cell || !other.dataItem.pinned || other.dataItem.special === "finder") continue;
                                    if (other.y + other.height / 2 < point.y) target++;
                                }
                                win.host.reorderPinned(cell.key, target);
                            }
                            onClicked: event => {
                                if (moved) return;
                                if (event.button === Qt.RightButton) ui.openMenu(cell, win.host.menuFor(cell.dataItem));
                                else if (cell.dataItem.special === "downloads") win.host.readStack(rows => ui.openMenu(cell, rows));
                                else if (!cell.separator) win.host.activate(cell.dataItem, event.button === Qt.MiddleButton);
                            }
                        }
                    }
                }
            }
        }
        DockGlassPanel {
            id: hoverLabel
            visible: win.host.showLabels && ui.hoveredCell !== null && !menu.visible && !ui.tucked
            dark: win.host.darkMode
            shadow: false
            width: Math.min(220, label.implicitWidth + 18)
            bodyH: 28
            x: win.left ? strip.x + strip.width + 12 : strip.x - width - 12
            y: ui.hoveredCell ? ui.hoveredCell.mapToItem(ui, 0, 0).y + (ui.size - height) / 2 : 0
            Text {
                id: label
                anchors.centerIn: parent
                width: Math.min(200, implicitWidth)
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: ui.hoveredCell ? ui.hoveredCell.dataItem.name || "" : ""
                color: win.host.darkMode ? "white" : "#202024"
                font.family: win.host.fontFamily
                font.pixelSize: 13
            }
        }
        DockGlassPanel {
            id: menu
            visible: ui.menuRows.length > 0
            dark: win.host.darkMode
            shadow: false
            width: Math.max(100, Math.min(250, parent.width - strip.width - win.host.margin - 8))
            bodyH: menuCol.height + 12
            x: win.left ? strip.x + strip.width + 8 : strip.x - width - 8
            y: Math.max(36, Math.min(parent.height - height - 6, ui.menuY - height / 2))
            Column {
                id: menuCol
                x: 6; y: 6
                width: parent.width - 12
                Repeater {
                    model: ui.menuRows
                    delegate: Rectangle {
                        required property var modelData
                        width: menuCol.width
                        height: modelData.kind === "sep" ? 9 : 26
                        radius: 6
                        color: action.containsMouse && action.enabled ? win.host.accent : "transparent"
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: parent.modelData.kind === "sep" ? "" : (ui.armed === parent.modelData.label ? "Click again to confirm" : win.host.menuText(parent.modelData))
                            color: action.containsMouse && action.enabled ? "white" : (win.host.darkMode ? "#f0f0f4" : "#202024")
                            opacity: parent.modelData.disabled ? 0.5 : 1
                            font.family: win.host.fontFamily
                            font.pixelSize: 13
                        }
                        MouseArea {
                            id: action
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: parent.modelData.kind !== "sep" && !parent.modelData.disabled
                            onClicked: {
                                var item = parent.modelData;
                                if (item.confirm && ui.armed !== item.label) { ui.armed = item.label; return; }
                                if (item.sub) { ui.menuRows = item.sub; return; }
                                ui.closeMenu();
                                if (item.run) item.run();
                            }
                        }
                    }
                }
            }
        }
    }
}
