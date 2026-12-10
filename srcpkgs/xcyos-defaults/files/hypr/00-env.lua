-- 00-env.lua -- session environment (SYSTEM DEFAULT, shipped by xcyos-defaults)
-- v6: Hyprland 0.57 dropped hyprlang (".conf configs are no longer
-- supported" -- official announcement, 2026-10-28); the three-tier model
-- (ADR-034/035) is unchanged, the syntax is Lua now. Users override by
-- setting the same variables in their own hyprland.lua AFTER the require
-- lines (later hl.env calls win).
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("MOZ_ENABLE_WAYLAND", "1")
-- NVIDIA: modeset+fbdev are set at boot by `xcy gpu policy`
-- (/run/modprobe.d/nvidia.conf), and the session launcher exports the
-- VA-API variables on NVIDIA-only machines; nothing needed here.
