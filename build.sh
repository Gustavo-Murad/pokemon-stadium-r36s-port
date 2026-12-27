#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Pokémon Stadium 0, 1 e 2 para consoles portáteis Linux aarch64, a partir do Kyujo Trilogy e das SUAS ROMs.
#
#   ./build.sh --roms ~/minhas-roms [--work PASTA] [--jobs N]
#
# Resultado: dist/  (o .sh e a pasta "pokestadium", para copiar para a pasta ports do cartão)
# O resultado contém código dos jogos: é só para quem compilou. Não publique nem repasse.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
HERE="$PWD"
KYUJO_URL=https://github.com/clearmoon247/kyujo-trilogy.git
KYUJO_REV=a43335c91bdad6b3b94a3564b2c8ad4900290bd2
SHA_S1=0d3b1d740c6ee6da6923550bf24ad827262fd8c0      # Pokemon Stadium (USA) (Rev 2)
SHA_S0=8bc8d2ff7df25b26bd0c353d2adfe83e4e3a7a87      # Pokemon Stadium (Japan)
SHA_S2=d8343e69a7dc63b869cf6361d87cde64444281d3      # Pokemon Stadium 2 (USA)

fail() { echo; echo "Compilação interrompida: $*" >&2; exit 1; }
step() { echo; echo "== $*"; }
ROMS="$HERE/roms"; WORK="$HERE/work"; JOBS="$(nproc 2>/dev/null || echo 4)"
while (($#)); do
  case "$1" in
    --roms) ROMS="${2:?--roms pede uma pasta}"; shift ;;
    --work) WORK="${2:?--work pede uma pasta}"; shift ;;
    --jobs) JOBS="${2:?--jobs pede um número}"; shift ;;
    -h|--help) sed -n '3,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) fail "opção desconhecida: $1" ;;
  esac; shift
done
[ "$(id -u)" != 0 ] || fail "rode como usuário comum, sem sudo"
case "$(uname -m)" in x86_64) ;; *) fail "compile em um Linux x86-64 (pode ser o WSL)" ;; esac
[ -d "$ROMS" ] || fail "pasta de ROMs não encontrada: $ROMS (use --roms)"
ROMS="$(cd "$ROMS" && pwd)"; mkdir -p "$WORK"; WORK="$(cd "$WORK" && pwd)"
case "$WORK" in *" "*) fail "a pasta de trabalho não pode ter espaços no caminho: $WORK (use --work)" ;; esac
ROOT="$WORK/kyujo-trilogy"; LOGS="$WORK/logs"; mkdir -p "$LOGS"
quiet() { local n="$1"; shift; "$@" > "$LOGS/$n.log" 2>&1 || { tail -n 30 "$LOGS/$n.log" >&2; fail "$n (registro completo: $LOGS/$n.log)"; }; }

