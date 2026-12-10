// WindowTitle -- the focused window's title (wlr-foreign-toplevel, which
// niri, Hyprland and mango all speak).
import QtQuick
import Quickshell.Wayland
import qs.widgets

Txt {
    readonly property var active: ToplevelManager.activeToplevel

    dim: true
    text: active ? (active.title || active.appId || "") : ""
}
