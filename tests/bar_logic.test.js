// node tests/bar_logic.test.js
const assert = require("assert"), fs = require("fs"), path = require("path");
const { execFileSync } = require("child_process");
const dir = path.join(__dirname, "..", "PearShell");
const src = fs.readFileSync(path.join(dir, "BarLogic.js"), "utf8").replace(/^\.pragma library/, "");
const L = new Function(src + "; return { bannerLife, fileQuery, shQuote, luaQuote, execLua, powerProfiles, hoursMinutes, osRelease };")();

// expire timeouts are milliseconds
assert.strictEqual(L.bannerLife(5000, false), 5000);
assert.strictEqual(L.bannerLife(-1, false), 6000);
assert.strictEqual(L.bannerLife(-1, true), 10000);
assert.strictEqual(L.bannerLife(0, false), 0);
assert.strictEqual(L.bannerLife(1e12, false), 2147483647);

assert.strictEqual(L.fileQuery("file "), "");
assert.strictEqual(L.fileQuery("find  My Notes "), "my notes");
assert.strictEqual(L.fileQuery("file"), null);
assert.strictEqual(L.fileQuery("Files"), null);
assert.strictEqual(L.fileQuery("Profile x"), null);

// every argument reaches the program unchanged: undo the Lua quoting, then let a real shell split the command
const args = ["a b", "it's", 'say "hi"', "back\\slash", "$HOME `id`", "line\nbreak", "", "-x", "é ü"];
const lua = L.execLua(["printf", "%s\\0"].concat(args), "/");
const inner = lua.match(/^hl\.dsp\.exec_cmd\("([\s\S]*)"\)$/)[1];
const cmd = inner.replace(/\\([\s\S])/g, (_, c) => c === "n" ? "\n" : c === "r" ? "\r" : c);
const got = execFileSync("sh", ["-c", cmd]).toString().split("\0").slice(0, -1);
assert.deepStrictEqual(got, args);

const pp = L.powerProfiles("  performance:\n    CpuDriver:  amd_pstate\n\n* balanced:\n    PlatformDriver: x\n\n  power-saver:\n");
assert.deepStrictEqual(pp, { list: ["performance", "balanced", "power-saver"], active: "balanced" });
assert.deepStrictEqual(L.powerProfiles(""), { list: [], active: "" });
assert.strictEqual(L.hoursMinutes(7500), "2:05");
assert.deepStrictEqual(L.osRelease('NAME="Fedora Linux"\nVERSION_ID=44\nID=fedora\nLOGO="fedora-logo-icon"\n'), { id: "fedora", logo: "fedora-logo-icon" });
assert.deepStrictEqual(L.osRelease(""), { id: "", logo: "" });

// a `font.family` that reads `font.weight` depends on the font it writes: a binding loop that floods the log
for (const f of fs.readdirSync(dir).filter(n => n.endsWith(".qml")))
    assert(!/font\.family:[^;\n]*(fontForWeight|forWeight)\(\s*(\w+\.)?font\./.test(fs.readFileSync(path.join(dir, f), "utf8")), f + ": font.family reads its own font");
console.log("bar_logic: ok");
