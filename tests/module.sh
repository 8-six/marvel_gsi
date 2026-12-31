#!/bin/bash

set -u

ZIP=$(realpath "${1:?usage: tests/module.sh <module.zip>}")
FAILED=0

. "$(dirname "$0")/fake-android.sh"

if [ "$(id -u)" = 0 ]; then
  echo "Do not run this as root"
  exit 1
fi

fake_android_create
trap fake_android_remove EXIT

DATA=$ROOT/data/adb/marvel_gsi_fix
CONFIG=$DATA/config
STATE=$DATA/state
LOGS=$DATA/logs

check() {
  if eval "$2"; then
    echo "ok      $1"
  else
    echo "FAILED  $1"
    FAILED=1
  fi
}

run_service() {
  run_sh "$MODULE/features/$1/service.sh"
}

fake_program() {
  printf '#!/bin/sh\n%s\n' "$2" > "$MODULE/features/$1"
  chmod 755 "$MODULE/features/$1"
}

add_module() {
  mkdir -p "$MODULES/$1"
  echo "id=$1" > "$MODULES/$1/module.prop"
}

for id in marvel_fps_fix marvel_sms_fix marvel_display_fix other_module; do
  add_module "$id"
done
touch "$MODULES/marvel_sms_fix/disable"

install_module "$ZIP"

check "install: removes only the old modules" '[ ! -d $MODULES/marvel_fps_fix ] && [ -d $MODULES/other_module ]'
check "install: keeps an old module turned off" '[ "$(cat $CONFIG/sms.enabled)" = 0 ]'
check "install: does not call setprop" '! grep -q setprop $CALLS'

run_sh "$MODULE/post-fs-data.sh"
check "options of the stock ROM start turned off" 'grep -qx off $STATE/charge-limit.status && grep -qx off $STATE/dc-dimming.status &&
  grep -qx off $STATE/refresh-rate.status && grep -qx off $STATE/streaming.status'

echo auto > "$CONFIG/fingerprint.enabled"
echo 1 > "$CONFIG/volte.enabled"
touch "$STATE/network.done.0"
install_module "$ZIP" > /dev/null

check "update: turns on what the module turned off" '[ ! -e $CONFIG/fingerprint.enabled ]'
check "update: keeps the choices of the user" '[ "$(cat $CONFIG/sms.enabled $CONFIG/volte.enabled)" = "$(printf "0\n1")" ]'
check "update: keeps the state" '[ -e $STATE/network.done.0 ]'

# The first v1.0 build, with its settings inside the module folder
mv "$DATA" "$DATA.saved"
mkdir -p "$MODULE"/{sms,rede,volte,camera}
echo "camera sms rede volte" > "$MODULE/partes"
touch "$MODULE/sms/disable" "$MODULE/rede/feito.1" "$MODULE/camera/gravou"
install_module "$ZIP" > /dev/null

check "update: moves the settings of the preview" '
  [ "$(cat $CONFIG/sms.enabled)" = 0 ] && [ "$(cat $CONFIG/volte.enabled)" = 1 ] &&
  [ "$(cat $CONFIG/network.enabled)" = 1 ] && [ -e $STATE/network.done.1 ] && [ -e $STATE/camera.changed ]'

mv "$DATA" "$DATA.preview"
mv "$DATA.saved" "$DATA"

add_module marvel_camera_fix
run_sh "$MODULE/post-fs-data.sh"

check "boot: does not run next to an old module" 'grep -q "old module" $STATE/camera.status'
check "boot: post-fs-data does not call setprop" '! grep -q "^setprop" $CALLS'
mv "$MODULES/marvel_camera_fix" "$ROOT/"

echo com.marvel.display.overlay > "$ROOT/data/system/overlays.xml"
run_sh "$MODULE/post-fs-data.sh"
check "display: waits one boot after the old overlay" 'grep -q "reboot once more" $STATE/display.status'
echo com.android.internal.display.cutout.emulation.tall > "$ROOT/data/system/overlays.xml"

for _ in 1 2 3; do
  run_sh "$MODULE/post-fs-data.sh"
done

check "boot: 2 failed boots turn off only the fixes that touch system files" '
  [ "$(cat $CONFIG/{display,fingerprint,camera}.enabled | sort -u)" = auto ] && [ ! -e $CONFIG/tap-wake.enabled ]'
