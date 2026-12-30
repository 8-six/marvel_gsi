#!/system/bin/sh
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/refresh-rate/panel.sh"

is_running || exit 0

kill "$pid"
state_unset refresh-rate.pid
restore_rate
