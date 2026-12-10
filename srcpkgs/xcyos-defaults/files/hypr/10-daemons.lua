-- 10-daemons.lua -- session daemons, runit-native (SYSTEM DEFAULT)
-- ADR-014: ALL session daemons are started by Hyprland itself at session
-- start -- the runit-native replacement for systemd --user units (and for
-- uwsm, which is systemd-only; audit pass 2, re-verified passes 3-6).
-- Order matters: audio stack first.
-- v6: exec-once became hl.exec_cmd inside hl.on("hyprland.start", ...) --
-- the exact shape of the official example/hyprland.lua (verified v0.57.2).
hl.on("hyprland.start", function()
    -- apps D-Bus starts (portals) need the session's display: niri
    -- --session exports it itself, Hyprland does not (Odyssey's lesson)
    hl.exec_cmd("dbus-update-activation-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE")
    -- audio and the update check: Turnstile user services (`xcy usvc`);
    -- ensure installs them, and runs the audio stack itself without Turnstile
    hl.exec_cmd("xcy usvc ensure")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    -- the desktop shell: bar, launcher, notifications, lock, OSD,
    -- settings (ADR-X20; `xcy shell use` chooses which; Waybar + dunst
    -- are the classic fallback, installed but no longer started here)
    hl.exec_cmd("xcy shell launch hyprland")
    hl.exec_cmd("xcy wallpaper restore") -- awww/swww, swaybg, else hyprpaper
    -- idle: dim, lock, screens off, suspend (timeouts: `xcy power idle`)
    hl.exec_cmd("xcy power idle run hyprland")
    -- polkit: the shell draws the prompt; else the classic agent
    hl.exec_cmd("xcy shell polkit-agent")
    -- night light (`xcy nightlight`)
    hl.exec_cmd("xcy nightlight session")
    hl.exec_cmd("xcy input apply") -- the keyboard and pointer of Settings (ADR-X26)
    hl.exec_cmd("xcy display watch") -- the monitors Settings kept, then a profile per monitor set (ADR-X30)
    -- the desktop is up: boot QA and the boot guard read this marker
    hl.exec_cmd("xcyos-session --ready")
    -- the packages' XDG autostart entries (/etc/xdg/autostart,
    -- ~/.config/autostart), once; what this tier starts is refused
    hl.exec_cmd("xcy session autostart")
    -- first login: the welcome guide, once per user (opt out:
    -- ~/.config/xcyos/no-welcome)
    hl.exec_cmd("xcy welcome --autostart")
end)
