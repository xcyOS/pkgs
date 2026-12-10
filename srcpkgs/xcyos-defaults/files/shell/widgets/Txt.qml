// Txt -- text in the shell's type and ink.
import QtQuick
import qs.services

Text {
    property bool dim: false

    color: dim ? Theme.muted : Theme.foreground
    font.family: Theme.fontFamily
    font.pixelSize: Theme.textNormal
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
