// NotifCard -- one notification: app, summary, body, its actions, an
// inline reply when the sender asks for one, and a
// close mark. A critical one has a red edge.
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.services
import qs.widgets

Rectangle {
    id: card

    required property Notification notif

    function sendReply(): void {
        if (reply.text === "" || !card.notif.hasInlineReply)
            return;
        card.notif.sendInlineReply(reply.text);
        reply.text = "";
    }

    implicitHeight: content.implicitHeight + 2 * Theme.pad
    radius: Theme.radius
    color: Theme.background
    border.width: Theme.hairline
    border.color: card.notif.urgency === NotificationUrgency.Critical ? Theme.error : Theme.border

    IconImage {
        id: icon

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: Theme.pad
        implicitSize: 32
        readonly property string src: card.notif.image !== "" ? card.notif.image : (card.notif.appIcon !== "" ? Quickshell.iconPath(card.notif.appIcon, true) : "")
        visible: src !== ""
        source: src
    }

    Column {
        id: content

        anchors.left: icon.visible ? icon.right : parent.left
        anchors.right: close.left
        anchors.top: parent.top
        anchors.margins: Theme.pad
        spacing: 4

        Txt {
            width: parent.width
            dim: true
            font.pixelSize: Theme.textSmall
            text: card.notif.appName
            visible: text !== ""
        }
        Txt {
            width: parent.width
            font.bold: true
            text: card.notif.summary
        }
        Txt {
            width: parent.width
            dim: true
            wrapMode: Text.Wrap
            maximumLineCount: 4
            textFormat: Text.StyledText
            text: card.notif.body
            visible: text !== ""
        }
        Row {
            spacing: Theme.gap
            visible: card.notif.actions.length > 0
            topPadding: 4

            Repeater {
                model: card.notif.actions

                Btn {
                    required property NotificationAction modelData

                    label: modelData.text
                    onClicked: modelData.invoke()
                }
            }
        }
        // the inline reply of a chat app (ADR-X26): Enter or Send sends it
        Row {
            spacing: Theme.gap
            visible: card.notif.hasInlineReply
            topPadding: 4

            Field {
                id: reply

                width: content.width - send.width - Theme.gap
                placeholder: card.notif.inlineReplyPlaceholder !== "" ? card.notif.inlineReplyPlaceholder : "Reply"
                onAccepted: card.sendReply()
            }
            Btn {
                id: send

                label: "Send"
                enabled: reply.text !== ""
                onClicked: card.sendReply()
            }
        }
    }

    Txt {
        id: close

        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Theme.pad
        dim: !closeArea.containsMouse
        text: "x"

        MouseArea {
            id: closeArea

            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: card.notif.dismiss()
        }
    }
}
