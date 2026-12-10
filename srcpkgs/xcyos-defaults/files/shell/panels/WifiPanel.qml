// WifiPanel -- networks in range (`xcy shell wifi list --json`); a click
// connects. A new secured network asks for its password here; it goes to
// `xcy shell wifi connect SSID --password-stdin` on stdin, never on a
// command line.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Column {
    id: root

    property var doc: ({
            enabled: true,
            networks: []
        })
    property string asking: ""
    property string message: ""

    function reload(): void {
        list.running = true;
    }

    function connect(net: var): void {
        if (net.active) {
            Sys.run(["xcy", "shell", "wifi", "disconnect"]);
            later.restart();
        } else if (net.secure && !net.known) {
            root.asking = net.ssid;
        } else {
            root.message = "Connecting to " + net.ssid + "...";
            conn.command = ["xcy", "shell", "wifi", "connect", net.ssid];
            conn.running = true;
        }
    }

    function sendPassword(pw: string): void {
        root.message = "Connecting to " + root.asking + "...";
        conn.pending = pw;
        conn.command = ["xcy", "shell", "wifi", "connect", root.asking, "--password-stdin"];
        conn.running = true;
        root.asking = "";
        pw.text = "";
    }

    spacing: Theme.gap
    Component.onCompleted: root.reload()

    Process {
        id: list

        command: ["xcy", "shell", "wifi", "list", "--json"]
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
        id: conn

        property string pending: ""

        stdinEnabled: true
        stdout: StdioCollector {
            onStreamFinished: root.message = this.text.trim()
        }
        onStarted: {
            if (conn.pending !== "") {
                conn.write(conn.pending + "\n");
                conn.pending = "";
            }
        }
        onExited: (code, status) => {
            if (code !== 0 && root.message.startsWith("Connecting"))
                root.message = "Could not connect (wrong password?)";
            root.reload();
        }
    }

    Timer {
        id: later

        interval: 3000
        onTriggered: root.reload()
    }

    Row {
        spacing: Theme.gap

        Txt {
            width: 160
            height: 30
            font.bold: true
            text: "Wi-Fi"
        }
        Btn {
            label: root.doc.enabled ? "Turn off" : "Turn on"
            onClicked: {
                Sys.run(["xcy", "shell", "wifi", root.doc.enabled ? "off" : "on"]);
                later.restart();
            }
        }
        Btn {
            label: "Scan"
            onClicked: {
                Sys.run(["xcy", "shell", "wifi", "scan"]);
                later.restart();
            }
        }
    }

    Repeater {
        model: root.doc.networks

        Rectangle {
            required property var modelData

            width: root.width
            height: 32
            radius: Theme.radiusSmall
            color: modelData.active ? Theme.raised : (area.containsMouse ? Theme.surface : "transparent")

            Txt {
                anchors.left: parent.left
                anchors.leftMargin: Theme.gap
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 90
                text: (parent.modelData.active ? "* " : "") + parent.modelData.ssid
            }
            Txt {
                anchors.right: parent.right
                anchors.rightMargin: Theme.gap
                anchors.verticalCenter: parent.verticalCenter
                dim: true
                text: parent.modelData.signal + "%" + (parent.modelData.secure ? " lock" : "")
            }
            MouseArea {
                id: area

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.connect(parent.modelData)
            }
        }
    }

    // the password of a new secured network
    Row {
        visible: root.asking !== ""
        spacing: Theme.gap

        Field {
            id: pw

            width: root.width - go.width - Theme.gap
            secret: true
            placeholder: "Password for " + root.asking
            onAccepted: root.sendPassword(pw.text)
        }
        Btn {
            id: go

            primary: true
            label: "Connect"
            onClicked: root.sendPassword(pw.text)
        }
    }

    Txt {
        visible: root.message !== ""
        width: root.width
        dim: true
        wrapMode: Text.Wrap
        text: root.message
    }
}
