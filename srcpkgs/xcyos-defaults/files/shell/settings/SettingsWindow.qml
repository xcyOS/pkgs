// SettingsWindow -- xcyOS Settings (Super+comma, `xcy settings --gui`).
// The pages are `xcy shell schema` (the same table as the terminal
// `xcy settings`), plus Appearance (`xcy theme`) and Shell (`xcy shell
// list|use`). Nothing here knows how a setting is made: the status is
// `xcy shell status PAGE`, a button is `xcy shell act PAGE ACTION`.
import QtQuick
import Quickshell
import qs.services
import qs.widgets

FloatingWindow {
    id: win

    // the left column: two pages of the shell's own, then the schema
    readonly property var pages: [
        {
            title: "Appearance",
            kind: "theme"
        },
        {
            title: "Shell",
            kind: "shell"
        }
    ].concat(Schema.pages.map(p => ({
                title: p.title,
                kind: "schema",
                page: p
            })))
    property int current: 0

    function select(title: string): void {
        for (let i = 0; i < win.pages.length; i++) {
            if (win.pages[i].title === title) {
                win.current = i;
                return;
            }
        }
    }

    title: "xcyOS Settings"
    implicitWidth: 980
    implicitHeight: 640
    minimumSize: Qt.size(720, 480)
    color: Theme.background

    // built when opened (a LazyLoader in shell.qml), gone when closed
    Component.onCompleted: {
        Schema.reload();
        if (Shell.settingsPage !== "") {
            win.select(Shell.settingsPage);
            Shell.settingsPage = "";
        }
    }
    onClosed: Shell.settingsOpen = false

    Connections {
        target: Shell

        function onSettingsPageChanged(): void {
            if (Shell.settingsPage !== "") {
                win.select(Shell.settingsPage);
                Shell.settingsPage = "";
            }
        }
    }

    // the page list
    Rectangle {
        id: nav

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 232
        color: Theme.surface

        Txt {
            id: heading

            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Theme.pad * 1.5
            font.pixelSize: Theme.textLarge
            font.bold: true
            text: "Settings"
        }

        ListView {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: heading.bottom
            anchors.bottom: parent.bottom
            anchors.margins: Theme.gap
            spacing: 2
            clip: true
            model: win.pages

            delegate: Rectangle {
                required property var modelData
                required property int index

                width: ListView.view.width
                height: 34
                radius: Theme.radiusSmall
                color: index === win.current ? Theme.accent : (area.containsMouse ? Theme.raised : "transparent")

                Txt {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.pad
                    text: parent.modelData.title
                    color: parent.index === win.current ? Theme.onAccent : Theme.foreground
                }

                MouseArea {
                    id: area

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.current = parent.index
                }
            }
        }
    }

    Rectangle {
        anchors.left: nav.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Theme.hairline
        color: Theme.border
    }

    Item {
        id: body

        readonly property var page: win.pages[win.current] ?? null

        anchors.left: nav.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: Theme.pad * 2

        ThemePage {
            anchors.fill: parent
            visible: body.page !== null && body.page.kind === "theme"
        }
        ShellPage {
            anchors.fill: parent
            visible: body.page !== null && body.page.kind === "shell"
        }
        SchemaPage {
            anchors.fill: parent
            visible: body.page !== null && body.page.kind === "schema"
            page: body.page !== null && body.page.kind === "schema" ? body.page.page : null
        }
    }
}
