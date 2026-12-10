// History -- the notification sidebar on the right edge (Super+N, or a
// click on the clock): every notification still tracked, Do Not Disturb
// and Clear all. Escape or a click outside closes it.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

PanelWindow {
    id: win

    visible: Shell.historyOpen && !Shell.locked
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "xcyos-history"

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.historyOpen = false
    }

    Rectangle {
        id: side

        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: Theme.barHeight + Theme.gap
        anchors.rightMargin: Theme.gap
        anchors.bottomMargin: Theme.gap
        width: 400
        radius: Theme.radius
        color: Theme.background
        border.width: Theme.hairline
        border.color: Theme.border
        focus: true
        Keys.onEscapePressed: Shell.historyOpen = false

        MouseArea {
            anchors.fill: parent
        }

        Row {
            id: header

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.pad
            spacing: Theme.gap

            Txt {
                width: parent.width - dnd.width - clear.width - 2 * Theme.gap
                height: dnd.height
                font.pixelSize: Theme.textLarge
                font.bold: true
                text: "Notifications"
            }
            Btn {
                id: dnd

                label: "Do not disturb"
                primary: Notifs.dnd
                onClicked: Notifs.dnd = !Notifs.dnd
            }
            Btn {
                id: clear

                label: "Clear"
                enabled: Notifs.count > 0
                onClicked: Notifs.clearAll()
            }
        }

        ListView {
            id: list

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.margins: Theme.pad
            spacing: Theme.gap
            clip: true
            model: ScriptModel {
                values: Array.from(Notifs.history).reverse()
            }

            delegate: NotifCard {
                required property var modelData

                notif: modelData
                width: list.width
            }
        }

        Txt {
            anchors.centerIn: parent
            visible: Notifs.count === 0
            dim: true
            text: "Nothing new"
        }
    }
}
