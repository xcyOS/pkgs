// AudioPanel -- outputs, inputs and the streams that play
// (`xcy shell audio sinks|sources|streams --json`): pick the default
// device, set a volume per device or stream (`xcy shell audio default ID`,
// `xcy shell audio volume ID PCT`).
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Column {
    id: root

    property var sinks: []
    property var sources: []
    property var streams: []

    function reload(): void {
        sinkProc.running = true;
        sourceProc.running = true;
        streamProc.running = true;
    }

    function parse(text: string): var {
        try {
            const d = JSON.parse(text);
            return d.v === 1 ? d.nodes : [];
        } catch (e) {
            return [];
        }
    }

    function change(argv: var): void {
        Sys.run(["xcy", "shell", "audio"].concat(argv));
        later.restart();
    }

    spacing: Theme.gap
    Component.onCompleted: root.reload()

    Process {
        id: sinkProc

        command: ["xcy", "shell", "audio", "sinks", "--json"]
        stdout: StdioCollector {
            onStreamFinished: root.sinks = root.parse(this.text)
        }
    }
    Process {
        id: sourceProc

        command: ["xcy", "shell", "audio", "sources", "--json"]
        stdout: StdioCollector {
            onStreamFinished: root.sources = root.parse(this.text)
        }
    }
    Process {
        id: streamProc

        command: ["xcy", "shell", "audio", "streams", "--json"]
        stdout: StdioCollector {
            onStreamFinished: root.streams = root.parse(this.text)
        }
    }
    Timer {
        id: later

        interval: 600
        onTriggered: root.reload()
    }

    Repeater {
        model: [
            {
                title: "Output",
                nodes: root.sinks
            },
            {
                title: "Input",
                nodes: root.sources
            },
            {
                title: "Playing",
                nodes: root.streams
            }
        ]

        Column {
            id: group

            required property var modelData
            // outputs and inputs can be the default; streams cannot
            readonly property bool device: modelData.title !== "Playing"

            width: root.width
            spacing: 4
            visible: modelData.nodes.length > 0

            Txt {
                font.bold: true
                text: group.modelData.title
            }

            Repeater {
                model: group.modelData.nodes

                Column {
                    id: node

                    required property var modelData

                    width: root.width

                    Txt {
                        width: parent.width
                        color: node.modelData.default ? Theme.accent : Theme.foreground
                        text: node.modelData.description + (node.modelData.muted ? " (muted)" : "")

                        MouseArea {
                            anchors.fill: parent
                            enabled: group.device
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.change(["default", String(node.modelData.id)])
                        }
                    }
                    Slider {
                        width: parent.width
                        from: 0
                        to: 150
                        step: 5
                        value: node.modelData.volume ?? 0
                        onMoved: v => root.change(["volume", String(node.modelData.id), String(v)])
                    }
                }
            }
        }
    }

    Btn {
        label: "Sound settings"
        onClicked: Shell.openSettings("Sound")
    }
}
