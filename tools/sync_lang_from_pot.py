# SPDX-FileCopyrightText: 2026 Júlia Rosell Saldaña
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Mimotchi
# Copyright (C) 2026 Júlia Rosell Saldaña
#
# Aquest programa és programari lliure: el podeu redistribuir i modificar
# segons els termes de la Llicència Pública General de GNU, versió 3 o
# posterior, publicada per la Free Software Foundation. Es distribueix
# amb l'esperança que sigui útil, però SENSE CAP GARANTIA. Vegeu COPYING.

from __future__ import annotations

import argparse
import json
from collections import OrderedDict
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
LANG = ROOT / "LANG"
POT = LANG / "mimotchi.ca.pot"


def parse_catalog(path: Path) -> OrderedDict[str, str]:
    messages: OrderedDict[str, str] = OrderedDict()
    msgid = ""
    msgstr = ""
    section = ""

    def finish() -> None:
        if msgid:
            messages[msgid] = msgstr

    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("msgid "):
            finish()
            msgid = _po_string(line[6:])
            msgstr = ""
            section = "msgid"
        elif line.startswith("msgstr "):
            msgstr = _po_string(line[7:])
            section = "msgstr"
        elif line.startswith('"'):
            if section == "msgid":
                msgid += _po_string(line)
            elif section == "msgstr":
                msgstr += _po_string(line)
    finish()
    messages.pop("", None)
    return messages


def write_catalog(path: Path, locale: str, messages: OrderedDict[str, str]) -> None:
    lines = [
        'msgid ""',
        'msgstr ""',
        '"Project-Id-Version: Mimotchi 0.1.0\\n"',
        f'"Language: {locale}\\n"',
        '"Content-Type: text/plain; charset=UTF-8\\n"',
        "",
    ]
    for key, value in messages.items():
        lines.append(f"msgid {_po_quote(key)}")
        lines.append(f"msgstr {_po_quote(value)}")
        lines.append("")
    path.write_text("\n".join(lines), encoding="utf-8")


def sync_file(path: Path, base: OrderedDict[str, str], check: bool) -> list[str]:
    locale = path.stem
    current = parse_catalog(path) if path.exists() else OrderedDict()
    missing = [key for key in base if key not in current]
    errors: list[str] = []

    if check:
        if missing:
            errors.append(f"{path.name} is missing: {', '.join(missing)}")
        return errors

    output: OrderedDict[str, str] = OrderedDict()
    for key, catalan_text in base.items():
        if key in current:
            output[key] = current[key]
        elif locale == "ca":
            output[key] = catalan_text
        else:
            output[key] = ""
    write_catalog(path, locale, output)
    return errors


def _po_string(value: str) -> str:
    return json.loads(value.strip())


def _po_quote(value: str) -> str:
    return json.dumps(value, ensure_ascii=False)


def main() -> int:
    parser = argparse.ArgumentParser(description="Sync LANG/*.po from the Catalan POT base.")
    parser.add_argument("--check", action="store_true", help="Only report missing keys.")
    parser.add_argument("po_files", nargs="*", help="Specific PO files to sync. Defaults to LANG/*.po.")
    args = parser.parse_args()

    base = parse_catalog(POT)
    targets = [Path(item) for item in args.po_files] or sorted(LANG.glob("*.po"))
    errors: list[str] = []
    for target in targets:
        errors.extend(sync_file(target, base, args.check))

    if errors:
        for error in errors:
            print(f"ERROR: {error}")
        return 1
    print("LANG catalogs are synchronized with mimotchi.ca.pot.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
