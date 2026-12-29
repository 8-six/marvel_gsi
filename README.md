# marvel_gsi

Módulo de KernelSU que corrige digital, SMS, toque duplo, tela, câmera e rede ao usar uma GSI no Motorola Edge 70 Fusion (`marvel`).

| Aparelho | Firmware | GSI | Root |
|:---:|:---:|:---:|:---:|
| XT2605-3 | A171SWEH.36-31-2 | RestlessOS 17.0.0, instalado ou via DSU | BakaSU |

Testado em um único aparelho, com esta combinação. **A v1.0 do módulo único ainda não foi testada no celular.**

O que vem depois da v1.0 está em [docs/ESCOPO.md](docs/ESCOPO.md).

## Partes

| Parte | Sem ela | Com ela |
|:---|:---|:---|
| `fingerprint` | O cadastro da digital falha | Desbloqueia pela digital |
| `sms` | SMS não chega | SMS chega, também com a tela apagada |
| `tap-wake` | Toque duplo não responde | Acende a tela e, no bloqueio, também apaga |
| `display` | Sem recorte da câmera, barra de status de 24 dp | Recorte, barra e cantos com as medidas da stock |
| `camera` | Sem ultra-wide, vídeo de 352×288 | Ultra-wide, 4K na principal e 1080p nas outras |
| `rede` | 4G e 5G podem vir bloqueados | Libera os dois, uma única vez por chip |
| `volte` | VoLTE ativado à mão | Força o VoLTE. **Não testada**, vem desligada |

Para desbloquear pela digital com a tela apagada, mantenha `fingerprint` e `tap-wake` ligadas.

## Instalar

Para trocar a stock pelo RestlessOS do zero, siga o [guia de instalação](docs/INSTALACAO.md). Se a GSI já está no celular:

1. Baixe o zip em [Releases](https://github.com/8-six/marvel_gsi/releases).
2. Instale pelo gerenciador do KernelSU. Os cinco módulos antigos são removidos, e o que estava desligado continua desligado.
3. Reinicie duas vezes: na primeira, o Android ainda refaz o índice do overlay de tela.

O botão de ação do módulo mostra o estado de cada parte. O log fica em `/data/adb/modules/marvel_gsi_fix/<parte>/log.txt`.

Para desligar uma parte, crie o arquivo `disable` na pasta dela e reinicie. Para ligar, apague-o:

```bash
su -c 'touch /data/adb/modules/marvel_gsi_fix/tap-wake/disable' # desliga
su -c 'rm /data/adb/modules/marvel_gsi_fix/volte/disable'       # liga
```

## Compatibilidade

`[x]` funciona  `[~]` funciona com ressalva  `[ ]` não funciona  `[?]` não testado

| | Função | Observação |
|:---:|:---|:---|
| `[x]` | Digital | Com `fingerprint` |
| `[x]` | SMS | Com `sms` |
| `[~]` | Chamadas | O VoLTE precisa ser [ativado à mão](docs/INSTALACAO.md#5-configurar) |
| `[~]` | 4G e 5G NSA | Com `rede` |
| `[x]` | Wi-Fi e roteador | 2,4 e 5 GHz |
| `[x]` | Bluetooth | Testado em chamada |
| `[x]` | GPS | |
| `[x]` | Áudio e microfone | |
| `[x]` | Sensor de proximidade | |
| `[x]` | Carga rápida | |
| `[~]` | Câmera | Com `camera`. O app precisa permitir a escolha da lente, como o Open Camera. Veja abaixo como chegar à ultra-wide |
| `[~]` | eSIM | Ative na stock antes: os comandos do OpenEUICC são recusados pelo rádio |
| `[~]` | Play Integrity | Só `MEETS_BASIC_INTEGRITY` |
| `[ ]` | RCS | O app de mensagens da ROM não oferece |
| `[?]` | Pagamento por NFC | A leitura de etiqueta funciona |
| `[?]` | Streaming em HD | O Widevine é L1 |

## Limites

| Parte | Limite |
|:---|:---|
| Todas | Só atuam em GSI com base TrebleDroid. Na stock, ficam inativas |
| `fingerprint` | Exige o driver desta firmware. Se o serviço de digital reiniciar, só volta no próximo boot |
| `sms` | Fica inativo se a ROM já trouxer a correção |
| `tap-wake` | Não detecta se o celular está no bolso. Só apaga no bloqueio, em área sem notificações e acima do ícone da digital |
| `display` | Medidas fixas para o painel de 1272×2772 |
| `camera` | Exige o driver desta firmware |

`fingerprint` e `display` se desligam depois de dois boots que não terminam. Uma atualização do módulo volta a ligá-las.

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

O zip sai em `dist/`. Mantenha o `id` de `module/module.prop`: com outro `id`, o KernelSU instala um segundo módulo em vez de atualizar.

Os scripts têm um teste que roda no PC com `busybox`, sem root: `tests/modulo.sh`. Montagem, SELinux e hardware só se testam no celular.

Para publicar, suba `version` e `versionCode` e envie uma tag com a data, como `2026.12.31`. A action compila, testa e cria a release.