check "boot: says why the fixes are off" 'grep -qx "off: 2 boots did not finish" $STATE/display.status'
check "boot: keeps the previous log" '[ -s $LOGS/display.log.old ]'

turn_on() {
  for fix in "$@"; do
    echo 1 > "$CONFIG/$fix.enabled"
  done
}

guard_boot() {
  set_prop ro.boot.bootreason "$1"
  : > "$CALLS"
  run_sh "$MODULE/post-fs-data.sh"
}

config_of() {
  cat "$CONFIG/$1.enabled"
}

turn_on display fingerprint camera
guard_boot reboot
run_sh "$MODULE/guard.sh"
check "guard: a boot that works clears the count" '
  [ ! -e $STATE/display.tries ] && [ -s $STATE/display.good ] && [ $(config_of display) = 1 ]'

guard_boot hardware_reset
guard_boot hardware_reset
check "guard: a fix that already worked can fail once" '[ $(config_of display) = 1 ]'
run_sh "$MODULE/guard.sh"

echo "# new version" >> "$MODULE/features/display/service.sh"
guard_boot reboot
guard_boot reboot
check "guard: a normal reboot is not a failure of a new fix" '[ $(config_of display) = 1 ]'
for fix in display fingerprint camera; do
  unlink "$STATE/$fix.tries"
done
guard_boot reboot
guard_boot hardware_reset
check "guard: one forced reboot turns off a new fix" '[ $(config_of display) = auto ] && [ $(config_of camera) = 1 ]'

run_sh "$MODULE/guard.sh"

turn_on display
guard_boot reboot
echo "null" > "$ROOT/focus"
echo "F DEBUG: Abort message: 'Failed open(DisplayCutoutEmulationTallOverlay.apk@idmap)'" > "$ROOT/crashes"
run_sh "$MODULE/guard.sh"
check "guard: a black screen turns off only the culprit" '
  [ $(config_of display) = auto ] && [ $(config_of camera) = 1 ] && [ $(config_of fingerprint) = 1 ]'
check "guard: reboots after a black screen" 'grep -q rebooted $CALLS && grep -q Tall $LOGS/guard-crash.txt'

: > "$ROOT/crashes"
guard_boot reboot
check "guard: the reason is still there after the reboot" 'grep -q "^off: the screen did not work" $STATE/display.status'
run_sh "$MODULE/guard.sh"
check "guard: without a clue, turns off the others" '[ "$(cat $CONFIG/camera.enabled $CONFIG/fingerprint.enabled | sort -u)" = auto ]'
check "guard: reboots only once" '! grep -q rebooted $CALLS'

guard_boot reboot
run_sh "$MODULE/guard.sh"
check "guard: does nothing when its fixes are off" '! grep -q rebooted $CALLS && [ $(config_of sms) = 0 ]'

echo "Window{2 u0 Launcher}" > "$ROOT/focus"
printf '#!/bin/sh\necho $$\n' > "$ROOT/system/bin/pidof"
turn_on camera
guard_boot reboot
run_sh "$MODULE/guard.sh"
check "guard: SystemUI restarting all the time is a failure" '[ $(config_of camera) = auto ]'

printf '#!/bin/sh\necho 4447\n' > "$ROOT/system/bin/pidof"
turn_on camera
guard_boot reboot
run_sh "$MODULE/guard.sh"
check "guard: can reboot again after a boot that works" '[ ! -e $STATE/guard.rebooted ]'
unlink "$CONFIG/camera.enabled"
echo auto | tee "$CONFIG/display.enabled" > "$CONFIG/fingerprint.enabled"

unlink "$STATE/network.done.0"
run_service network
run_service network
check "network: changes each SIM only once" '[ $(grep -c "cmd phone set" $CALLS) = 1 ]'

check "network: an empty slot is not an error" 'grep -q ^active $STATE/network.status'
cp "$ROOT/bin/app_process" "$ROOT/app_process.saved"
fake_command app_process 'echo "17284 1015732"'
run_service network
check "network: fixes the filter of the 2G switch" 'grep -q "2G switch was blocking" $LOGS/network.log && grep -q ^active $STATE/network.status'
fake_command app_process ':'
run_service network
check "network: reports a refused filter" 'grep -q ^error $STATE/network.status'
cp "$ROOT/app_process.saved" "$ROOT/bin/app_process"

