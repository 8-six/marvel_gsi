#!/system/bin/sh
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/streaming/library.sh"

is_hidden || exit 0
in_global_namespace umount -l "$LIBRARY"
restart_widevine
