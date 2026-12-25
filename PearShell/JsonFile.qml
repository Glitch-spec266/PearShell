// JsonFile: a settings file that a crash or a typing mistake cannot empty.
//   * written in one step (a temporary file that replaces the old one), and the last good text is also kept in <path>.bak
//   * a file that does not parse is put aside as <path>.broken and the backup is used instead; it is never overwritten with defaults
//   * save() does nothing until the file has been read
// Use `parsed` for the data (first load, and again whenever another program changes the file with watchChanges on) and `missing` for
// "nothing saved yet".
import QtQuick
import Quickshell.Io
import "SafeJson.js" as Safe

FileView {
    id: f

    property bool ready: false           // the file has been read (or is known not to exist): saving is allowed
    property string good: ""             // the text of the last good version, read or written
    signal parsed(var data)
    signal missing()

    printErrors: false
    onFileChanged: reload()
    onLoaded: {
        var t = text();
        if (ready && t === good) return;                          // our own save coming back
        var r = Safe.pick(t, ready ? good : bak.text());
        if (r.from !== "file" && ready) return;                   // damaged while we run: the values in memory stay
        if (r.from !== "file") { console.warn("[pearshell]", path, "is damaged, using", r.from === "backup" ? "the backup" : "the defaults"); aside.setText(t); }
        ready = true;
        if (r.data === null) { missing(); return; }
        good = r.from === "file" ? t : JSON.stringify(r.data, null, 2);
        if (r.from === "file") bak.setText(t); else setText(good);
        parsed(r.data);
    }
    onLoadFailed: error => {
        if (ready) return;
        // only a file that does not exist may be written later: one that cannot be read is left alone
        ready = error === FileViewError.FileNotFound;
        missing();
    }

    function save(data) {
        if (!ready) return;
        var t = JSON.stringify(data, null, 2);
        if (t === good) return;
        good = t;
        setText(t);
        bak.setText(t);
    }

    property FileView bak: FileView { path: f.path === "" ? "" : f.path + ".bak"; preload: false; blockLoading: true; printErrors: false }
    property FileView aside: FileView { path: f.path === "" ? "" : f.path + ".broken"; preload: false; printErrors: false }
}
