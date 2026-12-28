#!/system/bin/sh
# Nao monta nem altera arquivos do sistema.
D=${0%/*}; L=$D/log.txt
say() { echo "$(date '+%F %T') $*" >> "$L"; }
: > "$L"
IF=vendor.qti.hardware.radio.qcrilhook.IQtiOemHook
B=${ATEL_ROM_BIN:-/system/bin/qcom-atel-ready}
if [ ! -e "$B" ] && [ ! -e "$D/force" ]; then say "ROM sem base TrebleDroid (stock?): inativo"; exit 0; fi
if grep -q "$IF" "$B" 2>/dev/null && [ ! -e "$D/force" ]; then say "A ROM ja tem a correcao AIDL: inativo, pode remover o modulo"; exit 0; fi
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 3; done
say "iniciando"
exec "$D/atel_ready" oemhook0 oemhook1 >> "$L" 2>&1
