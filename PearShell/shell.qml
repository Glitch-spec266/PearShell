// macbar + macdock in ONE Quickshell process.
//
// Install (everything together in one config):
//   ~/.config/quickshell/macbar/shell.qml       (this file)
//   ~/.config/quickshell/macbar/MacBar.qml      (the menu bar)
//   ~/.config/quickshell/macbar/MacDock.qml     (the Dock)
//   ~/.config/quickshell/macbar/liquidglass.frag
// Run:  qs -c macbar        (remove your separate `qs -c macdock` autostart)
//
// Settings stay where they were: ~/.config/macbar/settings.json and ~/.config/macdock/settings.json (+ pinned.json).
// Layer namespaces are unchanged ("macbar" / "macdock"), so your existing layerrule / windowrule lines keep working.
// The Spotlight IPC bind is unchanged:  qs -c PearShell ipc call spotlight toggle
//
// What is shared now (this is where the memory saving comes from):
//   * one Quickshell / Qt process instead of two,
//   * one window-geometry feed for both Liquid Glass backdrops (it only runs while one of them needs it and something can move),
//   * one wallpaper lookup, and the wallpaper image is decoded once (Qt shares identical images inside a process).

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "CaptureGate.js" as CaptureGate
import "HubLogic.js" as Logic

ShellRoot {
    // The UI font ("Open Runde") ships with PearShell: registered here, first, so every Text below can use it
    // without installing anything. (The installer also copies it to ~/.local/share/fonts.)
    FontLoader { id: uiFontLoader; source: Qt.resolvedUrl("assets/fonts/OpenRunde-Regular.otf") }
    FontLoader { id: uiBoldFontLoader; source: Qt.resolvedUrl("assets/fonts/OpenRunde-Semibold.otf") }

    Scope {
        id: sharedHub

        property var monData: []
        property var glassClients: []
        property var wallpaperMap: ({})
        readonly property string boldFontFamily: uiBoldFontLoader.status === FontLoader.Ready ? uiBoldFontLoader.name : "Open Runde Semibold"

        // the single settings window lives in MacDock.qml; everything else reaches it through here
        property var bar: macBar
        property var dock: macDock
        property var mission: missionControl
        property var widgets: macWidgets
        property var desktop: desktopIcons
        property var clock: clockApp
        property var about: aboutApp
        property var decor: decorLoader.item         // null when the host's compositor draws the title bars ("windowControls": false)
        function openSettings(pane) { macDock.openPrefs(pane); }

        // ── what the host desktop provides (~/.config/macbar/settings.json; without these keys everything works as upstream) ──
        //   "externalWallpaper": true      never start or ask a wallpaper daemon; the picture in use is "wallpaperPath" in the same file
        //   "wallpaperCommand": ["cmd"…]   run with the picture's path appended when a picture is picked (needs externalWallpaper)
        //   "windowControls": false        no titlebars from PearShell: the compositor draws them
        //   "lockCommand": ["cmd"…]        locks the screen instead of PearLock (read by PearLock/lock-via-ipc.sh as well)
        FileView {
            id: hostFile
            path: Quickshell.env("HOME") + "/.config/macbar/settings.json"
            blockLoading: true                       // known before anything is built from it
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
        }
        property var hostLast: ({ v: null })         // plain bookkeeping: mutated inside the binding WITHOUT notifying
        readonly property var host: {
            var h = Logic.parseHost(hostFile.text(), hostLast.v);
            hostLast.v = h;
            return h;
        }
        readonly property bool externalWallpaper: host.externalWallpaper
        readonly property string externalWallpaperPath: host.externalWallpaper ? host.wallpaperPath : ""
        readonly property bool windowControls: host.windowControls
        // for MacBar.saveSettings(): it writes the whole file from its own keys, which would drop the ones above
        function withHostKeys(o) { return Logic.withHostKeys(o, host); }

        // the file is the truth: both glasses take the picture from it, whatever they had saved themselves
        function syncWallpaper() {
            if (!externalWallpaper) return;
            wallpaperMap = externalWallpaperPath !== "" ? { "wallpaper.default": externalWallpaperPath } : {};
            if (externalWallpaperPath === "") return;
            macBar.wallpaperPath = externalWallpaperPath;
            macDock.wallpaperPath = externalWallpaperPath;
        }
        onExternalWallpaperPathChanged: Qt.callLater(syncWallpaper)
        onExternalWallpaperChanged: { Qt.callLater(syncWallpaper); if (!externalWallpaper) refreshWallpaper(); }
        Connections {
            target: macDock                          // its own settings file, read a little later, still holds an older picture
            function onWallpaperPathChanged() { if (sharedHub.externalWallpaper) Qt.callLater(sharedHub.syncWallpaper); }
        }
        // A picture was picked. True = the host takes care of it, the caller must not touch any wallpaper daemon.
        function setWallpaper(path) {
            if (!externalWallpaper) return false;
            if (host.wallpaperCommand) launch(host.wallpaperCommand.concat([String(path)]));
            else console.log("[pearshell] externalWallpaper is on but wallpaperCommand is not set: the picture was not changed");
            return true;
        }

        // ── starting programs ──
        // Every app goes through here (argument array, optional working directory): see assets/launch.sh for why.
        readonly property string launchScript: decodeURIComponent(String(Qt.resolvedUrl("assets/launch.sh")).replace(/^file:\/\//, ""))
        function launch(argv, dir) {
            var a = Logic.argv(Array.prototype.slice.call(argv || []));
            if (!a) { console.log("[pearshell] launch: not an argument array"); return false; }
            Quickshell.execDetached(["bash", launchScript, dir ? String(dir) : ""].concat(a));
            return true;
        }
        function lockScreen() {
            if (host.lockCommand) launch(host.lockCommand);
            else Quickshell.execDetached(["sh", Quickshell.env("HOME") + "/.config/quickshell/PearLock/lock-via-ipc.sh"]);
        }

        // set by MacBar / MacDock (Binding elements) when their glass needs live data
        property bool barWantsGeo: false
        property bool dockWantsGeo: false
        property bool decorWantsGeo: false          // the window titlebars (WindowDecor.qml) follow the windows from the same feed
        readonly property bool anyWantsGeo: barWantsGeo || dockWantsGeo || decorWantsGeo

        // ── minimise / hide, the macOS way ──
        // ⌘M, the amber light and Window → Minimize park a window on the special workspace "minimized" (⌘H: "hidden").
        // Bringing one back must put it on the desktop you are on, in front, NOT open that special workspace on top of everything
        // (that is what plain focus / activate did: the window came back inside an overlay, above every other window).
        function toplevelOf(addr) {
            var ts = Hyprland.toplevels.values, a = Logic.safeAddr(addr);
            for (var i = 0; a !== "" && i < ts.length; i++) if (Logic.safeAddr(ts[i].address) === a) return ts[i];
            return null;
        }
        function hyprOf(tl) {
            if (!tl) return null;
            var ts = Hyprland.toplevels.values;
            for (var i = 0; i < ts.length; i++) if (ts[i].wayland === tl) return ts[i];
            return null;
        }
        function wsNameOf(h) {
            if (!h) return "";
            if (h.workspace && h.workspace.name) return String(h.workspace.name);
            var o = h.lastIpcObject;
            return (o && o.workspace && o.workspace.name) ? String(o.workspace.name) : "";
        }
        // on the desktop in front? Minimised and hidden windows belong to every desktop: they come back to whichever is in front.
        function onThisDesktop(tl) {
            var name = wsNameOf(hyprOf(tl)), cur = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.activeWorkspace : null;
            return !cur || name === "" || name === String(cur.name) || Logic.isTuckedName(name);
        }
        function isTucked(tl) { return Logic.isTuckedName(wsNameOf(hyprOf(tl))); }
        // focus + raise a window; a minimised / hidden one first comes back to the current desktop
        function showWindow(addr) {
            var a = Logic.safeAddr(addr), sel = 'window = "address:' + a + '"';
            if (a === "") return;                    // it comes from IPC too, and ends up in Lua source
            var lua = 'local w = hl.get_window("address:' + a + '"); if not w then return end; '
                + 'local ws = w.workspace; '
                + 'if ws and ws.special and (ws.name == "special:minimized" or ws.name == "special:hidden") then '
                +   'local cur = hl.get_active_workspace(); '
                +   'if cur then hl.dispatch(hl.dsp.window.move({ workspace = tostring(cur.id), follow = false, ' + sel + ' })) end; '
                +   'local sp = hl.get_active_special_workspace(); '
                +   'if sp and sp.name == ws.name then hl.dispatch(hl.dsp.workspace.toggle_special(string.sub(ws.name, 9))) end '
                + 'end; '
                + 'hl.dispatch(hl.dsp.focus({ ' + sel + ' })); hl.dispatch(hl.dsp.window.bring_to_top())';
            Quickshell.execDetached(["hyprctl", "eval", lua]);
        }
        // the same for a Wayland toplevel (Dock, switcher); false when Hyprland does not know it
        function showToplevel(tl) {
            var h = hyprOf(tl);
            if (!h) return false;
            showWindow(h.address);
            return true;
        }
        // Window → Show Minimized / Hidden Windows: every one of them comes back to this desktop
        function restoreAll(name) {
            var lua = 'local cur = hl.get_active_workspace(); if not cur then return end; '
                + 'for _, w in ipairs(hl.get_windows()) do '
                +   'if w.workspace and w.workspace.name == "special:' + name + '" then '
                +     'hl.dispatch(hl.dsp.window.move({ workspace = tostring(cur.id), follow = false, window = "address:" .. w.address })) '
                +   'end '
                + 'end; '
                + 'local sp = hl.get_active_special_workspace(); '
                + 'if sp and sp.name == "special:' + name + '" then hl.dispatch(hl.dsp.workspace.toggle_special("' + name + '")) end';
            Quickshell.execDetached(["hyprctl", "eval", lua]);
        }

        // ── the genie: minimise the focused window, bring back the last one (IPC "window", title bar buttons) ──
        // One effect at a time: MinimizeFx loses a job that is replaced before its picture has arrived, so the rest wait here.
        property var minimized: []                   // addresses, the most recently minimised last
        property var fxQueue: []
        function fxRun(job) { fxQueue = fxQueue.concat([job]); fxNext(); }
        function fxNext() {
            if (minimizeFx.busy || fxQueue.length === 0) return;
            var job = fxQueue[0];
            fxQueue = fxQueue.slice(1);
            job();
            if (fxQueue.length > 0) Qt.callLater(fxNext);
        }
        // where the window is (global coordinates); onto = the monitor it is about to be moved to
        function winRect(addr, onto) {
            var h = toplevelOf(addr), o = h ? h.lastIpcObject : null, m = h ? h.monitor : null;
            if (!o || !o.at || !o.size) return { x: 0, y: 0, width: 1, height: 1 };
            var dx = m && onto ? onto.x - m.x : 0, dy = m && onto ? onto.y - m.y : 0;
            return { x: o.at[0] + dx, y: o.at[1] + dy, width: o.size[0], height: o.size[1] };
        }
        // its place in the Dock; the middle of the Dock until MacDock offers minimizeRect(address, screenName)
        function dockRect(addr, screenName) {
            var r = macDock.minimizeRect ? macDock.minimizeRect(addr, screenName) : null, s = Quickshell.screens;
            for (var i = 0; !r && i < s.length; i++)
                if (s[i].name === screenName) r = { x: s[i].x + s[i].width / 2 - 24, y: s[i].y + s[i].height - 60, width: 48, height: 48 };
            return r || { x: 0, y: 0, width: 48, height: 48 };
        }
        // which: a window address, or the title of one of the shell's own windows
        function minimizeWindow(which) {
            var h = toplevelOf(which), ts = Hyprland.toplevels.values;
            for (var i = 0; !h && i < ts.length; i++) if (ts[i].title === which) h = ts[i];
            if (!h) return;
            var a = Logic.safeAddr(h.address);
            fxRun(function () {
                var w = toplevelOf(a);
                if (!w || Logic.isTuckedName(wsNameOf(w))) return;             // closed or already minimised meanwhile
                var scr = w.monitor ? w.monitor.name : "";
                Hyprland.refreshToplevels();                                  // the real position arrives before the picture does
                minimizeFx.play({ screen: scr, tl: w.wayland, winFn: function () { return winRect(a, null); }, targetFn: function () { return dockRect(a, scr); },
                    before: function () { Hyprland.dispatch('hl.dsp.window.move({ workspace = "special:minimized", follow = false, window = "address:' + a + '" })'); } });
            });
        }
        function minimizeFocused() {
            var h = Hyprland.activeToplevel, ws = h ? h.workspace : null;
            // on an empty desktop the last focused window, which is on another one, can still be reported as active
            if (!h || (ws && !ws.active && String(ws.name).indexOf("special") !== 0)) return;
            minimizeWindow(h.address);
        }
        function lastMinimized() {
            var i, h, best = null, ts = Hyprland.toplevels.values;
            for (i = minimized.length - 1; i >= 0; i--) { h = toplevelOf(minimized[i]); if (h && wsNameOf(h) === "special:minimized") return h; }
            // minimised before this shell started: the one that had the focus last
            for (i = 0; i < ts.length; i++) {
                if (wsNameOf(ts[i]) !== "special:minimized") continue;
                if (!best || (ts[i].lastIpcObject || {}).focusHistoryID < (best.lastIpcObject || {}).focusHistoryID) best = ts[i];
            }
            return best;
        }
        function restoreLast() {
            fxRun(function () {
                var h = lastMinimized(), m = Hyprland.focusedMonitor;
                if (!h) return;
                var a = Logic.safeAddr(h.address), scr = m ? m.name : "";
                Hyprland.refreshToplevels();
                minimizeFx.play({ reverse: true, screen: scr, tl: h.wayland, winFn: function () { return winRect(a, m); }, targetFn: function () { return dockRect(a, scr); },
                    after: function () { showWindow(a); } });
            });
        }
        property bool barWantsWallpaper: false
        property bool dockWantsWallpaper: false
        property bool widgetsWantWallpaper: false

        // ── screen recording / screen sharing: the window captures sit out ──
        // A recorder (wf-recorder, a screen share) and the glass's live ScreencopyViews all pull frames from Hyprland at the same
        // time. With dozens of captures running, the compositor cut the Wayland connection ("invalid object NN") and the shell
        // crashed. While something records, the glass keeps its last frames (and refreshes slowly, only while a popover is open);
        // live capture resumes 1.5 s after the recording ends, spread over 0.6 s.
        property bool captureQuiet: false
        readonly property bool wantQuiet: macBar.recording || macBar.recRun || macBar.privacy.share.length > 0
        onWantQuietChanged: { if (wantQuiet) { quietRelease.stop(); captureQuiet = true; } else quietRelease.restart(); }
        Timer { id: quietRelease; interval: 1500; onTriggered: sharedHub.captureQuiet = false }

        // ── capture hold: the Dock's window PREVIEWS (thumbnails) are not captured while windows are being opened / closed ──
        // (Liquid Glass backdrops are NOT affected: they capture exactly as in the older version, see tlFor below.)
        // Crash: opening / closing many windows quickly ended with
        //   wl_display#1: error 0: invalid object NNN
        // (WAYLAND_DEBUG showed a hyprland_toplevel_export_frame_v1 destroyed by the shell while it was still in flight, i.e. before
        // Hyprland answered ready / failed; the compositor then killed the whole Wayland connection.)
        // Two stages, so an in-flight frame is never aborted:
        //   stage 1 (captureHold): live capture stops, the current frame finishes;
        //   stage 2 (captureCut, 0.5 s later): the capture source is released. A short hold never reaches stage 2.
        // The hold starts on every openwindow / closewindow and ends 1.2 s after the last one; the previews then resume.
        // windowCapture = false (Dock Preferences, or  qs -c <config> ipc call glass captures false) switches the window previews off.
        readonly property bool windowCapture: macDock.windowCapture      // Dock Preferences -> "Live window capture" (saved in macdock/settings.json)
        property bool churn: false
        readonly property bool captureHold: churn || !windowCapture || macBar.gaming
        // Liquid Glass: only stage 1, and only while windows open / close. Live capture pauses (the glass keeps its last frame, the capture
        // source stays attached, so nothing goes blank), then resumes. Not tied to the previews switch, never cut.
        // The glass no longer pauses while windows open / close (that made it lazy when a bunch of tiled terminals were opened / closed:
        // every open or close froze the whole backdrop for 350 ms, and a series of them kept it frozen). Only a close the shell itself is about
        // to send (preClose) and gaming pause it. PEARSHELL_CHURNPAUSE=1 (environment) brings the old pause back.
        readonly property bool glassHold: (churn && Quickshell.env("PEARSHELL_CHURNPAUSE") !== "0") || storm || preClose || macBar.gaming
        property bool captureCut: false
        // ── capture storm ──
        // Windows opening / closing / re-tiling make Hyprland fail the frames that are in flight, and every failed capture is a context that is
        // destroyed and rebuilt: the burst of those is what takes the Wayland connection down ("invalid object NN"). When several captures
        // fail within two seconds (CaptureGate.js counts them) every stream and single shot sits out until it has been quiet for 1.2 s.
        property bool storm: false
        Timer {
            id: stormCheck
            interval: 50
            onTriggered: if (CaptureGate.recentFails(2000) >= 5) { stormEnd.restart(); sharedHub.storm = true; }
        }
        Component.onCompleted: CaptureGate.onFail(function () { if (!stormCheck.running) stormCheck.start(); })
        Timer { id: stormEnd; interval: 1200; onTriggered: sharedHub.storm = false }
        // Dock previews no longer pause as a whole while windows open / close (that froze every preview for ~1.5 s):
        // only the CLOSING window's own preview stops its live capture, the moment Hyprland announces the close
        // (before the toplevel is destroyed, so no frame is ever aborted in flight). Everything else keeps running.
        // The menu bar's glass (Control Center, menus, popovers) is the part the person is LOOKING at while windows tile, so it only sits
        // out for a close the shell itself sends and for gaming: no churn pause, no storm pause. Its streams exist only while a popover is open.
        readonly property bool barHold: preClose || macBar.gaming || (churn && Quickshell.env("PEARSHELL_CHURNPAUSE") === "1")
        readonly property bool previewHold: !windowCapture || storm || preClose || macBar.gaming
        property var closingWins: ({})
        onCaptureHoldChanged: { if (captureHold) cutDelay.restart(); else { cutDelay.stop(); captureCut = false; } }
        Timer { id: cutDelay; interval: 500; onTriggered: sharedHub.captureCut = true }
        Timer { id: closingForget; interval: 3000; onTriggered: sharedHub.closingWins = ({}) }
        // was 1.2 s: the glass froze for over a second after every window that opened or closed. Closing windows are now handled
        // where the crash really was (SafeCapture keeps a capture alive until its in-flight frame is done), so the pause can be short.
        // The list asked for at the moment a window closes can still hold it, which kept the Dock hidden on an empty desktop: ask again.
        Timer { id: settled; interval: 1000; onTriggered: Hyprland.refreshToplevels() }
        Timer { id: churnRelease; interval: 350; onTriggered: sharedHub.churn = false }

        // ── closing on purpose: go quiet first, then close ──
        // When the person clicks Close / Quit, every live capture stops for ~150 ms BEFORE the close request is sent, so no frame is
        // in flight when the window disappears. (A window that closes by itself is covered by SafeCapture's grace period.)
        property bool preClose: false
        property var preCloseQueue: []
        Timer {
            id: preCloseT
            interval: 150
            onTriggered: {
                var q = sharedHub.preCloseQueue;
                sharedHub.preCloseQueue = [];
                for (var i = 0; i < q.length; i++) { try { q[i](); } catch (err) { console.log("[pearshell] close:", err); } }
                // stay quiet through the close itself, then let go
                preCloseDone.restart();
            }
        }
        Timer { id: preCloseDone; interval: 250; onTriggered: if (sharedHub.preCloseQueue.length === 0) sharedHub.preClose = false }
        function closeQuietly(fn) {
            preClose = true;
            preCloseDone.stop();
            var q = preCloseQueue.slice();
            q.push(fn);
            preCloseQueue = q;
            preCloseT.restart();
        }
        // forget admission records of windows that no longer exist (the table grew by one entry per window ever opened)
        function tlPrune() {
            var ts = Hyprland.toplevels.values, live = {}, k;
            for (var i = 0; i < ts.length; i++) live[ts[i].address] = true;
            for (k in tlState.ready) if (!live[k]) delete tlState.ready[k];
        }

        Timer { id: wpKick; interval: 250; onTriggered: sharedHub.refreshWallpaper() }
        readonly property bool wantsWallpaper: !externalWallpaper && (barWantsWallpaper || dockWantsWallpaper || widgetsWantWallpaper)
        property real wpLast: 0
        function refreshWallpaper() { if (externalWallpaper) return; wpLast = Date.now(); if (!wpProc.running) wpProc.running = true; }
        // the lookup below starts a dozen processes: not while nobody is there, but at once when somebody is back
        onInputActiveChanged: if (inputActive && wantsWallpaper && Date.now() - wpLast > 4000) refreshWallpaper()

        // window + monitor geometry through hyprctl: only when this Quickshell build cannot deliver it itself (see geoRead)
        Process {
            id: geoProc
            command: ["sh", "-c", "printf '{\"m\":'; hyprctl -j monitors; printf ',\"c\":'; hyprctl -j clients; printf '}'"]
            stdout: StdioCollector {
                onStreamFinished: {
                    if (text === sharedHub.geoLast) return;          // nothing moved: no JSON parse, no re-sync of every backdrop
                    sharedHub.geoLast = text;
                    sharedHub.geoHot = true; geoCool.restart();      // something changed: keep polling fast for a moment
                    try { var o = JSON.parse(text); sharedHub.monData = o.m; sharedHub.glassClients = o.c; } catch (err) { }
                }
            }
        }
        // ── when the geometry is read ──
        // Hyprland announces windows opening, closing, changing workspace and so on: each announcement starts a short run of
        // reads (geoPass). It does NOT announce a window being dragged, resized or moved by a key, so while someone is using the
        // pointer or keyboard a slow check (2.5 Hz) looks for that, and whatever moves is followed at 60 Hz until it has been
        // still for 250 ms. With no input and no announcements nothing runs at all.
        property bool geoHot: false             // something is moving right now
        property int geoPass: 0                 // reads left after an announcement
        property string lastActive: ""
        property string geoLast: ""
        property string geoPlace: ""
        property int ipcMiss: 0
        Timer { id: geoCool; interval: 250; onTriggered: sharedHub.geoHot = false }
        onAnyWantsGeoChanged: if (anyWantsGeo) geoPass = 8
        // false once nobody has touched the pointer, keyboard or touchscreen for a second
        readonly property bool inputActive: !inputIdle.isIdle
        IdleMonitor { id: inputIdle; enabled: sharedHub.anyWantsGeo || sharedHub.wantsWallpaper; timeout: 1; respectInhibitors: false }
        Connections {
            target: Hyprland
            function onRawEvent(event) {
                if (event.name === "openwindow" || event.name === "closewindow") { sharedHub.churn = true; churnRelease.restart(); settled.restart(); }
                sharedHub.minimized = Logic.minimizedAfter(sharedHub.minimized, event.name, event.data);
                if (event.name === "closewindow") {
                    var cw = {}, a = String(event.data).replace(/^0x/, "");
                    for (var k in sharedHub.closingWins) cw[k] = true;
                    cw[a] = true;
                    sharedHub.closingWins = cw;
                    closingForget.restart();
                }
                // titles changing (terminals, browsers, players do it all the time) move nothing on screen
                var en = event.name;
                if (en === "windowtitle" || en === "windowtitlev2" || en === "activewindow") return;
                // our own window previews / screen captures announce themselves as "screencast": not a change
                if (en === "screencast" || en === "screencastv2") return;
                // workspace switch, window moved to another workspace / monitor, fullscreen, float toggle, special workspace:
                // refresh monitors + windows NOW so the glass (and smart hide) follow within a frame, not on the next poll
                if (en === "workspace" || en === "workspacev2" || en === "focusedmon" || en === "focusedmonv2" || en === "activespecial" || en === "activespecialv2"
                    || en === "moveworkspace" || en === "moveworkspacev2" || en === "movewindow" || en === "movewindowv2" || en === "fullscreen"
                    || en === "changefloatingmode" || en === "openwindow" || en === "closewindow") {
                    try { Hyprland.refreshMonitors(); Hyprland.refreshToplevels(); } catch (err) { }
                    if (en.indexOf("workspace") >= 0 || en.indexOf("focusedmon") === 0) wpKick.restart();   // per-workspace wallpapers
                }
                // focus only matters when it moves to ANOTHER window (titles changing re-send the same one)
                if (en === "activewindowv2") { if (event.data === sharedHub.lastActive) return; sharedHub.lastActive = event.data; }
                if (sharedHub.anyWantsGeo) sharedHub.geoPass = 8;
                tlDebounce.restart();
            }
        }

        // ── window capture gate (shared by the Menu Bar and the Dock glass) ──
        // A window is only handed to a ScreencopyView 0.2 s after it appeared (shorter than the open animation, so nobody sees it),
        // and windows that appear together (opening a batch of apps, a game launcher...) are admitted ONE EVERY 110 ms instead of
        // all at once. Hyprland answers every live capture with a frame request; starting a dozen of them in the same instant
        // while a screen recorder is also pulling frames is what made the compositor drop frames and the Wayland connection
        // die ("invalid object NN"). Short-lived dialogs that close while their first frame is in flight are covered by the 0.2 s.
        property int tlTick: 0
        property var tlState: ({ ready: {}, last: 0, next: 0 })     // plain bookkeeping: mutated inside bindings WITHOUT notifying (no binding loop)
        Timer { id: tlYoung; onTriggered: { sharedHub.tlState.next = 0; sharedHub.tlTick++; } }
        Timer { id: tlDebounce; interval: 120; onTriggered: { sharedHub.tlPrune(); sharedHub.tlSeed(); sharedHub.tlTick++; } }
        function tlArm() {
            var st = tlState, d = st.next - Date.now();
            tlYoung.interval = Math.max(10, d) + 15;
            tlYoung.restart();
        }
        // Windows are admitted the moment Hyprland first lists them (not the first time their workspace becomes visible), so switching to a
        // workspace whose windows are already open captures them AT ONCE instead of after the 0.2 s "young window" delay.
        function tlSeed() {
            var ts = Hyprland.toplevels.values, st = tlState, now = Date.now();
            for (var i = 0; i < ts.length; i++) {
                var a = ts[i].address;
                if (st.ready[a] === undefined) { st.ready[a] = Math.max(now + 100, st.last + 70); st.last = st.ready[a]; }
            }
        }
        function tlFor(addr) {
            var a = String(addr).replace(/^0x/, "");
            var ts = Hyprland.toplevels.values;
            for (var i = 0; i < ts.length; i++) {
                if (ts[i].address !== a) continue;
                var st = tlState, now = Date.now();
                if (st.ready[a] === undefined) {
                    st.ready[a] = Math.max(now + 100, st.last + 70);
                    st.last = st.ready[a];
                }
                if (st.ready[a] > now) {
                    if (st.next === 0 || st.ready[a] < st.next) { st.next = st.ready[a]; Qt.callLater(tlArm); }
                    return null;
                }
                return ts[i].wayland;
            }
            return null;
        }
        Timer {
            interval: sharedHub.geoHot ? (sharedHub.ipcOk ? 16 : 90) : sharedHub.geoPass > 4 ? 16 : sharedHub.geoPass > 0 ? 80 : 400
            repeat: true
            running: sharedHub.geoPass > 0 || (sharedHub.anyWantsGeo && (sharedHub.geoHot || sharedHub.inputActive))
            triggeredOnStart: true
            onTriggered: sharedHub.geoRead()
        }
        function geoRead() {
            if (!ipcBroken) ipcPoll();
            // the first answers take a few reads to arrive; after that, no data means this build cannot provide it
            if (!ipcOk && (ipcBroken || ++ipcMiss > 4) && !geoProc.running) geoProc.running = true;
            if (!geoHot && geoPass > 0) geoPass--;
        }

        // Asks Hyprland over Quickshell's own IPC socket (no process spawns). The answer lands in lastIpcObject and is used by the next read.
        property bool ipcOk: false
        property bool ipcBroken: false
        function ipcPoll() {
            var ts, ms, i, o, m, cl = [], mo = [];
            try {
                ts = Hyprland.toplevels.values;
                ms = Hyprland.monitors.values;
                for (i = 0; i < ts.length; i++) { o = ts[i].lastIpcObject; if (o && o.address !== undefined) cl.push(o); }
                for (i = 0; i < ms.length; i++) { m = ms[i].lastIpcObject; if (m && m.name !== undefined) mo.push(m); }
                Hyprland.refreshToplevels();
                // monitors change with an announcement (or a new bar size, see kickGeo), never during a drag
                if ((!geoHot && geoPass > 0) || mo.length < ms.length) Hyprland.refreshMonitors();
            } catch (err) { ipcBroken = true; ipcOk = false; return; }
            if (mo.length === 0 || (ts.length > 0 && cl.length === 0)) { ipcOk = false; return; }
            ipcOk = true; ipcMiss = 0;
            tlSeed();
            var k = Logic.geoKey(mo, cl);
            if (k.place !== geoPlace) { geoPlace = k.place; geoHot = true; geoCool.restart(); }
            // the stacking order counts too: the Dock's glass and the titlebars draw overlapping windows by it
            if (k.place + k.focus === geoLast) return;
            geoLast = k.place + k.focus;
            monData = mo;
            glassClients = cl;
        }
        // Re-read monitors + windows right now (the bar changed size, so every tiled window just moved), even when nothing else wants
        // the geometry at the time. Forgets the last fingerprint so the result is always applied.
        function kickGeo() { geoLast = ""; geoPlace = ""; geoPass = 8; tlDebounce.restart(); }

        // wallpaper the glass refracts (Noctalia settings.toml -> awww/swww/hyprpaper)
        Process {
            id: wpProc
            command: ["sh", "-c",
                ""
                + "out=\"\"\n"
                + "st=\"${XDG_STATE_HOME:-$HOME/.local/state}/noctalia\"; ns=\"${NOCTALIA_STATE_HOME:-/nonexistent}\"\n"
                + "for f in \"$ns/settings.toml\" \"$st/settings.toml\" \"$HOME/.config/noctalia/settings.toml\" \"$HOME/.config/noctalia/config.toml\"; do\n"
                + "  [ -f \"$f\" ] || continue\n"
                + "  out=\"$out$(awk '\n"
                + "    /^[ \\t]*\\[\\[/ { sec = \"\"; next }\n"
                + "    /^[ \\t]*\\[/ { sec = $0; gsub(/[\\[\\] \\t\"]/, \"\", sec); next }\n"
                + "    sec ~ /^wallpaper\\.(default|last|monitors\\..+)$/ && /^[ \\t]*path[ \\t]*=/ {\n"
                + "      v = $0; sub(/^[^=]*=[ \\t]*\"/, \"\", v); sub(/\".*$/, \"\", v); print sec \"\\t\" v\n"
                + "    }' \"$f\")\n"
                + "\"\n"
                + "done\n"
                + "if [ -z \"$(printf %s \"$out\" | tr -d ' \\t\\n')\" ]; then\n"
                + "  p=$(swww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1)\n"
                + "  [ -z \"$p\" ] && p=$(awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1)\n"
                + "  [ -z \"$p\" ] && p=$(hyprctl hyprpaper listactive 2>/dev/null | head -n1 | sed 's/.*= //')\n"
                + "  if [ -z \"$p\" ]; then f=\"$HOME/.config/hypr/hyprpaper.conf\"\n"
                + "    [ -f \"$f\" ] && p=$(grep -E '^[[:space:]]*(path|wallpaper)[[:space:]]*=' \"$f\" | head -n1 | sed -E 's/^[^=]*=[[:space:]]*//; s/^[^,\\/]*,//')\n"
                + "  fi\n"
                + "  p=$(printf %s \"$p\" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')\n"
                + "  [ -n \"$p\" ] && out=\"wallpaper.default$(printf '\\t')$p\"\n"
                + "fi\n"
                + "printf '%s' \"$out\"\n"
            ]
            stdout: StdioCollector {
                onStreamFinished: {
                    if (sharedHub.externalWallpaper) return;          // switched on while this was running
                    var m = {}, lines = text.split("\n");
                    for (var i = 0; i < lines.length; i++) {
                        var k = lines[i].indexOf("\t");
                        if (k <= 0) continue;
                        var key = lines[i].substring(0, k).trim(), val = lines[i].substring(k + 1).trim();
                        if (val !== "" && m[key] === undefined) m[key] = val;
                    }
                    if (JSON.stringify(m) !== JSON.stringify(sharedHub.wallpaperMap)) sharedHub.wallpaperMap = m;
                }
            }
        }

        Timer {
            interval: 4000        // was 15 s: a wallpaper change reaches the glass within a few seconds
            repeat: true
            running: sharedHub.wantsWallpaper && sharedHub.inputActive
            onTriggered: sharedHub.refreshWallpaper()
        }
    }

    MacBar { id: macBar; hub: sharedHub }
    MacDock { id: macDock; hub: sharedHub; bar: macBar }
    // Keep the desktop layer below widgets; desktop placement also reserves each widget's live footprint.
    Desktop { id: desktopIcons; hub: sharedHub }
    MacWidgets { id: macWidgets; hub: sharedHub }
    // The Settings toggle governs the app; a manual components.json override wins when present.
    ClockApp { id: clockApp; hub: sharedHub; appEnabled: clockApp.manualOverride ? clockApp.manualVal : macBar.clockAppEnabled }
    AboutApp { id: aboutApp; hub: sharedHub }
    Island { bar: macBar; clock: clockApp; agenda: sideWidgets.days }
    Wallpaper { }
    SideWidgets { id: sideWidgets; osLogo: macBar.osLogo }
    TileOverlay { dark: macBar.darkMode }
    // Mission Control / App Exposé (three-finger swipe up / down, or  qs -c PearShell ipc call missioncontrol toggle)
    MissionControl { id: missionControl; hub: sharedHub }
    Polkit { id: polkitSheet; hub: sharedHub }
    // macOS titlebars (close / minimise / zoom lights) on every app window: Hyprland draws none
    LazyLoader {
        id: decorLoader
        WindowDecor { hub: sharedHub }
    }
    Connections {
        target: sharedHub
        function onWindowControlsChanged() { decorSync(); }
    }
    function decorSync() {
        if (!sharedHub.windowControls && sharedHub.decor) sharedHub.decor.restoreProps();     // give the windows their borders back
        decorLoader.active = sharedHub.windowControls;
        if (!sharedHub.windowControls) sharedHub.decorWantsGeo = false;                       // its Binding is gone and does not reset this
    }
    // minimise / restore effect, driven by the hub. Not while something records or a game runs: a capture then can take the shell down.
    MinimizeFx {
        id: minimizeFx
        hub: sharedHub
        effect: sharedHub.captureQuiet || sharedHub.storm || macBar.gaming ? "instant" : (macDock.minimizeEffect === "scale" ? "scale" : "genie")
        onBusyChanged: if (!busy) Qt.callLater(sharedHub.fxNext)
    }

    Component.onCompleted: {
        sharedHub.bar = macBar;
        sharedHub.dock = macDock;
        sharedHub.widgets = macWidgets;
        sharedHub.desktop = desktopIcons;
        decorSync();
        sharedHub.syncWallpaper();
    }

    // qs -c PearShell ipc call windecor toggle | on | off     (also Settings → Desktop & Dock → Windows)
    IpcHandler {
        target: "windecor"
        function toggle(): void { if (sharedHub.decor) sharedHub.decor.enabled = !sharedHub.decor.enabled; }
        function on(): void { if (sharedHub.decor) sharedHub.decor.enabled = true; }
        function off(): void { if (sharedHub.decor) sharedHub.decor.enabled = false; }
    }
    // qs -c PearShell ipc call window minimize | restore        (the focused window / the last minimised one, with the genie)
    IpcHandler {
        target: "window"
        function minimize(): void { sharedHub.minimizeFocused(); }
        function restore(): void { sharedHub.restoreLast(); }
    }
    // qs -c PearShell ipc call windows raise <address> | restore minimized | restore hidden
    // (not "show": the qs command line takes that word as its own `ipc show`)
    IpcHandler {
        target: "windows"
        function raise(addr: string): void { sharedHub.showWindow(addr); }
        function restore(name: string): void { sharedHub.restoreAll(name === "hidden" ? "hidden" : "minimized"); }
    }

    // reopen settings even when both the Dock and the Menu Bar are disabled:
    //   qs -c PearShell ipc call settings open
    IpcHandler {
        target: "settings"
        function open(): void { macDock.openPrefs("general"); }
        function toggle(): void { macDock.togglePrefs("general"); }
        // qs -c PearShell ipc call settings pane wallpaper   (general, dock, menubar, appearance, wallpaper, behavior, apps, about)
        function pane(id: string): void { macDock.openPrefs(id); }
    }
    // qs -c PearShell ipc call clock open | tab alarms | stop | snooze
    IpcHandler {
        target: "clock"
        function open(): void { clockApp.open(); }
        function tab(name: string): void { clockApp.open(name); }
        function stop(): void { clockApp.stopRing(); }
        function snooze(): void { clockApp.snooze(); }
    }
    // qs -c PearShell ipc call about open | close | toggle      (the Apple menu's "About This Mac")
    IpcHandler {
        target: "about"
        function open(): void { aboutApp.open(); }
        function close(): void { aboutApp.close(); }
        function toggle(): void { aboutApp.toggle(); }
    }
    IpcHandler {
        target: "notifications"
        function open(): void { macBar.notifPopRequest(true); }
        function close(): void { macBar.notifPopRequest(false); }
        function clear(): void { macBar.notifClearAnimated(); }
        // the lock screen: a notification swiped away
        function dismiss(id: int): void { macBar.notifDelete(id); macBar.notifUnread = Math.max(0, macBar.notifUnread - 1); }
    }
    // qs -c PearShell ipc call gaming toggle | on | off
    IpcHandler {
        target: "gaming"
        function toggle(): void { macBar.gamingMode = !macBar.gaming; }
        function on(): void { macBar.gamingMode = true; }
        function off(): void { macBar.gamingMode = false; macBar.gamingAutoActive = false; }
    }
    // qs -c <config> ipc call glass captures false   (true to switch window previews back on)
    IpcHandler {
        target: "glass"
        function captures(on: bool): void { macDock.windowCapture = on; }
    }
}
