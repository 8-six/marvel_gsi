# marvel_gsi

Módulos de KernelSU que corrigem digital, SMS, toque duplo, tela e câmera ao usar uma GSI no Motorola Edge 70 Fusion (`marvel`).

| Aparelho | Firmware | GSI | Root |
|:---:|:---:|:---:|:---:|
| XT2605-3 | A171SWEH.36-31-2 | RestlessOS 17.0.0, instalado ou via DSU | BakaSU |

Testado em um único aparelho, com esta combinação.

O plano para juntar tudo em um módulo só está em [docs/ESCOPO.md](docs/ESCOPO.md).

## Módulos

| Módulo | Sem ele | Com ele |
|:---|:---|:---|
| `marvel-fingerprint` | O cadastro da digital falha | Desbloqueia pela digital |
| `marvel-sms` | SMS não chega | SMS chega, também com a tela apagada |
| `marvel-tap-wake` | Toque duplo não responde | Acende a tela e, no bloqueio, também apaga |
| `marvel-display` | Sem recorte da câmera, barra de status de 24 dp | Recorte, barra e cantos com as medidas da stock |
| `marvel-camera` | Sem ultra-wide, vídeo de 352×288 | Ultra-wide, 4K na principal e 1080p nas outras |

Para desbloquear pela digital com a tela apagada, instale `marvel-fingerprint` e `marvel-tap-wake`.

## Instalar

Para trocar a stock pelo RestlessOS do zero, siga o [guia de instalação](docs/INSTALACAO.md). Se a GSI já está no celular:

1. Baixe os zips em [Releases](https://github.com/8-six/marvel_gsi/releases).
2. Instale cada um pelo gerenciador do KernelSU.
3. Reinicie. Com o `marvel-display`, reinicie duas vezes: na primeira, o Android ainda refaz o índice do overlay.

Se algo falhar, veja `/data/adb/modules/<id>/log.txt`.

## Compatibilidade

`[x]` funciona  `[~]` funciona com ressalva  `[ ]` não funciona  `[?]` não testado

| | Função | Observação |
|:---:|:---|:---|
| `[x]` | Digital | Com `marvel-fingerprint` |
| `[x]` | SMS | Com `marvel-sms` |
| `[~]` | Chamadas | O VoLTE precisa ser [ativado à mão](docs/INSTALACAO.md#5-configurar) |
| `[~]` | 4G e 5G NSA | Libere LTE e NR nos tipos de rede |
| `[x]` | Wi-Fi e roteador | 2,4 e 5 GHz |
| `[x]` | Bluetooth | Testado em chamada |
| `[x]` | GPS | |
| `[x]` | Áudio e microfone | |
| `[x]` | Sensor de proximidade | |
| `[x]` | Carga rápida | |
| `[~]` | Câmera | Com `marvel-camera`. O app precisa permitir a escolha da lente, como o Open Camera. Veja abaixo como chegar à ultra-wide |
| `[~]` | eSIM | Ative na stock antes: os comandos do OpenEUICC são recusados pelo rádio |
| `[~]` | Play Integrity | Só `MEETS_BASIC_INTEGRITY` |
| `[ ]` | RCS | O app de mensagens da ROM não oferece |
| `[?]` | Pagamento por NFC | A leitura de etiqueta funciona |
| `[?]` | Streaming em HD | O Widevine é L1 |

## Limites

| Módulo | Limite |
|:---|:---|
| Todos | Só atuam em GSI com base TrebleDroid. Na stock, ficam inativos |
| `marvel-fingerprint` | Exige o driver desta firmware. Se o serviço de digital reiniciar, só volta no próximo boot |
| `marvel-sms` | Fica inativo se a ROM já trouxer a correção |
| `marvel-tap-wake` | Não detecta se o celular está no bolso. Só apaga no bloqueio, em área sem notificações e acima do ícone da digital |
| `marvel-display` | Medidas fixas para o painel de 1272×2772 |
| `marvel-camera` | Exige o driver desta firmware |

`marvel-fingerprint` e `marvel-display` se desativam depois de dois boots que não terminam.

### Ultra-wide no Open Camera

As três câmeras aparecem como IDs 0 (principal), 1 (frontal) e 2 (ultra-wide). Por padrão, o botão de troca do Open Camera só alterna entre a principal e a frontal. Para alcançar a ultra-wide, ligue a API Camera2 em `Configurações > API de câmera > API Camera2`: o botão de troca passa a percorrer os três IDs.

## Compilar

```bash
# módulos nativos
NDK=/caminho/android-ndk-r27c ./build.sh

# também recompila MarvelDisplay.apk e bar.jar
mkdir -p local && adb pull /system/framework/framework-res.apk local/
NDK=/caminho/android-ndk-r27c BUILD_TOOLS=/caminho/build-tools/37.0.0 ./build.sh
```

Os zips saem em `dist/`. Mantenha o `id` de cada `module.prop`: com outro `id`, o KernelSU instala um segundo módulo em vez de atualizar.

Para publicar, suba `version` e `versionCode` do módulo alterado e envie uma tag com a data, como `2026.12.31`. A action compila os zips e cria a release.
