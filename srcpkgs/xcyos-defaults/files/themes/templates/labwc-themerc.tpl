# themerc -- rendered by the xcyOS theme engine ({{ __theme }}); do not
# hand-edit: re-run `xcy theme set`. Copied to
# ~/.local/share/themes/xcyos/labwc/themerc, the theme the labwc system
# tier names (<theme><name>xcyos</name>). Your own
# ~/.config/labwc/themerc-override wins over these values.

border.width: 2
padding.height: 4
titlebar.height: 28

window.active.border.color: {{ palette.accent }}
window.inactive.border.color: {{ palette.border }}
window.active.title.bg.color: {{ palette.background }}
window.inactive.title.bg.color: {{ palette.background }}
window.active.label.text.color: {{ palette.foreground }}
window.inactive.label.text.color: {{ palette.muted }}
window.label.text.justify: center
window.active.button.unpressed.image.color: {{ palette.foreground }}
window.inactive.button.unpressed.image.color: {{ palette.muted }}

menu.border.color: {{ palette.border }}
menu.items.bg.color: {{ palette.background }}
menu.items.text.color: {{ palette.foreground }}
menu.items.active.bg.color: {{ palette.selection }}
menu.items.active.text.color: {{ palette.foreground }}
menu.title.bg.color: {{ palette.background }}
menu.title.text.color: {{ palette.accent }}
menu.separator.color: {{ palette.border }}

osd.bg.color: {{ palette.background }}
osd.border.color: {{ palette.accent }}
osd.label.text.color: {{ palette.foreground }}
osd.window-switcher.style-classic.item.active.bg.color: {{ palette.selection }}
osd.window-switcher.style-classic.item.active.border.color: {{ palette.accent }}
