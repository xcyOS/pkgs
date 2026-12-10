// Clock -- the time and date (QML-side; nothing to ask xcy). A click
// opens the calendar (panels/CalendarPanel.qml), a right click the
// notification history.
import QtQuick
import Quickshell
import qs.services
import qs.widgets

Pill {
    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    label: Qt.formatDateTime(clock.date, "ddd d MMM   HH:mm") + (Notifs.dnd ? "   DND" : (Notifs.count > 0 ? "   " + Notifs.count : ""))
    onClicked: button => {
        if (button === Qt.RightButton)
            Shell.historyOpen = !Shell.historyOpen;
        else
            Shell.togglePanel("calendar");
    }
}
