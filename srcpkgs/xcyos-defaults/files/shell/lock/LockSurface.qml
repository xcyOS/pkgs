// LockSurface -- what each screen shows while locked: the time, the date,
// the user and a password field.
import QtQuick
import Quickshell
import qs.services
import qs.widgets

Rectangle {
    id: surface

    required property var lock

    color: Theme.background

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Column {
        anchors.centerIn: parent
        spacing: Theme.gap * 2
        width: 340

        Txt {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Theme.textHuge
            font.weight: Font.Light
            text: Qt.formatDateTime(clock.date, "HH:mm")
        }
        Txt {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            dim: true
            font.pixelSize: Theme.textLarge
            text: Qt.formatDateTime(clock.date, "dddd d MMMM")
        }

        Item {
            width: 1
            height: Theme.gap * 2
        }

        Rectangle {
            width: parent.width
            height: 44
            radius: height / 2
            color: Theme.surface
            border.width: Theme.hairline
            border.color: surface.lock.message !== "" ? Theme.error : (field.activeFocus ? Theme.accent : Theme.border)

            TextInput {
                id: field

                anchors.fill: parent
                anchors.leftMargin: Theme.pad * 1.5
                anchors.rightMargin: Theme.pad * 1.5
                focus: true
                enabled: !surface.lock.busy
                echoMode: TextInput.Password
                passwordCharacter: "*"
                verticalAlignment: TextInput.AlignVCenter
                horizontalAlignment: TextInput.AlignHCenter
                color: Theme.foreground
                font.family: Theme.fontFamily
                font.pixelSize: Theme.textLarge
                clip: true
                Keys.onReturnPressed: {
                    surface.lock.submit(field.text);
                    field.text = "";
                }
                Keys.onEnterPressed: {
                    surface.lock.submit(field.text);
                    field.text = "";
                }
                Keys.onEscapePressed: field.text = ""

                Txt {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    visible: field.text.length === 0
                    dim: true
                    text: surface.lock.busy ? "Checking..." : "Password for " + (Quickshell.env("USER") ?? "you")
                }
            }
        }

        Txt {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            color: Theme.error
            text: surface.lock.message
            visible: text !== ""
        }
    }

    Component.onCompleted: field.forceActiveFocus()
}
