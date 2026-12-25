const assert = require("assert"), { test } = require("node:test");
const D = require("./load.js")("DockOrder.js", ["key", "clean", "toggle", "move"]);

test("clean drops what is not an id", () => {
    assert.deepStrictEqual(D.clean(["firefox", null, 3, "", "Firefox.desktop", "kitty"]), ["firefox", "kitty"]);
    assert.strictEqual(D.clean({ a: 1 }), null);
});
test("toggle removes by key, adds at the end, and never adds without an id", () => {
    assert.deepStrictEqual(D.toggle(["Alacritty.desktop", "b"], "alacritty", "Alacritty"), ["b"]);
    assert.deepStrictEqual(D.toggle(["b"], "c", "C"), ["b", "C"]);
    assert.deepStrictEqual(D.toggle(["b"], "c", undefined), ["b"]);
});
test("move", () => {
    const p = ["__apps", "a", "b", "c"], k = ["__apps", "a", "b", "c"];
    assert.deepStrictEqual(D.move(p, k, 1, 3), ["__apps", "b", "c", "a"]);
    assert.deepStrictEqual(D.move(p, k, 3, 0), ["c", "__apps", "a", "b"]);
    assert.deepStrictEqual(D.move(p, k, 9, 0), p);
    assert.deepStrictEqual(D.move(p, k, 0, 99), ["a", "b", "c", "__apps"]);
});
test("a pin that is not installed stays behind the one it followed", () => {
    const p = ["gone0", "a", "gone1", "gone2", "b", "c"], k = ["a", "b", "c"];
    assert.deepStrictEqual(D.move(p, k, 0, 2), ["gone0", "b", "c", "a", "gone1", "gone2"]);
});
