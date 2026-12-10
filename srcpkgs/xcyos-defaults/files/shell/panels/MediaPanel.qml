// MediaPanel -- what plays, and the buttons (ADR-X26): the cover, the
// title, the artist and album, the position (`xcy shell media`, read when
// it opens and every second while it is open), previous, play or pause,
// next (`xcy shell key prev|play|next`, the media keys' path), and a
// click on the bar to seek (`xcy shell media seek S`).
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Column {
    id: root

    // the last `xcy shell media` document
    property var track: ({})
    readonly property bool playing: (root.track.status ?? "") === "Playing"
    readonly property int length: root.track.length ?? 0
    readonly property int position: root.track.position ?? 0

    function clock(s: int): string {
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    function key(name: string): void {
        Sys.run(["xcy", "shell", "key", name]);
        later.restart();
    }

    spacing: Theme.gap
    Component.onCompleted: mediaProc.running = true

    Process {
        id: mediaProc

        command: ["xcy", "shell", "media"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text);
                    if (d.v === 1)
                        root.track = d;
                } catch (e) {}
            }
        }
    }

    // the position moves while it plays
    Timer {
        interval: 1000
        repeat: true
        running: root.playing
        onTriggered: mediaProc.running = true
    }
    Timer {
        id: later

        interval: 500
        onTriggered: mediaProc.running = true
    }

    Txt {
        width: root.width
        visible: root.track.player === null || root.track.player === undefined
        dim: true
        text: "Nothing is playing."
    }

    Row {
        width: root.width
        spacing: Theme.pad
        visible: root.track.player !== null && root.track.player !== undefined

        Image {
            id: cover

            width: 72
            height: 72
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 144
            sourceSize.height: 144
            visible: status === Image.Ready
            source: root.track.art ?? ""
        }

        Column {
            width: root.width - (cover.visible ? cover.width + Theme.pad : 0)
            spacing: 4

            Txt {
                width: parent.width
                font.bold: true
                text: root.track.title ?? ""
            }
            Txt {
                width: parent.width
                text: root.track.artist ?? ""
                visible: text !== ""
            }
            Txt {
                width: parent.width
                dim: true
                text: (root.track.album ?? "") + ((root.track.player ?? "") !== "" ? "  (" + root.track.player + ")" : "")
            }
        }
    }

    // the position: a click seeks
    Rectangle {
        width: root.width
        height: 6
        radius: 3
        visible: root.length > 0
        color: Theme.surface

        Rectangle {
            width: root.length > 0 ? parent.width * Math.min(1, root.position / root.length) : 0
            height: parent.height
            radius: parent.radius
            color: Theme.accent
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                // the area reaches 6 px past the bar on each side
                const share = Math.max(0, Math.min(1, (mouse.x - 6) / root.width));
                Sys.run(["xcy", "shell", "media", "seek", String(Math.round(root.length * share))]);
                later.restart();
            }
        }
    }

    Txt {
        visible: root.length > 0
        dim: true
        font.pixelSize: Theme.textSmall
        text: root.clock(root.position) + " / " + root.clock(root.length)
    }

    Row {
        spacing: Theme.gap
        visible: root.track.player !== null && root.track.player !== undefined

        Btn {
            label: "Previous"
            onClicked: root.key("prev")
        }
        Btn {
            primary: true
            label: root.playing ? "Pause" : "Play"
            onClicked: root.key("play")
        }
        Btn {
            label: "Next"
            onClicked: root.key("next")
        }
    }
}
