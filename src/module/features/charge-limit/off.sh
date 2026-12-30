#!/system/bin/sh
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/charge-limit/limits.sh"

# In a boot, the limit is already off.
[ "$(getprop sys.boot_completed)" = 1 ] || exit 0
[ -e "$LIMITS/upper_limit" ] && write_limits -1 -1
