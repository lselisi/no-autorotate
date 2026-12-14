#!/system/bin/sh
# KSU 的「执行」按钮

MODDIR=${0%/*}
exec /system/bin/sh "$MODDIR/bin/nar-keys"
