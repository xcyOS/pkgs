// Meter -- a thin horizontal level (the OSD, the battery).
import QtQuick
import qs.services

Rectangle {
    id: meter

    // 0..100
    property int value: 0
    property color fill: Theme.accent

    implicitHeight: 6
    radius: height / 2
    color: Theme.raised

    Rectangle {
        width: parent.width * Math.max(0, Math.min(100, meter.value)) / 100
        height: parent.height
        radius: parent.radius
        // no width animation: the OSD window appears with its value, and
        // an animation from zero showed an empty bar in software rendering
        color: meter.fill
    }
}
