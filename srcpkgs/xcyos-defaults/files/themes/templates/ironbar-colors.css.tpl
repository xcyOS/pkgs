/* xcy.css — rendered by the xcyOS theme engine ({{ __theme }}).
 * Loaded by ironbar via its css option (the 40-spawn.kdl tier starts
 * ironbar with this stylesheet). */
* {
    font-family: sans-serif;
    font-size: 13px;
}
.bar {
    background: alpha({{ palette.background }}, 0.85);
    color: {{ palette.foreground }};
}
.button:hover {
    background: {{ palette.selection }};
}
.tray menu {
    background: {{ palette.background }};
    border-color: {{ palette.border }};
}
.popup {
    background: {{ palette.background }};
    border-color: {{ palette.border }};
}
.popup-label { color: {{ palette.foreground }}; }
.focused { color: {{ palette.accent }}; }
