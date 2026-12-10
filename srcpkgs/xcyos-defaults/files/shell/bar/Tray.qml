// Tray -- StatusNotifierItem icons. Left click activates (or opens the
// menu of a menu-only item), right click opens the menu, middle click is
// the secondary action, the wheel scrolls.
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.services

Row {
    id: tray

    required property var barWindow

    spacing: 4
    height: Theme.barHeight

    Repeater {
        model: SystemTray.items

        delegate: Item {
            id: slot

            required property SystemTrayItem modelData

            width: 22
            height: Theme.barHeight

            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: slot.modelData.icon
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    const item = slot.modelData;
                    if (mouse.button === Qt.MiddleButton) {
                        item.secondaryActivate();
                    } else if (mouse.button === Qt.RightButton || item.onlyMenu) {
                        if (item.hasMenu) {
                            const p = slot.mapToItem(tray.barWindow.contentItem, 0, slot.height);
                            item.display(tray.barWindow, p.x, p.y);
                        }
                    } else {
                        item.activate();
                    }
                }
                onWheel: wheel => slot.modelData.scroll(wheel.angleDelta.y, false)
            }
        }
    }
}
