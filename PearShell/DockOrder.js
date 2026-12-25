.pragma library
// The order of the icons kept in the Dock (pinned.json). Pure functions, tested by tests/dockorder.test.js.
// A pin is a desktop entry id ("firefox", with or without ".desktop"); "__apps" is the Apps icon.

function key(id) { return String(id).replace(/\.desktop$/, "").toLowerCase(); }

// what pinned.json may contain: a list of ids, each one once. Anything else in it is dropped; null = not a list at all.
function clean(a) {
    if (!Array.isArray(a)) return null;
    var out = [], seen = {};
    for (var i = 0; i < a.length; i++) {
        if (typeof a[i] !== "string" || a[i].trim() === "") continue;
        var k = key(a[i]);
        if (seen[k]) continue;
        seen[k] = true;
        out.push(a[i]);
    }
    return out;
}

// keep in / remove from the Dock
function toggle(pinned, itemKey, id) {
    var out = pinned.filter(function (p) { return key(p) !== itemKey; });
    if (out.length === pinned.length && id) out.push(id);
    return out;
}

// The icon at position `from` of the visible ones (`keys`) goes to position `to`. A pin that is not shown (its app is not
// installed right now) stays behind the pin it used to follow.
function move(pinned, keys, from, to) {
    if (from < 0 || from >= keys.length) return pinned;
    var vis = keys.slice(), moved = vis.splice(from, 1)[0];
    vis.splice(Math.max(0, Math.min(to, vis.length)), 0, moved);
    var head = [], behind = {}, byKey = {}, prev = null;
    for (var i = 0; i < pinned.length; i++) {
        var k = key(pinned[i]);
        if (keys.indexOf(k) >= 0) { byKey[k] = pinned[i]; prev = k; behind[k] = []; }
        else if (prev === null) head.push(pinned[i]);
        else behind[prev].push(pinned[i]);
    }
    var out = head;
    for (var v = 0; v < vis.length; v++)
        if (byKey[vis[v]] !== undefined) out = out.concat([byKey[vis[v]]], behind[vis[v]]);
    return out;
}
