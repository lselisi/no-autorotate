#!/system/bin/sh
# late_start service

MODDIR=${0%/*}
. "$MODDIR/bin/common.sh"

nar_init
[ "$ENABLED" = 1 ] || exit 0

if [ "$MODE" = once ]; then
    nar_apply_rules
    exit 0
fi

nar_daemon_pid >/dev/null 2>&1 || nar_start_daemon >/dev/null
exit 0
