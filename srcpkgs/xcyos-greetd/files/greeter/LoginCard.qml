// LoginCard -- the clock, the user, the password, the session, the
// keyboard layout and the power buttons, centred on the screen.
import QtQuick
import Quickshell

Item {
    id: card

    required property var greeter
    property date now: new Date()

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: card.now = new Date()
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 380)
        spacing: 14

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            color: card.greeter.ink
            font.pixelSize: 56
            text: Qt.formatTime(card.now, "HH:mm")
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            color: card.greeter.faint
            font.pixelSize: 15
            text: Qt.formatDate(card.now, "dddd d MMMM")
        }

        Item {
            width: 1
            height: 12
        }

        Cycler {
            width: parent.width
            greeter: card.greeter
            label: {
                const u = card.greeter.users[card.greeter.userIndex];
                return u ? (u.full !== "" ? u.full + " (" + u.name + ")" : u.name) : "no users";
            }
            onBack: card.greeter.cycleUser(-1)
            onForward: card.greeter.cycleUser(1)
        }

        Rectangle {
            width: parent.width
            height: 44
            radius: 8
            color: Qt.tint(card.greeter.paper, Qt.rgba(1, 1, 1, 0.06))
            border.width: 1
            border.color: password.activeFocus ? card.greeter.accent : card.greeter.edge

            TextInput {
                id: password

                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                focus: true
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                color: card.greeter.ink
                font.pixelSize: 16
                enabled: !card.greeter.busy
                Keys.onReturnPressed: {
                    card.greeter.login(password.text);
                    password.text = "";
                }
                Keys.onEnterPressed: {
                    card.greeter.login(password.text);
                    password.text = "";
                }
                Keys.onUpPressed: card.greeter.cycleUser(-1)
                Keys.onDownPressed: card.greeter.cycleUser(1)

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: password.text.length === 0
                    color: card.greeter.faint
                    font.pixelSize: 16
                    text: card.greeter.busy ? "Signing in..." : "Password, then Enter"
                }
            }
        }

        Text {
            width: parent.width
            visible: text !== ""
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            color: card.greeter.alarm
            text: card.greeter.note
        }

        Cycler {
            width: parent.width
            greeter: card.greeter
            label: card.greeter.session ? card.greeter.session.name : "no desktop sessions"
            onBack: card.greeter.cycleSession(-1)
            onForward: card.greeter.cycleSession(1)
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            color: card.greeter.faint
            font.pixelSize: 13
            text: "Keyboard: " + card.greeter.keyboardLayout
        }
    }

    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 24
        spacing: 18

        Repeater {
            model: [
                {
                    title: "Restart",
                    verb: "reboot"
                },
                {
                    title: "Power off",
                    verb: "poweroff"
                }
            ]

            Text {
                required property var modelData

                color: powerArea.containsMouse ? card.greeter.accent : card.greeter.faint
                font.pixelSize: 14
                text: modelData.title

                MouseArea {
                    id: powerArea

                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Quickshell.execDetached(["loginctl", parent.modelData.verb])
                }
            }
        }
    }
}
