LIBRARY=/vendor/lib64/liboemcrypto.so
SERVICE=vendor.drm-widevine-hal

# The mount command of Android tries to make a loop device from /dev/null.
BUSYBOX=/data/adb/ksu/bin/busybox

# The manager can run cli.sh in another mount namespace, where the service does not see the mount.
in_global_namespace() {
  /system/bin/nsenter -t 1 -m -- $BUSYBOX "$@"
}

is_hidden() {
  grep -q " $LIBRARY " /proc/1/mounts
}

restart_widevine() {
  setprop ctl.restart "$SERVICE"
}
