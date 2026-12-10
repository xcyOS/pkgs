// Osd -- what the on-screen display shows. `xcy shell key NAME` makes
// the change and then calls `xcy shell ipc osd KIND VALUE`.
pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    // volume | muted | brightness
    property string kind: ""
    property int value: 0
    property bool shown: false

    function show(kind: string, value: int): void {
        root.kind = kind;
        root.value = Math.max(0, Math.min(100, value));
        root.shown = true;
        hide.restart();
    }

    Timer {
        id: hide

        interval: 1500
        onTriggered: root.shown = false
    }
}
