# marvel_gsi

Cinco módulos de KernelSU que corrigem digital, SMS, toque duplo, tela e câmera ao usar uma GSI no Motorola Edge 70 Fusion (`marvel`).

Testados em um único XT2605-3, com RestlessOS 17.0.0 via DSU sobre a firmware A171SWEH.36-31-2 e BakaSU. Os resultados estão em [Testes](#testes).

| Módulo | O que corrige | Limites |
|---|---|---|
| `marvel-fingerprint` | A tela não acendia para o sensor Egis EL721 ler o dedo | Só funciona com o driver dessa firmware. Se o serviço de digital reiniciar, a correção só volta no próximo boot |
| `marvel-sms` | O modem retinha os SMS recebidos | Fica inativo quando a ROM já traz a correção |
| `marvel-tap-wake` | O toque duplo não acendia a tela nem a apagava no bloqueio, e a tela apagada ignorava o dedo na digital | Não detecta se o celular está no bolso. Só apaga na tela de bloqueio, em área sem notificações e acima do ícone da digital |
| `marvel-display` | O recorte da câmera, a altura e as margens da barra de status e o raio dos cantos vinham com os valores genéricos da GSI | Usa medidas fixas deste painel, de 1272×2772 |
| `marvel-camera` | A ultra-wide não aparecia, e o sistema só oferecia vídeo de até 352×288 | Só funciona com o driver dessa firmware. O app precisa permitir a escolha da lente, como o Open Camera |

Para desbloquear pela digital com a tela apagada, instale `marvel-fingerprint` e `marvel-tap-wake`.

## Instalar

Baixe os zips em [Releases](https://github.com/8-six/marvel_gsi/releases), instale cada um pelo gerenciador do KernelSU e reinicie. Se algo falhar, veja `/data/adb/modules/<id>/log.txt`.

Os módulos ficam inativos em ROMs sem `/system/bin/qcom-atel-ready`, como a stock. `marvel-fingerprint` e `marvel-display` se desativam depois de dois boots que não terminam.

Depois de instalar ou atualizar o `marvel-display`, reinicie duas vezes. Na primeira partida, o Android refaz o índice do overlay e a correção da tela ainda não vale.

## Testes

Feitos em 27 e 28/12/2026. A última rodada usou os cinco módulos juntos.

### O que os módulos mudaram

| Função | Sem módulo | Com módulo |
|---|---|---|
| Digital, tela acesa | O cadastro falha | Desbloqueia; recusa dedo não cadastrado |
| Digital, tela apagada | Falha | Desbloqueia |
| Receber SMS | Não chega | Chega com a tela acesa e apagada |
| Toque duplo no bloqueio | Não responde | Acende e apaga a tela |
| Barra de status, altura | 24 dp | 144 px, como na stock |
| Barra de status, relógio até a borda | 34 px | 68 px; na stock, 69 px |
| Recorte da câmera | Ausente | 100×135 px, central, como na stock |
| Vídeo no Open Camera | 352×288 | 4K na principal, 1080p na ultra-wide e na frontal |

### O resto do aparelho

| Área | Teste | Resultado |
|---|---|---|
| Chamadas | Fazer e receber, também por Bluetooth | OK, com VoLTE ativado à mão |
| Tela apagada | Chamada simulada por `ConnectionService` e alarme | Acende e toca; a chamada também vibra |
| Proximidade | Sensor coberto durante a chamada simulada | A tela apaga e volta |
| Dados móveis | 4G e 5G NSA | OK, depois de liberar LTE/NR nos tipos de rede |
| Wi-Fi | Cliente e roteador, em 2,4 e 5 GHz | OK |
| GPS | Posição no Organic Maps | OK |
| Áudio | Tom de 1 kHz no alto-falante, gravado pelo microfone | OK |
| Música | Reprodução com a tela bloqueada | OK |
| NFC | Leitura de etiqueta | OK; pagamento não testado |
| DRM | Nível do Widevine | L1; streaming não testado |
| Carga | Carregador de tomada | Rápida |
| Sistema | SELinux, kernel e serviços | Enforcing, nenhum pânico, nenhum serviço em ciclo |
| Repouso | 997 s fora do cabo, com a tela apagada | Acordado 3% do tempo; estimativa de 0,3% a 0,6% de bateria por hora |

### O que não funciona

| Área | Resultado |
|---|---|
| Play Integrity | Só `MEETS_BASIC_INTEGRITY`. Causa não encontrada |
| eSIM | A ROM não traz gerenciador. O OpenEUICC instalado como app de sistema abre o canal com o chip, mas o rádio recusa os comandos (`INTERNAL_ERR`). Um eSIM ativado antes na stock tem sinal |
| RCS | O app de mensagens da ROM não oferece |
| App Store da ROM | Fecha ao abrir, também sem os módulos |
| USB | Uma falha de conexão depois do repouso, resolvida ao reencaixar o cabo. Causa não confirmada |

Não foram testados: instalação definitiva da GSI, uso por dias seguidos e ligação, SMS e internet pelo eSIM.

## Compilar

```bash
NDK=/caminho/android-ndk-r27c ./build.sh
```

Os zips saem em `dist/`. O script reaproveita o `MarvelDisplay.apk` e o `bar.jar` do repositório. Para recompilá-los, copie o framework do aparelho e informe o build-tools:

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
