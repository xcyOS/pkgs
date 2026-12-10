// Cycler -- one choice shown, arrows to step through the others (the
// user, the desktop session).
import QtQuick

Item {
    id: cycler

    required property var greeter
    property string label: ""

    signal back
    signal forward

    height: 36

    Text {
        id: leftArrow

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        horizontalAlignment: Text.AlignHCenter
        color: leftArea.containsMouse ? cycler.greeter.accent : cycler.greeter.faint
        font.pixelSize: 18
        text: "<"

        MouseArea {
            id: leftArea

            anchors.fill: parent
            hoverEnabled: true
            onClicked: cycler.back()
        }
    }

    Text {
        anchors.left: leftArrow.right
        anchors.right: rightArrow.left
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        color: cycler.greeter.ink
        font.pixelSize: 16
        text: cycler.label
    }

    Text {
        id: rightArrow

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        horizontalAlignment: Text.AlignHCenter
        color: rightArea.containsMouse ? cycler.greeter.accent : cycler.greeter.faint
        font.pixelSize: 18
        text: ">"

        MouseArea {
            id: rightArea

            anchors.fill: parent
            hoverEnabled: true
            onClicked: cycler.forward()
        }
    }
}
