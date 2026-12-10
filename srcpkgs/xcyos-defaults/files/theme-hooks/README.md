# /etc/xcyos/hooks/theme-set.d/ (v5)

Executed by `xcy theme set` AFTER the staged atomic swap, in sort order.
Contracts:

* run as the invoking user (themes are per-user state)
* `$XCYOS_THEME_TARGETS` — space-separated rendered target basenames
* failures are logged and NEVER abort the theme application
* keep hooks idempotent: they run on every `xcy theme set`

Example (reload waybar to pick up the new palette):

    #!/bin/sh
    case " $XCYOS_THEME_TARGETS " in
        *" waybar-colors.css "*) pkill -x waybar ;;
    esac
