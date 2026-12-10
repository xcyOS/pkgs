// xcy-theme.kdl — rendered by the xcyOS theme engine ({{ __theme }})
// Included by config.kdl AFTER the system tiers: these values win.
layout {
    background-color "{{ palette.background }}"
    focus-ring {
        active-color "{{ palette.accent }}"
        inactive-color "{{ palette.muted }}"
    }
    border {
        active-color "{{ palette.accent }}"
        inactive-color "{{ palette.muted }}"
    }
}
cursor {
    xcursor-theme "{{ meta.cursor }}"
    xcursor-size {{ meta.cursor_size }}
}
