# Escopo do módulo único

Plano do módulo que junta os cinco antigos. A **v1.0 está implementada na `develop`**, mas ainda não foi testada no celular. Atualizado em 29/12/2026.

| Campo | Valor |
|:---|:---|
| Nome | Marvel GSI Fix |
| `id` | `marvel_gsi_fix` (não mudar depois de publicado) |
| Zip | `marvel-gsi-fix-<versão>.zip`, no lugar dos cinco atuais |
| Aparelho | Só o `marvel` (XT2605-3), firmware A171SWEH.36-31-2 |
| ROM testada | RestlessOS 17.0.0-202611021750, base TrebleDroid e GrapheneOS |

**Certeza:** `alta` = já funciona nos módulos atuais ou é só script; `média` = mecanismo confirmado em código ou documentação, falta testar no celular; `baixa` = falta descobrir se o aparelho oferece.

## Versões

| Versão | Objetivo | Condição para publicar |
|:---|:---|:---|
| v1.0 | Juntar tudo, sem perder nada do que já funciona | Boot e as cinco correções testados no celular |
| v1.1 | Tela de configurações, recuperação da digital e, por último, o extra para o Vector | v1.0 estável |
| v1.2 | Ajustes de tela, carga e toque | Controles encontrados no driver |

### v1.0

| Item | Como | Certeza |
|:---|:---|:---:|
| Digital, SMS, toque duplo, tela e câmera | Uma subpasta por correção, em processos separados: a falha de uma não para as outras | alta |
| Firmware ou sensor diferente | Só a parte afetada fica inativa. A instalação não aborta | alta |
| Desligar uma correção | Arquivo `<parte>/disable`, preservado nas atualizações | alta |
| Trava de dois boots sem concluir | Por parte, para digital e tela, como hoje | alta |
| Migração | O instalador marca os cinco módulos antigos para remoção | média |
| Desinstalação | `uninstall.sh` desfaz as opções persistentes que o módulo gravou | média |
| 4G e 5G nos dois chips | `cmd phone set-allowed-network-types-for-users`, uma única vez por chip. Pular slot sem chip, que responde com erro | alta |
| VoLTE disponível | `persist.dbg.volte_avail_ovr`, que o TrebleDroid também usa. `cmd phone cc` foi recusado, mesmo com root. Vem desligado | baixa |
| Câmeras auxiliares | `persist.sys.phh.include_all_cameras=true`, a mesma opção do TrebleDroid. Já ativa no celular de teste | alta |
| SMS: reiniciar o ajudante se ele cair | Laço com limite de tentativas | alta |
| Toque duplo: zerar a contagem de falhas | Hoje desiste após 10 quedas no mesmo boot, mesmo espaçadas | alta |
| Toque duplo: menos consultas | Com a tela desbloqueada, um `dumpsys` a cada 3 s, no máximo | média |
| Logs com tamanho limitado | O do toque duplo cresce a cada gesto | alta |
| Estado na lista de módulos | `override.description` do KernelSU, por exemplo "5 de 5 ativas". Conferir se o BakaSU aceita | média |
| Diagnóstico | `action.sh`, abaixo | alta |
| Aviso de conflito | O diagnóstico e o instalador apontam os casos da seção "Convivência com outros módulos" | alta |

**O diagnóstico mostra:** estado de cada correção; firmware, ROM e se são as testadas; RKP; IMS ativo; `secure app spawning`, que quebra o root; `/metadata` em `tmpfs`; memória, temperatura e bateria. Nunca mostra IMEI, número, conta ou número de série.

### v1.1

| Item | Como | Certeza |
|:---|:---|:---:|
| Tela de configurações | `webroot/`, aberta pelo gerenciador, com um botão por parte. É a única tela: também controla o extra do Vector, sem outro app com root | média |
| Aviso de versão nova | `updateJson`, gerado pela action de release | média |
| Digital volta se o serviço reiniciar | Refazer as montagens, hoje só no próximo boot | média |
| Extra para o Vector, por último | APK separado e opcional. Começa pelo texto da digital. Candidatos: toque duplo sem `dumpsys` e bolso | baixa |

### v1.2

Tudo desligado por padrão.

