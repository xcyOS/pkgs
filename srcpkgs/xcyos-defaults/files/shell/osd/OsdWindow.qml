// OsdWindow -- volume and brightness after a key press, low in the
// middle of the screen; gone after a second and a half.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

PanelWindow {
    visible: Osd.shown && !Shell.locked
    anchors.bottom: true
    margins.bottom: 96
    implicitWidth: 300
    implicitHeight: 56
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "xcyos-osd"

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.background
        border.width: Theme.hairline
        border.color: Theme.border

        Row {
            anchors.centerIn: parent
            spacing: Theme.pad

            Txt {
                width: 84
                text: Osd.kind === "brightness" ? "Brightness" : (Osd.kind === "muted" ? "Muted" : "Volume")
            }
            Meter {
                anchors.verticalCenter: parent.verticalCenter
                width: 140
                value: Osd.kind === "muted" ? 0 : Osd.value
                fill: Osd.kind === "muted" ? Theme.muted : Theme.accent
            }
            Txt {
                width: 36
                horizontalAlignment: Text.AlignRight
                dim: true
                text: Osd.value
            }
        }
    }
}
