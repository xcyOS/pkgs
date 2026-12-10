// Clipboard -- the clipboard history (Super+V: `xcy shell ipc clipboard`)
// from `xcy clip list --json`. Type to filter, Enter or a click puts an
// entry back on the clipboard (`xcy clip copy ID`), Delete forgets it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.widgets

PanelWindow {
    id: win

    property var entries: []
    property string query: ""
    property int current: 0
    readonly property var shown: win.entries.filter(e => e.preview.toLowerCase().includes(win.query.toLowerCase()))

    function pick(i: int): void {
        const e = win.shown[i];
        if (e === undefined)
            return;
        Sys.run(["xcy", "clip", "copy", String(e.id)]);
        Shell.clipboardOpen = false;
    }

    visible: Shell.clipboardOpen && !Shell.locked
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
    WlrLayershell.namespace: "xcyos-clipboard"

    onVisibleChanged: {
        if (visible) {
            win.query = "";
            win.current = 0;
            list.running = true;
        }
    }

    Process {
        id: list

        command: ["xcy", "clip", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    if (d.v === 1)
                        win.entries = d.entries;
                } catch (e) {
                    win.entries = [];
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.clipboardOpen = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: 560
        height: 460
        radius: Theme.radius
        color: Theme.background
        border.width: Theme.hairline
        border.color: Theme.border

        MouseArea {
            anchors.fill: parent
        }

        Field {
            id: filter

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.pad
            placeholder: "Clipboard history: type to filter"
            focus: true
            onTextChanged: {
                win.query = filter.text;
                win.current = 0;
            }
            onAccepted: win.pick(win.current)
            Keys.onEscapePressed: Shell.clipboardOpen = false
            Keys.onDownPressed: win.current = Math.min(win.current + 1, win.shown.length - 1)
            Keys.onUpPressed: win.current = Math.max(win.current - 1, 0)
            Keys.onDeletePressed: {
                const e = win.shown[win.current];
                if (e !== undefined) {
                    Sys.run(["xcy", "clip", "delete", String(e.id)]);
                    win.entries = win.entries.filter(x => x.id !== e.id);
                }
            }
        }

        ListView {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: filter.bottom
            anchors.bottom: parent.bottom
            anchors.margins: Theme.pad
            clip: true
            spacing: 2
            model: win.shown
            currentIndex: win.current

            delegate: Rectangle {
                required property var modelData
                required property int index

                width: ListView.view.width
                height: 30
                radius: Theme.radiusSmall
                color: index === win.current ? Theme.raised : "transparent"

                Txt {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.gap
                    text: parent.modelData.preview
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.pick(parent.index)
                }
            }
        }

        Txt {
            anchors.centerIn: parent
            visible: win.shown.length === 0
            dim: true
            text: "Nothing copied yet"
        }
    }
}
