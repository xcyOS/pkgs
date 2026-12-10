// PowerMenu -- lock, log out, suspend, hibernate, reboot, power off
// (Super+Shift+Escape: `xcy shell ipc power`, ADR-X26). The verbs are
// `xcy session list` (hibernate only where it can work); each runs
// `xcy session VERB`, which goes through elogind. Everything but lock asks
// once more. Escape or a click outside closes it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.widgets

PanelWindow {
    id: win

    // the verbs this machine offers, in menu order
    property var verbs: ["lock", "logout", "suspend", "reboot", "poweroff"]
    // the verb waiting for its confirmation, or ""
    property string pending: ""

    function label(verb: string): string {
        const names = {
            lock: "Lock",
            logout: "Log out",
            suspend: "Suspend",
            hibernate: "Hibernate",
            reboot: "Reboot",
            poweroff: "Power off"
        };
        return names[verb] ?? verb;
    }

    function pick(verb: string): void {
        if (verb !== "lock" && win.pending !== verb) {
            win.pending = verb;
            return;
        }
        Shell.powerOpen = false;
        Sys.run(["xcy", "session", verb]);
    }

    visible: Shell.powerOpen && !Shell.locked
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
    WlrLayershell.namespace: "xcyos-power"

    onVisibleChanged: {
        win.pending = "";
        if (visible)
            listProc.running = true;
    }

    Process {
        id: listProc

        command: ["xcy", "session", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const got = this.text.split("\n").map(l => l.trim()).filter(l => l !== "");
                if (got.length > 0)
                    win.verbs = got;
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.powerOpen = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: buttons.implicitWidth + 4 * Theme.pad
        height: body.implicitHeight + 3 * Theme.pad
        radius: Theme.radius
        color: Theme.background
        border.width: Theme.hairline
        border.color: Theme.border
        focus: true
        Keys.onEscapePressed: Shell.powerOpen = false

        // clicks inside stay inside
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: body

            anchors.centerIn: parent
            spacing: Theme.pad

            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                font.pixelSize: Theme.textLarge
                font.bold: true
                text: win.pending === "" ? "Leave the desktop" : win.label(win.pending) + " now? Click it again."
            }

            Row {
                id: buttons

                spacing: Theme.gap

                Repeater {
                    model: win.verbs

                    Btn {
                        required property string modelData

                        implicitWidth: 112
                        implicitHeight: 64
                        primary: win.pending === modelData
                        label: win.label(modelData)
                        onClicked: win.pick(modelData)
                    }
                }
            }

            Btn {
                anchors.horizontalCenter: parent.horizontalCenter
                label: "Cancel"
                onClicked: Shell.powerOpen = false
            }
        }
    }
}