step "1/7 Ferramentas e ROMs"
miss=(); for t in git clang clang++ ld.lld llvm-strip llvm-objcopy llvm-nm cmake ninja make python3 curl patch mips-linux-gnu-ld; do command -v "$t" >/dev/null || miss+=("$t"); done
[ -f "$WORK/sysroot/.pronto" ] || command -v mmdebstrap >/dev/null || miss+=(mmdebstrap)
((${#miss[@]} == 0)) || fail "faltam: ${miss[*]} (veja a lista de pacotes em COMPILAR.md)"
eval "$(python3 -I tools/find_roms.py "$ROMS" "$SHA_S0" "$SHA_S1" "$SHA_S2")"
[ -n "${ROM_S0:-}" ] || fail "não achei Pokemon Stadium (Japan) em $ROMS"
[ -n "${ROM_S1:-}" ] || fail "não achei Pokemon Stadium (USA) (Rev 2) em $ROMS"
[ -n "${ROM_S2:-}" ] || fail "não achei Pokemon Stadium 2 (USA) em $ROMS"
echo "   ROMs conferidas"

step "2/7 Sysroot Debian 13 arm64"
bash scripts/setup-sysroot.sh "$WORK/sysroot"
export PORT_SYSROOT="$WORK/sysroot"

step "3/7 Kyujo Trilogy (${KYUJO_REV:0:7}) com os patches deste port"
if [ ! -d "$ROOT/.git" ]; then
  git init -q "$ROOT"; git -C "$ROOT" remote add origin "$KYUJO_URL"
fi
git -C "$ROOT" cat-file -e "$KYUJO_REV^{commit}" 2>/dev/null || git -C "$ROOT" fetch -q --depth 1 origin "$KYUJO_REV"
want="$(cat patches/*.patch | sha256sum | cut -c1-16)"
if [ "$(cat "$ROOT/.port-patches" 2>/dev/null || true)" != "$want" ]; then
  git -C "$ROOT" -c advice.detachedHead=false checkout -q -f --detach "$KYUJO_REV"
  git -C "$ROOT" clean -fdq games tools
  for p in patches/00*.patch; do git -C "$ROOT" apply --whitespace=nowarn "$HERE/$p"; echo "   $(basename "$p")"; done
  echo "$want" > "$ROOT/.port-patches"
fi

step "4/7 Microcódigos do RSP, lidos das suas ROMs"
progs="$(python3 -I tools/extract_microcode.py "$ROM_S1" "$ROM_S0" "$WORK/microcode")"
mapfile -t progs <<< "$progs"
python3 -I tools/rsp_aot.py "$WORK/microcode/rsp_aot_gen.inc" "${progs[@]}"
for g in Kyujo Kyujo0; do cp -u "$WORK/microcode/rsp_aot_gen.inc" "$ROOT/games/$g/src/rsp/"; done

step "5/7 Kyujo Trilogy para o computador (a primeira vez leva bastante tempo)"
# Prepara as fontes, o WebAssembly dos Stadium 0 e 1 e o C recompilado do Stadium 2, que a etapa seguinte reaproveita.
(cd "$ROOT" && KYUJO_JOBS="$JOBS" KYUJO_YES=1 bash ./build.sh linux --roms "$ROMS" --stadium-rev 2 < /dev/null)

step "6/7 Os três jogos para Linux aarch64"
W="$ROOT/.work"; G="$W/games"; K2="$G/kyujo2"; X="$HERE/toolchain"; SYS="$PORT_SYSROOT"
WABT="$W/kyujo-work/tools/src/wabt"; GLH="$ROOT/launcher/third_party/khronos"; SDLI="$SYS/usr/include/SDL2"
chmod +x "$X/clang-aarch64" "$X/cc_compile_only_aarch64.sh"
# Stadium 0 e 1: código gerado em -O2 e memória protegida por páginas (sem checagem a cada acesso)
export KYUJO_OPT=O2 KYUJO_GUARD=1 KYUJO_CORE_FLAGS="-mcpu=cortex-a35"
shell_aarch64() {        # pasta do jogo, wasm, saída
  python3 -I "$1/tools/native/build_shell.py" --wasm "$2" --wabt "$WABT" --out "$3" --front sdl --target linux --gpu \
    --cc "$X/cc_compile_only_aarch64.sh" --jobs "$JOBS" --sdl-include "$SDLI" --gl-headers "$GLH" "$SYS/usr/include/aarch64-linux-gnu" "$SYS/usr/include"
}
echo "   Pokémon Stadium"
KYUJO_DECOMP="$G/Kyujo/ext/decomp" KYUJO_ROM_VERSION=us_rev2 quiet kyujo-aarch64 \
  shell_aarch64 "$G/Kyujo" "$G/Kyujo/build/desktop_us_rev2-opt.wasm" "$G/Kyujo/build/shell-linux-aarch64_us_rev2"
echo "   Pokémon Stadium 0"
KYUJO_DECOMP="$G/Kyujo0/ext/decomp" quiet kyujo0-aarch64 \
  shell_aarch64 "$G/Kyujo0" "$G/Kyujo0/build/desktop-opt.wasm" "$G/Kyujo0/build/shell-linux-aarch64"
echo "   Pokémon Stadium 2"
RT="$K2/.work/N64ModernRuntime"; QP="$HERE/patches/n64modernruntime-screen-queue.patch"
git -C "$RT" apply --reverse --check "$QP" 2>/dev/null || git -C "$RT" apply "$QP"
quiet kyujo2-aarch64-cfg cmake -S "$K2" -B "$K2/build/native-linux-aarch64" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$X/aarch64-linux.cmake" \
  -DBUILD_RUNTIME_TRACE=ON -DKYUJO2_REVISION=Trilogy -DKYUJO_REFERENCE_ROM="$K2/other_projects/Pokemon Stadium (USA).z64" \
  -DCMAKE_BUILD_TYPE=Debug -DCMAKE_C_FLAGS_DEBUG="-O2 -g" -DCMAKE_CXX_FLAGS_DEBUG="-O2 -g" -DKYUJO2_GPU=ON \
  -DGLES_ROOT="$SYS/usr" -DSDL_ROOT="$SYS/usr" -DSDL_HEADERS="$SDLI" -DSDL_LIB="$SYS/usr/lib/aarch64-linux-gnu/libSDL2.so"
quiet kyujo2-aarch64 cmake --build "$K2/build/native-linux-aarch64" --target Kyujo2 -j"$JOBS"
echo "   menu e junção"
export TRILOGY_KYUJO_REVS=2
TRILOGY_LINUX_ARCH=-aarch64 quiet modules-aarch64 python3 -I "$ROOT/tools/build_modules.py" --root "$ROOT" --work "$W" linux
quiet trilogy-aarch64-cfg cmake -S "$ROOT/launcher" -B "$ROOT/build/trilogy-linux-aarch64" -G Ninja -DCMAKE_TOOLCHAIN_FILE="$X/aarch64-linux.cmake" \
  -DTRILOGY_MODULES="$ROOT/build/modules-linux-aarch64" -DTRILOGY_GLES_HEADERS="$GLH" -DTRILOGY_KYUJO_REV=2 -DBUILD_TESTING=OFF
quiet trilogy-aarch64 cmake --build "$ROOT/build/trilogy-linux-aarch64" --target KyujoTrilogy

step "7/7 Pacote para o console"
python3 -I tools/package.py --root "$ROOT" --sysroot "$SYS" --roms "$ROMS" --out "$HERE/dist"
echo
echo "Pronto: copie o conteúdo de dist/ para a pasta ports do cartão."
echo "Este pacote contém os jogos e código deles: é só para você. Não publique nem repasse."
