// ThemePage -- Appearance: the themes `xcy theme list --json` knows, the
// active one marked; a click runs `xcy theme set NAME`, which re-renders
// every themed program; the shell follows through the state document.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Item {
    id: root

    property var themes: []
    property string current: Theme.name
    property string busy: ""

    onVisibleChanged: {
        if (visible)
            list.running = true;
    }

    Process {
        id: list

        command: ["xcy", "theme", "list", "--json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    if (d.v === 1) {
                        root.themes = d.themes;
                        root.current = d.current;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: setter

        onExited: (code, exitStatus) => {
            root.busy = "";
            list.running = true;
            Theme.reload();
        }
    }

    Column {
        anchors.fill: parent
        spacing: Theme.pad

        Txt {
            font.pixelSize: Theme.textLarge + 4
            font.bold: true
            text: "Appearance"
        }
        Txt {
            dim: true
            text: "The palette of the bar, the launcher, the terminals and every desktop."
        }

        Flow {
            width: parent.width
            spacing: Theme.pad

            Repeater {
                model: root.themes

                Btn {
                    required property string modelData

                    label: modelData
                    primary: modelData === root.current
                    busy: root.busy === modelData
                    enabled: root.busy === ""
                    onClicked: {
                        root.busy = modelData;
                        setter.command = ["xcy", "theme", "set", modelData];
                        setter.running = true;
                    }
                }
            }
        }

        // the palette in use
        Row {
            spacing: Theme.gap

            Repeater {
                model: [Theme.background, Theme.surface, Theme.foreground, Theme.muted, Theme.accent, Theme.selection, Theme.success, Theme.warning, Theme.error]

                Rectangle {
                    required property color modelData

                    width: 36
                    height: 36
                    radius: Theme.radiusSmall
                    color: modelData
                    border.width: Theme.hairline
                    border.color: Theme.border
                }
            }
        }
    }
}
