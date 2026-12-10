// KeysOverlay -- the key cheat sheet (Super+/: `xcy shell ipc keys`),
// from `xcy keys --json`, generated from the desktop's real keybind
// files. When that is not available it shows what `xcy keys` prints, and
// says so when neither works. Any key or click closes it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.widgets

PanelWindow {
    id: win

    // [{keys, what}] from the JSON, or [] and `plain` instead
    property var rows: []
    property string plain: ""

    // one row of whatever shape `xcy keys --json` gives: the first string
    // field is the chord, the others its description
    function row(o: var): var {
        const vals = Object.keys(o).map(k => o[k]).filter(v => typeof v === "string" || Array.isArray(v)).map(v => Array.isArray(v) ? v.join(" + ") : v);
        const keys = o.keys ?? o.key ?? o.chord ?? vals[0] ?? "";
        const what = o.description ?? o.action ?? o.what ?? o.command ?? vals.slice(1).join("  ");
        return {
            keys: Array.isArray(keys) ? keys.join(" + ") : String(keys),
            what: String(what)
        };
    }

    function load(text: string): void {
        try {
            const d = JSON.parse(text);
            const list = Array.isArray(d) ? d : (d.binds ?? d.keys ?? d.bindings ?? []);
            win.rows = list.map(win.row);
            win.plain = "";
        } catch (e) {
            win.rows = [];
            plainProc.running = true;
        }
    }

    visible: Shell.keysOpen && !Shell.locked
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.scrim
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "xcyos-keys"

    onVisibleChanged: {
        if (visible)
            jsonProc.running = true;
    }

    Process {
        id: jsonProc

        command: ["xcy", "keys", "--json"]
        stdout: StdioCollector {
            onStreamFinished: win.load(this.text)
        }
    }

    Process {
        id: plainProc

        command: ["xcy", "keys"]
        stdout: StdioCollector {
            onStreamFinished: win.plain = this.text.trim() !== "" ? this.text : "The key cheat sheet is not available (xcy keys)."
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.keysOpen = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 900)
        height: Math.min(parent.height - 80, 640)
        radius: Theme.radius
        color: Theme.background
        border.width: Theme.hairline
        border.color: Theme.border
        focus: true
        Keys.onPressed: Shell.keysOpen = false

        Txt {
            id: head

            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Theme.pad * 1.5
            font.pixelSize: Theme.textLarge
            font.bold: true
            text: "Keys"
        }

        Flickable {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: head.bottom
            anchors.bottom: parent.bottom
            anchors.margins: Theme.pad * 1.5
            clip: true
            contentHeight: grid.implicitHeight + plainText.implicitHeight

            Flow {
                id: grid

                width: parent.width
                spacing: Theme.gap

                Repeater {
                    model: win.rows

                    Row {
                        required property var modelData

                        width: grid.width / 2 - Theme.gap
                        spacing: Theme.gap

                        Txt {
                            width: 170
                            color: Theme.accent
                            font.family: Theme.monoFamily
                            text: parent.modelData.keys
                        }
                        Txt {
                            width: parent.width - 170 - Theme.gap
                            text: parent.modelData.what
                        }
                    }
                }
            }

            Text {
                id: plainText

                anchors.top: grid.bottom
                width: parent.width
                visible: win.plain !== ""
                color: Theme.foreground
                font.family: Theme.monoFamily
                font.pixelSize: Theme.textNormal - 1
                wrapMode: Text.Wrap
                text: win.plain
            }
        }
    }
}
