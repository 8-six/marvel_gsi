#!/system/bin/sh
D=${0%/*}
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 3; done
sleep 20
rm -f "$D/tries"
cmd overlay list --user 0 | grep -qF '[x] com.marvel.display.overlay' && R=ativo || R="overlay nao aplicado"
echo "$(date '+%F %T') $R" >> "$D/log.txt"
