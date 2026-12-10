// Sys -- the system as xcy reports it: one long-running
// `xcy shell watch 2`, a JSON line whenever something changed and at
// least every 30 s (docs/SHELL-PROTOCOL.md, "v": 1). Nothing here reads
// the system itself.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // the last document; {} until xcy answered
    property var doc: ({})
    // false while xcy is not answering or speaks another protocol
    property bool online: false

    readonly property var battery: root.doc.battery ?? null
    readonly property var network: root.doc.network ?? null
    readonly property var volume: root.doc.volume ?? null
    readonly property var brightness: root.doc.brightness ?? null
    readonly property var bluetooth: root.doc.bluetooth ?? null
    readonly property var media: root.doc.media ?? null
    readonly property string powerProfile: root.doc.power_profile ?? ""
    readonly property string firewall: root.doc.firewall ?? ""
    readonly property int pendingTrials: root.doc.pending_trials ?? 0
    readonly property int updates: (root.doc.updates && root.doc.updates.packages) ? root.doc.updates.packages.length : 0
    // {file, started, pid} while `xcy capture record` runs, else null
    readonly property var recording: root.doc.recording ?? null
    // {mode, temp, active} of `xcy nightlight`
    readonly property var nightlight: root.doc.nightlight ?? null
    // `xcy power inhibit`: true while idle is held off (keep awake)
    readonly property bool idleInhibit: root.doc.idle_inhibit === true
    property string theme: ""

    function apply(line: string): void {
        let d;
        try {
            d = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (d.v !== 1) {
            root.online = false;
            return;
        }
        root.doc = d;
        root.online = true;
        const t = d.theme ?? "";
        if (t !== root.theme)
            root.theme = t;
    }

    // Quickshell's crash-recovery variables: a shell that crashed and was
    // started again keeps them, and a qs started by anything that inherits
    // them starts the desktop a second time (xcy_common::run::QS_CRASH_ENV;
    // xcy selftest keeps the two lists the same)
    readonly property var crashEnv: [
        "__QUICKSHELL_CRASH_INFO_FD",
        "__QUICKSHELL_CRASH_DUMP_PID",
        "__QUICKSHELL_CRASH_DUMP_FD",
        "__QUICKSHELL_CRASH_LOG_FD",
        "__QUICKSHELL_CRASH_SIGNAL"
    ]

    // run a command detached from the shell (it outlives a reload),
    // without those variables
    function run(argv: var): void {
        const clean = ["env"];
        for (const name of crashEnv)
            clean.push("-u", name);
        Quickshell.execDetached(clean.concat(argv));
    }

    Process {
        id: watcher

        command: ["xcy", "shell", "watch", "2"]
        running: true
        stdout: SplitParser {
            onRead: data => root.apply(data)
        }
        onExited: (code, status) => {
            root.online = false;
            restart.start();
        }
    }

    // xcy went away (an update replaced it): start it again
    Timer {
        id: restart

        interval: 3000
        onTriggered: watcher.running = true
    }
}
