#!/system/bin/sh
# stop the daemon. the setting itself is left alone

MODDIR=${0%/*}
. "$MODDIR/bin/common.sh"

nar_init
nar_stop_daemon
rm -rf "$NF_RUN"
