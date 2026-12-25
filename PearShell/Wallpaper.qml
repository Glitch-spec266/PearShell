// Wallpaper: draws the picture the host desktop chose ("externalWallpaper" and "wallpaperPath" in settings.json).
// Without externalWallpaper this creates no surface and awww keeps drawing the wallpaper.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root
    property bool external: false
    property string path: ""

    FileView {
        id: store
        path: Quickshell.env("HOME") + "/.config/macbar/settings.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var o = JSON.parse(text());
                root.external = o.externalWallpaper === true;
                if (typeof o.wallpaperPath === "string") root.path = o.wallpaperPath;
            } catch (err) { }        // half-written: the next change brings the whole file
        }
    }

    Variants {
        model: root.external ? Quickshell.screens : []
        PanelWindow {
            id: w
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "black"
            WlrLayershell.namespace: "macwallpaper"
            WlrLayershell.layer: WlrLayer.Background
            mask: Region { }

            property bool flip: false
            readonly property string want: root.path
            onWantChanged: show()
            Component.onCompleted: show()
            function show() {
                if (want === "") return;
                var next = flip ? a : b;
                next.source = "file://" + want.split("/").map(encodeURIComponent).join("/");
            }
            function ready(img) {
                if (img.status !== Image.Ready || (img === a) !== flip) return;
                flip = !flip;
            }
            component Picture: Image {
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                sourceSize: Qt.size(Math.round(w.width * w.devicePixelRatio), 0)
                Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }
            }
            Picture { id: a; opacity: w.flip ? 0 : 1; onStatusChanged: w.ready(a) }
            Picture { id: b; opacity: w.flip ? 1 : 0; onStatusChanged: w.ready(b) }
        }
    }
}
