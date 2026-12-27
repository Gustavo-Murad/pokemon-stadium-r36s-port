# Componentes de terceiros

Este repositório contém só código próprio do port, patches e o `exitwatch.py`. Os demais itens são baixados ou usados durante a compilação.

| Componente | Uso | Licença | Como entra |
|---|---|---|---|
| [Kyujo Trilogy](https://github.com/clearmoon247/kyujo-trilogy) (clearmoon247) | base do port: os três jogos e o menu | GPL-3.0-only | baixado por `build.sh` no commit fixado; os arquivos em `patches/` são trabalho derivado dele e citam trechos do código original |
| `launcher/exitwatch.py` (doster00, ports-skill-kit) | Select + Start fecha o jogo | GPL-3.0-or-later | incluído |
| [pokestadium](https://github.com/team-hippodrome/pokestadium), [pokestadium0](https://github.com/team-hippodrome/pokestadium0), [pokestadiumgs](https://github.com/team-hippodrome/pokestadiumgs) (Team Hippodrome, pret) | código decompilado dos jogos | sem licença declarada | baixado pelo Kyujo Trilogy durante a compilação; não está aqui |
| [N64Recomp](https://github.com/N64Recomp/N64Recomp) / [N64ModernRuntime](https://github.com/N64Recomp/N64ModernRuntime) | Stadium 2 | MIT / GPL-3.0 | baixado pelo Kyujo Trilogy; `n64modernruntime-screen-queue.patch` altera o segundo |
| [WABT](https://github.com/WebAssembly/wabt), [Binaryen](https://github.com/WebAssembly/binaryen), [wasi-libc](https://github.com/WebAssembly/wasi-libc) | Stadium 0 e 1 | Apache-2.0 / MIT e outras | baixado pelo Kyujo Trilogy |
| [Debian 13 arm64](https://www.debian.org) | bibliotecas e cabeçalhos para compilar | várias | baixado por `scripts/setup-sysroot.sh`; só a `libatomic.so.1` (GPL-3.0 com GCC Runtime Library Exception) vai no seu pacote |
| [SDL2](https://libsdl.org), OpenGL ES | janela, controle, som e imagem | zlib / do fabricante | do sistema do console |

A lista do próprio Kyujo Trilogy está no
[THIRD-PARTY.md](https://github.com/clearmoon247/kyujo-trilogy/blob/main/THIRD-PARTY.md) dele.

"Pokémon", "Pokémon Stadium", "Nintendo 64" e "Game Boy" são marcas de seus donos. Nenhum arquivo dos jogos é distribuído aqui.
