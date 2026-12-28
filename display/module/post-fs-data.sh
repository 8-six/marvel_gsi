#!/system/bin/sh
# Monta o overlay de tela sobre um que a ROM ja tem: o recorte simulado "Tall", das opcoes de desenvolvedor.
# O caminho precisa existir sem a montagem: o Zygisk a desfaz nos processos do WebView, que morrem se o arquivo sumir.
D=${0%/*}; L=$D/log.txt; O=/system/product/overlay/DisplayCutoutEmulationTall/DisplayCutoutEmulationTallOverlay.apk; T=/mnt/marvel_overlay
say() { echo "$(date '+%F %T') $*" >> "$L"; }
: > "$L"
[ -e /system/bin/qcom-atel-ready ] || { say "ROM sem base TrebleDroid (stock?): inativo"; exit 0; }
[ -f "$O" ] || { say "sem $O: inativo"; exit 0; }
# trava de seguranca: service.sh zera a contagem quando o boot termina
N=$(cat "$D/tries" 2>/dev/null || echo 0)
if [ "$N" -ge 2 ]; then say "2 boots sem concluir: modulo desativado"; touch "$D/disable"; rm -f "$D/tries"; exit 0; fi
echo $((N + 1)) > "$D/tries"
mkdir -p "$T" && mount -t tmpfs -o mode=755 tmpfs "$T" || { say "falha no tmpfs: inativo"; exit 0; }
fail() { say "$1: inativo"; umount "$T"; exit 0; }
cp "$D/MarvelDisplay.apk" "$T/" || fail "falha ao copiar o overlay"
chown 0:0 "$T/MarvelDisplay.apk"; chmod 644 "$T/MarvelDisplay.apk"
# sem este contexto o PackageManager nao consegue ler o overlay
/system/bin/chcon u:object_r:system_file:s0 "$T/MarvelDisplay.apk" || fail "falha no SELinux"
mount --bind "$T/MarvelDisplay.apk" "$O" || fail "falha ao montar"
say "montado"
