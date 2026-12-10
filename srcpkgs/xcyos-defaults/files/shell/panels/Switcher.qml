// Switcher -- Alt+Tab (`xcy shell ipc switcher next|prev`, ADR-X30): the
// open windows, most recently used first. Alt+Tab opens it on the window
// before this one and moves on; Alt+Shift+Tab moves back; releasing Alt,
// Enter or a click picks; Escape cancels.
//
// The order: niri and Hyprland from `xcy shell windows --json`
// (focus_timestamp, focusHistoryID); on mango and labwc from
// wlr-foreign-toplevel, the activations this shell saw (ToplevelManager).
// The surface takes the keyboard (exclusive), so the release of Alt
// reaches Keys.onReleased; when a compositor delivers no release (Alt let
// go before the surface was mapped), Enter, a click or Escape still end
// it, and it cancels itself after 15 s without a key.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

PanelWindow {
    id: win

    // [{id, title, appId, workspace, handle}], most recent first
    property var entries: []
    property int current: 0
    // steps that came before the list did
    property int pendingSteps: 0
    property bool loading: false
    // toplevels by their last activation (no IPC order on mango, labwc)
    property var recent: []
    readonly property bool useIpc: Quickshell.env("NIRI_SOCKET") !== null || Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") !== null

    function wrap(i: int): int {
        const n = Math.min(win.entries.length, 12);
        return n === 0 ? 0 : ((i % n) + n) % n;
    }

    function step(dir: string): void {
        const d = dir === "prev" ? -1 : 1;
        if (!Shell.switcherOpen) {
            win.pendingSteps = d;
            Shell.switcherOpen = true;
            win.load();
        } else if (win.loading) {
            win.pendingSteps += d;
        } else {
            win.current = win.wrap(win.current + d);
        }
        idle.restart();
    }

    function load(): void {
        win.entries = [];
        win.current = 0;
        if (win.useIpc) {
            win.loading = true;
            windowsProc.running = true;
            return;
        }
        const all = Array.from(ToplevelManager.toplevels.values);
        const seen = win.recent.filter(t => all.includes(t));
        const order = seen.concat(all.filter(t => !seen.includes(t)));
        win.entries = order.map(t => ({
                    id: "",
                    title: t.title,
                    appId: t.appId,
                    workspace: "",
                    handle: t
                }));
        win.settle();
    }

    function settle(): void {
        win.loading = false;
        if (win.entries.length === 0) {
            Shell.switcherOpen = false;
            return;
        }
        win.current = win.wrap(win.pendingSteps);
        win.pendingSteps = 0;
    }

    function pick(i: int): void {
        const e = win.entries[i];
        Shell.switcherOpen = false;
        if (!e)
            return;
        if (e.handle)
            e.handle.activate();
        else if (e.id !== "")
            Sys.run(["xcy", "shell", "focus-window", e.id]);
    }

    function iconOf(appId: string): string {
        const de = DesktopEntries.byId(appId);
        return Quickshell.iconPath(de ? de.icon : appId, "application-x-executable");
    }

    visible: Shell.switcherOpen && !Shell.locked
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "xcyos-switcher"

    onVisibleChanged: {
        if (visible)
            keyCatcher.forceActiveFocus();
    }

    Connections {
        target: Shell

        function onSwitcherStep(dir: string): void {
            win.step(dir);
        }
    }

    // the activation order, kept where no IPC gives it
    Connections {
        target: win.useIpc ? null : ToplevelManager

        function onActiveToplevelChanged(): void {
            const t = ToplevelManager.activeToplevel;
            if (t)
                win.recent = [t].concat(win.recent.filter(x => x !== t)).slice(0, 64);
        }
    }

    Process {
        id: windowsProc

        command: ["xcy", "shell", "windows", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    if (d.v === 1)
                        win.entries = d.windows.map(w => ({
                                    id: w.id,
                                    title: w.title,
                                    appId: w.app_id,
                                    workspace: w.workspace,
                                    handle: null
                                }));
                } catch (e) {}
                win.settle();
            }
        }
    }

    Timer {
        id: idle

        interval: 15000
        running: win.visible
        onTriggered: Shell.switcherOpen = false
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.switcherOpen = false
    }

    Item {
        id: keyCatcher

        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            idle.restart();
            if (event.key === Qt.Key_Escape)
                Shell.switcherOpen = false;
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                win.pick(win.current);
            else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier)))
                win.current = win.wrap(win.current - 1);
            else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right || event.key === Qt.Key_Down)
                win.current = win.wrap(win.current + 1);
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
                win.current = win.wrap(win.current - 1);
            event.accepted = true;
        }
        Keys.onReleased: event => {
            if (event.key === Qt.Key_Alt || event.key === Qt.Key_AltGr || event.key === Qt.Key_Meta)
                win.pick(win.current);
            event.accepted = true;
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 640)
        height: list.implicitHeight + 2 * Theme.pad
        radius: Theme.radius
        color: Theme.background
        border.width: Theme.hairline
        border.color: Theme.border

        // swallow clicks between the rows
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: list

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Theme.pad
            spacing: 2

            Txt {
                width: parent.width
                visible: win.entries.length === 0
                dim: true
                horizontalAlignment: Text.AlignHCenter
                text: win.loading ? "..." : "No windows"
            }

            Repeater {
                model: win.entries.slice(0, 12)

                Rectangle {
                    id: row

                    required property var modelData
                    required property int index

                    width: list.width
                    height: 44
                    radius: Theme.radiusSmall
                    color: row.index === win.current ? Theme.raised : "transparent"
                    border.width: row.index === win.current ? Theme.hairline : 0
                    border.color: Theme.accent

                    IconImage {
                        id: icon

                        anchors.left: parent.left
                        anchors.leftMargin: Theme.gap
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 28
                        source: win.iconOf(row.modelData.appId ?? "")
                    }

                    Txt {
                        anchors.left: icon.right
                        anchors.leftMargin: Theme.gap
                        anchors.right: ws.left
                        anchors.rightMargin: Theme.gap
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.title || row.modelData.appId || "?"
                    }

                    Txt {
                        id: ws

                        anchors.right: parent.right
                        anchors.rightMargin: Theme.gap
                        anchors.verticalCenter: parent.verticalCenter
                        dim: true
                        font.pixelSize: Theme.textSmall
                        text: row.modelData.workspace ? "workspace " + row.modelData.workspace : ""
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: win.current = row.index
                        onClicked: win.pick(row.index)
                    }
                }
            }
        }
    }
}
