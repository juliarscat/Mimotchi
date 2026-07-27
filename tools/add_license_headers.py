#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Júlia Rosell Saldaña
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Mimotchi
# Copyright (C) 2026 Júlia Rosell Saldaña
"""Posa la capçalera d'autoria i llicència a tot el codi font.

És idempotent: si el fitxer ja té una línia SPDX, no el toca. Es pot executar
tantes vegades com calgui i abans de cada publicació.

Es fa servir el format SPDX perquè és el que llegeixen les eines automàtiques
d'auditoria de llicències (REUSE, FOSSology, els escàners de GitHub). Una
capçalera en prosa és bonica i invisible per a una màquina.

Ús:
    python tools/add_license_headers.py [ruta]
    python tools/add_license_headers.py --check [ruta]
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

AUTHOR = "Júlia Rosell Saldaña"
YEAR = "2026"
PROJECT = "Mimotchi"

# El codi va amb GPL; el contingut, amb CC BY-SA. Vegeu LICENSE.md.
CODE_LICENSE = "GPL-3.0-or-later"

# El caràcter de comentari NO és el mateix a tot arreu: GDShader és sintaxi
# tipus C i rebutja les línies que comencen amb '#'. Posar-hi la capçalera
# equivocada no dona un avís: impedeix que el shader compili.
COMMENT_BY_SUFFIX = {
    ".gd": "#",
    ".py": "#",
    ".gdshader": "//",
    ".glsl": "//",
}
SKIP_DIRS = {".git", ".godot", ".import", "build", "builds", "__pycache__"}


def header_lines(comment: str) -> list[str]:
    return [
        f"{comment} SPDX-FileCopyrightText: {YEAR} {AUTHOR}",
        f"{comment} SPDX-License-Identifier: {CODE_LICENSE}",
        f"{comment}",
        f"{comment} {PROJECT}",
        f"{comment} Copyright (C) {YEAR} {AUTHOR}",
        f"{comment}",
        f"{comment} Aquest programa és programari lliure: el podeu redistribuir i modificar",
        f"{comment} segons els termes de la Llicència Pública General de GNU, versió 3 o",
        f"{comment} posterior, publicada per la Free Software Foundation. Es distribueix",
        f"{comment} amb l'esperança que sigui útil, però SENSE CAP GARANTIA. Vegeu COPYING.",
    ]


def has_header(text: str) -> bool:
    """Mira només les primeres línies: una menció a SPDX enmig d'un fitxer
    (per exemple en un comentari explicatiu) no és una capçalera."""
    return any("SPDX-License-Identifier" in line for line in text.split("\n")[:15])


def apply(path: Path) -> bool:
    text = path.read_text(encoding="utf-8")
    if has_header(text):
        return False

    comment = COMMENT_BY_SUFFIX[path.suffix]
    lines = text.split("\n")
    header = header_lines(comment)

    # Un shebang ha de continuar sent la primera línia del fitxer.
    if lines and lines[0].startswith("#!"):
        new = [lines[0]] + header + lines[1:]
    else:
        new = header + [""] + lines

    path.write_text("\n".join(new), encoding="utf-8")
    return True


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("root", nargs="?", default=".")
    parser.add_argument("--check", action="store_true",
                        help="No escriu res; falla si algun fitxer no té capçalera.")
    args = parser.parse_args()

    root = Path(args.root).resolve()
    missing: list[Path] = []
    changed = 0
    total = 0

    for path in sorted(root.rglob("*")):
        if not path.is_file() or path.suffix not in COMMENT_BY_SUFFIX:
            continue
        if set(path.relative_to(root).parts) & SKIP_DIRS:
            continue
        total += 1
        if args.check:
            if not has_header(path.read_text(encoding="utf-8")):
                missing.append(path.relative_to(root))
        elif apply(path):
            changed += 1
            print(f"  + {path.relative_to(root)}")

    if args.check:
        if missing:
            print("FALTEN CAPÇALERES DE LLICÈNCIA:")
            for item in missing:
                print(f"  - {item}")
            return 1
        print(f"Capçaleres correctes: {total} fitxers de codi.")
        return 0

    print(f"\n{changed} fitxers modificats de {total} fitxers de codi.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
