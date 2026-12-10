// Workspaces -- the workspaces of one screen, whatever the compositor:
//   Hyprland  its IPC socket (Quickshell.Hyprland), event driven
//   niri,     ext-workspace-v1 (Quickshell.WindowManager), event driven
//   mango,
//   labwc     (labwc 0.20 serves ext-workspace-v1; when it does not answer,
//             the poll below finds no IPC and the row stays empty)
//   else      `xcy shell workspaces` polled every two seconds
// Every item has name, active and focused; activate(item) switches.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.WindowManager

Singleton {
    id: root

    readonly property bool hyprland: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") !== null
    // ext-workspace-v1 answered with at least one workspace
    readonly property bool ext: !root.hyprland && WindowManager.windowsets.length > 0
    // the fallback document's workspaces
    property var polled: []

    function forScreen(screen: ShellScreen): var {
        if (!screen)
            return [];
        if (root.hyprland) {
            return Array.from(Hyprland.workspaces.values).filter(w => w.id >= 0 && w.monitor && w.monitor.name === screen.name).sort((a, b) => a.id - b.id).map(w => ({
                        name: w.name,
                        active: w.active,
                        focused: w.focused,
                        urgent: w.urgent,
                        target: w
                    }));
        }
        if (root.ext) {
            return Array.from(WindowManager.screenProjection(screen).windowsets).filter(w => w.shouldDisplay).map(w => ({
                        name: w.name,
                        active: w.active,
                        focused: w.active,
                        urgent: w.urgent,
                        target: w
                    }));
        }
        return root.polled.filter(w => w.output === screen.name || w.output === "").map(w => ({
                    name: w.name,
                    active: w.active,
                    focused: w.focused,
                    urgent: false,
                    target: null,
                    ref: w.ref
                }));
    }

    function activate(item: var): void {
        if (item.target && item.target.activate)
            item.target.activate();
        else if (item.ref !== undefined)
            Sys.run(["xcy", "shell", "focus-workspace", item.ref]);
    }

    Process {
        id: poll

        command: ["xcy", "shell", "workspaces"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    if (d.v === 1)
                        root.polled = d.workspaces;
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 2000
        repeat: true
        triggeredOnStart: true
        running: !root.hyprland && !root.ext
        onTriggered: poll.running = true
    }
}
