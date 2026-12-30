#!/system/bin/sh
# Usage: act.sh <gesture> <value of the sensor>

FEATURE=gestures
MODDIR=${0%/*/*/*}
. "$MODDIR/lib/common.sh"
. "$MODDIR/features/gestures/helper.sh"

is_awake() {
  dumpsys power | grep -q 'mWakefulness=Awake'
}

is_ringing() {
  dumpsys telephony.registry | grep -q 'mCallState=1'
}

toggle_light() {
  cmd vibrator_manager synced -f oneshot 80 > /dev/null 2>&1
  CLASSPATH=$MODDIR/features/gestures/torch.jar setsid app_process / Torch >> "$(log_file)" 2>&1 < /dev/null &
}

case "$1" in
  chop) toggle_light ;;
  lift) is_awake || input keyevent WAKEUP ;;
  flip) if [ "$2" = 0 ]; then stop_dnd; else start_dnd; fi ;;
  silence) is_ringing && input keyevent VOLUME_DOWN ;; # Android stops the ringtone with this key
  back-tap) is_awake && input keyevent SYSRQ ;;        # Screenshot
esac
