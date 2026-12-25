// node tests/island.test.js
const assert = require("assert");
const L = require("./load.js")("IslandLogic.js", ["takesNotif", "notifLife", "view", "alertFor", "nextEvent", "progress"]);

assert(L.takesNotif("Discord", true) && L.takesNotif("", true));
assert(!L.takesNotif("Katana", true) && !L.takesNotif("Ryoku AI", true) && !L.takesNotif("Discord", false));

assert.strictEqual(L.notifLife(6000, false), 6000);
assert.strictEqual(L.notifLife(0, false), 10000);
assert.strictEqual(L.notifLife(0, true), 0);

const none = { ringing: false, notifs: 0, alert: null, timer: false, music: false };
assert.strictEqual(L.view(none), "");
assert.strictEqual(L.view({ ...none, music: true }), "live");
assert.strictEqual(L.view({ ...none, music: true, alert: {} }), "alert");
assert.strictEqual(L.view({ ...none, alert: {}, notifs: 1 }), "notif");
assert.strictEqual(L.view({ ...none, notifs: 1, ringing: true }), "ring");

const st = o => ({ battery: true, charging: false, pct: 50, mic: [], cam: [], share: [], ...o });
assert.strictEqual(L.alertFor(null, st()), null);
assert.strictEqual(L.alertFor(st(), st()), null);
assert.strictEqual(L.alertFor(st(), st({ charging: true })).title, "Charging");
assert.strictEqual(L.alertFor(st({ battery: false, pct: 0 }), st({ charging: true })), null);
assert.strictEqual(L.alertFor(st({ pct: 21 }), st({ pct: 20 })).title, "Low Battery");
assert.strictEqual(L.alertFor(st({ pct: 20 }), st({ pct: 19 })), null);
assert.strictEqual(L.alertFor(st({ pct: 21, charging: true }), st({ pct: 20, charging: true })), null);
assert.strictEqual(L.alertFor(st({ mic: ["Zoom"] }), st({ mic: ["Zoom", "OBS"] })).detail, "OBS");
assert.strictEqual(L.alertFor(st({ mic: ["Zoom"] }), st()), null);

assert.strictEqual(L.view({ ...none, menu: true, notifs: 1 }), "menu");
assert.strictEqual(L.view({ ...none, menu: true, ringing: true }), "ring");

const ev = (title, start, end, allDay) => ({ title, start, end, allDay: !!allDay }), now = new Date("2026-12-25T12:00:00").getTime();
const days = [{ events: [ev("Trip", "2026-12-25", "2026-12-26", true), ev("Over", "2026-12-25T09:00:00", "2026-12-25T10:00:00"), ev("Now", "2026-12-25T11:30:00", "2026-12-25T12:30:00")] }, { events: [ev("Later", "2026-12-26T09:00:00", "2026-12-26T10:00:00")] }];
assert.strictEqual(L.nextEvent(days, now).title, "Now");
assert.strictEqual(L.nextEvent(days, now + 3600000).title, "Later");
assert.strictEqual(L.nextEvent([], now), null);

assert.strictEqual(L.progress(30, 120), 0.25);
assert.strictEqual(L.progress(30, 0), 0);
console.log("island: ok");
