#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Lê das SUAS ROMs os cinco microcódigos do RSP que o port converte em código nativo (rsp_aot.py).

Uso: extract_microcode.py "Pokemon Stadium (USA) (Rev 2).z64" "Pokemon Stadium (Japan).z64" PASTA
Os arquivos gerados são dados do jogo: ficam só no seu computador, nunca devem ser publicados."""
import os
import sys

# nome, ROM (0 = Stadium USA Rev 2, 1 = Stadium Japan), posição na ROM, tamanho, posição na IMEM
PROGRAMS = (
    ("s1audio", 0, 0x68160, 0xC60, 0x080),      # som do Stadium
    ("s1gbcolor", 0, 0xA9310, 0x9E4, 0x000),    # GB Tower do Stadium, tela colorida
    ("s1gbbw", 0, 0xA9DB0, 0xA40, 0x000),       # GB Tower do Stadium, preto e branco
    ("s0gba", 1, 0x9F278, 0xDF8, 0x000),        # GB Tower do Stadium 0
    ("s0gbb", 1, 0xA0070, 0xE38, 0x000),
)

def read_rom(path):
    d = bytearray(open(path, "rb").read())
    if d[:2] == b"\x37\x80": d[0::2], d[1::2] = d[1::2], d[0::2]                                  # .v64
    elif d[:2] == b"\x40\x12":
        for i in range(0, len(d), 4): d[i:i + 4] = d[i:i + 4][::-1]                               # .n64
    return bytes(d)

roms, out = [read_rom(p) for p in sys.argv[1:3]], sys.argv[3]
os.makedirs(out, exist_ok=True)
for name, rom, offset, size, imem in PROGRAMS:
    image = bytearray(4096)
    image[imem:imem + size] = roms[rom][offset:offset + size]
    path = os.path.join(out, name + ".bin")
    open(path, "wb").write(image)
    print("%s:%s:0x%X:0x%X" % (name, path, imem, imem + size))
