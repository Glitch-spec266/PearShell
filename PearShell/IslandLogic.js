.pragma library
// Pure helpers of the Dynamic Island (Island.qml), so tests/island.test.js can run them with node.

// Katana's own notifications keep the banner at the top right.
function takesNotif(app, enabled) { return enabled === true && !/^(katana|ryoku ai)$/i.test(String(app || "").trim()); }

// How long a notification stays in the island, in ms; 0 = until it is closed. "Until closed" is kept for urgent ones only,
// so an ordinary one cannot hide the music and the timer for good (it stays in Notification Center).
function notifLife(life, critical) { return life > 0 ? life : (critical ? 0 : 10000); }

// What the island shows, most important first; "" = nothing, the island is gone.
function view(s) {
    if (s.ringing) return "ring";
    if (s.menu) return "menu";
    if (s.notifs > 0) return "notif";
    if (s.alert) return "alert";
    return s.timer || s.music ? "live" : "";
}

// The alert for the change from `a` to `b` ({ battery, charging, pct, mic, cam, share } with app names in the last three), or null.
function alertFor(a, b) {
    function added(k) { return b[k].filter(function (x) { return a[k].indexOf(x) < 0; }); }
    if (!a || !b) return null;
    var use = [["cam", "Camera", "#30D158"], ["mic", "Microphone", "#FF9F0A"], ["share", "Screen Sharing", "#BF5AF2"]];
    for (var i = 0; i < use.length; i++) {
        var n = added(use[i][0]);
        if (n.length > 0) return { title: use[i][1], detail: n.join(", "), color: use[i][2] };
    }
    if (!a.battery || !b.battery) return null;                       // the first reading is not a change
    if (b.charging && !a.charging) return { title: "Charging", detail: b.pct + "%", color: "#30D158" };
    if (!b.charging && [20, 10, 5].some(function (t) { return a.pct > t && b.pct <= t; }))
        return { title: "Low Battery", detail: b.pct + "%", color: "#FF453A" };
    return null;
}

// The next timed event of assets/agenda.py's days that is not over yet, or null.
function nextEvent(days, now) {
    var best = null;
    (days || []).forEach(function (d) {
        (d.events || []).forEach(function (e) {
            if (!e.allDay && new Date(e.end || e.start).getTime() > now && (!best || new Date(e.start) < new Date(best.start))) best = e;
        });
    });
    return best;
}

// 0..1, also when a player reports no length
function progress(position, length) { return length > 0 ? Math.max(0, Math.min(1, position / length)) : 0; }
