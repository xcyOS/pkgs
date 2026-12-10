// Btn -- a plain button: label on a plate, the accent when primary.
import QtQuick
import qs.services

Rectangle {
    id: btn

    property string label: ""
    property bool primary: false
    property bool busy: false

    signal clicked

    implicitWidth: Math.max(72, lbl.implicitWidth + 2 * Theme.pad)
    implicitHeight: 30
    radius: Theme.radiusSmall
    opacity: btn.enabled ? 1 : 0.5
    color: btn.primary ? Theme.accent : (area.containsMouse ? Theme.raised : Theme.surface)
    border.width: Theme.hairline
    border.color: btn.primary ? Theme.accent : Theme.border

    Txt {
        id: lbl

        anchors.centerIn: parent
        text: btn.busy ? "..." : btn.label
        color: btn.primary ? Theme.onAccent : Theme.foreground
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        enabled: btn.enabled && !btn.busy
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
