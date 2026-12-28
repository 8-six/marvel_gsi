#!/system/bin/sh
D=${0%/*}; L=$D/log.txt
say() { echo "$(date '+%F %T') $*" >> "$L"; }
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 3; done
sleep 20
rm -f "$D/tries"
[ -e "$D/active" ] || exit 0
loaded() { P=$(getprop init.svc_debug_pid.ets_hal); [ -n "$P" ] || P=$(pidof android.hardware.biometrics.fingerprint-service-rbs); [ -n "$P" ] && grep -q libgf_hal "/proc/${P%% *}/maps"; }
if ! loaded; then say "servico iniciou antes do modulo, reiniciando"; setprop ctl.restart ets_hal; sleep 8; fi
if loaded && [ "$(getprop vendor.hw.fingerprint.status)" = ok ]; then
  say "ativo"
  # O servico ja carregou os arquivos: remove as montagens para nao ficarem visiveis aos apps.
  # Se o servico reiniciar, a digital volta ao estado original ate o proximo boot.
  # Para manter as montagens (testes): criar o arquivo keep_mount na pasta do modulo.
  if [ ! -e "$D/keep_mount" ]; then
    A=$P; . "$D/common.sh"; umount -l "$HAL"; umount -l "$LIB"; umount -l "$D/mnt"
    grep -qE " ($HAL|$LIB|$D/mnt) " /proc/mounts && say "aviso: restou alguma montagem" || say "montagens removidas"
    sleep 5; loaded; [ "$P" = "$A" ] && [ -d "/proc/${A%% *}" ] && say "servico continua ativo" || say "aviso: servico reiniciou e perdeu o filtro"
  fi
else say "servico de digital nao subiu: desativado para o proximo boot"; touch "$D/disable"; fi
logcat -d -s marvel_fps:* >> "$L" 2>/dev/null
