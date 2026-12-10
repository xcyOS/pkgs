// Popover -- the bar's Wi-Fi, Bluetooth, audio, calendar and media
// popovers (Shell.panel, or `xcy shell ipc panel wifi|bt|audio|calendar|
// media`). One window under the bar (the calendar under the clock, the
// others at the right end); a click outside or Escape closes it. The data
// and every change are `xcy shell wifi|bt|audio|media`
// (docs/SHELL-PROTOCOL.md).
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    id: win

    visible: Shell.panel !== "" && !Shell.locked
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    // the Wi-Fi password field needs the keyboard
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "xcyos-popover"

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.panel = ""
    }

    Rectangle {
        // the calendar opens under the clock in the middle, the others at
        // the right end
        x: Shell.panel === "calendar" ? (win.width - width) / 2 : win.width - width - Theme.gap
        anchors.top: parent.top
        anchors.topMargin: Theme.barHeight + Theme.gap
        width: 380
        height: Math.min(body.implicitHeight + 2 * Theme.pad, win.height - Theme.barHeight - 3 * Theme.gap)
        radius: Theme.radius
        color: Theme.background
        border.width: Theme.hairline
        border.color: Theme.border
        focus: true
        Keys.onEscapePressed: Shell.panel = ""

        // clicks inside stay inside
        MouseArea {
            anchors.fill: parent
        }

        Loader {
            id: body

            anchors.fill: parent
            anchors.margins: Theme.pad
            active: win.visible
            source: ({
                    wifi: "WifiPanel.qml",
                    bt: "BtPanel.qml",
                    audio: "AudioPanel.qml",
                    calendar: "CalendarPanel.qml",
                    media: "MediaPanel.qml"
                })[Shell.panel] ?? ""
        }
    }
}
