// CalendarPanel -- the clock's popover (ADR-X26): the month with today
// marked, the previous and the next month, and the notification history
// one click away. Pure QML: dates need nothing from xcy.
import QtQuick
import Quickshell
import qs.services
import qs.widgets

Column {
    id: root

    // the month on show: its first day
    property date shown: new Date(new Date().getFullYear(), new Date().getMonth(), 1)
    readonly property date today: new Date()
    // Monday first: the weekday of the 1st, 0..6
    readonly property int lead: (root.shown.getDay() + 6) % 7
    readonly property int days: new Date(root.shown.getFullYear(), root.shown.getMonth() + 1, 0).getDate()

    function step(months: int): void {
        root.shown = new Date(root.shown.getFullYear(), root.shown.getMonth() + months, 1);
    }

    function isToday(day: int): bool {
        return day === root.today.getDate() && root.shown.getMonth() === root.today.getMonth() && root.shown.getFullYear() === root.today.getFullYear();
    }

    spacing: Theme.gap

    Row {
        width: root.width
        spacing: Theme.gap

        Btn {
            label: "<"
            onClicked: root.step(-1)
        }
        Txt {
            width: root.width - 2 * 72 - 2 * Theme.gap
            height: 30
            horizontalAlignment: Text.AlignHCenter
            font.bold: true
            text: Qt.formatDate(root.shown, "MMMM yyyy")
        }
        Btn {
            label: ">"
            onClicked: root.step(1)
        }
    }

    Grid {
        id: month

        columns: 7
        spacing: 2

        Repeater {
            model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

            Txt {
                required property string modelData

                width: (root.width - 6 * 2) / 7
                horizontalAlignment: Text.AlignHCenter
                dim: true
                font.pixelSize: Theme.textSmall
                text: modelData
            }
        }

        Repeater {
            model: 42

            Rectangle {
                id: cell

                required property int index
                readonly property int day: cell.index - root.lead + 1
                readonly property bool inMonth: cell.day >= 1 && cell.day <= root.days

                width: (root.width - 6 * 2) / 7
                height: 28
                radius: Theme.radiusSmall
                color: cell.inMonth && root.isToday(cell.day) ? Theme.accent : "transparent"

                Txt {
                    anchors.centerIn: parent
                    visible: cell.inMonth
                    color: root.isToday(cell.day) ? Theme.onAccent : Theme.foreground
                    text: String(cell.day)
                }
            }
        }
    }

    Row {
        spacing: Theme.gap

        Btn {
            label: "Today"
            onClicked: root.shown = new Date(root.today.getFullYear(), root.today.getMonth(), 1)
        }
        Btn {
            label: "Notifications"
            onClicked: {
                Shell.panel = "";
                Shell.historyOpen = true;
            }
        }
        Btn {
            label: "Time and date"
            onClicked: Shell.openSettings("Time and date")
        }
    }
}
