-- 20-input.lua -- monitors and input (SYSTEM DEFAULT)
-- Monitors: keep Hyprland's auto rule (any GPU, any count; the official
-- example shape). Users with special layouts call hl.monitor themselves
-- AFTER this require -- later calls win.
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-- The keyboard follows XKB_DEFAULT_LAYOUT/VARIANT, which the session sets
-- from /etc/xcyos/keyboard.conf (the installer's pick) and
-- ~/.config/xcyos/keyboard.conf. Hyprland has its own "us" default, so
-- the variables are passed on here.
hl.config({
    input = {
        kb_layout   = os.getenv("XKB_DEFAULT_LAYOUT") or "us",
        kb_variant  = os.getenv("XKB_DEFAULT_VARIANT") or "",
        kb_options  = "terminate:ctrl_alt_bksp",
        follow_mouse = 1,
        touchpad = {
            natural_scroll = true,
            tap_to_click   = true,   -- 0.57 Lua key (hyprlang was tap-to-click)
        },
    },
})
