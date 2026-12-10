// Field -- a one-line text field on a plate; `secret` hides what is
// typed. Enter emits accepted.
import QtQuick
import qs.services

Rectangle {
    id: field

    property alias text: input.text
    property string placeholder: ""
    property bool secret: false

    signal accepted

    // a Field given focus types into its input
    onActiveFocusChanged: if (activeFocus) input.forceActiveFocus()

    implicitWidth: 200
    implicitHeight: 30
    radius: Theme.radiusSmall
    color: Theme.surface
    border.width: Theme.hairline
    border.color: input.activeFocus ? Theme.accent : Theme.border

    TextInput {
        id: input

        anchors.fill: parent
        anchors.leftMargin: Theme.gap
        anchors.rightMargin: Theme.gap
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        color: Theme.foreground
        selectionColor: Theme.selection
        font.family: Theme.fontFamily
        font.pixelSize: Theme.textNormal
        echoMode: field.secret ? TextInput.Password : TextInput.Normal
        onAccepted: field.accepted()
    }

    Txt {
        anchors.fill: input
        visible: input.text === "" && !input.activeFocus
        dim: true
        text: field.placeholder
    }
}
