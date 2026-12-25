// Force Quit Applications (Apple menu → Force Quit…): the open apps in a list, one of them can be ended the hard way.
import QtQuick
import Quickshell
import "I18n.js" as I18n
import "Fonts.js" as Fonts

Window {
    id: win
    required property var bar          // MacBar: palette, app list, forceQuitApp()
    property var apps: []
    property string sel: ""            // appId of the selected row
    property bool asking: false        // "Do you want to force … to quit?"
    readonly property var cur: { for (var i = 0; i < apps.length; i++) if (apps[i].appId === sel) return apps[i]; return null; }
    readonly property bool dark: bar.darkMode
    readonly property color fg: dark ? "#F5F5F7" : "#1D1D1F"
    readonly property color fg2: dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.5)

    title: "Force Quit Applications"
    width: 360; height: 380
    minimumWidth: width; maximumWidth: width; minimumHeight: height; maximumHeight: height
    visible: false
    color: dark ? "#1E1E20" : "#F2F2F7"

    function refresh() { apps = bar.swBuild(); if (!cur) { sel = apps.length > 0 ? apps[0].appId : ""; asking = false; } }
    function open() { sel = ""; asking = false; refresh(); visible = true; raise(); requestActivate(); }
    // windows open and close while the list is up
    Connections {
        target: win.visible ? win.bar : null
        function onGlassClientsChanged() { win.refresh(); }
        function onActiveTlChanged() { win.refresh(); }
    }

    component Btn: Rectangle {
        id: btn
        property string label: ""
        property bool main: false
        signal clicked()
        width: Math.max(84, lab.implicitWidth + 28); height: 28; radius: 14
        color: main ? win.bar.accent : (win.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08))
        opacity: enabled ? (ma.pressed ? 0.75 : 1) : 0.4
        Text { id: lab; anchors.centerIn: parent; text: btn.label; color: btn.main ? "white" : win.fg; font.family: Fonts.forWeight(Font.Normal, win.bar.fontFamily); font.pixelSize: 13 }
        MouseArea { id: ma; anchors.fill: parent; onClicked: btn.clicked() }
    }

    Item {
        anchors.fill: parent
        anchors.margins: 18
        focus: true
        Keys.onEscapePressed: { if (win.asking) win.asking = false; else win.visible = false; }
        Text {
            id: msg
            width: parent.width
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            text: win.asking && win.cur ? I18n.tr("Do you want to force “") + win.cur.name + I18n.tr("” to quit?") + "\n" + I18n.tr("You will lose any unsaved changes.")
                                        : I18n.tr("If an app doesn’t respond for a while, select its name and click Force Quit.")
            color: win.fg
            font.family: Fonts.forWeight(Font.Normal, win.bar.fontFamily); font.pixelSize: 13
        }
        Rectangle {
            anchors { top: msg.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: btns.top; bottomMargin: 14 }
            radius: 10
            color: win.dark ? "#2C2C2E" : "#FFFFFF"
            ListView {
                anchors.fill: parent
                anchors.margins: 5
                clip: true
                enabled: !win.asking
                boundsBehavior: Flickable.StopAtBounds
                model: win.apps
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool on: modelData.appId === win.sel
                    width: ListView.view.width; height: 32; radius: 7
                    color: on ? win.bar.accent : "transparent"
                    Image { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; sourceSize: Qt.size(40, 40); source: win.bar.swIcon(row.modelData) }
                    Text {
                        x: 36; width: parent.width - 44
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: row.modelData.name
                        color: row.on ? "white" : win.fg
                        font.family: Fonts.forWeight(Font.Normal, win.bar.fontFamily); font.pixelSize: 13
                    }
                    MouseArea { anchors.fill: parent; onClicked: win.sel = row.modelData.appId }
                }
            }
        }
        Row {
            id: btns
            anchors { right: parent.right; bottom: parent.bottom }
            spacing: 8
            Btn { visible: win.asking; label: I18n.tr("Cancel"); onClicked: win.asking = false }
            Btn {
                main: true
                enabled: win.cur !== null
                label: I18n.tr("Force Quit")
                onClicked: {
                    if (!win.asking) { win.asking = true; return; }
                    win.asking = false;
                    win.bar.forceQuitApp(win.cur);
                }
            }
        }
    }
}
