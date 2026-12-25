// node tests/hub-logic.test.js
const assert = require("assert"), fs = require("fs"), path = require("path"), vm = require("vm");
const src = fs.readFileSync(path.join(__dirname, "../PearShell/HubLogic.js"), "utf8").replace(/^\.pragma library/, "");
const L = vm.runInThisContext("(function () {" + src + "; return { parseHost, withHostKeys, safeAddr, minimizedAfter, geoKey, argv, commandArgs }; })()");

// host settings: absent file or keys = upstream behaviour
const none = L.parseHost("", null);
assert.deepStrictEqual([none.externalWallpaper, none.windowControls, none.lockCommand, none.wallpaperCommand], [false, true, null, null]);
const full = L.parseHost(JSON.stringify({ externalWallpaper: true, wallpaperPath: "~/a b.jpg", windowControls: false,
    lockCommand: ["lock", "--now"], wallpaperCommand: ["set", ""], darkMode: true }), null);
assert.strictEqual(full.externalWallpaper, true);
assert.strictEqual(full.wallpaperPath, "~/a b.jpg");
assert.strictEqual(full.windowControls, false);
assert.deepStrictEqual(full.lockCommand, ["lock", "--now"]);
assert.deepStrictEqual(full.wallpaperCommand, ["set", ""]);
// a half-written file keeps the last good settings
assert.strictEqual(L.parseHost('{"externalWallpaper": tr', full), full);
assert.strictEqual(L.parseHost("", full), full);
// commands must be argument arrays, never strings
for (const bad of ["lock --now", [], [""], ["a", 1], {}, null]) assert.strictEqual(L.argv(bad), null);
assert.deepStrictEqual(L.commandArgs('kitty --title "a b" -e tool', '/home/user'), ['kitty', '--title', 'a b', '-e', 'tool']);
assert.deepStrictEqual(L.commandArgs('xdg-open "$HOME"', '/home/user'), ['xdg-open', '/home/user']);
assert.deepStrictEqual(L.commandArgs("tool '$(id)' ';' ''", ''), ['tool', '$(id)', ';', '']);
assert.strictEqual(L.commandArgs('tool "unterminated', ''), null);
// MacBar's save keeps the host keys and its own values
assert.deepStrictEqual(L.withHostKeys({ darkMode: false }, full),
    { darkMode: false, externalWallpaper: true, wallpaperCommand: ["set", ""], windowControls: false, lockCommand: ["lock", "--now"] });

assert.strictEqual(L.safeAddr("55AAbb"), "0x55aabb");
assert.strictEqual(L.safeAddr("0x55aabb"), "0x55aabb");
for (const bad of ["", "0x", '1" }) os.execute("x")', null, undefined, "zz"]) assert.strictEqual(L.safeAddr(bad), "");

let o = [];
o = L.minimizedAfter(o, "movewindowv2", "a1,-98,special:minimized");
o = L.minimizedAfter(o, "movewindowv2", "b2,-98,special:minimized");
assert.deepStrictEqual(o, ["0xa1", "0xb2"]);
assert.deepStrictEqual(L.minimizedAfter(o, "movewindowv2", "a1,-98,special:minimized"), ["0xb2", "0xa1"]);
assert.deepStrictEqual(L.minimizedAfter(o, "movewindowv2", "b2,1,1"), ["0xa1"]);
assert.deepStrictEqual(L.minimizedAfter(o, "closewindow", "a1"), ["0xb2"]);
assert.strictEqual(L.minimizedAfter(o, "openwindow", "a1,1,kitty,t"), o);

const mon = { name: "eDP-1", x: 0, y: 0, width: 1920, height: 1080, scale: 1.25, reserved: [0, 24, 0, 0], activeWorkspace: { name: "1" } };
const win = { address: "0x1", at: [10, 20], size: [300, 200], workspace: { name: "1" }, monitor: 0, floating: true, fullscreen: 0, mapped: true, hidden: false, focusHistoryID: 0, title: "a" };
const k = L.geoKey([mon], [win]);
assert.deepStrictEqual(L.geoKey([mon], [{ ...win, title: "b" }]), k);
assert.notStrictEqual(L.geoKey([mon], [{ ...win, at: [11, 20] }]).place, k.place);
const f = L.geoKey([mon], [{ ...win, focusHistoryID: 1 }]);
assert.strictEqual(f.place, k.place);
assert.notStrictEqual(f.focus, k.focus);
console.log("hub-logic: ok");
