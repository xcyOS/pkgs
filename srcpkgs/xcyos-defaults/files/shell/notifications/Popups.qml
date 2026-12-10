// Popups -- new notifications in the top right corner, under the bar.
// Each leaves after its lifetime (Notifs.lifetime) but stays in the
// history; a click on the card's body opens the history.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    id: win

    visible: Notifs.popups.length > 0 && !Shell.locked
    anchors {
        top: true
        right: true
    }
    margins {
        top: Theme.gap
        right: Theme.gap
    }
    implicitWidth: 380
    implicitHeight: stack.implicitHeight
    exclusionMode: ExclusionMode.Normal
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    // an inline reply field takes the keyboard when it is clicked
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "xcyos-notifications"

    Column {
        id: stack

        width: parent.width
        spacing: Theme.gap

        Repeater {
            model: ScriptModel {
                values: Notifs.popups
            }

            delegate: NotifCard {
                id: popup

                required property var modelData

                notif: modelData
                width: stack.width

                Timer {
                    running: Notifs.lifetime(popup.notif) > 0 && !hover.containsMouse
                    interval: Notifs.lifetime(popup.notif)
                    onTriggered: Notifs.drop(popup.notif)
                }

                MouseArea {
                    id: hover

                    anchors.fill: parent
                    z: -1
                    hoverEnabled: true
                    onClicked: {
                        Notifs.drop(popup.notif);
                        Shell.historyOpen = true;
                    }
                }
            }
        }
    }
}
