#!/usr/bin/env bash
# Grava vbmeta sem verificação, kernel com BakaSU e RestlessOS no slot _a.
# Uso: instalar-gsi.sh <vbmeta.img> <boot com BakaSU> <GSI.img> [conferir]
. "$(dirname "$0")/comum.sh"
VB=${1:?informe o vbmeta.img}; BT=${2:?informe o boot com BakaSU}; IM=${3:?informe a imagem da GSI}
echo "Conferindo os arquivos..."
sha256sum -c --quiet - <<L || parar "arquivo diferente do testado"
3d45c37b8411b9fb08cdd3d2c5ffc990c38fb62dabc916d0c86b6122477b6ec9  $VB
1bb2c372f9bae2d65d45f933ce736697406da34d617e9f162b2cd8630709c915  $BT
6f9042714d439d77ef2a0554e4b3578a75e5e01b5c1eff4a766cce0468811753  $IM
L
echo "Arquivos íntegros."
[ "${4:-}" = conferir ] && exit 0
confirmar INSTALAR
ir_ao_bootloader
fb --disable-verity --disable-verification flash vbmeta "$VB"
fb flash boot "$BT"
fb reboot fastboot; sleep 8; esperar
[ "$(var is-userspace)" = yes ] || parar "o celular não entrou no fastbootd"
fb flash system "$IM"
# "fastboot -w" e "erase metadata" deixam /metadata sem formato: a ROM usa um tmpfs no lugar,
# a chave de /data se perde ao desligar e o segundo início cai no recovery.
fb reboot recovery
echo "FALTA FORMATAR: no recovery, escolha Wipe data/factory reset."
echo "Se aparecer 'No command', segure liga/desliga e toque em volume para cima."
