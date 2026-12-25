.pragma library
// Pure helpers behind shell.qml's shared hub. No QML objects in here, so tests/hub-logic.test.js can run them in node.

// ── settings a host desktop puts in ~/.config/macbar/settings.json ──
// MacBar's own save must carry these over (hub.withHostKeys), it only knows its own keys.
var HOST_KEYS = ["externalWallpaper", "wallpaperCommand", "windowControls", "lockCommand"];

// a command as an argument array, or null
function argv(v) {
    if (!Array.isArray(v) || v.length === 0 || v[0] === "") return null;
    for (var i = 0; i < v.length; i++) if (typeof v[i] !== "string") return null;
    return v.slice();
}

// Legacy command settings used a string. Parse literal words and quotes without invoking a shell.
function commandArgs(value, home) {
    if (Array.isArray(value)) return argv(value);
    if (typeof value !== "string") return null;
    var out = [], word = "", quote = "", escaped = false, started = false;
    for (var i = 0; i < value.length; i++) {
        var ch = value[i];
        if (escaped) { word += ch; escaped = false; started = true; }
        else if (ch === "\\" && quote !== "'") { escaped = true; started = true; }
        else if (quote) {
            if (ch === quote) quote = "";
            else word += ch;
        } else if (ch === "'" || ch === '"') { quote = ch; started = true; }
        else if (/\s/.test(ch)) {
            if (started) out.push(word);
            word = ""; started = false;
        } else { word += ch; started = true; }
    }
    if (quote || escaped) return null;
    if (started) out.push(word);
    return argv(out.map(function (arg) { return arg === "$HOME" ? String(home || "") : arg; }));
}

// `last` (the previous result) is kept while the file is empty or half-written; without one, the upstream defaults apply
function parseHost(text, last) {
    var o = null;
    try { o = JSON.parse(text); } catch (e) { }
    if (!o || typeof o !== "object" || Array.isArray(o)) {
        if (last) return last;
        o = {};
    }
    var raw = {};
    for (var i = 0; i < HOST_KEYS.length; i++) if (o[HOST_KEYS[i]] !== undefined) raw[HOST_KEYS[i]] = o[HOST_KEYS[i]];
    return { externalWallpaper: o.externalWallpaper === true, wallpaperPath: typeof o.wallpaperPath === "string" ? o.wallpaperPath : "",
             wallpaperCommand: argv(o.wallpaperCommand),
             windowControls: o.windowControls !== false, lockCommand: argv(o.lockCommand), raw: raw };
}

function withHostKeys(o, host) {
    for (var k in host.raw) if (o[k] === undefined) o[k] = host.raw[k];
    return o;
}

// ── windows ──
// "0x…" in lower case, or "" for anything that is not a window address (addresses end up inside Lua source)
function safeAddr(a) {
    var m = /^(?:0x)?([0-9a-f]{1,16})$/i.exec(String(a));
    return m ? "0x" + m[1].toLowerCase() : "";
}

function isTuckedName(ws) { return ws === "special:minimized" || ws === "special:hidden"; }

// the minimised windows, most recent last, after a "movewindowv2" (ADDRESS,WORKSPACEID,WORKSPACENAME) or "closewindow" (ADDRESS) event
function minimizedAfter(order, name, data) {
    var parts = String(data).split(","), a = safeAddr(parts[0]);
    if (a === "" || (name !== "movewindowv2" && name !== "closewindow")) return order;
    var out = order.filter(function (x) { return x !== a; });
    if (name === "movewindowv2" && parts.slice(2).join(",") === "special:minimized") out.push(a);
    return out;
}

// ── geometry fingerprint ──
// place: where everything is (a change means something moves); focus: the stacking order. Titles are left out on purpose.
function geoKey(mons, clients) {
    var place = "", focus = "", i, m, c, at, sz;
    for (i = 0; i < mons.length; i++) {
        m = mons[i];
        place += m.name + "," + m.x + "," + m.y + "," + m.width + "," + m.height + "," + m.scale + "," + (m.reserved ? m.reserved.join(" ") : "") + ","
               + (m.activeWorkspace ? m.activeWorkspace.name : "") + "," + (m.specialWorkspace ? m.specialWorkspace.name : "") + ";";   // names: 0.57 sends no id for special workspaces
    }
    place += "|";
    for (i = 0; i < clients.length; i++) {
        c = clients[i]; at = c.at; sz = c.size;
        place += c.address + "," + (at ? at[0] + "," + at[1] : "") + "," + (sz ? sz[0] + "," + sz[1] : "") + ","
               + (c.workspace ? c.workspace.name : "") + "," + c.monitor + "," + (c.floating ? 1 : 0) + "," + c.fullscreen + ","
               + (c.mapped ? 1 : 0) + (c.hidden ? 1 : 0) + ";";
        focus += c.focusHistoryID + ";";
    }
    return { place: place, focus: focus };
}
