// SideWidgets: the fixed column at the top left of the desktop: clock, system facts from fastfetch, coming calendar events.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland

Scope {
    id: root
    readonly property string linkFile: Quickshell.env("HOME") + "/.config/macbar/calendar-link"
    property string osLogo: ""
    property var facts: []          // [{ key, value }]
    property var days: []           // [{ date, events: [{ title, allDay, start, end }] }]
    property bool connected: false

    SystemClock { id: clock; precision: SystemClock.Seconds }

    Process {
        id: fetchProc
        command: ["fastfetch", "-c", "none", "--pipe", "--logo", "none", "-s", "OS:Kernel:WM:CPU:Memory:Disk:Uptime"]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = [], lines = text.split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var at = lines[i].indexOf(": ");
                    if (at > 0) out.push({ key: lines[i].slice(0, at).replace(/ \(.*/, "").replace("Window Manager", "WM"), value: root.brief(lines[i].slice(at + 2)) });
                }
                if (out.length) root.facts = out;
            }
        }
    }
    Process {
        id: agendaProc
        command: ["timeout", "60", "python3", Quickshell.shellPath("assets/agenda.py"), root.linkFile]
        stdout: StdioCollector {
            onStreamFinished: {
                try { var o = JSON.parse(text); root.connected = o.connected; root.days = o.days; } catch (err) { }   // keep the last list
            }
        }
    }
    Timer { interval: 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: fetchProc.running = true }
    Timer { interval: 600000; running: true; repeat: true; triggeredOnStart: true; onTriggered: agendaProc.running = true }
    FileView { path: root.linkFile; printErrors: false; watchChanges: true; onFileChanged: agendaProc.running = true }

    // The card is narrow: "2.83 GiB / 14.84 GiB (19%)" becomes "2.8 / 14.8 GiB", "2 hours, 15 mins" becomes "2h 15m".
    function brief(value) {
        return value.replace(/ (@|\(|- |x86_64).*/, "").replace(/^(Linux|AMD|Intel) /, "").replace(/(\d+\.\d)\d*( GiB)/g, "$1$2").replace(" GiB /", " /")
            .replace(/ days?/, "d").replace(/ hours?/, "h").replace(/ mins?/, "m").replace(/,/g, "");
    }
    function dayName(iso) {
        var d = new Date(iso + "T00:00:00");
        return Qt.formatDate(d, "dddd, MMM d").toUpperCase();
    }
    function hour(iso) { return Qt.formatTime(new Date(iso), "h:mm AP"); }
    // Rows that fit: a heading per day, today always first.
    readonly property var rows: {
        var today = Qt.formatDate(clock.date, "yyyy-MM-dd"), out = [{ day: dayName(today) }], left = 6;
        if (days.length === 0 || days[0].date !== today) out.push({ note: "No Events Today" });
        for (var i = 0; i < days.length && left > 0; i++) {
            if (days[i].date !== today) out.push({ day: dayName(days[i].date) });
            for (var j = 0; j < days[i].events.length && left > 0; j++, left--) out.push({ event: days[i].events[j] });
        }
        return out;
    }

    component Card: Rectangle {
        width: 264
        radius: 22
        color: Qt.rgba(0.015, 0.015, 0.02, UPower.onBattery ? 0.82 : 0.58)   // no blur on battery (katana_mac.lua), so denser
        border { width: 1; color: Qt.rgba(1, 1, 1, 0.13) }
    }
    component Label: Text {
        color: "white"
        font.family: "Inter"
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    Variants {
        model: Quickshell.screens.slice(0, 1)
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; left: true }
            margins { top: 12; left: 14 }
            implicitWidth: 264
            implicitHeight: Math.ceil(column.height) + 1
            color: "transparent"
            WlrLayershell.namespace: "macsidewidgets"
            WlrLayershell.layer: WlrLayer.Bottom

            Column {
                id: column
                spacing: 12

                Card {
                    height: 112
                    Row {
                        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 12 }
                        spacing: 16
                        Repeater {
                            model: ["h", "mm", "ss"]
                            Label {
                                    required property string modelData
                                    text: modelData === "h" ? String(clock.hours % 12 || 12) : Qt.formatTime(clock.date, modelData)
                                    color: modelData === "ss" ? Qt.rgba(1, 1, 1, 0.45) : "white"
                                    font { family: "Inter Display"; pixelSize: 58; weight: Font.Light; letterSpacing: -1; features: ({ "tnum": 1 }) }
                            }
                        }
                    }
                    Label {
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 }
                        text: Qt.formatDate(clock.date, "dddd, MMMM d")
                        color: Qt.rgba(1, 1, 1, 0.72)
                        font { pixelSize: 13; weight: Font.Medium }
                    }
                }

                Card {
                    height: facts.height + 28
                    Image {
                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                        width: 70; height: 77
                        sourceSize { width: 210; height: 231 }
                        fillMode: Image.PreserveAspectFit
                        source: root.osLogo
                    }
                    Column {
                        id: facts
                        anchors { left: parent.left; leftMargin: 94; right: parent.right; rightMargin: 12; top: parent.top; topMargin: 14 }
                        spacing: 4
                        Repeater {
                            model: root.facts
                            Row {
                                required property var modelData
                                Label { width: 50; text: parent.modelData.key; font { pixelSize: 11; weight: Font.Bold } }
                                Label { width: facts.width - 50; text: parent.modelData.value; color: Qt.rgba(1, 1, 1, 0.72); font.pixelSize: 11 }
                            }
                        }
                    }
                }

                Card {
                    height: agenda.height + 28
                    Column {
                        id: agenda
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                        spacing: 6
                        Repeater {
                            model: root.connected ? root.rows : []
                            Loader {
                                id: entry
                                required property var modelData
                                width: agenda.width
                                sourceComponent: modelData.event ? eventRow : textRow
                                Component {
                                    id: textRow
                                    Label {
                                        text: entry.modelData.day || entry.modelData.note
                                        color: entry.modelData.day ? Qt.rgba(1, 1, 1, 0.62) : "white"
                                        font { pixelSize: entry.modelData.day ? 10 : 12; weight: Font.DemiBold }
                                    }
                                }
                                Component {
                                    id: eventRow
                                    Rectangle {
                                        readonly property var event: entry.modelData.event
                                        height: event.allDay ? 22 : 34
                                        radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.14)
                                        Rectangle { x: 5; y: 5; width: 3; height: parent.height - 10; radius: 1.5; color: "white" }
                                        Label {
                                            x: 15; width: parent.width - 90
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: event.title
                                            font { pixelSize: 12; weight: Font.DemiBold }
                                        }
                                        Label {
                                            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                            horizontalAlignment: Text.AlignRight
                                            text: event.allDay ? "all-day" : root.hour(event.start) + "\n" + root.hour(event.end)
                                            color: Qt.rgba(1, 1, 1, 0.72)
                                            font.pixelSize: 10
                                        }
                                    }
                                }
                            }
                        }
                        Label {
                            visible: !root.connected
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Google Calendar\nClick to connect"
                            lineHeight: 1.25
                            font { pixelSize: 12; weight: Font.DemiBold }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(root.connected ? ["xdg-open", "https://calendar.google.com/"]
                            : ["kitty", "--title", "Connect Google Calendar", Quickshell.shellPath("assets/calendar-link"), root.linkFile])
                    }
                }
            }
        }
    }
}
