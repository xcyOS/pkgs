// ResultRow -- one launcher result: icon, title, detail.
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

Rectangle {
    id: row

    property var entry: ({})
    property bool selected: false

    signal activated
    signal hovered

    height: 44
    radius: Theme.radiusSmall
    color: row.selected ? Theme.raised : "transparent"
    border.width: row.selected ? Theme.hairline : 0
    border.color: Theme.accent

    IconImage {
        id: icon

        anchors.left: parent.left
        anchors.leftMargin: Theme.gap
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: 28
        visible: (row.entry.icon ?? "") !== ""
        source: visible ? Quickshell.iconPath(row.entry.icon, "application-x-executable") : ""
    }

    Txt {
        id: badge

        anchors.left: parent.left
        anchors.leftMargin: Theme.gap
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        horizontalAlignment: Text.AlignHCenter
        visible: !icon.visible
        color: Theme.accent
        font.family: Theme.monoFamily
        text: row.entry.kind === "calc" ? "=" : (row.entry.kind === "run" ? ">" : (row.entry.kind === "file" ? "/" : "*"))
    }

    Column {
        anchors.left: parent.left
        anchors.leftMargin: Theme.gap + 28 + Theme.gap
        anchors.right: parent.right
        anchors.rightMargin: Theme.gap
        anchors.verticalCenter: parent.verticalCenter

        Txt {
            width: parent.width
            text: row.entry.title ?? ""
        }
        Txt {
            width: parent.width
            dim: true
            font.pixelSize: Theme.textSmall
            text: row.entry.detail ?? ""
            visible: text !== ""
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: row.hovered()
        onClicked: row.activated()
    }
}
