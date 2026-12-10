-- 50-rules.lua -- window rules (SYSTEM DEFAULT)
-- v6: windowrule float, class:^(x)$ became hl.window_rule({ match = ... }).
-- Rules return handles; the system tier keeps them unnamed (no
-- set_enabled toggling from user configs needed).
hl.window_rule({
    name  = "float-pavucontrol",
    match = { class = "^(pavucontrol)$" },
    float = true,
})
hl.window_rule({
    name  = "float-nm-connection-editor",
    match = { class = "^(nm-connection-editor)$" },
    float = true,
})
