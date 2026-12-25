.pragma library
// Pure helpers of the menu bar (no QML types), so tests/bar_logic.test.js can run them with node.

// How long a banner stays, in ms. `timeout` is the notification's expire timeout in ms: above 0 = that long,
// 0 = until it is closed (returns 0), below 0 = the shell decides.
function bannerLife(timeout, critical) {
    var t = Number(timeout);
    if (t === 0) return 0;
    if (t > 0) return Math.min(2147483647, Math.max(1, Math.round(t)));
    return critical ? 10000 : 6000;
}

// "file x" / "find x" typed in Spotlight searches files: returns x ("" = nothing typed yet), or null for any other text.
function fileQuery(text) {
    var m = String(text || "").match(/^(?:file|find)\s+(.*)$/i);
    return m ? m[1].trim().toLowerCase() : null;
}

function shQuote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }
function luaQuote(s) {
    return "\"" + String(s).replace(/\\/g, "\\\\").replace(/"/g, "\\\"").replace(/\n/g, "\\n").replace(/\r/g, "\\r") + "\"";
}
// The Hyprland dispatcher that starts argv (every argument kept exactly as it is), in the folder cwd when one is given.
function execLua(argv, cwd) {
    var cmd = "exec " + argv.map(shQuote).join(" ");
    if (cwd) cmd = "cd " + shQuote(cwd) + " 2>/dev/null; " + cmd;
    return "hl.dsp.exec_cmd(" + luaQuote(cmd) + ")";
}

// `powerprofilesctl list` -> { list: ["power-saver", "balanced", ...], active: "balanced" }
function powerProfiles(text) {
    var out = { list: [], active: "" }, re = /^(\*?)\s*(power-saver|balanced|performance):\s*$/gm, m;
    while ((m = re.exec(String(text || ""))) !== null) { out.list.push(m[2]); if (m[1] === "*") out.active = m[2]; }
    return out;
}

// /etc/os-release -> { id: "arch", logo: "archlinux-logo" }
function osRelease(text) {
    function get(k) { var m = String(text || "").match(new RegExp("^" + k + "=[\"']?([^\"'\\n]*)", "m")); return m ? m[1].trim() : ""; }
    return { id: get("ID"), logo: get("LOGO") };
}

// seconds -> "2:05", as in "2:05 remaining"
function hoursMinutes(sec) {
    var m = Math.max(0, Math.round(Number(sec) / 60)), r = m % 60;
    return Math.floor(m / 60) + ":" + (r < 10 ? "0" : "") + r;
}
