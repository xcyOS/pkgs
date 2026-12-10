// Theme -- every colour, size and font the shell uses. Colours come from
// the active xcy theme (`xcy theme current --json`); the values below are
// cobalt-night, the default, until xcy answers. Nothing else in the shell
// writes a hex value.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string name: "cobalt-night"
    property bool dark: true

    // the palette (colors.toml)
    property color accent: "#58a6ff"
    property color background: "#0d1117"
    property color foreground: "#e6edf3"
    property color muted: "#8b949e"
    property color selection: "#1f6feb"
    property color border: "#30363d"
    property color success: "#3fb950"
    property color warning: "#d29922"
    property color error: "#f85149"

    // derived surfaces: the background lifted toward the ink
    readonly property color surface: Qt.tint(root.background, Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.05))
    readonly property color raised: Qt.tint(root.background, Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.10))
    readonly property color scrim: Qt.rgba(root.background.r, root.background.g, root.background.b, 0.72)
    readonly property color onAccent: root.dark ? root.background : "#ffffff"

    // geometry
    readonly property int barHeight: 34
    readonly property int radius: 10
    readonly property int radiusSmall: 6
    readonly property int gap: 8
    readonly property int pad: 12
    readonly property int hairline: 1

    // type
    readonly property string fontFamily: "Noto Sans"
    readonly property string monoFamily: "DejaVu Sans Mono"
    readonly property int textSmall: 11
    readonly property int textNormal: 13
    readonly property int textLarge: 16
    readonly property int textHuge: 56

    // motion
    readonly property int fast: 120
    readonly property int normal: 200

    function apply(text: string): void {
        let d;
        try {
            d = JSON.parse(text);
        } catch (e) {
            return;
        }
        if (d.v !== 1 || !d.colors)
            return;
        const c = d.colors;
        root.name = d.name ?? root.name;
        root.dark = d.dark ?? true;
        for (const key of ["accent", "background", "foreground", "muted", "selection", "border", "success", "warning", "error"]) {
            if (typeof c[key] === "string")
                root[key] = c[key];
        }
    }

    function reload(): void {
        paletteProc.running = true;
    }

    Process {
        id: paletteProc

        command: ["xcy", "theme", "current", "--json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.apply(this.text)
        }
    }

    // `xcy theme set` changed the theme: the state document says so
    Connections {
        target: Sys

        function onThemeChanged(): void {
            root.reload();
        }
    }
}
