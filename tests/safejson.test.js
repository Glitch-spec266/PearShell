const assert = require("assert"), { test } = require("node:test");
const S = require("./load.js")("SafeJson.js", ["parse", "pick"]);

test("a good file is used", () => assert.deepStrictEqual(S.pick('["a"]', '["b"]'), { data: ["a"], from: "file" }));
test("an empty, cut or non-object file falls back to the backup", () => {
    for (const bad of ["", "[\"a\", ", "null", "3", undefined]) assert.deepStrictEqual(S.pick(bad, '["b"]'), { data: ["b"], from: "backup" });
});
test("nothing usable", () => assert.deepStrictEqual(S.pick("{", ""), { data: null, from: "none" }));
