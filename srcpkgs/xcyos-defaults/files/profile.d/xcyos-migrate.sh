# /etc/profile.d/xcyos-migrate.sh -- run per-user migrations at login (v5).
# Runs `xcy migrate apply` quietly: pending migrations land within one
# login of an update (the omarchy migration delivery model). xcy missing
# (pre-v5 image) or failing must NEVER block login.
if command -v xcy >/dev/null 2>&1; then
        xcy migrate apply --quiet >/dev/null 2>&1 || true
fi
