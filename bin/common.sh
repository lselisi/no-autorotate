#!/system/bin/sh
# shared helpers

MODID=no-autorotate
USERS_ROOT=/data/system/users
SETTINGS=/system/bin/settings
NAR_LOG_MAX=${NAR_LOG_MAX:-65536}

INOTIFYD=
ENABLED=1
MODE=lock
BACKEND=auto
INTERVAL=5
USER_ID=
RULES="system:accelerometer_rotation=0"
LOG=0
PAUSE_UNTIL=0
NAR_FIXED=0

nar_init() {
    NF_MODDIR=${MODDIR:-/data/adb/modules/$MODID}
    NF_CONF=$NF_MODDIR/config.conf
    NF_RUN=$NF_MODDIR/run
    NF_PID=$NF_RUN/nard.pid
    NF_LOG=$NF_RUN/nar.log
    NF_OUT=$NF_RUN/daemon.out
    [ -d "$NF_RUN" ] || mkdir -p "$NF_RUN" 2>/dev/null
    nar_load
}

nar_load() {
    [ -f "$NF_CONF" ] && . "$NF_CONF" 2>/dev/null

    case $MODE in lock|once) ;; *) MODE=lock ;; esac
    case $BACKEND in auto|inotify|poll) ;; *) BACKEND=auto ;; esac
    case $ENABLED in 0|1) ;; *) ENABLED=1 ;; esac
    case $LOG in 0|1) ;; *) LOG=0 ;; esac
    case $INTERVAL in ''|*[!0-9]*) INTERVAL=5 ;; esac
    [ "$INTERVAL" -lt 1 ] && INTERVAL=1
    [ "$INTERVAL" -gt 300 ] && INTERVAL=300
    case $PAUSE_UNTIL in ''|*[!0-9]*) PAUSE_UNTIL=0 ;; esac
    case $USER_ID in ''|*[!0-9]*) USER_ID= ;; esac
    [ -n "$RULES" ] || RULES="system:accelerometer_rotation=0"
}

nar_log() {
    [ "$LOG" = 1 ] || return 0
    [ -n "${NF_LOG:-}" ] || return 0
    printf '%s %s\n' "$(date '+%m-%d %H:%M:%S')" "$*" >>"$NF_LOG" 2>/dev/null
    _sz=$(wc -c <"$NF_LOG" 2>/dev/null) || return 0
    [ "${_sz:-0}" -gt "$NAR_LOG_MAX" ] 2>/dev/null || return 0
    tail -c $((NAR_LOG_MAX / 2)) "$NF_LOG" >"$NF_LOG.tmp" 2>/dev/null && mv -f "$NF_LOG.tmp" "$NF_LOG"
    rm -f "$NF_LOG.tmp"
}

nar_resolve_settings() {
    [ -x "$SETTINGS" ] && return 0
    SETTINGS=$(command -v settings 2>/dev/null) || return 1
    [ -n "$SETTINGS" ]
}

nar_settings_get() {
    if [ -n "$USER_ID" ]; then
        "$SETTINGS" --user "$USER_ID" get "$1" "$2" 2>/dev/null && return 0
    fi
    "$SETTINGS" get "$1" "$2" 2>/dev/null
}

nar_settings_put() {
    if [ -n "$USER_ID" ]; then
        "$SETTINGS" --user "$USER_ID" put "$1" "$2" "$3" >/dev/null 2>&1 && return 0
    fi
    "$SETTINGS" put "$1" "$2" "$3" >/dev/null 2>&1
}

