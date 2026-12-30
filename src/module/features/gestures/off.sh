#!/system/bin/sh
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/gestures/helper.sh"

state_unset gestures.owner

if is_running; then
  kill "$pid"
  state_unset gestures.pid
fi

stop_dnd
