// BtPanel -- Bluetooth devices (`xcy shell bt devices --json`): power, a
// scan, and per device connect, disconnect or pair (`xcy shell bt …`,
// which is `xcy bt`).
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Column {
    id: root

    property var doc: ({
            powered: false,
            devices: []
        })
    property string busy: ""

    function reload(): void {
        list.running = true;
    }

    function act(verb: string, mac: string): void {
        if (actProc.running)
            return;
        root.busy = mac;
        actProc.command = ["xcy", "shell", "bt", verb, mac];
        actProc.running = true;
    }

    spacing: Theme.gap
    Component.onCompleted: root.reload()

    Process {
        id: list

        command: ["xcy", "shell", "bt", "devices", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    if (d.v === 1)
                        root.doc = d;
                } catch (e) {}
            }
        }
    }

    Process {
        id: actProc

        onExited: (code, status) => {
            root.busy = "";
            root.reload();
        }
    }

    Row {
        spacing: Theme.gap

        Txt {
            width: 140
            height: 30
            font.bold: true
            text: "Bluetooth"
        }
        Btn {
            label: root.doc.powered ? "Turn off" : "Turn on"
            onClicked: {
                actProc.command = ["xcy", "shell", "bt", "power", root.doc.powered ? "off" : "on"];
                actProc.running = true;
            }
        }
        Btn {
            label: "Scan 10 s"
            busy: root.busy === "scan"
            onClicked: {
                root.busy = "scan";
                actProc.command = ["xcy", "shell", "bt", "scan", "10"];
                actProc.running = true;
            }
        }
    }

    Repeater {
        model: root.doc.devices

        Row {
            required property var modelData

            spacing: Theme.gap

            Txt {
                width: root.width - actBtn.width - Theme.gap
                height: 30
                text: (parent.modelData.connected ? "* " : "") + (parent.modelData.name || parent.modelData.mac)
            }
            Btn {
                id: actBtn

                busy: root.busy === parent.modelData.mac
                label: parent.modelData.connected ? "Disconnect" : (parent.modelData.paired ? "Connect" : "Pair")
                onClicked: root.act(parent.modelData.connected ? "disconnect" : (parent.modelData.paired ? "connect" : "pair"), parent.modelData.mac)
            }
        }
    }

    Txt {
        visible: root.doc.devices.length === 0
        dim: true
        text: "No devices yet: Scan, then Pair."
    }
}
