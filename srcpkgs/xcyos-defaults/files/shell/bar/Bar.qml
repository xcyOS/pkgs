// Bar -- the top edge of one screen: workspaces and the focused window on
// the left, the clock in the middle, the system on the right.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

PanelWindow {
    id: bar

    required property ShellScreen modelData

    screen: bar.modelData
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    color: Theme.background
    WlrLayershell.namespace: "xcyos-bar"

    // hairline under the bar
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Theme.hairline
        color: Theme.border
    }

    Row {
        anchors.left: parent.left
        anchors.leftMargin: Theme.gap
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.gap

        Pill {
            label: "xcyOS"
            onClicked: Shell.launcherOpen = !Shell.launcherOpen
        }
        WorkspaceStrip {
            shellScreen: bar.modelData
        }
        WindowTitle {
            width: Math.min(implicitWidth, bar.width / 4)
        }
    }

    Clock {
        anchors.centerIn: parent
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: Theme.gap
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.gap / 2

        TrialBadge {}
        Tray {
            barWindow: bar
        }
        SysStatus {}
    }
}
