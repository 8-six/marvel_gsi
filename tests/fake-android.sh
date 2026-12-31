fake_command() {
  unlink "$ROOT/bin/$1" 2> /dev/null
  printf '#!/bin/sh\n%s\n' "$2" > "$ROOT/bin/$1"
  chmod 755 "$ROOT/bin/$1"
}

set_prop() {
  echo "$2" > "$ROOT/props/$1"
}

fake_android_create() {
  ROOT=$(mktemp -d /tmp/marvel-test.XXXXXX)
  MODULES=$ROOT/data/adb/modules
  MODULE=$MODULES/marvel_gsi_fix
  CALLS=$ROOT/calls

  mkdir -p "$ROOT"/{bin,props,proc,data/system,mnt/phh,system/bin,vendor/lib64/hw} "$MODULES" \
    "$ROOT/sys/class/touchscreen/primary" "$ROOT"/system/product/overlay/DisplayCutoutEmulation{Tall,Double}
  touch "$CALLS" "$ROOT/data/system/overlays.xml" "$ROOT/proc/mounts" "$ROOT/system/bin/qcom-atel-ready" \
    "$ROOT/sys/class/touchscreen/primary/gesture" \
    "$ROOT/system/product/overlay/DisplayCutoutEmulationTall/DisplayCutoutEmulationTallOverlay.apk" \
    "$ROOT/system/product/overlay/DisplayCutoutEmulationDouble/DisplayCutoutEmulationDoubleOverlay.apk"

  echo "1000.00 1" > "$ROOT/proc/uptime"
  printf 'MemTotal: 7800000 kB\nMemAvailable: 3200000 kB\n' > "$ROOT/proc/meminfo"

  for applet in $(busybox --list); do
    ln -s "$(command -v busybox)" "$ROOT/bin/$applet"
  done

  fake_command getprop "[ -n \"\$1\" ] || exit 0
cat \"$ROOT/props/\$1\" 2> /dev/null || echo"

  fake_command setprop "echo \"setprop \$*\" >> $CALLS
echo \"\$2\" > \"$ROOT/props/\$1\""

  fake_command resetprop "echo \"resetprop \$*\" >> $CALLS"

  fake_command cmd "echo \"cmd \$*\" >> $CALLS
case \"\$*\" in
  'phone get'*'-s 0') echo 'GSM|UMTS' ;;
  'phone get'*) echo 'No valid subscription found.' ;;
esac"

  fake_command dumpsys "case \"\$1\" in
  window) echo \"  mCurrentFocus=\$(cat \"$ROOT/focus\")\" ;;
  SurfaceFlinger)
    echo '    {id=0, hwcId=0, resolution=1272x2772, vsyncRate=60.00 Hz}'
    echo '    {id=1, hwcId=1, resolution=1272x2772, vsyncRate=144.00 Hz}'
    ;;
  power) echo '  mWakefulness=Awake' ;;
  *) printf '  level: 76\n  temperature: 314\n' ;;
esac"
  echo 'Window{1 u0 NotificationShade}' > "$ROOT/focus"
  fake_command app_process "echo \"app_process \$*\" >> $CALLS
[ \"\$2\" = AllowNetworks ] && echo none || echo 5"
  fake_command mount "exit 1"

  fake_command logcat "cat \"$ROOT/crashes\" 2> /dev/null"

  for name in umount pidof sleep; do
    fake_command "$name" ":"
  done

  printf '#!/bin/sh\necho 4447\n' > "$ROOT/system/bin/pidof"
  printf '#!/bin/sh\necho rebooted >> %s\n' "$CALLS" > "$ROOT/system/bin/reboot"
  chmod 755 "$ROOT/system/bin/pidof" "$ROOT/system/bin/reboot"

  set_prop ro.board.platform volcano
  set_prop sys.boot_completed 1
  set_prop ro.boot.bootreason reboot
  set_prop gsm.sim.state LOADED,ABSENT
}

# Publishes a fake release that contains the module.prop in the text $3.
fake_release() {
  local folder
  folder=$(mktemp -d "$ROOT/release.XXXXXX")
  echo "$3" > "$folder/module.prop"
  (cd "$folder" && zip -q "$ROOT/release.zip.new" module.prop)
  mv "$ROOT/release.zip.new" "$ROOT/release.zip"

  printf '{\n  "version": "%s",\n  "versionCode": %s\n}\n' "$1" "$2" > "$ROOT/release.json"
  fake_command curl "echo \"curl \$*\" >> $CALLS
while [ \$# -gt 1 ]; do
  [ \"\$1\" = -o ] && out=\$2
  shift
done
case \"\$1\" in
  https://github.com/8-six/marvel_gsi_fix/releases/latest/download/update.json) cat $ROOT/release.json ;;
  https://github.com/8-six/marvel_gsi_fix/releases/latest/download/marvel-gsi-fix-$1.zip) cp $ROOT/release.zip \$out ;;
  *) exit 22 ;;
esac"

  # Like ksud, which leaves this mark until the next boot.
  printf '#!/bin/sh\necho "ksud $*" >> %s\n[ "$2" = install ] && touch %s/update\nexit 0\n' \
    "$CALLS" "$MODULE" > "$ROOT/data/adb/ksud"
  chmod 755 "$ROOT/data/adb/ksud"
}

fake_android_remove() {
  case "$ROOT" in
    /tmp/marvel-test.*) rm -rf "/tmp/marvel-test.${ROOT#/tmp/marvel-test.}" ;;
  esac
}

run_sh() {
  env -i PATH="$ROOT/bin" START_DELAY=0 RETRY_DELAY=0 CHECK_DELAY=0 busybox sh "$@"
}

# Same steps as ksud
install_module() {
  local update=$ROOT/data/adb/modules_update/marvel_gsi_fix

  mkdir -p "$update"
  unzip -q "$1" -d "$update"
  find "$update" -name '*.sh' -exec \
    sed -i -E "s#(^|[ \"'=<(:-])/(data/adb|data/system|system|sys|vendor|mnt|proc|sdcard)/#\1$ROOT/\2/#g" {} +

  run_sh -c "
    MODPATH=$update
    ARCH=arm64
    KSU=true
    ui_print() { echo \"  \$*\"; }
    abort() { echo \"\$*\"; exit 1; }
    set_perm() { chmod \$4 \$1; }
    set_perm_recursive() { :; }
    . $update/customize.sh
  " || return 1

  local stamp
  stamp=$(date +%s%N)
  mkdir -p "$ROOT/removed.$stamp"

  local dir
  for dir in "$MODULES"/*/; do
    [ -e "$dir/remove" ] && mv "$dir" "$ROOT/removed.$stamp/"
  done

  [ -d "$MODULE" ] && mv "$MODULE" "$ROOT/removed.$stamp/"
  mv "$update" "$MODULE"
}
