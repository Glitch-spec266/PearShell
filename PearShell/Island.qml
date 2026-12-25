// Island: a Dynamic Island in the middle of the menu bar: music, timer, notifications, ringing alarms and short status alerts.
// Behaviour inspired by lunanoir21/quickshell-dynamic-island (MIT); the notch look by macnotch.web.app (ideas only, no code).
// The white dot next to the desktop numbers opens its menu: apps ranked by use, player, timers, stay awake, next event
// (also  qs -c PearShell ipc call island toggle).
//
// It costs nothing while there is nothing to show: no surface is mapped, and nothing here polls. Everything comes from data the
// shell already has (MPRIS, UPower, PipeWire, the notification daemon in MacBar, the timer in ClockApp).
// Glass on mains power (the compositor blurs behind it), solid black on battery, where blur is off anyway.
// Settings → Notifications → Dynamic Island, or "islandEnabled" in ~/.config/macbar/settings.json.
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland
import Quickshell.Widgets
import "I18n.js" as I18n
import "Fonts.js" as Fonts
import "IslandLogic.js" as Logic

Scope {
    id: root
    required property var bar
    required property var clock
    property var agenda: []                         // the days of SideWidgets' calendar card
    property real openedAt: 0
    readonly property bool on: bar.islandEnabled

    // ── what is going on ──
    readonly property var player: bar.player
    readonly property bool playing: on && player !== null && player.isPlaying && player.trackTitle !== ""
    property bool lingering: false                  // paused a moment ago: stays, so it can be resumed from here
    onPlayingChanged: { if (playing) { linger.stop(); lingering = false; } else if (on && player !== null) { lingering = true; linger.restart(); } }
    Timer { id: linger; interval: 8000; onTriggered: root.lingering = false }
    readonly property bool hasTrack: player !== null && player.trackTitle !== ""
    readonly property bool music: hasTrack && (playing || lingering || (hovered && view === "live"))
    readonly property bool timing: on && clock.timerActive

    property var alert: null
    Timer { id: alertEnd; interval: 3500; onTriggered: root.alert = null }
    readonly property var status: ({ battery: bar.hasBattery && bar.batPct > 0, charging: bar.charging, pct: bar.batPct,
                                     mic: bar.privacy.mic, cam: bar.privacy.cam, share: bar.privacy.share })
    property var lastStatus: null
    onStatusChanged: {
        var a = on ? Logic.alertFor(lastStatus, status) : null;
        lastStatus = status;
        if (a) { lastAlert = a; alert = a; alertEnd.restart(); }
    }

    // over a full-screen window only an alarm shows; notifications wait until it is gone
    readonly property bool covered: Hyprland.focusedMonitor !== null && Hyprland.focusedMonitor.activeWorkspace !== null && Hyprland.focusedMonitor.activeWorkspace.hasFullscreen
    readonly property var ringing: on && clock.appEnabled ? clock.ringing : null
    property var lastRing: ({ kind: "timer", label: "", time: "" })          // what the page still says while it closes
    property var lastAlert: ({ title: "", detail: "", color: "white" })
    onRingingChanged: if (ringing) lastRing = ringing
    readonly property string view: Logic.view({ ringing: ringing !== null, menu: on && bar.islandMenu, notifs: covered ? 0 : bar.islandNotifs.count, alert: covered ? null : alert,
                                                timer: timing && !covered, music: (playing || lingering || held) && !covered })
    property bool hovered: false
    readonly property bool held: hovered && player !== null      // never taken away from under the pointer
    Connections { target: root.bar; function onIslandEnabledChanged() { root.bar.islandMenu = false; } }
    IpcHandler { target: "island"; function toggle(): void { root.bar.islandMenu = !root.bar.islandMenu; } }
    readonly property bool open: view === "notif" || view === "ring" || (view === "live" && hovered)

    // the compositor's blur behind the glass; a config reload drops the rule
    function registerRule() {
        Quickshell.execDetached(["hyprctl", "eval", 'hl.layer_rule({ name = "macisland", match = { namespace = "macisland" }, blur = true, ignore_alpha = 0.3, no_anim = true })']);
    }
    Component.onCompleted: registerRule()
    Timer { id: ruleReload; interval: 400; onTriggered: root.registerRule() }
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (event.name === "configreloaded") ruleReload.restart(); }
    }

    QtObject {
        id: pal
        readonly property color fg: "white"
        readonly property color fg2: Qt.rgba(1, 1, 1, 0.62)
        readonly property color btnOff: Qt.rgba(1, 1, 1, 0.14)
        readonly property color btnHover: Qt.rgba(1, 1, 1, 0.24)
        readonly property color accent: root.bar.accent
        readonly property string fam: root.bar.fontFamily
    }
    component Label: Text {
        textFormat: Text.PlainText
        color: pal.fg
        elide: Text.ElideRight
        font.family: Fonts.forWeight(Font.DemiBold, pal.fam)
        font.pixelSize: 13
        font.weight: Font.DemiBold
    }
    component Pill: Rectangle {
        id: pill
        property string text: ""
        property bool strong: false
        signal clicked()
        width: Math.max(72, pillText.implicitWidth + 24); height: 28; radius: 14
        color: strong ? "#FF9F0A" : (pma.containsMouse ? pal.btnHover : pal.btnOff)
        Label { id: pillText; anchors.centerIn: parent; text: pill.text; color: pill.strong ? "black" : pal.fg }
        MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pill.clicked() }
    }
    component Btn: Item {
        id: btn
        property string kind: "play"
        property bool can: true
        signal clicked()
        width: 34; height: 34
        opacity: can ? (bma.pressed ? 0.5 : 1) : 0.35
        PlayerGlyph { anchors.centerIn: parent; width: 18; height: 16; kind: btn.kind; col: pal.fg }
        MouseArea { id: bma; anchors.fill: parent; enabled: btn.can; cursorShape: Qt.PointingHandCursor; onClicked: btn.clicked() }
    }
    component Art: ClippingRectangle {
        color: pal.btnOff
        Image {
            anchors.fill: parent
            source: root.player ? root.player.trackArtUrl : ""
            sourceSize: Qt.size(112, 112)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    component Player: Item {
        id: pl
        property bool seen: false
        width: parent ? parent.width : 0; height: 84
        Art { id: art; width: 56; height: 56; radius: 12 }
        Column {
            anchors { left: art.right; leftMargin: 12; right: buttons.left; rightMargin: 8; verticalCenter: art.verticalCenter }
            spacing: 2
            Label { width: parent.width; text: root.player ? root.player.trackTitle : ""; font.pixelSize: 14 }
            Label { width: parent.width; text: root.player ? root.player.trackArtist : ""; color: pal.fg2 }
        }
        Row {
            id: buttons
            anchors { right: parent.right; verticalCenter: art.verticalCenter }
            Btn { kind: "prev"; can: root.player !== null && root.player.canGoPrevious; onClicked: root.player.previous() }
            Btn { kind: root.player !== null && root.player.isPlaying ? "pause" : "play"; can: root.player !== null && root.player.canTogglePlaying; onClicked: root.player.togglePlaying() }
            Btn { kind: "next"; can: root.player !== null && root.player.canGoNext; onClicked: root.player.next() }
        }
        Rectangle {
            y: 72; width: parent.width; height: 4; radius: 2
            color: pal.btnOff
            Rectangle {
                width: parent.width * (root.player ? Logic.progress(root.player.position, root.player.length) : 0)
                height: 4; radius: 2; color: pal.fg
            }
        }
        // MPRIS does not announce the position: ask once a second, only while the bar can be seen
        Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: pl.seen && pl.visible && root.playing; onTriggered: root.player.positionChanged() }
    }
    component TimerRow: Item {
        width: parent ? parent.width : 0; height: 32
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: root.clock.fmtDur(root.clock.timerLeft()); color: "#FF9F0A"
            font.pixelSize: 24; font.features: ({ "tnum": 1 })
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 8
            Pill { text: I18n.tr("Cancel"); onClicked: root.clock.cancelTimer() }
            Pill {
                readonly property bool runs: root.clock.timer.state === "running"
                text: I18n.tr(runs ? "Pause" : "Resume"); strong: true
                onClicked: runs ? root.clock.pauseTimer() : root.clock.resumeTimer()
            }
        }
    }

    LazyLoader {
        active: root.view !== "" || leave.running
        PanelWindow {
            id: win
            screen: {
                var n = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "", s = Quickshell.screens;
                for (var i = 0; i < s.length; i++) if (s[i].name === n) return s[i];
                return s[0];
            }
            anchors.top: true
            implicitWidth: 400
            implicitHeight: 440
            // the menu takes the keyboard; a click anywhere else closes it
            WlrLayershell.keyboardFocus: root.view === "menu" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            HyprlandFocusGrab { windows: [win]; active: root.view === "menu"; onCleared: root.bar.islandMenu = false }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "macisland"
            WlrLayershell.layer: WlrLayer.Overlay        // the menu bar's own surface covers this place on Top
            mask: Region { item: shape }

            // the notch: grows out of the screen's top edge, with two small curves ("ears") where it leaves it
            Shape {
                id: outline
                anchors.fill: parent
                opacity: shape.opacity
                preferredRendererType: Shape.CurveRenderer
                readonly property real open: Math.max(0, Math.min(1, (shape.height - shape.small) / 60))
                readonly property real ear: 6 + 8 * open
                readonly property real r: Math.min(shape.height / 2, 11 + 13 * open)
                readonly property real l: shape.x
                readonly property real e: shape.x + shape.width
                readonly property real b: shape.height
                ShapePath {
                    fillColor: UPower.onBattery ? "black" : Qt.rgba(0.015, 0.015, 0.02, 0.62)
                    strokeColor: UPower.onBattery ? "transparent" : Qt.rgba(1, 1, 1, 0.13)
                    strokeWidth: 1
                    startX: outline.l - outline.ear; startY: 0
                    PathQuad { x: outline.l; y: outline.ear; controlX: outline.l; controlY: 0 }
                    PathLine { x: outline.l; y: outline.b - outline.r }
                    PathArc { x: outline.l + outline.r; y: outline.b; radiusX: outline.r; radiusY: outline.r; direction: PathArc.Counterclockwise }
                    PathLine { x: outline.e - outline.r; y: outline.b }
                    PathArc { x: outline.e; y: outline.b - outline.r; radiusX: outline.r; radiusY: outline.r; direction: PathArc.Counterclockwise }
                    PathLine { x: outline.e; y: outline.ear }
                    PathQuad { x: outline.e + outline.ear; y: 0; controlX: outline.e; controlY: 0 }
                }
            }
            Item {
                id: shape
                // while it leaves, the last content shrinks with it
                property string shown: ""
                Binding on shown { when: root.view !== ""; value: root.view; restoreMode: Binding.RestoreNone }
                readonly property Item page: shown === "ring" ? ringPage : shown === "menu" ? menuPage : shown === "notif" ? notifPage : shown === "alert" ? alertPage : (root.open ? livePage : compactPage)
                readonly property real small: root.bar.barH

                Spring { id: sw; target: root.view === "" ? shape.small : shape.page.width; response: 0.34; damping: 0.82; epsilon: 0.3; animated: !root.bar.reduceMotion }
                Spring { id: sh; target: root.view === "" ? shape.small : shape.page.height; response: 0.34; damping: 0.86; epsilon: 0.3; animated: !root.bar.reduceMotion }
                anchors.horizontalCenter: parent.horizontalCenter
                width: sw.value
                height: sh.value
                clip: true
                opacity: root.view === "" ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 180 } }
                HoverHandler { onHoveredChanged: root.hovered = hovered }
                Component.onDestruction: root.hovered = false

                component Page: Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    opacity: shape.page === this ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }

                // ── small: cover and title, the timer, or both ──
                Page {
                    id: compactPage
                    width: Math.max(150, row.width + 28); height: shape.small
                    Row {
                        id: row
                        anchors.centerIn: parent
                        spacing: 8
                        Art { visible: root.music; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; radius: 5 }
                        Label { visible: root.music; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 180); text: root.player ? root.player.trackTitle : "" }
                        Label { visible: root.timing; anchors.verticalCenter: parent.verticalCenter; text: root.clock.fmtDur(root.clock.timerLeft()); color: "#FF9F0A"; font.features: ({ "tnum": 1 }) }
                    }
                }

                // ── a short status alert ──
                Page {
                    id: alertPage
                    width: Math.max(150, arow.width + 32); height: shape.small
                    Row {
                        id: arow
                        anchors.centerIn: parent
                        spacing: 8
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: root.lastAlert.color }
                        Label { anchors.verticalCenter: parent.verticalCenter; text: I18n.tr(root.lastAlert.title) }
                        Label { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 180); text: root.lastAlert.detail; color: pal.fg2 }
                    }
                }

                // ── open: the player and the timer; a click opens the menu ──
                Page {
                    id: livePage
                    width: 360; height: col.height + 28
                    TapHandler { onTapped: root.bar.islandMenu = true }
                    Column {
                        id: col
                        x: 16; y: 14
                        width: parent.width - 32
                        spacing: 12
                        Player { visible: root.music; seen: livePage.visible }
                        TimerRow { visible: root.timing }
                    }
                }

                // ── the menu (the white dot in the menu bar): apps, player, timers, stay awake, next event ──
                Page {
                    id: menuPage
                    width: 380; height: menuCol.height + 28
                    property int sel: 0
                    readonly property var apps: (search.text.trim() !== "" ? root.bar.searchApps(search.text) : root.bar.appSections[0].apps).slice(0, 6)
                    function launch(e) { if (!e) return; root.bar.islandMenu = false; root.bar.launchApp(e); }
                    onVisibleChanged: if (visible) { search.text = ""; sel = 0; search.forceActiveFocus(); root.openedAt = Date.now(); }
                    Column {
                        id: menuCol
                        x: 16; y: 14
                        width: parent.width - 32
                        spacing: 12
                        Rectangle {
                            width: parent.width; height: 34; radius: 17
                            color: pal.btnOff
                            Label { x: 14; anchors.verticalCenter: parent.verticalCenter; visible: search.text === ""; text: I18n.tr("Search apps"); color: pal.fg2 }
                            TextInput {
                                id: search
                                x: 14; width: parent.width - 28; anchors.verticalCenter: parent.verticalCenter
                                color: pal.fg; selectionColor: pal.accent; clip: true
                                font.family: pal.fam; font.pixelSize: 14
                                onTextChanged: menuPage.sel = 0
                                Keys.onEscapePressed: root.bar.islandMenu = false
                                Keys.onTabPressed: menuPage.sel = (menuPage.sel + 1) % Math.max(1, menuPage.apps.length)
                                Keys.onBacktabPressed: menuPage.sel = (menuPage.sel + menuPage.apps.length - 1) % Math.max(1, menuPage.apps.length)
                                onAccepted: menuPage.launch(menuPage.apps[menuPage.sel])
                            }
                        }
                        Row {
                            height: 70
                            Repeater {
                                model: menuPage.apps
                                delegate: Rectangle {
                                    id: app
                                    required property var modelData
                                    required property int index
                                    width: 58; height: 70; radius: 14
                                    color: index === menuPage.sel ? pal.btnOff : "transparent"
                                    Image {
                                        anchors.horizontalCenter: parent.horizontalCenter; y: 8
                                        width: 36; height: 36
                                        source: root.bar.iconSrc(app.modelData.icon)
                                        sourceSize: Qt.size(72, 72)
                                        asynchronous: true
                                    }
                                    Label { x: 4; y: 50; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; text: app.modelData.name; font.pixelSize: 10 }
                                    MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onEntered: menuPage.sel = app.index; onClicked: menuPage.launch(app.modelData) }
                                }
                            }
                            Label { visible: menuPage.apps.length === 0; height: 70; verticalAlignment: Text.AlignVCenter; text: I18n.tr("No Results"); color: pal.fg2 }
                        }
                        Player { visible: root.hasTrack; seen: menuPage.visible }
                        TimerRow { visible: root.timing }
                        Row {
                            spacing: 8
                            Repeater {
                                model: root.timing ? [] : [5, 10, 25]
                                delegate: Pill { required property int modelData; text: modelData + " min"; onClicked: { root.bar.islandMenu = false; root.clock.startTimer(modelData * 60000, ""); } }
                            }
                            Pill { text: I18n.tr("Stay Awake"); strong: root.bar.keepAwake; onClicked: root.bar.keepAwake = !root.bar.keepAwake }
                        }
                        Label {
                            readonly property var next: menuPage.visible ? Logic.nextEvent(root.agenda, root.openedAt) : null
                            visible: next !== null
                            width: parent.width
                            text: next ? Qt.formatDateTime(new Date(next.start), "ddd h:mm AP") + "   " + next.title : ""
                            color: pal.fg2
                        }
                    }
                }

                // ── an alarm or a finished timer ──
                Page {
                    id: ringPage
                    width: 360; height: 60
                    Column {
                        x: 18; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 36 - ringButtons.width - 10
                        Label { width: parent.width; text: root.lastRing.kind === "timer" && root.lastRing.label === "Timer" ? I18n.tr("Timer") : root.lastRing.label; font.pixelSize: 14 }
                        Label { width: parent.width; text: root.lastRing.time; color: pal.fg2 }
                    }
                    Row {
                        id: ringButtons
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        Pill {
                            text: I18n.tr(root.lastRing.kind === "timer" ? "Repeat" : "Snooze")
                            onClicked: root.lastRing.kind === "timer" ? root.clock.repeatTimer() : root.clock.snooze()
                        }
                        Pill { text: I18n.tr("Stop"); strong: true; onClicked: root.clock.stopRing() }
                    }
                }

                // ── notifications: the newest one, the rest wait behind it ──
                Page {
                    id: notifPage
                    property real cardH: 74
                    width: 380; height: cardH
                    Repeater {
                        model: root.bar.islandNotifs
                        delegate: MacBar.NotifBody {
                            id: card
                            required property int index
                            required property int nid
                            required property real time
                            required property int life
                            required app
                            required summary
                            required body
                            required icon
                            required urgency
                            t: pal
                            host: root.bar
                            stamp: time; nowMs: time
                            width: notifPage.width
                            visible: index === 0
                            showClose: root.hovered
                            onCloseClicked: root.bar.notifToastRemove(nid)
                            Binding { target: notifPage; property: "cardH"; value: card.height; when: card.index === 0; restoreMode: Binding.RestoreNone }
                            TapHandler { onTapped: root.bar.notifActivate(card.nid) }
                            Timer {
                                interval: Logic.notifLife(card.life, card.urgency === 2)
                                running: card.index === 0 && interval > 0 && !root.hovered && root.view === "notif"
                                onTriggered: root.bar.notifToastRemove(card.nid)
                            }
                        }
                    }
                }
            }
        }
    }
    // keeps the surface for the closing animation
    Timer { id: leave; interval: 450 }
    onViewChanged: if (view === "") leave.restart(); else leave.stop()
}