set_prop gsm.sim.state PIN_REQUIRED,ABSENT
touch "$STATE/network.done.1"
run_service network
check "network: sets up an empty slot again" '[ -e $STATE/network.done.0 ] && [ ! -e $STATE/network.done.1 ]'

echo 1 > "$CONFIG/sms.enabled"
fake_program sms/atel_ready 'echo crash; exit 3'
run_service sms
check "sms: gives up after 10 crashes" '[ $(grep -c crash $LOGS/sms.log) = 10 ] && grep -q ^error $STATE/sms.status'

echo 0 > "$CONFIG/tap-wake.double_tap_sleep"
fake_program tap-wake/tapwake 'echo "args: $*"; seq 3000; exit 5'
run_service tap-wake
check "tap-wake: keeps the exit code" 'grep -q "code 5" $LOGS/tap-wake.log'
check "tap-wake: limits the log" '[ $(wc -l < $LOGS/tap-wake.log) -lt 500 ]'

fake_program tap-wake/tapwake 'echo "args: $*"'
run_service tap-wake
check "tap-wake: passes the options" 'grep -qx "args: --no-sleep" $LOGS/tap-wake.log'

# The service restarts without the library, and "resetprop -w" returns when that happens.
service_starts_with() {
  mkdir -p "$ROOT/proc/$1"
  echo "/vendor/lib64/$2" > "$ROOT/proc/$1/maps"
  set_prop init.svc_debug_pid.ets_hal "$1"
}

cp "$MODULE/features/fingerprint/hal.sh" "$ROOT/hal.sh"
cat >> "$MODULE/features/fingerprint/hal.sh" << EOF
sleep() { :; }
unmount_driver() {
  echo unmounted >> $CALLS
  sed -i s/libgf_hal.so/lib/ $ROOT/proc/50*/maps
}
mount_driver() { echo mounted >> $CALLS; [ ! -e $ROOT/broken ]; }
setprop() {
  echo "setprop \$*" >> $CALLS
  echo libgf_hal.so > $ROOT/proc/501/maps
}
resetprop() {
  if [ "\$3" = 501 ]; then
    touch $MODULE/disable
    echo > $ROOT/props/init.svc_debug_pid.ets_hal
  else
    echo 501 > $ROOT/props/init.svc_debug_pid.ets_hal
  fi
}
EOF

echo 1 > "$CONFIG/fingerprint.enabled"
touch "$STATE/fingerprint.mounted"
set_prop vendor.hw.fingerprint.status ok

service_starts_with 501 other
service_starts_with 500 libgf_hal.so
: > "$CALLS"
run_service fingerprint
check "fingerprint: recovers if the service restarts" '
  grep -q "recovered" $LOGS/fingerprint.log && [ "$(cat $STATE/fingerprint.status)" = active ]'
check "fingerprint: does not leave mounts after it recovers" '
  [ "$(tr "\n" " " < $CALLS)" = "unmounted mounted setprop ctl.restart ets_hal unmounted " ]'
unlink "$MODULE/disable"

touch "$ROOT/broken"
service_starts_with 501 other
service_starts_with 500 libgf_hal.so
run_service fingerprint
check "fingerprint: says when it could not recover" 'grep -q "^error: .*reboot" $STATE/fingerprint.status'
cp "$ROOT/hal.sh" "$MODULE/features/fingerprint/hal.sh"

turn_on display
: > "$CALLS"
run_service display
check "display: makes space for the fingerprint text" 'grep -q "MarvelPromptGap .* 89" $CALLS'
echo 0 > "$CONFIG/display.fingerprint_text"
: > "$CALLS"
run_service display
check "display: keeps the original space when the text option is off" \
  'grep -q MarvelBarSide $CALLS && ! grep -q MarvelPromptGap $CALLS'
unlink "$CONFIG/display.fingerprint_text"

# busybox runs its own mount, not the fake one.
sed 's/^mount /: /; s/&& mount /\&\& : /' "$MODULE/features/display/post-fs-data.sh" > "$MODULE/features/display/no-mount.sh"
printf '#!/bin/sh\n' > "$ROOT/system/bin/chcon"
chmod 755 "$ROOT/system/bin/chcon"
add_module nomount
mkdir -p "$MODULES/nomount/bin"
printf '#!/bin/sh\necho "nm $*" >> %s\n' "$CALLS" > "$MODULES/nomount/bin/nm"
chmod 755 "$MODULES/nomount/bin/nm"
: > "$CALLS"
run_sh "$MODULE/features/display/no-mount.sh"
check "display: a NoMount rule keeps the fingerprint text visible to SystemUI" \
  'grep -q "^nm rule add .*DoubleOverlay.apk $MODULE/features/display/MarvelPrompt.apk$" $CALLS'
