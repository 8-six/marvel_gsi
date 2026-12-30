#!/system/bin/sh
# Widevine offers L1, but the secure chip refuses to make the L1 certificate, so no video starts.
# Widevine uses L3 for all apps when it cannot load the library of L1.

FEATURE=streaming
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/streaming/library.sh"

require_gsi
[ -f "$LIBRARY" ] || is_hidden || skip "the L1 library was not found"

if ! is_hidden; then
  in_global_namespace mount -o bind /dev/null "$LIBRARY"
  is_hidden && restart_widevine
fi

if is_hidden; then
  log_i "Widevine uses L3"
  set_status active
else
  log_e "could not hide the L1 library"
  set_status error "could not hide the L1 library"
fi
