#!/system/bin/sh

FEATURE=refresh-rate
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/refresh-rate/panel.sh"

LOW=60
HIGH=144
HOLD_MS=3000

EXIT_CODE=$STATE_DIR/refresh-rate.exit

listen() {
  # The pipe would hide the exit code of the helper.
  {
    "$MODDIR/features/refresh-rate/touchrate" "$low" "$high" $HOLD_MS 2>&1 &
    echo $! > "$PID_FILE"
    wait $!
    echo $? > "$EXIT_CODE"
  } | log_stream

  return "$(cat "$EXIT_CODE")"
}

require_gsi
wait_boot

if is_running; then
  set_status active
  exit 0
fi

low=$(mode_id $LOW)
high=$(mode_id $HIGH)
[ -n "$low" ] && [ -n "$high" ] || skip "the panel has no $LOW Hz and $HIGH Hz modes"

log_i "$HIGH Hz on touch, $LOW Hz after $((HOLD_MS / 1000)) s without touch"
set_status active
supervise listen
