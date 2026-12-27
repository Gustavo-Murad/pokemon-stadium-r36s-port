#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Baixa um sysroot Debian 13 (trixie) arm64: a base dos sistemas testados. Não precisa de root.
# Uso: scripts/setup-sysroot.sh PASTA
set -euo pipefail
D="${1:?informe a pasta do sysroot}"
[ -f "$D/.pronto" ] && { echo "sysroot já existe: $D"; exit 0; }
command -v mmdebstrap >/dev/null || { echo "Falta o mmdebstrap: sudo apt install mmdebstrap debian-archive-keyring" >&2; exit 1; }
KEY=/usr/share/keyrings/debian-archive-keyring.gpg
[ -f "$KEY" ] || { echo "Falta o debian-archive-keyring: sudo apt install debian-archive-keyring" >&2; exit 1; }
[ ! -e "$D" ] || [ -z "$(ls -A "$D")" ] || { echo "$D já tem arquivos e não está completo: escolha outra pasta ou esvazie esta" >&2; exit 1; }
mkdir -p "$(dirname "$D")"
T="$(mktemp -d)"; trap 'rm -f "$T/sysroot.tar"; rmdir "$T"' EXIT
mmdebstrap --mode=unshare --variant=extract --architectures=arm64 --keyring="$KEY" \
  --include=libc6-dev,linux-libc-dev,libstdc++-14-dev,libgcc-14-dev,libatomic1,libsdl2-dev,libgles-dev,libegl-dev,zlib1g-dev \
  trixie "$T/sysroot.tar" http://deb.debian.org/debian
mkdir -p "$D"; tar -xf "$T/sysroot.tar" -C "$D" --exclude='./dev/*' --no-same-owner
# Debian 13: /lib é um link para /usr/lib; o variant "extract" pode não criá-lo
[ -e "$D/lib" ] || ln -s usr/lib "$D/lib"
[ -f "$D/usr/include/SDL2/SDL.h" ] && [ -e "$D/usr/lib/aarch64-linux-gnu/libc.so" ] || { echo "sysroot incompleto" >&2; exit 1; }
touch "$D/.pronto"; echo "sysroot pronto: $D"
