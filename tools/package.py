#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Monta dist/: "Pokemon Stadium Trilogy.sh" + pasta "pokestadium", com as ROMs do usuário e a configuração inicial. Uso pessoal: não publicar."""
import argparse
import os
import shutil
import subprocess
from pathlib import Path

import importlib.util

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("find_roms", HERE / "find_roms.py")
find_roms = importlib.util.module_from_spec(spec); spec.loader.exec_module(find_roms)
SUMS = ["8bc8d2ff7df25b26bd0c353d2adfe83e4e3a7a87", "0d3b1d740c6ee6da6923550bf24ad827262fd8c0", "d8343e69a7dc63b869cf6361d87cde64444281d3"]
KEYS = ["rom_kyujo0", "rom_kyujo", "rom_kyujo2"]
# cartuchos aceitos, pela ordem em que ocupam as portas 1 a 4: (nome no cabeçalho, código japonês?)
ORDER = [("POKEMON RED", False), ("PM_CRYSTAL", None), ("POKEMON BLUE", False), ("POKEMON GREEN", None), ("POKEMON YELLOW", None),
         ("POKEMON_GLD", None), ("POKEMON_SLV", None), ("POKEMON RED", True), ("POKEMON BLUE", True)]


def put(src, dst):
    """Copia só o conteúdo e substitui o anterior: ROMs e bibliotecas podem vir como somente leitura."""
    dst.unlink(missing_ok=True)
    shutil.copyfile(src, dst)


def cartridge(path):
    with open(path, "rb") as f: h = f.read(0x150)
    title = h[0x134:0x143].split(b"\0")[0].decode("ascii", "replace")
    for rank, (name, jp) in enumerate(ORDER):
        if title.startswith(name) and (jp is None or jp == (h[0x14A] == 0)): return rank
    return None


ap = argparse.ArgumentParser()
for o in ("root", "sysroot", "roms", "out"): ap.add_argument("--" + o, required=True, type=Path)
a = ap.parse_args()
game = a.out / "pokestadium"
saves = [p for p in (game / "saves", game / "trilogy.cfg") if p.exists()] + list((game / "roms").glob("*.sav"))
if saves: raise SystemExit("package: %s já tem saves ou configuração; guarde-os e use outra pasta" % a.out)
for d in ("roms", "lib", "licenses"): (game / d).mkdir(parents=True, exist_ok=True)

put(HERE.parent / "launcher" / "Pokemon Stadium Trilogy.sh", a.out / "Pokemon Stadium Trilogy.sh")
for n in ("exitwatch.py", "LEIA-ME.txt"): put(HERE.parent / "launcher" / n, game / n)
subprocess.run(["llvm-strip", "--strip-debug", "-o", str(game / "KyujoTrilogy"), str(a.root / "build/trilogy-linux-aarch64/KyujoTrilogy")], check=True)
put(os.path.realpath(a.sysroot / "usr/lib/aarch64-linux-gnu/libatomic.so.1"), game / "lib/libatomic.so.1")
for n in ("LICENSE", "NOTICE.md", "THIRD-PARTY.md"): put(a.root / n, game / "licenses" / ("KyujoTrilogy-" + n))
upstream = a.root / "dist/KyujoTrilogy-Linux/licenses"
if upstream.is_dir():
    for p in upstream.iterdir(): put(p, game / "licenses" / p.name)

cfg = ["# Pokemon Stadium Trilogy settings"]
base = "/roms/ports/pokestadium/roms/"          # o iniciador corrige o começo do caminho (/roms ou /roms2)
for i, p in sorted(find_roms.find(a.roms, SUMS).items()):
    name = Path(p).stem + ".z64"
    (game / "roms" / name).unlink(missing_ok=True); (game / "roms" / name).write_bytes(find_roms.z64(p)); cfg.append("%s=%s%s" % (KEYS[i], base, name))
cfg += ["rom_dir=" + base.rstrip("/"), "fullscreen=1", "last_game=kyujo", "searched_home=1", "game_widescreen=1", "game_scale_style=0", "game_volume=100",
        "wide_default=1"]
paks = {}
for p in sorted(q for q in a.roms.rglob("*") if q.suffix.lower() in (".gb", ".gbc")):
    rank = cartridge(p)
    if rank is None: continue
    put(p, game / "roms" / p.name); paks.setdefault(rank, p.name)
if paks:
    cfg.append("pak_setup_done=1")
    for port, rank in enumerate(sorted(paks)[:4], 1):
        cfg += ["pak%d_rom=%s%s" % (port, base, paks[rank]), "pak%d_save=" % port]; print("   porta %d: %s" % (port, paks[rank]))
(game / "trilogy.cfg.padrao").write_text("\n".join(cfg) + "\n")
for p in (a.out / "Pokemon Stadium Trilogy.sh", game / "KyujoTrilogy", game / "exitwatch.py"): p.chmod(0o755)
print("   pacote em %s" % a.out)
