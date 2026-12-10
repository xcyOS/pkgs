// Launcher -- Super+Space (`xcy shell ipc launcher`). Type to search the
// desktop's applications and the xcy menu (`xcy menu json`); a line of
// arithmetic shows its result (Enter copies it); `>` runs the rest as a
// command; `:` searches emoji (`xcy shell emoji`, Enter copies one); `/`
// finds files by name (`xcy search query`, ADR-X30: Enter opens one,
// Ctrl+Enter its folder). Up/Down choose, Enter runs, Escape closes.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.widgets
import "fuzzy.js" as Fuzzy
import "calc.js" as Calc

PanelWindow {
    id: win

    property string query: ""
    property int current: 0
    // the xcy menu's entries, read each time the launcher opens
    property var menuEntries: []
    // [{glyph, name}] of `xcy shell emoji`, read once
    property var emojis: []
    // [{path, name, dir, is_dir}] of `xcy search query`, and why it is empty
    property var files: []
    property string filesNote: ""

    visible: Shell.launcherOpen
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
    WlrLayershell.namespace: "xcyos-launcher"

    // [{kind, title, detail, run: () => void}], best first
    readonly property var results: {
        const q = win.query.trim();
        const out = [];
        if (q.startsWith(">")) {
            const cmd = q.slice(1).trim();
            if (cmd.length > 0)
                out.push({
                    kind: "run",
                    title: cmd,
                    detail: "Run command",
                    run: () => Sys.run(["sh", "-c", cmd])
                });
            return out;
        }
        if (q.startsWith("/")) {
            for (const f of win.files)
                out.push({
                    kind: "file",
                    title: f.name + (f.is_dir ? "/" : ""),
                    detail: f.dir,
                    icon: "",
                    run: () => Sys.run(["xcy", "open", f.path]),
                    folder: () => Sys.run(["xcy", "open", "files", f.dir])
                });
            if (out.length === 0 && q.length > 1)
                out.push({
                    kind: "file",
                    title: win.filesNote !== "" ? win.filesNote : "No file names match",
                    detail: "Files are indexed every 30 minutes (xcy search index)",
                    icon: "",
                    run: () => {}
                });
            return out;
        }
        if (q.startsWith(":")) {
            // the emoji mode (ADR-X26): every word must be in the name
            const words = q.slice(1).trim().toLowerCase().split(/\s+/).filter(w => w !== "");
            for (const e of win.emojis) {
                if (out.length >= 40)
                    break;
                if (words.every(w => e.name.includes(w)))
                    out.push({
                        kind: "emoji",
                        title: e.glyph + "   " + e.name,
                        detail: "Enter copies it",
                        icon: "",
                        run: () => Sys.run(["wl-copy", e.glyph])
                    });
            }
            return out;
        }
        const value = Calc.evaluate(q);
        if (value !== null)
            out.push({
                kind: "calc",
                title: "= " + value,
                detail: "Enter copies the result",
                run: () => Sys.run(["wl-copy", value])
            });
        const scored = [];
        for (const app of DesktopEntries.applications.values) {
            const s = Fuzzy.best(q, [app.name, app.genericName, app.keywords.join(" "), app.comment]);
            if (s >= 0)
                scored.push({
                    score: s,
                    kind: "app",
                    title: app.name,
                    detail: app.comment || app.genericName,
                    icon: app.icon,
                    run: () => app.execute()
                });
        }
        for (const e of win.menuEntries) {
            const s = Fuzzy.best(q, [e.label, e.id]);
            if (s >= 0 && q.length > 0)
                scored.push({
                    score: s - 1,
                    kind: "menu",
                    title: e.label,
                    detail: "xcy menu",
                    icon: "",
                    run: () => Sys.run(["xcy", "menu", "run", e.id])
                });
        }
        scored.sort((a, b) => b.score - a.score || a.title.localeCompare(b.title));
        return out.concat(scored.slice(0, 40));
    }

    function close(): void {
        Shell.launcherOpen = false;
    }

    function launch(i: int): void {
        const r = win.results[i];
        if (!r)
            return;
        win.close();
        r.run();
    }

    // Ctrl+Enter: a file's folder in the file manager
    function launchFolder(i: int): void {
        const r = win.results[i];
        if (!r || !r.folder) {
            win.launch(i);
            return;
        }
        win.close();
        r.folder();
    }

    function searchFiles(): void {
        const text = win.query.trim().slice(1).trim();
        if (filesProc.running)
            filesProc.running = false;
        if (text.length < 2) {
            win.files = [];
            return;
        }
        win.filesNote = "";
        filesProc.command = ["xcy", "search", "query", text, "--json"];
        filesProc.running = true;
    }

    onVisibleChanged: {
        if (visible) {
            win.query = "";
            input.text = "";
            win.current = 0;
            menu.running = true;
            if (win.emojis.length === 0)
                emojiProc.running = true;
            input.forceActiveFocus();
        }
    }
    onResultsChanged: win.current = 0
    onQueryChanged: {
        if (win.query.trim().startsWith("/"))
            filesDelay.restart();
    }
    onCurrentChanged: list.positionViewAtIndex(win.current, ListView.Contain)

    Process {
        id: menu

        command: ["xcy", "menu", "json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    if (d.v === 1)
                        win.menuEntries = d.entries;
                } catch (e) {}
            }
        }
    }

    // the file search waits for a pause in typing
    Timer {
        id: filesDelay

        interval: 150
        onTriggered: win.searchFiles()
    }

    Process {
        id: filesProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    if (d.v === 1)
                        win.files = d.results;
                } catch (e) {
                    win.files = [];
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: win.filesNote = this.text.trim().replace(/^xcy search: /, "")
        }
    }

    Process {
        id: emojiProc

        command: ["xcy", "shell", "emoji"]
        stdout: StdioCollector {
            onStreamFinished: {
                win.emojis = this.text.split("\n").filter(l => l.includes("\t")).map(l => {
                    const tab = l.indexOf("\t");
                    return {
                        glyph: l.slice(0, tab),
                        name: l.slice(tab + 1)
                    };
                });
            }
        }
    }

    // a click outside the panel closes
    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    Rectangle {
        id: panel

        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 5
        width: Math.min(640, parent.width - 4 * Theme.pad)
        height: column.implicitHeight + 2 * Theme.pad
        radius: Theme.radius
        color: Theme.background
        border.width: Theme.hairline
        border.color: Theme.border

        // swallow clicks inside the panel
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: column

            anchors.fill: parent
            anchors.margins: Theme.pad
            spacing: Theme.gap

            Rectangle {
                width: parent.width
                height: 40
                radius: Theme.radiusSmall
                color: Theme.surface
                border.width: Theme.hairline
                border.color: input.activeFocus ? Theme.accent : Theme.border

                TextInput {
                    id: input

                    anchors.fill: parent
                    anchors.leftMargin: Theme.pad
                    anchors.rightMargin: Theme.pad
                    focus: true
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.foreground
                    selectionColor: Theme.selection
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.textLarge
                    clip: true
                    onTextChanged: win.query = text
                    Keys.onEscapePressed: win.close()
                    Keys.onReturnPressed: event => (event.modifiers & Qt.ControlModifier) ? win.launchFolder(win.current) : win.launch(win.current)
                    Keys.onEnterPressed: event => (event.modifiers & Qt.ControlModifier) ? win.launchFolder(win.current) : win.launch(win.current)
                    Keys.onUpPressed: win.current = Math.max(0, win.current - 1)
                    Keys.onDownPressed: win.current = Math.min(win.results.length - 1, win.current + 1)

                    Txt {
                        anchors.fill: parent
                        visible: input.text.length === 0
                        dim: true
                        font.pixelSize: Theme.textLarge
                        text: "Search apps, = for maths, > to run a command, : for emoji, / for files"
                    }
                }
            }

            ListView {
                id: list

                width: parent.width
                height: Math.min(contentHeight, 9 * 44)
                clip: true
                model: win.results
                currentIndex: win.current
                boundsBehavior: Flickable.StopAtBounds

                delegate: ResultRow {
                    required property var modelData
                    required property int index

                    width: list.width
                    entry: modelData
                    selected: index === win.current
                    onActivated: win.launch(index)
                    onHovered: win.current = index
                }
            }
        }
    }
}