mv "$ROOT/system/product/overlay/DisplayCutoutEmulationDouble" "$ROOT/no-double"
: > "$CALLS"
run_sh "$MODULE/features/display/no-mount.sh"
check "display: a ROM without the file of the text still gets the screen overlay" \
  '! grep -q "^nm " $CALLS && grep -q "the ROM has no" $DATA/logs/display.log && grep -q "^pending" $STATE/display.status'
mv "$ROOT/no-double" "$ROOT/system/product/overlay/DisplayCutoutEmulationDouble"
touch "$MODULES/nomount/disable"
: > "$CALLS"
run_sh "$MODULE/features/display/no-mount.sh"
check "display: does not use a NoMount that is off" '! grep -q "^nm " $CALLS'
mv "$MODULES/nomount" "$ROOT/"

fake_program sms/atel_ready 'echo "sms ran"'
fake_program tap-wake/tapwake 'echo "tap-wake ran"'
for fix in fingerprint display; do
  unlink "$STATE/$fix.status"
  echo "busybox sleep 1; echo active > $STATE/$fix.status" > "$MODULE/features/$fix/service.sh"
  echo 1 > "$CONFIG/$fix.enabled"
done
run_sh "$MODULE/service.sh"
busybox sleep 2 # The fixes run in the background.
check "boot: service.sh starts every fix" '
  grep -q "sms ran" $LOGS/sms.log && grep -q "tap-wake ran" $LOGS/tap-wake.log &&
  [ "$(cat $STATE/fingerprint.status $STATE/display.status | sort -u)" = active ]'
echo auto | tee "$CONFIG/fingerprint.enabled" > "$CONFIG/display.enabled"

DRIVER_COPY=$ROOT/mnt/phh/_vendor_lib64_hw_com.qti.chi.override.so
truncate -s 4M "$DRIVER_COPY"
ln "$DRIVER_COPY" "$ROOT/vendor/lib64/hw/com.qti.chi.override.so"
sed -i "s/^DRIVER_SHA256=.*/DRIVER_SHA256=$(sha256sum < "$DRIVER_COPY" | cut -d' ' -f1)/" \
  "$MODULE/features/camera/post-fs-data.sh"
run_sh "$MODULE/features/camera/post-fs-data.sh"
check "camera: patches the driver and checks it" 'grep -qx active $STATE/camera.status'

cli() {
  run_sh "$MODULE/cli.sh" "$@"
}

run_sh "$MODULE/post-fs-data.sh"
cli set display.enabled 1 > /dev/null
check "cli: lists what needs a reboot" 'cli status | grep -qx changed=display.enabled'
cli set display.enabled 0 > /dev/null
check "cli: a change that was undone does not" '! cli status | grep -q ^changed='
check "cli: refuses unknown settings and values" '! cli set ../x 1 2> /dev/null && ! cli set sms.enabled 2 2> /dev/null'
check "cli: refuses unknown logs" '! cli log ../config/sms.enabled 2> /dev/null'
check "cli: prints no colors when Android has none" '[ -z "$(cli colors)" ]'

: > "$CALLS"
touch "$STATE/volte.changed"
echo 0 > "$CONFIG/volte.enabled"
run_sh "$MODULE/service.sh" 2> /dev/null
check "volte: turning it off undoes the property" 'grep -q "delete persist.dbg.volte_avail_ovr" $CALLS'

mkdir -p "$ROOT/sys/module/qpnp_adaptive_charge/parameters" "$ROOT/sys/class/drm/card0-DSI-1"
echo 0 > "$ROOT/sys/class/drm/card0-DSI-1/panelDC"
fake_command service "echo \"service \$*\" >> $CALLS
echo \"\$5\" > $ROOT/sys/class/drm/card0-DSI-1/panelDC"
fake_command resetprop "busybox sleep 1"
set_prop debug.tracing.screen_state 2
limits() { cat "$ROOT"/sys/module/qpnp_adaptive_charge/parameters/{upper,lower}_limit | tr '\n' ' '; }
touch "$ROOT"/sys/module/qpnp_adaptive_charge/parameters/{upper,lower}_limit

