// Schema -- the settings pages and their actions, from
// `xcy shell schema` (the same table the terminal `xcy settings` shows).
// Actions run through `xcy shell act PAGE ACTION` (pkexec asks for the
// password); the shell never builds a privileged command itself.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // [{index, title, status: [argv], actions: [{label, argv}]}]
    property var pages: []

    function reload(): void {
        loader.running = true;
    }

    // [page, action] of the action whose argv ends with `tail`, or null
    // (the bar's Keep/Undo find `xcy trial keep|revert` this way)
    function find(tail: var): var {
        for (const p of root.pages) {
            for (let i = 0; i < p.actions.length; i++) {
                const argv = p.actions[i].argv;
                const end = argv.slice(argv.length - tail.length);
                if (end.length === tail.length && end.every((a, k) => a === tail[k]))
                    return [p.index, i];
            }
        }
        return null;
    }

    // run the action whose argv ends with `tail`, if the schema has one
    function actBy(tail: var): bool {
        const hit = root.find(tail);
        if (hit === null)
            return false;
        Sys.run(["xcy", "shell", "act", String(hit[0]), String(hit[1])]);
        return true;
    }

    Process {
        id: loader

        command: ["xcy", "shell", "schema"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    if (d.v === 1 && Array.isArray(d.pages))
                        root.pages = d.pages;
                } catch (e) {}
            }
        }
    }
}
