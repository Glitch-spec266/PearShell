.pragma library
// Reading a settings file that may be damaged (see JsonFile.qml). Pure functions, tested by tests/safejson.test.js.

// the object / list in `text`, or null when it is empty, cut short or not JSON
function parse(text) {
    try {
        var v = JSON.parse(text);
        return (v !== null && typeof v === "object") ? v : null;
    } catch (e) { return null; }
}

// what to use: the file, else the copy of the last good version, else nothing
function pick(text, backup) {
    var v = parse(text);
    if (v !== null) return { data: v, from: "file" };
    v = parse(backup);
    return { data: v, from: v !== null ? "backup" : "none" };
}
