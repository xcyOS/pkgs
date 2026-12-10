// Slider -- a value between `from` and `to` in steps of `step`; drag or
// click to move it, `moved` fires once the pointer is released.
import QtQuick
import qs.services

Item {
    id: slider

    property real from: 0
    property real to: 100
    property real step: 1
    property real value: 0

    signal moved(real value)

    function at(x: real): real {
        const f = Math.max(0, Math.min(1, x / slider.width));
        const v = slider.from + f * (slider.to - slider.from);
        return Math.round(v / slider.step) * slider.step;
    }

    implicitWidth: 240
    implicitHeight: 24

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 4
        radius: 2
        color: Theme.raised

        Rectangle {
            width: parent.width * (slider.value - slider.from) / Math.max(1, slider.to - slider.from)
            height: parent.height
            radius: 2
            color: Theme.accent
        }
    }

    Rectangle {
        x: slider.width * (slider.value - slider.from) / Math.max(1, slider.to - slider.from) - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 14
        height: 14
        radius: 7
        color: Theme.accent
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => slider.value = slider.at(mouse.x)
        onPositionChanged: mouse => slider.value = slider.at(mouse.x)
        onReleased: slider.moved(slider.value)
    }
}
