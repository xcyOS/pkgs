// SchemaPage -- one page of `xcy shell schema`: its state (`xcy shell
// status PAGE`), its actions (`xcy shell act PAGE ACTION`, through
// pkexec, so the password prompt appears) and its typed rows (choice,
// toggle, slider, text, button: RowControl, values from `xcy shell values
// PAGE`, changes through `xcy shell set PAGE ROW VALUE`). The output of
// the last action replaces the state until Refresh.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Item {
    id: root

    // {index, title, status, actions} or null
    property var page: null
    property string output: ""
    property string outputTitle: ""
    property int running: -1
    // the rows' values and options (`xcy shell values PAGE`)
    property var values: ({})
    property var options: ({})

    function refresh(): void {
        if (root.page === null)
            return;
        root.outputTitle = "Now";
        root.output = "";
        root.values = {};
        root.options = {};
        statusProc.command = ["xcy", "shell", "status", String(root.page.index)];
        statusProc.running = true;
        if ((root.page.rows ?? []).length > 0) {
            valuesProc.command = ["xcy", "shell", "values", String(root.page.index)];
            valuesProc.running = true;
        }
    }

    function setRow(row: var, value: var): void {
        if (root.page === null || actProc.running)
            return;
        root.outputTitle = row.label;
        root.output = "";
        const argv = ["xcy", "shell", "set", String(root.page.index), row.id];
        actProc.command = value === null ? argv : argv.concat([String(value)]);
        actProc.running = true;
    }

    function act(i: int): void {
        if (root.page === null || actProc.running)
            return;
        root.running = i;
        root.outputTitle = root.page.actions[i].label;
        root.output = "";
        actProc.command = ["xcy", "shell", "act", String(root.page.index), String(i)];
        actProc.running = true;
    }

    onPageChanged: root.refresh()
    onVisibleChanged: {
        if (visible)
            root.refresh();
    }

    Process {
        id: statusProc

        stdout: StdioCollector {
            onStreamFinished: root.output = this.text
        }
    }

    Process {
        id: actProc

        stdout: StdioCollector {
            onStreamFinished: root.output = this.text
        }
        onExited: (code, exitStatus) => {
            if (code !== 0 && root.output === "")
                root.output = "The action failed (exit " + code + ").";
            root.running = -1;
            // the rows show what the change did; the bar follows by itself
            if (root.page !== null && (root.page.rows ?? []).length > 0) {
                valuesProc.command = ["xcy", "shell", "values", String(root.page.index)];
                valuesProc.running = true;
            }
        }
    }

    Process {
        id: valuesProc

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    if (d.v === 1) {
                        root.values = d.values ?? {};
                        root.options = d.options ?? {};
                    }
                } catch (e) {}
            }
        }
    }

    Txt {
        id: title

        anchors.left: parent.left
        anchors.top: parent.top
        font.pixelSize: Theme.textLarge + 4
        font.bold: true
        text: root.page ? root.page.title : ""
    }

    Flow {
        id: actions

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: title.bottom
        anchors.topMargin: Theme.pad
        spacing: Theme.gap

        Repeater {
            model: root.page ? root.page.actions : []

            Btn {
                required property var modelData
                required property int index

                label: modelData.label
                busy: root.running === index
                enabled: root.running === -1
                onClicked: root.act(index)
            }
        }
    }

    Column {
        id: rows

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: actions.bottom
        anchors.topMargin: Theme.pad
        spacing: Theme.gap

        Repeater {
            model: root.page ? (root.page.rows ?? []) : []

            RowControl {
                required property var modelData

                row: modelData
                value: root.values[modelData.id] ?? null
                options: modelData.options.length > 0 ? modelData.options : (root.options[modelData.id] ?? [])
                onApply: v => root.setRow(modelData, v)
            }
        }
    }

    Row {
        id: outHead

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: rows.bottom
        anchors.topMargin: Theme.pad * 1.5
        spacing: Theme.gap

        Txt {
            width: parent.width - refreshBtn.width - Theme.gap
            height: refreshBtn.height
            dim: true
            text: root.outputTitle
        }
        Btn {
            id: refreshBtn

            label: "Refresh"
            onClicked: root.refresh()
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: outHead.bottom
        anchors.bottom: parent.bottom
        anchors.topMargin: Theme.gap
        radius: Theme.radius
        color: Theme.surface
        border.width: Theme.hairline
        border.color: Theme.border

        Flickable {
            id: flick

            anchors.fill: parent
            anchors.margins: Theme.pad
            clip: true
            contentWidth: width
            contentHeight: outText.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            TextEdit {
                id: outText

                width: flick.width
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                color: Theme.foreground
                selectionColor: Theme.selection
                font.family: Theme.monoFamily
                font.pixelSize: Theme.textNormal - 1
                text: statusProc.running ? "..." : root.output
            }
        }
    }
}
