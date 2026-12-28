# marvel_gsi

Cinco módulos de KernelSU que corrigem digital, SMS, toque duplo, tela e câmera ao usar uma GSI no Motorola Edge 70 Fusion (`marvel`).

Testados em um único XT2605-3, com RestlessOS 17.0.0 via DSU sobre a firmware A171SWEH.36-31-2 e BakaSU. O consumo de bateria não foi medido.

| Módulo | O que corrige | Limites |
|---|---|---|
| `marvel-fingerprint` | A tela não acendia para o sensor Egis EL721 ler o dedo | Só funciona com o driver dessa firmware. Se o serviço de digital reiniciar, a correção só volta no próximo boot |
| `marvel-sms` | O modem retinha os SMS recebidos | Fica inativo quando a ROM já traz a correção |
| `marvel-tap-wake` | O toque duplo não acendia a tela nem a apagava no bloqueio, e a tela apagada ignorava o dedo na digital | Não detecta se o celular está no bolso. Só apaga na tela de bloqueio, em área sem notificações e acima do ícone da digital |
| `marvel-display` | O recorte da câmera, a altura da barra de status e o raio dos cantos vinham com os valores genéricos da GSI | Usa medidas fixas deste painel, de 1272×2772 |
| `marvel-camera` | A ultra-wide não aparecia, e o sistema só oferecia vídeo de até 352×288 | Só funciona com o driver dessa firmware. O app precisa permitir a escolha da lente, como o Open Camera |

Para desbloquear pela digital com a tela apagada, instale `marvel-fingerprint` e `marvel-tap-wake`.

## Instalar

Baixe os zips em [Releases](https://github.com/8-six/marvel_gsi/releases), instale cada um pelo gerenciador do KernelSU e reinicie. Se algo falhar, veja `/data/adb/modules/<id>/log.txt`.

Os módulos ficam inativos em ROMs sem `/system/bin/qcom-atel-ready`, como a stock. `marvel-fingerprint` e `marvel-display` se desativam depois de dois boots que não terminam.

Depois de instalar ou atualizar o `marvel-display`, reinicie duas vezes. Na primeira partida, o Android refaz o índice do overlay e a correção da tela ainda não vale.

## Compilar

```bash
NDK=/caminho/android-ndk-r27c ./build.sh
```

Os zips saem em `dist/`. O script reaproveita o `MarvelDisplay.apk` do repositório. Para recompilá-lo, copie o framework do aparelho e informe o build-tools:

```bash
mkdir -p local
adb pull /system/framework/framework-res.apk local/
NDK=/caminho/android-ndk-r27c BUILD_TOOLS=/caminho/build-tools/37.0.0 ./build.sh
```

Mantenha o `id` de cada `module.prop`: com outro `id`, o KernelSU instala um segundo módulo em vez de atualizar.

## Publicar

Suba `version` e `versionCode` no `module.prop` do módulo que mudou, faça o commit e envie uma tag com a data. A action compila os cinco zips e cria a release.

```bash
git tag 2026.12.31 && git push origin main 2026.12.31
```
