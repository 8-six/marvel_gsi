#!/system/bin/sh
D=${0%/*}; L=$D/log.txt; G=/sys/class/touchscreen/primary/gesture
say() { echo "$(date '+%F %T') $*" >> "$L"; }
: > "$L"
[ -e /system/bin/qcom-atel-ready ] || { say "ROM sem base TrebleDroid (stock?): inativo"; exit 0; }
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 3; done
sleep 10
[ -w "$G" ] || { say "controle de gestos ausente"; exit 0; }
n=0
while [ $n -lt 10 ] && [ ! -e "$D/disable" ]; do
  # Decimal, lido pelo driver: 17 = dedo na area da digital, 49 = toque duplo.
  echo 17 > "$G"; echo 49 > "$G"
  "$D/tapwake" >> "$L" 2>&1; say "saiu com codigo $?"
  n=$((n+1)); sleep 10
done
say "desistiu"
