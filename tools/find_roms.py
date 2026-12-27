#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Acha as três ROMs de N64 pelo SHA-1 (.z64, .n64 ou .v64). Uso: find_roms.py PASTA SHA_S0 SHA_S1 SHA_S2 -> ROM_S0=... ROM_S1=... ROM_S2=..."""
import hashlib
import os
import shlex
import sys


def z64(path):
    d = bytearray(open(path, "rb").read())
    if d[:2] == b"\x37\x80": d[0::2], d[1::2] = d[1::2], d[0::2]
    elif d[:2] == b"\x40\x12":
        for i in range(0, len(d), 4): d[i:i + 4] = d[i:i + 4][::-1]
    return d


def find(folder, sums):
    found = {}
    for base, _, names in sorted(os.walk(folder)):
        for n in sorted(names):
            p = os.path.join(base, n)
            if n.lower().endswith((".z64", ".n64", ".v64")) and os.path.getsize(p) in (16 << 20, 32 << 20, 64 << 20):
                s = hashlib.sha1(z64(p)).hexdigest()
                if s in sums: found.setdefault(sums.index(s), p)
    return found


if __name__ == "__main__":
    for i, p in sorted(find(sys.argv[1], sys.argv[2:5]).items()): print("ROM_S%d=%s" % (i, shlex.quote(p)))
