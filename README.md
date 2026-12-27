# Pokémon Stadium 0, 1 e 2 — port nativo para consoles portáteis (R36S, R36H Pro Max, RG52 Mini)

Port **não oficial** dos três Pokémon Stadium de Nintendo 64 para consoles portáteis Linux ARM de 64 bits, rodando pelo menu
**Ports**, **sem emulador de N64** e com o **Transfer Pak funcionando** (cartuchos de Game Boy e GB Tower).

Ele é construído sobre o **[Kyujo Trilogy](https://github.com/clearmoon247/kyujo-trilogy)**, de
[clearmoon247](https://github.com/clearmoon247), que transformou os três jogos em um programa nativo para Windows, Linux x86-64,
Android e Nintendo Switch. Este repositório acrescenta o que faltava para os portáteis Linux ARM: a compilação para aarch64,
otimizações para processadores fracos, correções e o iniciador.

| Jogo | ROM necessária |
|---|---|
| Pokémon Stadium 0 (exclusivo do Japão, aqui com textos em inglês) | Pokémon Stadium (Japan) |
| Pokémon Stadium | Pokémon Stadium (USA) (Rev 2) |
| Pokémon Stadium 2 | Pokémon Stadium 2 (USA) |

> **Este repositório não contém jogos, ROMs nem o programa pronto.** Você compila no seu computador, com as suas próprias ROMs.
> Veja o motivo em [Por que não há download pronto](#por-que-não-há-download-pronto).

## Por que este port existe

Até aqui, jogar Pokémon Stadium 0, 1 e 2 nesses consoles dependia dos emuladores de N64, e a experiência era ruim: bugs gráficos,
lentidão, outros problemas durante o jogo e a dificuldade de usar o Transfer Pak, que é metade da graça de Pokémon Stadium.
Foi isso que motivou este port: rodar os jogos como programa nativo, em boa velocidade, com a imagem certa e com os seus cartuchos.

## O que funciona

- **Os três jogos**, com som, controles e saves.
- **Transfer Pak:** até quatro cartuchos ao mesmo tempo, com os seus Pokémon disponíveis no Stadium. Funcionou perfeitamente nos
  nossos testes, nos três jogos.
- **GB Tower:** dá para jogar o próprio jogo de Game Boy dentro do Stadium, na velocidade normal. Testado com Red, Yellow,
  Green japonês e Crystal.
- **Saves compartilhados:** os três Stadium usam o mesmo `.sav`, ao lado da ROM do Game Boy.

| Cartuchos aceitos | Stadium 0 | Stadium | Stadium 2 |
|---|---|---|---|
| Red, Blue, Yellow, Green | sim | sim | sim |
| Gold, Silver, Crystal | não | não | sim |

## Consoles testados

| Console | Sistema | Resultado |
|---|---|---|
| RG52 Mini (RK3562) | dArkOS, versão do mamaich | funciona; batalhas a cerca de 30 quadros/s e GB Tower a 60 |
| R36H Pro Max (RK3326) | DavOS | funciona; leves quedas de velocidade em alguns ataques; GB Tower a 60 quadros/s |
| R36S (RK3326) | dArkOSen | funciona |

**Deve funcionar em outros consoles e sistemas** que tenham:

- Linux **aarch64** (64 bits) com **glibc 2.38 ou mais nova**: sistemas baseados em Debian 13, como dArkOS, dArkOSen, DavOS e MuradOS;
- OpenGL ES 3 e SDL2 do próprio sistema;
- cerca de 1 GB de memória e 200 MB livres no cartão.

O **ArkOS original não serve**, porque a glibc dele é antiga; o iniciador avisa na tela quando for esse o caso.
Testou em outro aparelho? Conte em uma *issue*, dizendo o console, o sistema e como foi.

## Instalação

1. **Compile** com as suas ROMs, em um Linux x86-64 ou no WSL do Windows. O passo a passo está em **[COMPILAR.md](COMPILAR.md)**:

   ```bash
   ./build.sh --roms ~/minhas-roms
   ```

2. Copie o conteúdo da pasta `dist/` (o arquivo `Pokemon Stadium Trilogy.sh` e a pasta `pokestadium`) para a pasta `ports` do cartão:

   ```
   ports/
   ├── Pokemon Stadium Trilogy.sh
   └── pokestadium/
   ```

   Tanto faz ser `/roms/ports` ou `/roms2/ports`: o iniciador acerta os caminhos sozinho.
3. No console, atualize a lista de jogos e abra **Pokemon Stadium Trilogy** em **Ports**.

**Para atualizar**, copie por cima. **Não apague a pasta antiga:** os saves ficam dentro dela.

## Controles

| Botão | Ação |
|---|---|
| Direcional / analógico esquerdo | direcional / analógico do N64 |
| Analógico direito | botões C (para cima abre o menu da GB Tower) |
| Start | Start |
| Select | menu do port |
| Select + Start | fecha o jogo |
| X, na tela inicial | escolhe os cartuchos do Transfer Pak |

Os botões podem ser trocados em **Settings → Controls**.

O Kyujo traz ligado um atalho opcional: segurar **L + R** na batalha dá a vitória depois do próximo golpe. Dá para desligar nas
opções de cada jogo.

## Saves

- **Cartuchos:** `pokestadium/roms/*.sav`, o formato comum de emuladores de Game Boy. Para trazer um save seu, copie-o com o mesmo
  nome da ROM.
- **Stadium:** `pokestadium/saves/`.

Faça uma cópia dos dois antes de trocar de cartão ou de console. Copie os arquivos sempre com o jogo fechado.

## Opções e problemas

Crie um arquivo vazio com o nome indicado dentro de `ports/pokestadium/`:

- `keepes` — não fecha o menu do console (EmulationStation) durante o jogo. Por padrão ele fecha, para sobrar memória, e volta sozinho.
- `keepcpu` — não aumenta a velocidade do processador durante o jogo (só nos RK3326).

Se algo der errado, abra uma *issue* com o arquivo `ports/pokestadium/log.txt`. **Não anexe ROMs nem o programa compilado.**

Limitações conhecidas:

- Nos RK3326 (R36S, R36H Pro Max) há leves quedas de velocidade em alguns ataques, principalmente com o console quente.
- Só a revisão 2 do Pokémon Stadium (USA) é compilada por estes scripts.

## O que este port muda no Kyujo Trilogy

As mudanças estão em [`patches/`](patches), uma por assunto. As principais:

- **GB Tower na velocidade normal:** os programas do RSP usados no som e na tela do Game Boy, antes interpretados, viram código nativo;
  o interpretador do Game Boy ficou mais rápido; e o Stadium 0 deixou de esperar pelo desenho da tela quando não precisa.
- **Batalhas mais rápidas:** o código dos jogos é compilado com mais otimização, e a proteção de memória é feita por páginas.
- **Stadium 2 sem congelar em consoles lentos:** a fila de atualização da tela não cresce mais sem limite.
- **Stadium 2 não fecha mais** ao usar golpes como Flame Wheel, Sacred Fire e Pay Day.
- **Stadium 0:** corrige o "THE GAME STOPPED" na tela de vitória com certos times, o falso aviso de cartucho com defeito e o Green
  japonês parado no logotipo da Nintendo.
- **Menos cortes no som** quando o console está no limite.

## Por que não há download pronto

O programa compilado contém código dos jogos. O próprio Kyujo Trilogy pede que os pacotes prontos fiquem só com quem os compilou
("*strictly for the person who built them*"), e este port segue a mesma regra. Por isso aqui só há código próprio, patches e scripts.
Por favor, não publique nem peça o pacote compilado nas *issues*.

## Créditos

Este port só existe por causa do trabalho destas pessoas:

- **[clearmoon247](https://github.com/clearmoon247)** — [Kyujo Trilogy](https://github.com/clearmoon247/kyujo-trilogy) (Kyujo0, Kyujo e
  Kyujo2): o port nativo dos três jogos, os menus, o Transfer Pak, a GB Tower e os textos em inglês do Stadium 0. É a base de tudo aqui.
- **[Team Hippodrome](https://github.com/team-hippodrome)** e **pret** — as decompilações de
  [Pokémon Stadium](https://github.com/team-hippodrome/pokestadium), [Stadium 0](https://github.com/team-hippodrome/pokestadium0) e
  [Stadium 2](https://github.com/team-hippodrome/pokestadiumgs).
- **[N64Recomp](https://github.com/N64Recomp/N64Recomp)** e **[N64ModernRuntime](https://github.com/N64Recomp/N64ModernRuntime)** —
  a recompilação e o ambiente de execução do Stadium 2.
- **[doster00](https://github.com/doster00)** — o `exitwatch.py` (Select + Start) e o ports-skill-kit usado no desenvolvimento.
- **mamaich**, **christianhaitian** e os autores do **dArkOSen** e do **DavOS** — os sistemas dos consoles.
- Port para os portáteis: **[Gustavo-Murad](https://github.com/Gustavo-Murad)**, feito com auxílio do Claude (Anthropic).

Os demais componentes e licenças estão em [THIRD_PARTY.md](THIRD_PARTY.md).

## Licença e aviso legal

O código deste repositório é distribuído sob a **[GPL-3.0](LICENSE)**, a mesma licença do Kyujo Trilogy.

Projeto de fãs, sem fins lucrativos e sem afiliação, autorização ou apoio de Nintendo, Game Freak, Creatures Inc., The Pokémon Company
ou dos autores do Kyujo Trilogy. "Pokémon", "Pokémon Stadium", "Nintendo 64" e "Game Boy" são marcas de seus donos, citadas só para
dizer com quais jogos e aparelhos o projeto funciona. Nenhum arquivo dos jogos é distribuído aqui: use as suas próprias cópias.

---

## English (short)

Unofficial native port of **Pokémon Stadium 0 (Japan), Pokémon Stadium and Pokémon Stadium 2** to aarch64 Linux handhelds, based on
**[Kyujo Trilogy](https://github.com/clearmoon247/kyujo-trilogy)** by clearmoon247. It adds a Linux aarch64 cross-build, speed work for
Cortex-A35/A53 class CPUs, a few fixes and a launcher for the *Ports* menu.

- **Why:** on these handhelds the three games suffered from graphical bugs, slowdowns and other problems in N64 emulators. Here they run
  natively, and the Transfer Pak and GB Tower worked flawlessly in our tests.
- **Tested on:** RG52 Mini (mamaich's dArkOS), R36H Pro Max (DavOS) and R36S (dArkOSen). Other aarch64 systems with glibc 2.38+,
  OpenGL ES 3 and SDL2 should work too.
- **No ROMs and no prebuilt binaries:** a compiled package contains game code, so you build your own with
  `./build.sh --roms <folder>` on x86-64 Linux or WSL (see [COMPILAR.md](COMPILAR.md)), then copy `dist/` to the card's `ports` folder.
- **License:** GPL-3.0. Not affiliated with Nintendo, Game Freak, Creatures Inc., The Pokémon Company or the Kyujo Trilogy authors.