cli set charge-limit.enabled 1 > "$ROOT/status"
check "charge-limit: starts at once, without a reboot" '
  [ "$(limits)" = "80 75 " ] && grep -qx status.charge-limit=active $ROOT/status && ! grep -q changed=charge $ROOT/status'
cli set charge-limit.enabled 0 > "$ROOT/status"
check "charge-limit: stops at once" '
  [ "$(limits)" = "-1 -1 " ] && grep -qx status.charge-limit=off $ROOT/status && ! grep -q changed=charge $ROOT/status'

: > "$CALLS"
cli set dc-dimming.enabled 1 > "$ROOT/status"
check "dc-dimming: starts at once" 'grep -qx status.dc-dimming=active $ROOT/status'
busybox sleep 1
echo 0 > "$ROOT/sys/class/drm/card0-DSI-1/panelDC"
busybox sleep 1
check "dc-dimming: comes back if the panel turns it off late" '[ $(grep -c "i32 1" $CALLS) = 2 ]'
cli set dc-dimming.enabled 0 > "$ROOT/status"
busybox sleep 1.2
: > "$CALLS"
busybox sleep 1
check "dc-dimming: stops at once" '[ ! -s $CALLS ] && grep -qx status.dc-dimming=off $ROOT/status'

fake_program refresh-rate/touchrate "echo \"touchrate \$*\" >> $CALLS
mkdir -p $ROOT/proc/\$\$
echo touchrate > $ROOT/proc/\$\$/comm
exec busybox sleep 30"
: > "$CALLS"
cli set refresh-rate.enabled 1 > "$ROOT/status"
busybox sleep 0.5
HELPER=$(cat "$STATE/refresh-rate.pid")
check "refresh-rate: starts at once, with the modes of the panel" '
  grep -qx "touchrate 0 1 3000" $CALLS && grep -qx status.refresh-rate=active $ROOT/status'
cli set refresh-rate.enabled 1 > /dev/null
busybox sleep 0.5
check "refresh-rate: runs only one time" '[ $(grep -c ^touchrate $CALLS) = 1 ]'
cli set refresh-rate.enabled 0 > "$ROOT/status"
busybox sleep 0.5
check "refresh-rate: stops at once and gives the rate back" '
  ! kill -0 $HELPER 2> /dev/null && grep -qx status.refresh-rate=off $ROOT/status &&
  [ "$(grep SurfaceFlinger $CALLS | tail -n 1)" = "service call SurfaceFlinger 1035 i32 -1" ] &&
  [ $(grep -c ^touchrate $CALLS) = 1 ]'
fake_command resetprop "echo \"resetprop \$*\" >> $CALLS"

mkdir -p "$ROOT/proc/1"
: > "$ROOT/proc/1/mounts"
echo library > "$ROOT/vendor/lib64/liboemcrypto.so"
fake_command nsenter "case \"\$*\" in
  *' mount '*) echo \"none $ROOT/vendor/lib64/liboemcrypto.so none\" > $ROOT/proc/1/mounts ;;
  *' umount '*) : > $ROOT/proc/1/mounts ;;
esac"
mv "$ROOT/bin/nsenter" "$ROOT/system/bin/nsenter"
: > "$CALLS"
cli set streaming.enabled 1 > "$ROOT/status"
check "streaming: starts at once and restarts only Widevine" '
  [ -s $ROOT/proc/1/mounts ] && grep -qx status.streaming=active $ROOT/status &&
  [ "$(grep ctl $CALLS)" = "setprop ctl.restart vendor.drm-widevine-hal" ]'
cli set streaming.enabled 0 > "$ROOT/status"
check "streaming: stops at once" '
  [ ! -s $ROOT/proc/1/mounts ] && grep -qx status.streaming=off $ROOT/status && [ $(grep -c ctl.restart $CALLS) = 2 ]'
unlink "$ROOT/system/bin/nsenter"
cli set streaming.enabled 1 > "$ROOT/status" 2> /dev/null
check "streaming: tells that the mount failed" 'grep -q "^status.streaming=error" $ROOT/status'
cli set streaming.enabled 0 > /dev/null

