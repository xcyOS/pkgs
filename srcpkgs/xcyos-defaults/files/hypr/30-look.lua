-- 30-look.lua -- look & feel (SYSTEM DEFAULT)
-- Deliberately conservative; theming is a user choice (xcy theme).
-- Colors live in the machine-written tier (xcy-theme), not here.
hl.config({
    general = {
        layout           = "dwindle",
        resize_on_border = true,
        gaps_in          = 4,
        gaps_out         = 8,
    },
    decoration = {
        rounding = 6,
        blur = {
            enabled = false,
        },
    },
    dwindle = {
        -- (pseudotile is a dispatcher in 0.57, not a config key)
        preserve_split = true,
    },
    misc = {
        force_default_wallpaper = 2,
    },
})
