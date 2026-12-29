# Instalar o RestlessOS no XT2605-3

Passo a passo da instalação feita em 28/12/2026, com os arquivos e as configurações exatas. **Apaga todos os dados do celular.**

Serve para `marvel_g` com firmware A171SWEH.36-31-2, slot `_a` e bootloader desbloqueado. Os scripts param se algum desses itens for diferente.

## Arquivos

| Arquivo | Origem | SHA-256 |
|:---|:---|:---|
| Firmware `RETBR_MARVEL_G_A171SWEH.36_31_2…cid50_CFC.xml.zip` | [stockrom.net](https://www.stockrom.net/motorola) | `8211ee5555343c1ae28643a85cdd3f134143f199d3667a8eacc33e4f8466ae02` |
| `RestlessOS-arm64-ab-17.0.0-202611021750.img.xz` | [treble_restlessos](https://github.com/cawilliamson/treble_restlessos/releases/tag/17.0.0-202611021750) | `321e4834585876c3f4e78a93f5ea2176046958cf0292aec3ffc09936f237e81a` |
| `6.1.157-android14-2025-12-BakaSU-AnyKernel3.zip` | [Wild r23](https://github.com/WildKernels/GKI_KernelSU_SUSFS/releases/tag/r23) | `4ab61a1ff3f3a72d222691719162391576da97397bce63c10fbf0e0772f48b53` |
| `BakaSU_v4.2.0-rc3_35262-universal-release.apk` | [Wild r23](https://github.com/WildKernels/GKI_KernelSU_SUSFS/releases/tag/r23) | `38c06e79fe2e0f55fd9bfa167b0e8c1579df1775f50c3822bf30a9ee58499f45` |
| `Magisk-v31.1.apk`, só para montar o boot no PC | [Magisk](https://github.com/topjohnwu/Magisk/releases/tag/v31.1) | `89cefac0a318afa39fb3880c45c87b036c05bc1ebf02a7a715b7f8d7c26ac6e7` |
| `marvel-gsi-fix-v1.0.zip` | [Releases](https://github.com/8-six/marvel_gsi/releases) | No `SHA256SUMS` da release |
| `ims-caf-u-resigned.apk`, baixado pelo celular na etapa 5 | [treble.phh.me](https://treble.phh.me/ims-caf-u-resigned.apk) | `09a72f205255a5d86b596373a4c85797decad9067beaaf7cee8df1a03d952fe8` |

App e kernel do BakaSU precisam ser da mesma release: o app 1.0.0 não carrega módulos com este kernel.

No PC, use Linux com `adb` e `fastboot` do [Platform-Tools](https://developer.android.com/tools/releases/platform-tools). Extraia a firmware em uma pasta, descompacte a ROM com `xz -dk` e monte o kernel:

```bash
scripts/montar-boot.sh firmware/boot.img 6.1.157-android14-2025-12-BakaSU-AnyKernel3.zip Magisk-v31.1.apk boot_bakasu.img
```

O resultado precisa ser `1bb2c372f9bae2d65d45f933ce736697406da34d617e9f162b2cd8630709c915`.

## 1. Preparar a stock

1. Copie para outro lugar fotos, conversas e códigos de duas etapas.
2. Com root, copie `persist`, `modemst1`, `modemst2`, `fsg_a` e `fsc` para o PC. Eles contêm o IMEI: não os publique.
3. Ative o eSIM. O RestlessOS usa o perfil, mas não consegue ativá-lo.
4. Remova as contas Google, o PIN e a digital. Sem isso, o celular pode pedir a conta antiga depois de formatado.
5. Mantenha "Desbloqueio de OEM" ligado.

## 2. Voltar à firmware original

```bash
scripts/restaurar-stock.sh firmware conferir
scripts/restaurar-stock.sh firmware
```

`Fetching super … FAILED` é um aviso inofensivo do `fastboot`. O `radio.img` apaga `modemst1` e `modemst2`, e o modem as recria no primeiro início.

Antes de seguir, confira na stock os dois IMEIs com `*#06#`, o sinal de cada chip e uma ligação.

## 3. Gravar o RestlessOS

```bash
scripts/instalar-gsi.sh firmware/vbmeta.img boot_bakasu.img RestlessOS-arm64-ab-17.0.0-202611021750.img
```

No fim, o celular abre o recovery. Escolha **Wipe data/factory reset** e mantenha o eSIM se houver essa opção.

> Não use `fastboot -w` nem `fastboot erase metadata` no lugar do recovery. O sistema liga uma vez e, no reinício, para em "Cannot load Android system".

Pule as contas, ative a depuração USB e confira se a formatação valeu:

```bash
adb shell 'grep " /metadata " /proc/mounts'
```

A linha precisa mostrar `f2fs` ou `ext4`. Se mostrar `tmpfs`, formate de novo pelo recovery. Depois reinicie uma vez, antes de instalar qualquer coisa.

## 4. Root e módulo

1. Instale o APK do BakaSU. A tela inicial deve mostrar `Working`.
2. Em **Settings**, desligue `Check beta updates`, `Check module updates` e `Check manager updates`.
3. Em **Superuser**, libere o Shell, se for usar os comandos abaixo.
4. Instale o zip e reinicie duas vezes.

```bash
adb push marvel-gsi-fix-v1.0.zip /data/local/tmp/
adb shell "su -c '/data/adb/ksud module install /data/local/tmp/marvel-gsi-fix-v1.0.zip'"
```

O botão de ação do módulo mostra o estado de cada parte.

## 5. Configurar

| Item | Onde | Valor |
|:---|:---|:---|
| 4G e 5G | Automático, pela parte `rede`. Se falhar, comando abaixo | GSM, UMTS, LTE e NR nos dois chips |
| VoLTE | Rede e internet > SIMs > cada chip > Carrier settings overrides | `VoLTE / Vo4G availability` em `Forced available` e `Enable overrides` ligado |
| Serviço de VoLTE | Sistema > TrebleDroid Settings > IMS features | `Install IMS APK for Qualcomm vendor`, com internet. Reinicie |
| Câmeras | Automático, pela parte `camera` | Vale após reiniciar mais uma vez |
| Relógio | Automático | Vem em 02/11/2026 e só acerta com internet |
| Dados móveis | Rede e internet > SIMs | Vêm desligados. O roaming vem ligado |

```bash
for s in 0 1; do adb shell cmd phone set-allowed-network-types-for-users -s $s 10001001000000000100; done
```

### Google Play isolado

A loja da ROM fecha ao abrir, então os APKs vêm de [apps.grapheneos.org](https://apps.grapheneos.org) e entram pelo PC, um pacote por pasta:

| Pacote | Versão | SHA-256 do `base.apk` |
|:---|:---:|:---|
| `com.google.android.gms` | 264032035 | `1bfbf0c0ddab74708e723d1fd9080dc16e8623b161973edcb08b257bddce42f0` |
| `com.android.vending` | 85354840 | `99e272eb43df794fb96c5c60ca5dfc0b7b96b16465e120b00eda374c559ea272` |

```bash
adb install-multiple com.google.android.gms/*.apk
adb install-multiple com.android.vending/*.apk
```

A ROM recusa o `com.google.android.gsf`, com `GSF installation is not allowed`.

## Se algo falhar

| Sintoma | O que fazer |
|:---|:---|
| Um script mostra `PAREI` | Não desligue nem reinicie. Leia o erro antes |
| "Cannot load Android system" no segundo início | `/metadata` sem formato: escolha **Factory data reset** nessa tela |
| O celular não inicia depois do módulo | Aperte volume para baixo várias vezes logo após o logo: pelo código, o BakaSU desativa os módulos. Não testado |
| Voltar à stock | Repita a etapa 2 |

Nunca feche o bootloader com a GSI instalada, não ative o slot `_b`, que tem firmware antiga, e não grave firmware anterior à 36-31-2.
