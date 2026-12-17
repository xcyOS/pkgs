-- 40-keybinds.lua -- reference keybinds (SYSTEM DEFAULT)
-- v6 Lua shapes verified against the official example/hyprland.lua and
-- the wiki dispatchers page (v0.57.2, pass 6):
--   hl.bind(key, hl.dsp.exec_cmd("cmd"))       -- exec
--   hl.dsp.window.close()                      -- killactive
--   hl.dsp.window.float()                      -- togglefloating (action
--                                                defaults to toggle)
--   hl.dsp.window.fullscreen()                 -- fullscreen
--   hl.dsp.focus({ direction = "left" })       -- movefocus
--   hl.dsp.window.move({ workspace = N })      -- movetoworkspace
--   hl.dsp.exit()                              -- exit
-- A later user bind for the same key REPLACES the default.
-- One keybind table for every xcyOS desktop (xcy_common::keys TABLE; the
-- selftest checks this file against niri/20-keybinds.kdl and
-- mango/20-keybinds.conf; `xcy keys` prints it). Apps only through
-- `xcy open ROLE` and `xcy term` (ADR-X21): no binding names an app.
local mod = "SUPER"

-- launchers / session; the desktop shell only through `xcy shell ipc`
-- (ADR-X20: whichever shell `xcy shell use` chose answers)
hl.bind(mod .. " + Return", hl.dsp.exec_cmd("xcy term")) -- kitty, then ghostty, foot, alacritty, xterm
hl.bind(mod .. " + T", hl.dsp.exec_cmd("xcy term")) -- the same, the old key of the other desktops
hl.bind(mod .. " + E", hl.dsp.exec_cmd("xcy open files")) -- the file manager (xcy apps)
hl.bind(mod .. " + B", hl.dsp.exec_cmd("xcy open browser")) -- the web browser (xcy apps)
hl.bind(mod .. " + space", hl.dsp.exec_cmd("xcy shell ipc launcher"))
hl.bind(mod .. " + D", hl.dsp.exec_cmd("xcy shell ipc launcher"))
hl.bind(mod .. " + comma", hl.dsp.exec_cmd("xcy shell ipc settings"))
hl.bind(mod .. " + SHIFT + N", hl.dsp.exec_cmd("xcy shell ipc notifications"))
hl.bind(mod .. " + V", hl.dsp.exec_cmd("xcy shell ipc clipboard")) -- clipboard history
hl.bind(mod .. " + slash", hl.dsp.exec_cmd("xcy shell ipc keys")) -- the key sheet
hl.bind(mod .. " + ALT + R", hl.dsp.exec_cmd("xcy capture record toggle")) -- screen recording
hl.bind(mod .. " + SHIFT + D", hl.dsp.exec_cmd("xcy menu dmenu | fuzzel --dmenu --log-level=none | xargs -r -d '\\n' xcy menu run"))
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + SHIFT + Q", hl.dsp.window.close()) -- the same, the old key of the other desktops
hl.bind(mod .. " + SHIFT + space", hl.dsp.window.float())
hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mod .. " + L", hl.dsp.exec_cmd("xcy shell ipc lock")) -- hyprlock as the fallback
hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())
hl.bind(mod .. " + SHIFT + Escape", hl.dsp.exec_cmd("xcy shell ipc power")) -- the power menu
-- ADR-X30: the shell's window switcher (focusHistoryID order; releasing
-- Alt picks) and the next display layout
hl.bind("ALT + Tab", hl.dsp.exec_cmd("xcy shell ipc switcher next"))
hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd("xcy shell ipc switcher prev"))
hl.bind(mod .. " + P", hl.dsp.exec_cmd("xcy display profile cycle"))
hl.bind(mod .. " + ALT + I", hl.dsp.exec_cmd("xcy power inhibit toggle")) -- keep awake on or off
hl.bind("CTRL + ALT + Delete", hl.dsp.exec_cmd("xcy open monitor")) -- the system monitor

-- focus / move (the official example's direction words)
hl.bind(mod .. " + left",  hl.dsp.focus({ direction = "left"  }))
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + up",    hl.dsp.focus({ direction = "up"    }))
hl.bind(mod .. " + down",  hl.dsp.focus({ direction = "down"  }))
hl.bind(mod .. " + SHIFT + left",  hl.dsp.window.move({ direction = "left"  }))
hl.bind(mod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }))
hl.bind(mod .. " + SHIFT + up",    hl.dsp.window.move({ direction = "up"    }))
hl.bind(mod .. " + SHIFT + down",  hl.dsp.window.move({ direction = "down"  }))

-- workspaces 1-9 (switch / move window)
for i = 1, 9 do
    hl.bind(mod .. " + " .. i,           hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. i,   hl.dsp.window.move({ workspace = i }))
end

-- screenshots and the colour picker: `xcy capture` (the same keys on
-- every desktop)
hl.bind("Print", hl.dsp.exec_cmd("xcy capture region"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("xcy capture screen"))
hl.bind("CTRL + Print", hl.dsp.exec_cmd("xcy capture window"))
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd("xcy capture region")) -- the same, the old key of the other desktops
hl.bind(mod .. " + SHIFT + C", hl.dsp.exec_cmd("xcy capture color"))

-- media keys (locked: fire on the lockscreen too; the old bindl flag):
-- the change through xcy, then the shell's on-screen display
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("xcy shell key volume-up"),       { locked = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("xcy shell key volume-down"),     { locked = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("xcy shell key mute"),            { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("xcy shell key brightness-up"),   { locked = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("xcy shell key brightness-down"), { locked = true })
hl.bind("XF86AudioPlay",         hl.dsp.exec_cmd("xcy shell key play"),            { locked = true })
hl.bind("XF86AudioNext",         hl.dsp.exec_cmd("xcy shell key next"),            { locked = true })
hl.bind("XF86AudioPrev",         hl.dsp.exec_cmd("xcy shell key prev"),            { locked = true })
