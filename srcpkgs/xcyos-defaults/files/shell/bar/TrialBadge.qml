// TrialBadge -- a change that undoes itself unless kept (`xcy trial`):
// Keep or Undo it from the bar. Both go through `xcy shell act`, so the
// password prompt appears; hidden while nothing is pending.
import QtQuick
import qs.services
import qs.widgets

Row {
    spacing: 4
    visible: Sys.pendingTrials > 0

    Pill {
        label: "Pending change"
        warn: true
        onClicked: Shell.openSettings("Pending changes")
    }
    Pill {
        label: "Keep"
        accent: true
        onClicked: Schema.actBy(["trial", "keep"])
    }
    Pill {
        label: "Undo"
        onClicked: Schema.actBy(["trial", "revert"])
    }
}
