# Funções usadas por restaurar-stock.sh e instalar-gsi.sh.
set -euo pipefail
FB=${FASTBOOT:-fastboot}; ADB=${ADB:-adb}
parar(){ echo "PAREI: $*. Não desligue nem reinicie o celular antes de entender o erro." >&2; exit 1; }
trap 'parar "um comando falhou (linha $LINENO)"' ERR
esperar(){ # um único celular em fastboot, por até 90 s
  for _ in $(seq 45); do
    ID=$(timeout 5 "$FB" devices | awk '$2 ~ /^fastboot/{print $1}' || true)
    [ "$(printf '%s' "$ID" | grep -c . || true)" = 1 ] && return 0; sleep 2
  done; parar "preciso de exatamente um celular em modo fastboot"
}
fb(){ "$FB" -s "$ID" "$@" </dev/null; }
var(){ { timeout 10 "$FB" -s "$ID" getvar "$1" 2>&1 || true; } | sed -n "s/^$1: *//p" | head -1 | tr -d '\r'; }
ir_ao_bootloader(){ # aceita o celular ligado, com depuração USB, ou já no bootloader
  local u; u=$(timeout 10 "$ADB" devices -l | awk '/ usb:/ && $2=="device"{print $1}' || true)
  [ "$(printf '%s' "$u" | grep -c . || true)" -le 1 ] || parar "mais de um celular no USB"
  if [ -n "$u" ]; then "$ADB" -s "$u" reboot bootloader; fi
  esperar
  local p s t; p=$(var product); s=$(var current-slot); t=$(var securestate)
  echo "modelo=$p slot=$s estado=$t"
  [ "$p" = marvel ] || parar "modelo diferente de marvel"
  [ "${s#_}" = a ] || parar "slot ativo não é o a"
  [[ "$t" =~ ^flashing_unlocked(:|$) ]] || parar "bootloader bloqueado"
}
confirmar(){ local r; read -r -p "Isto APAGA TODOS OS DADOS. Digite $1 para continuar: " r
  [ "$r" = "$1" ] || { echo "Cancelado. Nada foi gravado."; exit 0; }; }