| Item | Como | Certeza |
|:---|:---|:---:|
| Fluidez da tela | `peak_refresh_rate` e `min_refresh_rate`. O painel oferece 60, 90, 120 e 144 Hz | média |
| Cores | Modos do Android. O painel anuncia nativo, sRGB e Display P3 | média |
| Limite de carga | `charge_control_start_threshold` e `charge_control_end_threshold` existem em `power_supply/battery`. Falta ver se o driver obedece. Precisa voltar ao normal se o módulo falhar ou sair | média |
| Sensibilidade do toque | O driver tem `sample`, `interpolation` e `edge`. Significado e valores desconhecidos | baixa |
| DC dimming | Nenhum controle apareceu na listagem | baixa |
| Toque duplo no bolso | O driver tem `pocket_mode`. Testar | baixa |
| Gestos Moto | Sensores da Motorola | baixa |

## RKP

**Decisão: não incluir por enquanto.** Repor o endereço não basta, porque o chip seguro recusa o pedido. O diagnóstico só mostra o estado.

O RKP busca no Google os certificados que provam que uma chave está no chip seguro. O caso da GSI:

- O endereço do servidor fica na propriedade `remote_provisioning.hostname`, definida pelo fabricante no sistema.
- O AOSP registra que a GSI substitui as propriedades `remote_provisioning.*`. O valor da Motorola, portanto, se perde.
- Se ela ficar vazia, o Android considera o RKP desligado.
- O TrebleDroid não a define nos arquivos consultados. O GrapheneOS, origem da RestlessOS, tem servidor próprio. Falta ver o que chega à RestlessOS.

**Correção testada, sem sucesso:** repor os dois valores da stock com `resetprop -n` em `post-fs-data`. Não usar o servidor do GrapheneOS, que é mantido para os aparelhos deles.

| Pode melhorar | Não muda |
|:---|:---|
| Apps que usam chave de hardware sem exigir bootloader fechado | `DEVICE` e `STRONG` do Play Integrity: exigem bootloader fechado |
| Manter o `BASIC`, que no Android 13+ exige raiz de atestação do Google | O estado "desbloqueado" gravado no certificado |

Outra propriedade perdida é `remote_provisioning.tee.rkp_only`, que indica se o aparelho só usa RKP. O `product` da stock não a define: não mexer.

O README da RestlessOS diz que a atestação por hardware não funciona em GSI. Por isso, medir antes de corrigir.

### Medido em 29/12/2026

