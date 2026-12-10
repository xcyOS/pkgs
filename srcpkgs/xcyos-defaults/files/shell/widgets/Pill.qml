// Pill -- one item of the bar: a short label on a rounded plate that
// lights up under the pointer. clicked/scrolled are the item's actions.
import QtQuick
import qs.services

Rectangle {
    id: pill

    property string label: ""
    // accent: the item asks for attention (a pending change, updates)
    property bool accent: false
    property bool warn: false

    signal clicked(int button)
    signal scrolled(int delta)

    implicitWidth: lbl.implicitWidth + 2 * Theme.pad
    implicitHeight: Theme.barHeight - 2 * 5
    radius: height / 2
    color: pill.accent ? Theme.accent : (area.containsMouse ? Theme.raised : Theme.surface)
    border.width: Theme.hairline
    border.color: pill.warn ? Theme.warning : Theme.border

    Behavior on color {
        ColorAnimation {
            duration: Theme.fast
        }
    }

    Txt {
        id: lbl

        anchors.centerIn: parent
        text: pill.label
        color: pill.accent ? Theme.onAccent : (pill.warn ? Theme.warning : Theme.foreground)
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => pill.clicked(mouse.button)
        onWheel: wheel => pill.scrolled(wheel.angleDelta.y)
    }
}
