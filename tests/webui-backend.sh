#!/bin/bash
# Installs the module in a fake Android for tests/webui.js, prints its folder and waits until stdin
# closes. The status, logs and device facts below are examples.
#
# Usage: tests/webui-backend.sh <module.zip>

set -u

. "$(dirname "$0")/fake-android.sh"

fake_android_create
trap fake_android_remove EXIT

mkdir -p "$ROOT/sdcard/Download"
fake_command svc "echo \"svc \$*\" >> $CALLS"
mv "$ROOT/bin/svc" "$ROOT/system/bin/svc"
fake_command am "echo \"am \$*\" >> $CALLS"

set_prop ro.product.vendor.model "motorola edge 70 fusion"
set_prop ro.build.version.release 17
set_prop ro.build.version.security_patch 2026-11-01
set_prop ro.build.display.id "RestlessOS 17.0.0-202611021750"
set_prop ro.vendor.build.fingerprint "motorola/marvel_g/marvel:16/A171SWEH.36-31-2"
set_prop persist.sys.phh.ims.caf true

# Material You colors: name, light and dark
cat > "$ROOT/colors" << 'EOF'
primary #ff006971 #ff81d3dd
on_primary #ffffffff #ff00363b
primary_container #ff9df0f9 #ff004f55
on_primary_container #ff004f55 #ff9df0f9
secondary_container #ffcce7eb #ff324b4e
on_secondary_container #ff324b4e #ffcce7eb
error #ffba1a1a #ffffb4ab
error_container #ffffdad6 #ff93000a
on_error_container #ff93000a #ffffdad6
surface #fff5fafb #ff0e1415
surface_container #ffe9efef #ff1a2121
surface_container_high #ffe3e9ea #ff252b2c
surface_container_highest #ffdee4e4 #ff303637
on_surface #ff161d1d #ffdee4e4
on_surface_variant #ff3f484a #ffbec8c9
outline #ff6f797a #ff899294
outline_variant #ffbec8c9 #ff3f484a
inverse_surface #ff2b3132 #ffdee4e4
inverse_on_surface #ffecf2f2 #ff2b3132
EOF

# Answers like a SIM that starts without 4G and 5G.
fake_command cmd "echo \"cmd \$*\" >> $CALLS
case \"\$*\" in
  'overlay lookup'*)
    role=\${4#*system_}
    [ \${role##*_} = light ] && column=2 || column=3
    awk -v role=\${role%_*} -v column=\$column '\$1 == role { print \$column }' $ROOT/colors
    ;;
  'phone get'*'-s 0')
    grep -q 'phone set.*-s 0' $CALLS && echo 'GSM|UMTS|LTE|NR' || echo 'GSM|UMTS'
    ;;
  'phone get'*) echo 'No valid subscription found.' ;;
esac"

install_module "$1" > /dev/null
run_sh "$MODULE/post-fs-data.sh" 2> /dev/null

# Any file works as the driver, as long as the module expects its hash.
mkdir -p "$ROOT/vendor/bin/hw"
DRIVER=$ROOT/vendor/bin/hw/android.hardware.biometrics.fingerprint-service-rbs
echo driver > "$DRIVER"
sed -i "s/^HAL_SHA256=.*/HAL_SHA256=$(sha256sum < "$DRIVER" | cut -d' ' -f1)/" \
  "$MODULE/features/fingerprint/hal.sh"

STATE=$ROOT/data/adb/marvel_gsi_fix/state
LOGS=$ROOT/data/adb/marvel_gsi_fix/logs

for fix in fingerprint display camera tap-wake network; do
  echo active > "$STATE/$fix.status"
done
echo "error: crashed 10 times in a row" > "$STATE/sms.status"

cat > "$LOGS/sms.log" << 'EOF'
12-29 21:04:11 I/sms: starting
oemhook0: sent (0, 0)
oemhook1: not found, giving up
12-29 21:18:40 W/sms: exited with code 139
12-29 21:20:22 E/sms: gave up
EOF
cat > "$LOGS/fingerprint.log" << 'EOF'
12-29 21:03:58 I/fingerprint: driver mounted
12-29 21:04:31 I/fingerprint: service is running with the library
EOF
echo "12-29 21:03:58 I/display: overlay mounted" > "$LOGS/display.log"
echo "12-29 21:03:59 I/camera: driver patched" > "$LOGS/camera.log"
cat > "$LOGS/tap-wake.log" << 'EOF'
12-29 21:04:21 I/tap-wake: starting
gesture=4
EOF
echo "12-29 21:04:56 I/network: SIM 1: 4G and 5G allowed" > "$LOGS/network.log"
echo "12-28 08:02:10 I/sms: starting" > "$LOGS/sms.log.old"
echo "12-28 08:01:57 I/display: overlay mounted" > "$LOGS/display.log.old"

printf '#!/bin/sh\necho "listening to 5 sensors"\nexec sleep 60\n' > "$MODULE/features/gestures/motogestures"
chmod 755 "$MODULE/features/gestures/motogestures"

fake_release v9.1 999 "$(printf 'id=marvel_gsi_fix\nversionCode=999')"

echo "$ROOT"
cat > /dev/null
