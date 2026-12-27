#!/bin/sh
# Como o tools/cc_compile_only.sh do Kyujo Trilogy, para aarch64: só compila; a junção é feita depois, com o menu
d=$(dirname "$0")
for a in "$@"; do [ "$a" = "-c" ] && exec "$d/clang-aarch64" "$@"; done
out=""; prev=""
for a in "$@"; do [ "$prev" = "-o" ] && out="$a"; prev="$a"; done
[ -n "$out" ] && : > "$out"
exit 0
