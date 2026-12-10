// WorkspaceStrip -- the screen's workspaces as dots; the active one is a
// wide accent bar, an urgent one is red. Click to switch.
import QtQuick
import Quickshell
import qs.services

Row {
    id: strip

    property ShellScreen shellScreen

    spacing: 6
    height: Theme.barHeight

    Repeater {
        model: ScriptModel {
            values: Workspaces.forScreen(strip.shellScreen)
        }

        delegate: Rectangle {
            required property var modelData

            anchors.verticalCenter: parent.verticalCenter
            width: modelData.active ? 26 : 10
            height: 10
            radius: 5
            color: modelData.urgent ? Theme.error : (modelData.active ? Theme.accent : (area.containsMouse ? Theme.foreground : Theme.muted))

            Behavior on width {
                NumberAnimation {
                    duration: Theme.normal
                    easing.type: Easing.OutCubic
                }
            }

            MouseArea {
                id: area

                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Workspaces.activate(parent.modelData)
            }
        }
    }
}
