#!/system/bin/sh
# Uses the limit that the Motorola kernel already has. It returns to off on every boot.

FEATURE=charge-limit
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/charge-limit/limits.sh"

STOP_AT=80
START_AT=75

require_gsi
[ -e "$LIMITS/upper_limit" ] || skip "the kernel has no charge limit"
wait_boot

if write_limits $STOP_AT $START_AT; then
  log_i "stops at $STOP_AT%, starts again at $START_AT%"
  set_status active
else
  log_e "the kernel refused the limit"
  set_status error "the kernel refused the limit"
fi
