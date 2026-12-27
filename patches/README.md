# Patches

`build.sh` aplica estes arquivos sobre o Kyujo Trilogy, no commit indicado em `KYUJO_REV`. Todos são GPL-3.0-only, como o original.

| Patch | O que faz |
|---|---|
| `0001-stadium0-game-boy-cartridges` | Stadium 0: o Green japonês não para mais no logotipo da Nintendo; fim do falso aviso de cartucho com defeito depois de uma batalha |
| `0002-bigger-display-lists` | Stadium 0: listas de desenho maiores (a tela de vitória com certos times não cabia). Nos três jogos, uma lista inválida é descartada e registrada no log, em vez de fechar o jogo |
| `0003-build-options` | Nível de otimização e memória protegida por páginas (`KYUJO_OPT`, `KYUJO_GUARD`, `KYUJO_CORE_FLAGS`); no Stadium 0, tradução de endereços embutida no código |
| `0004-faster-gb-tower` | Desvios do interpretador do Game Boy, cópias do RSP em blocos e filtro de som em NEON |
| `0005-stadium0-no-needless-rsp-wait` | Stadium 0: só o retraço de tela espera pelo RSP; imagem convertida em NEON. `KYUJO_RSP_SETTLE_ALL=1` volta ao modo antigo |
| `0006-audio-pace` | Com pouca reserva de som, o ajuste de ritmo chega a 4 % (era 1,5 %), o que evita cortes |
| `0007-native-rsp-microcode` | Liga os microcódigos convertidos por `tools/rsp_aot.py`. `KYUJO_RSP_AOT=0` desliga; `KYUJO_RSP_AOT_VERIFY=1` compara cada execução com o interpretador |
| `0008-stadium2-empty-command-handlers` | Stadium 2: quatro funções vazias, usadas só por tabelas, não eram recompiladas e fechavam o jogo em golpes como Flame Wheel |
| `0009-linux-aarch64-modules` | Junta os objetos compilados para aarch64 (`TRILOGY_LINUX_ARCH`) |
| `n64modernruntime-screen-queue` | N64ModernRuntime (Stadium 2): no máximo uma atualização de tela na fila; sem isso o jogo parecia congelar em consoles lentos |

O arquivo gerado por `tools/rsp_aot.py` contém dados dos jogos. Ele é criado na pasta `work/`, a partir das ROMs de quem compila, e
nunca deve ser publicado.
