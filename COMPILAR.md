# Como compilar

Você precisa de um computador com **Linux x86-64**, ou Windows com **WSL** (Ubuntu), e das suas próprias ROMs.
Testado no Ubuntu 26.04, em WSL. O Kyujo Trilogy pede **clang 18 ou mais novo**, então use Ubuntu 24.04, Debian 13 ou posteriores.

Reserve cerca de 6 GB de disco e boa conexão. A primeira compilação levou 25 minutos em um computador de 6 núcleos.

## 1. Pacotes

```bash
sudo apt update
sudo apt install build-essential git clang lld llvm cmake ninja-build make python3 python3-venv python3-pil curl unzip patch \
  squashfs-tools binutils-mips-linux-gnu libsdl2-dev mmdebstrap uidmap debian-archive-keyring
```

## 2. ROMs

Coloque tudo em uma pasta. Os nomes não importam: as ROMs de N64 são reconhecidas pelo conteúdo, em `.z64`, `.n64` ou `.v64`.

| Jogo | SHA-1 (formato .z64) |
|---|---|
| Pokémon Stadium (Japan) | `8bc8d2ff7df25b26bd0c353d2adfe83e4e3a7a87` |
| Pokémon Stadium (USA) (Rev 2) | `0d3b1d740c6ee6da6923550bf24ad827262fd8c0` |
| Pokémon Stadium 2 (USA) | `d8343e69a7dc63b869cf6361d87cde64444281d3` |

As três são necessárias. Os cartuchos de Game Boy (`.gb` e `.gbc`) são opcionais: os que estiverem na pasta entram no pacote, e os
quatro primeiros já ficam ligados aos Transfer Paks. Dá para trocar depois, no console.

## 3. Compilar

No WSL, clone dentro da pasta pessoal do Linux (`~`), e não em `/mnt/c`: lá fica bem mais lento e o caminho não pode ter espaços.

```bash
git clone https://github.com/Gustavo-Murad/pokemon-stadium-r36s-port.git
cd pokemon-stadium-r36s-port
./build.sh --roms ~/minhas-roms
```

O script faz, em ordem:

1. confere as ferramentas e as ROMs;
2. baixa um Debian 13 arm64 só com o necessário para compilar (sem root);
3. baixa o Kyujo Trilogy no commit fixado e aplica os [patches](patches/README.md);
4. lê das suas ROMs os microcódigos do RSP e os converte em C;
5. compila o Kyujo Trilogy para o computador, o que prepara os jogos;
6. compila os três jogos para Linux aarch64;
7. monta o pacote em `dist/`.

Se parar no meio, corrija o que foi apontado e rode de novo: ele reaproveita os downloads e boa parte da compilação.

| Opção | Uso |
|---|---|
| `--roms PASTA` | onde estão as ROMs (padrão: `roms/` neste repositório) |
| `--work PASTA` | pasta de trabalho (padrão: `work/`) |
| `--jobs N` | tarefas em paralelo. Diminua se faltar memória |

Os registros ficam em `work/logs/` e em `work/kyujo-trilogy/.work/logs/`.

## 4. Copiar para o console

Copie o conteúdo de `dist/` para a pasta `ports` do cartão. No WSL, abra a pasta no Windows com `explorer.exe dist`.

O pacote contém os jogos e código deles. **É só para você: não publique nem repasse.**
