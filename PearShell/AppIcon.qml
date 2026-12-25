import QtQuick
import QtQuick.Effects
import Quickshell

Item {
    id: icon
    property url source: ""
    property string iconName: ""
    property string appId: ""
    property string style: "default"
    property color tintColor: "#0a84ff"
    property size sourceSize: Qt.size(128, 128)
    property bool pressed: false
    property bool shadow: false
    readonly property bool clear: style === "clear"
    readonly property bool tile: clear || style === "dark" || style === "tinted"
    readonly property string symbolic: {
        if (!clear) return "";
        const names = [iconName, appId.replace(/\.desktop$/i, "")];
        for (let i = 0; i < names.length; i++) {
            const name = names[i];
            if (!name || name.indexOf("/") >= 0) continue;
            const shortName = name.split(".").pop().toLowerCase();
            const candidates = [name, name.toLowerCase(), shortName];
            for (let j = 0; j < candidates.length; j++) {
                const candidate = candidates[j];
                const path = Quickshell.iconPath(candidate.endsWith("-symbolic") ? candidate : candidate + "-symbolic", true);
                if (path) return path;
            }
        }
        return "";
    }

    Rectangle {
        anchors.fill: parent
        visible: icon.tile
        radius: width * 0.23
        gradient: Gradient {
            GradientStop { position: 0; color: "#99505256" }
            GradientStop { position: 1; color: "#bb15161a" }
        }
        border.width: 1
        border.color: "#66ffffff"
    }
    Image {
        id: art
        anchors.centerIn: parent
        width: parent.width * (icon.tile ? 0.69 : 1)
        height: parent.height * (icon.tile ? 0.69 : 1)
        source: icon.symbolic || icon.source
        sourceSize: icon.sourceSize
        visible: !effect.visible
        asynchronous: true
        smooth: true
        mipmap: true
        fillMode: Image.PreserveAspectFit
    }
    MultiEffect {
        id: effect
        anchors.fill: art
        source: art
        visible: icon.clear || icon.style === "tinted" || icon.pressed || icon.shadow
        saturation: icon.clear || icon.style === "tinted" ? -1 : 0
        contrast: icon.clear && !icon.symbolic ? 0.35 : 0
        colorization: icon.symbolic || icon.style === "tinted" ? 1 : 0
        colorizationColor: icon.clear ? "white" : icon.tintColor
        brightness: (icon.symbolic ? 1 : (icon.clear ? 0.16 : 0)) - (icon.pressed ? 0.3 : 0)
        shadowEnabled: icon.shadow && !icon.tile
        shadowColor: "black"
        shadowOpacity: 0.32
        shadowBlur: 0.55
        shadowVerticalOffset: 3
    }
}
