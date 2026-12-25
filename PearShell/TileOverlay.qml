// Split screen: the outline while a window is dragged to an edge, and the layout menu under the green light.
// Driven by custom Hyprland events from katana_tile.lua ("pearshell-tile:..."); katana-win-ctl moves the windows.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

Scope {
    id: root
    property bool dark: true
    property string zone: "none"
    property string address: ""
    property point light: Qt.point(0, 0)
    property bool menuOpen: false
    readonly property string tool: Quickshell.env("HOME") + "/.local/bin/katana-win-ctl"

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") root.menuOpen = false; // katana_tile.lua forgot the menu
            if (event.name !== "custom") return;
            var f = String(event.data).split(":");
            if (f[0] !== "pearshell-tile") return;
            if (f[1] === "preview") { if (f[2] === "none") fadeOut.restart(); root.zone = f[2]; root.menuOpen = false; }
            else if (f[1] === "menu" && f[2] === "none") root.menuOpen = false;
            else if (f[1] === "menu") {
                root.address = f[2];
                root.light = Qt.point(Number(f[3]), Number(f[4]));
                root.menuOpen = true;
            }
        }
    }
    Timer { id: fadeOut; interval: 160 }
    function act(args) {
        root.menuOpen = false;
        Quickshell.execDetached([root.tool].concat(args, root.address));
    }

    // Parts of the desktop, as fractions: x, y, width, height.
    readonly property var parts: ({
        left: [0, 0, 0.5, 1], right: [0.5, 0, 0.5, 1], top: [0, 0, 1, 0.5], bottom: [0, 0.5, 1, 0.5], max: [0, 0, 1, 1],
        tl: [0, 0, 0.5, 0.5], tr: [0.5, 0, 0.5, 0.5], bl: [0, 0.5, 0.5, 0.5], br: [0.5, 0.5, 0.5, 0.5]
    })

    LazyLoader {
        active: root.zone !== "none" || fadeOut.running
        PanelWindow {
            id: preview
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region { }
            WlrLayershell.namespace: "mactile"
            WlrLayershell.layer: WlrLayer.Overlay
            Rectangle {
                property var part: root.parts[root.zone] || part || [0, 0, 1, 1]
                readonly property real areaW: preview.width - 16
                readonly property real areaH: preview.height - 46
                x: 8 + part[0] * (areaW + 8)
                y: 38 + part[1] * (areaH + 8)
                width: part[2] === 1 ? areaW : (areaW - 8) / 2
                height: part[3] === 1 ? areaH : (areaH - 8) / 2
                radius: 14
                color: Qt.rgba(1, 1, 1, 0.16)
                border { width: 1.5; color: Qt.rgba(1, 1, 1, 0.45) }
                opacity: root.zone === "none" ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            }
        }
    }

    component Layout: Rectangle {
        id: tile
        property var shown: []
        property var args: []
        property string label
        width: 46; height: 34; radius: 7
        color: area.containsMouse ? "#0a84ff" : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: label
        readonly property color ink: area.containsMouse || root.dark ? "white" : "#1d1d1f"
        Rectangle {
            anchors.centerIn: parent
            width: 30; height: 21; radius: 4
            color: "transparent"
            border { width: 1.3; color: tile.ink }
            Repeater {
                model: tile.shown
                Rectangle {
                    required property string modelData
                    readonly property var part: root.parts[modelData]
                    x: 3 + part[0] * 24.6; y: 3 + part[1] * 15.6
                    width: part[2] * 24 - (part[2] < 1 ? 0.6 : 0); height: part[3] * 15 - (part[3] < 1 ? 0.6 : 0)
                    radius: 1.6
                    color: tile.ink
                }
            }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.act(tile.args) }
    }
    component Heading: Text {
        color: root.dark ? Qt.rgba(1, 1, 1, 0.6) : Qt.rgba(0, 0, 0, 0.55)
        font { family: "Inter"; pixelSize: 11; weight: Font.DemiBold }
        leftPadding: 8
    }

    LazyLoader {
        active: root.menuOpen
        PanelWindow {
            anchors { top: true; left: true }
            margins { left: Math.max(6, root.light.x - 24); top: root.light.y + 12 }
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: 204
            implicitHeight: menu.height + 16
            color: "transparent"
            WlrLayershell.namespace: "mactilemenu"
            WlrLayershell.layer: WlrLayer.Overlay
            Rectangle {
                anchors.fill: parent
                radius: 12
                color: root.dark ? Qt.rgba(0.15, 0.15, 0.16, 0.97) : Qt.rgba(0.96, 0.96, 0.97, 0.98)
                border { width: 1; color: root.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.14) }
                Column {
                    id: menu
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                    spacing: 4
                    Heading { text: "Move & Resize" }
                    Row {
                        Layout { label: "Left"; shown: ["left"]; args: ["snap", "left"] }
                        Layout { label: "Right"; shown: ["right"]; args: ["snap", "right"] }
                        Layout { label: "Top"; shown: ["top"]; args: ["snap", "top"] }
                        Layout { label: "Bottom"; shown: ["bottom"]; args: ["snap", "bottom"] }
                    }
                    Heading { text: "Fill & Arrange"; topPadding: 4 }
                    Row {
                        Layout { label: "Fill"; shown: ["max"]; args: ["snap", "max"] }
                        Layout { label: "Left & Right"; shown: ["left", "right"]; args: ["arrange", "two"] }
                        Layout { label: "Left & Quarters"; shown: ["left", "tr", "br"]; args: ["arrange", "three"] }
                        Layout { label: "Quarters"; shown: ["tl", "tr", "bl", "br"]; args: ["arrange", "four"] }
                    }
                }
            }
        }
    }
}