fake_program gestures/motogestures "echo \"motogestures \$*\" >> $CALLS
mkdir -p $ROOT/proc/\$\$
echo motogestures > $ROOT/proc/\$\$/comm
exec busybox sleep 30"
fake_command settings "echo 0"
fake_command input "echo \"input \$*\" >> $CALLS"
: > "$CALLS"
cli set gestures.enabled 1 > "$ROOT/status"
busybox sleep 0.5
HELPER=$(cat "$STATE/gestures.pid")
check "gestures: starts at once, with the back tap off" '
  grep -q "^motogestures .*act.sh chop lift flip silence$" $CALLS && grep -qx status.gestures=active $ROOT/status'
cli set gestures.chop 0 > "$ROOT/status"
busybox sleep 0.5
check "gestures: an option starts only one new listener, without a reboot" '
  ! kill -0 $HELPER 2> /dev/null && [ $(grep -c ^motogestures $CALLS) = 2 ] &&
  grep -q "act.sh lift flip silence$" $CALLS && ! grep -q "^changed=gestures" $ROOT/status'

act() {
  run_sh "$MODULE/features/gestures/act.sh" "$@"
}
: > "$CALLS"
act flip 0
check "gestures: a phone that faces up changes nothing" '[ ! -s $CALLS ]'
act flip 1
check "gestures: face down starts Do Not Disturb" 'grep -q "set_dnd priority" $CALLS'
HELPER=$(cat "$STATE/gestures.pid")
cli set gestures.enabled 0 > "$ROOT/status"
busybox sleep 0.5
check "gestures: stops at once and ends Do Not Disturb" '
  ! kill -0 $HELPER 2> /dev/null && grep -q "set_dnd off" $CALLS && [ ! -e $STATE/gestures.dnd ] &&
  grep -qx status.gestures=off $ROOT/status'
fake_command settings "echo 1"
: > "$CALLS"
act flip 1
act flip 0
check "gestures: keeps the Do Not Disturb of the user" '[ ! -s $CALLS ]'
act lift 1
act silence 1
check "gestures: do nothing if the screen is on or no call rings" '! grep -q ^input $CALLS'

CODE=$(sed -n 's/^versionCode=//p' "$MODULE/module.prop")
NEW=$((CODE + 1))

fake_command curl "exit 6"
check "update: tells that GitHub does not answer" 'cli check-update 2>&1 | grep -qx "could not reach GitHub"'
fake_release v9.0 "$CODE" "id=marvel_gsi_fix"
check "update: finds nothing in the same version" '[ -z "$(cli check-update)" ] && ! cli update 2> /dev/null'
fake_release v9.1 "$NEW" "id=other_module versionCode=$NEW"
check "update: finds a new version" '[ "$(cli check-update)" = update=v9.1 ]'
check "update: refuses the file of another module" '! cli update 2> /dev/null && ! grep -q "^ksud module install" $CALLS'
fake_release v9.1 "$NEW" "$(printf 'id=marvel_gsi_fix\nversionCode=%s' "$CODE")"
check "update: refuses the file of another version" '! cli update 2> /dev/null && ! grep -q "^ksud module install" $CALLS'
fake_release v9.1 "$NEW" "$(printf 'id=marvel_gsi_fix\nversionCode=%s' "$NEW")"
check "update: installs, asks for a reboot and removes the file" '
  cli update | grep -qx updated=1 && grep -q "^ksud module install" $CALLS && [ ! -e $DATA/update.zip ]'

run_sh "$MODULE/action.sh" > "$ROOT/report" 2>&1
check "report: is complete" 'grep -q "^Warnings" $ROOT/report && grep -q "^Logs:" $ROOT/report'

unlink "$ROOT/system/bin/qcom-atel-ready"
unlink "$DRIVER_COPY"
for feature in fingerprint display camera sms tap-wake network volte charge-limit dc-dimming refresh-rate streaming gestures; do
  echo 1 > "$CONFIG/$feature.enabled"
done
: > "$CALLS"

run_sh "$MODULE/post-fs-data.sh"
for feature in display camera sms tap-wake network volte charge-limit dc-dimming refresh-rate streaming gestures; do
  run_service "$feature"
done

check "stock ROM: changes nothing" '[ ! -s $CALLS ]'

touch "$STATE/volte.changed"
run_sh "$MODULE/uninstall.sh"
check "uninstall: undoes the saved properties" 'grep -q "delete persist.dbg.volte_avail_ovr" $CALLS'
check "uninstall: removes the data" '[ ! -e $DATA ]'

[ -z "${VERBOSE:-}" ] || cat "$ROOT/report"
exit $FAILED
