// ShellPage -- which desktop shell draws this desktop (`xcy shell list`,
// `xcy shell use ID`); the change applies from the next login.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Item {
    id: root

    property string listing: ""
    property string note: ""

    onVisibleChanged: {
        if (visible)
            lister.running = true;
    }

    Process {
        id: lister

        command: ["xcy", "shell", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.listing = this.text
        }
    }

    Process {
        id: chooser

        stdout: StdioCollector {
            onStreamFinished: root.note = this.text
        }
        // a refusal (`xcy shell use` says why on stderr)
        stderr: StdioCollector {
            onStreamFinished: {
                if (this.text !== "")
                    root.note = this.text;
            }
        }
        onExited: (code, exitStatus) => lister.running = true
    }

    Column {
        anchors.fill: parent
        spacing: Theme.pad

        Txt {
            font.pixelSize: Theme.textLarge + 4
            font.bold: true
            text: "Shell"
        }
        Txt {
            dim: true
            width: parent.width
            wrapMode: Text.Wrap
            text: "The bar, launcher, notifications and lock screen. Any piece a shell lacks comes from the classic tools; the choice applies from the next login."
        }
        Row {
            spacing: Theme.gap

            Btn {
                label: "Use the xcyOS shell"
                onClicked: {
                    chooser.command = ["xcy", "shell", "use", "quickshell"];
                    chooser.running = true;
                }
            }
            Btn {
                label: "Use the classic tools"
                onClicked: {
                    chooser.command = ["xcy", "shell", "use", "classic"];
                    chooser.running = true;
                }
            }
        }
        // ADR-X29: third-party shells; `--install` asks for the password
        // (pkexec) and installs their packages first. A shell that does
        // not run on a desktop is refused there, with the reason below.
        Row {
            spacing: Theme.gap

            Btn {
                label: "DankMaterialShell"
                onClicked: {
                    chooser.command = ["xcy", "shell", "use", "dms", "--install"];
                    chooser.running = true;
                }
            }
            Btn {
                label: "Noctalia"
                onClicked: {
                    chooser.command = ["xcy", "shell", "use", "noctalia", "--install"];
                    chooser.running = true;
                }
            }
            Btn {
                label: "Caelestia (Hyprland)"
                onClicked: {
                    chooser.command = ["xcy", "shell", "use", "caelestia", "--on", "hyprland", "--install"];
                    chooser.running = true;
                }
            }
        }
        Txt {
            visible: root.note !== ""
            color: Theme.accent
            text: root.note
        }
        Text {
            width: parent.width
            color: Theme.foreground
            font.family: Theme.monoFamily
            font.pixelSize: Theme.textNormal - 1
            wrapMode: Text.Wrap
            text: root.listing
        }
    }
}