nar_apply_rules() {
    NAR_FIXED=0
    for _r in $RULES; do
        case $_r in *=*) ;; *) continue ;; esac
        _k=${_r%%=*}
        _want=${_r#*=}
        _ns=${_k%%:*}
        _key=${_k#*:}
        [ -n "$_ns" ] && [ -n "$_key" ] || continue

        _cur=$(nar_settings_get "$_ns" "$_key")
        if [ "$_cur" != "$_want" ]; then
            if nar_settings_put "$_ns" "$_key" "$_want"; then
                NAR_FIXED=1
                nar_log "set $_ns:$_key '$_cur' -> '$_want'"
            else
                nar_log "FAIL $_ns:$_key=$_want"
            fi
        fi
    done
}

nar_daemon_pid() {
    [ -f "$NF_PID" ] || return 1
    _p=$(tr -d '[:space:]' <"$NF_PID" 2>/dev/null)
    case $_p in ''|*[!0-9]*) return 1 ;; esac
    kill -0 "$_p" 2>/dev/null || return 1
    if [ -r "/proc/$_p/cmdline" ]; then
        _cmd=$(tr '\0' ' ' <"/proc/$_p/cmdline" 2>/dev/null)
        case $_cmd in
            ''|*nard*) ;;
            *) return 1 ;;
        esac
    fi
    printf '%s' "$_p"
}

nar_lock_instance() {
    _p=$(nar_daemon_pid)
    if [ -n "$_p" ] && [ "$_p" != "$$" ]; then
        return 1
    fi
    printf '%s\n' "$$" >"$NF_PID" 2>/dev/null
}

nar_kids() {
    _c=$(cat "/proc/$1/task/$1/children" 2>/dev/null)
    [ -n "$_c" ] || _c=$(pgrep -P "$1" 2>/dev/null)
    printf '%s' "$_c"
}

nar_conf_set() {
    [ -f "$NF_CONF" ] || return 1
    if grep -q "^[[:space:]]*$1=" "$NF_CONF" 2>/dev/null; then
        sed "s|^[[:space:]]*$1=.*|$1=$2|" "$NF_CONF" >"$NF_CONF.tmp" 2>/dev/null \
            && mv -f "$NF_CONF.tmp" "$NF_CONF"
    else
        printf '%s=%s\n' "$1" "$2" >>"$NF_CONF"
    fi
}

# call directly, not in $(...) - the daemon dies with the subshell
nar_start_daemon() {
    if nar_daemon_pid >/dev/null 2>&1; then return 0; fi
    rm -f "$NF_PID"
    : >"$NF_OUT" 2>/dev/null
    ( trap '' HUP; exec /system/bin/sh "$NF_MODDIR/bin/nard" >>"$NF_OUT" 2>&1 </dev/null ) &
    _i=0
    while [ "$_i" -lt 6 ]; do
        sleep 1
        nar_daemon_pid >/dev/null 2>&1 && return 0
        _i=$((_i + 1))
    done
    return 1
}

nar_stop_daemon() {
    if ! nar_daemon_pid >/dev/null 2>&1; then
        rm -f "$NF_PID"
        return 0
    fi
    kill "$_p" 2>/dev/null
    _i=0
    while [ "$_i" -lt 3 ]; do
        kill -0 "$_p" 2>/dev/null || break
        for _c in $(nar_kids "$_p"); do
            kill "$_c" 2>/dev/null
        done
        sleep 1
        _i=$((_i + 1))
    done
    if kill -0 "$_p" 2>/dev/null; then
        kill -9 "$_p" 2>/dev/null
        sleep 1
    fi
    rm -f "$NF_PID"
    return 0
}

nar_wait_system() {
    _i=0
    while [ "$_i" -lt 120 ]; do
        "$SETTINGS" get system accelerometer_rotation >/dev/null 2>&1 && return 0
        sleep 2
        _i=$((_i + 2))
    done
    return 1
}

nar_resolve_inotifyd() {
    for _p in /system/bin/inotifyd /system/xbin/inotifyd; do
        if [ -x "$_p" ]; then
            INOTIFYD=$_p
            return 0
        fi
    done
    INOTIFYD=$(command -v inotifyd 2>/dev/null) || return 1
    [ -n "$INOTIFYD" ]
}

nar_now() { date +%s; }
