#!/system/bin/sh
# KSU 解压后所有文件都是 0644,脚本要自己补执行位

command -v ui_print >/dev/null 2>&1 || ui_print() { echo "$1"; }

rm -rf "$MODPATH/run"
chmod 0755 "$MODPATH"/service.sh "$MODPATH"/action.sh "$MODPATH"/uninstall.sh "$MODPATH"/customize.sh \
    "$MODPATH"/bin/common.sh "$MODPATH"/bin/nard "$MODPATH"/bin/narctl "$MODPATH"/bin/nar-event "$MODPATH"/bin/nar-keys
chmod 0644 "$MODPATH"/module.prop "$MODPATH"/config.conf

ui_print "- 装好了,重启后自动锁定。"
ui_print "- 之后用 KSU 模块页的 WebUI 或「执行」按钮调节,不用重启。"