- `hostname`, `tee.rkp_only`, `strongbox.rkp_only` e `enable_rkpd` estão vazias, lidas com root.
- A stock define, em `/product/etc/build.prop`: `remote_provisioning.enable_rkpd=true` e `remote_provisioning.hostname=remoteprovisioning.googleapis.com`.
- O chip seguro oferece RKP: `cmd remote_provisioning list` devolve `default`, e o `rkpdapp` está instalado.
- `ro.product.vendor.*` traz os valores da Motorola. Não há o que corrigir na identidade.
- **Teste com os valores da stock**, sem o fabricante falso que um módulo de terceiros definia: `cmd remote_provisioning certify default` passou da etapa de rede e falhou com `Failure in CSR v2 generation`.
- A mensagem vem do KeyMint do fabricante, ao montar o pedido. A causa é desconhecida. Há relatos iguais em outros aparelhos Qualcomm, sem solução confirmada, até com bootloader fechado ([#1331](https://github.com/crdroidandroid/issue_tracker/issues/1331), [#1292](https://github.com/crdroidandroid/issue_tracker/issues/1292), [#94](https://github.com/beakthoven/TrickyStoreOSS/issues/94)).
- **Risco de ligar assim mesmo:** o sistema passaria a tentar um RKP que falha, o que pode atrasar ou quebrar a atestação atual.
- O chip seguro responde `-18` ao pedido e `-100` (não implementado) na segunda tentativa, em formato antigo. O `-18` é o mesmo código do relato #1331, em outra ROM com Android 17.
- O keystore também falhou com `SECURE_HW_COMMUNICATION_FAILED` ao criar chaves para apps, logo após a falha do RKP. A atestação está quebrada mesmo sem o RKP, ou piora com ele ligado: falta separar.
- O serviço do KeyMint cita só estas propriedades do sistema: `ro.boot.vbmeta.device_state`, `ro.build.version.release` e `ro.build.version.security_patch`. Trocar o estado do bootloader para o real e a data para a da stock, com o sistema ligado, não mudou o erro.
- O StrongBox não serve de alternativa: o vendor só o inicia com `ro.boot.strongbox_support=true`. Não forçar.
- **Encerrado do lado do módulo.** Para reabrir: o mesmo `csr` na stock com o bootloader aberto. Se falhar lá também, a GSI não é a causa.
- O `BASIC` do README precisa ser medido de novo sem módulos que alteram a atestação.

## Problemas parecidos, já verificados

| Problema | Situação |
|:---|:---|
| Versão e data de segurança que o chip seguro recebe | O TrebleDroid já trata em `rw-system.sh`. Não mexer |
| Perfis de vídeo | O TrebleDroid aponta para um arquivo que não existe neste aparelho. O módulo de câmera já corrige |
| "Dispositivo não certificado" no Google | Resolve-se pelo registro no site do Google, não por módulo |
| Widevine | É L1 no README. HD em streaming ainda não testado |
| Som por Bluetooth AAC, fone USB, foto dentro de apps | Há relatos na RestlessOS (#253, #256, #261). Testar antes de incluir algo |

## Convivência com outros módulos

O pacote não exige nenhum outro módulo: ele faz as próprias montagens e usa `skip_mount`.

| Módulo | Orientação | Motivo |
|:---|:---|:---|
| Os cinco `marvel_*` antigos | Remover | As correções seriam aplicadas duas vezes |
| Mais de um metamódulo | Não usar | O KernelSU [aceita só um](https://kernelsu.org/guide/metamodule.html) |
| NoMount-Suite | Cuidado: manter as montagens deste módulo fora dele | Ele [assume as montagens feitas por outros módulos](https://github.com/Bouteillepleine/NoMount-Suite) e as desfaz |
| Zygisk Next | Pode usar | Desfaz montagens em alguns processos. `marvel-display` já foi feito para isso |
| Bloqueador por `hosts` | Um só | O Re-Malwack [pede para não combinar com o AdAway](https://github.com/ZG089/Re-Malwack) |
| TrickyStore e semelhantes | Não recomendado | Interceptam chaves e atestação, e impedem um diagnóstico confiável |
| "Performance", térmico e `build.prop` genéricos | Não usar | Podem disputar as mesmas propriedades. Ver "Fora do escopo" |

### Suíte de root

Conferido em 29/12/2026. Só a primeira linha foi testada neste aparelho.

| Parte | Escolha | Motivo |
|:---|:---|:---|
| Root | BakaSU 4.2.0-rc3 com o kernel Wild r23, como no guia | É o par testado. App e kernel precisam ser da mesma release |
| Alternativa | [KernelSU](https://github.com/tiann/KernelSU/releases) oficial | Projeto de origem, com correção recente para o Android 17. Exige refazer o boot e testar tudo |
| Metamódulo | Nenhum, ou um só | Este módulo não precisa. O [meta-overlayfs](https://github.com/KernelSU-Modules-Repo/meta-overlayfs) foi arquivado em outubro |
| Zygisk | Nenhum, ou um só | O [Zygisk Next 1.5.4](https://github.com/Dr-TSNG/ZygiskNext/releases) exige UAPI 7, e este root tem a 6. O [NeoZygisk 2.4](https://github.com/JingMatrix/NeoZygisk/releases) cita Android 17 |
| Xposed | [Vector](https://github.com/JingMatrix/Vector/releases), só se algum módulo pedir | Cita Android 17 |

## Em investigação

| Problema | Hipótese | Falta |
|:---|:---|:---|
| Depois de reiniciar, app que guarda chave ligada à digital falha até digitar a senha | A digital é aceita, mas a chave não existe mais no Android Keystore (`KeyNotFound`). O app estava na lista de um módulo que intercepta chaves, principal suspeito | Refazer a digital do app sem esse módulo, reiniciar e comparar |
| Streaming em HD, fone USB, Bluetooth AAC, foto dentro de apps | Não testados neste aparelho | Testar |

### Folha da digital sobre a barra de 3 botões

Medido em 29/12/2026, com a tela de 2772 px de altura:

| Elemento | Posição vertical |
|:---|:---|
| Ícone, sobre o sensor | 2398 a 2610 |
| Barra de navegação | 2637 a 2772 |
| Texto de ajuda (`indicator`) | 2678 a 2722, dentro da barra |

- O sensor e a barra têm medidas coerentes. O `marvel-display` não participa.
- A causa é o layout do SystemUI: o texto fica 24 dp abaixo do ícone, sem descontar a barra. Entre os dois só há 27 px.
- Esses 24 dp estão escritos direto no [layout](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/packages/SystemUI/res/layout/biometric_prompt_one_pane_layout.xml), não em uma medida que o módulo possa trocar, como faz com a barra de status.
- **Fora do módulo principal.** A correção certa é na ROM.
- **Extra opcional, na v1.1:** um APK separado para o Vector, com escopo só no SystemUI. Depois de cada layout, se o texto invadir a barra, ele sobe para o espaço livre entre 2330 e 2398, via `setTranslationY`. Não move o ícone nem a área do sensor. Qualquer erro deve ser ignorado, para não derrubar o SystemUI. Sem o Vector, o APK não faz nada.

## Riscos a tratar na v1.0

- **Tempo de boot:** o KernelSU espera no máximo 10 s pelo `post-fs-data.sh`. Com tudo em um módulo, medir a soma de digital, tela e câmera.
- **`setprop` em `post-fs-data`:** pode travar o boot. Usar `resetprop -n`.
- **Duplicidade:** se um módulo antigo continuar ativo, as montagens ocorrem duas vezes. Cada parte deve conferir antes de agir.

## Fora do escopo

| Item | Motivo |
|:---|:---|
| Falsificar atestação ou usar chaves vazadas | Forja a identidade de outro aparelho, e o Google revoga as chaves |
| Fingerprint da stock no sistema | Não muda o `DEVICE` e pode afetar boot e atualizações |
| eSIM e RCS | O rádio recusa os comandos, e o RCS depende do app de mensagens |
| APK de IMS | É de terceiros, e a ROM já o instala |
| Dolby, câmera Moto, Smart Connect, Moto AI | Dependem do sistema da Motorola |
| Desligar controle térmico, limpar RAM, listas de `build.prop` | Pioram ou não têm efeito |

## Dados a coletar

```bash
# opções do TrebleDroid
adb shell "getprop | grep -E 'persist.sys.phh|persist.dbg'"

# tela, carga e toque: só nomes e taxas
adb shell "dumpsys display | grep -oE '(fps|peakRefreshRate|vsync)=[0-9.]+' | sort -u"
adb shell "su -c 'ls /sys/class/touchscreen/primary/ /sys/class/power_supply/*/ /sys/class/backlight/*/'"
```

## Fontes

- RKP: [a GSI substitui as propriedades, e a ordem de leitura da identidade](https://android.googlesource.com/platform/hardware/interfaces/+/refs/heads/main/security/keymint/aidl/vts/functional/KeyMintAidlTestBase.cpp), [vazia significa desligado](https://android.googlesource.com/platform/packages/modules/RemoteKeyProvisioning/+/8e62152), [leitura da propriedade](https://android.googlesource.com/platform/packages/modules/RemoteKeyProvisioning/+/refs/heads/main/app/src/com/android/rkpdapp/utils/Settings.java), [documentação](https://source.android.com/docs/core/ota/modular-system/remote-key-provisioning)
- [Níveis do Play Integrity](https://developer.android.com/google/play/integrity/verdicts)
- TrebleDroid: [opções do app](https://github.com/TrebleDroid/treble_app/blob/master/app/src/main/java/me/phh/treble/app/Misc.kt), [`rw-system.sh`](https://github.com/TrebleDroid/device_phh_treble/blob/android-17.0/rw-system.sh)
- [Módulos do KernelSU](https://kernelsu.org/guide/module.html)
- [RestlessOS](https://github.com/cawilliamson/treble_restlessos)
