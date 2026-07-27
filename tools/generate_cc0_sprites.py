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

import struct
import zlib
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def rgba(hex_color: str) -> tuple[int, int, int, int]:
    value = hex_color.strip().lstrip("#")
    if len(value) == 6:
        value += "ff"
    return tuple(int(value[i : i + 2], 16) for i in range(0, 8, 2))


def write_png(path: Path, width: int, height: int, rects: list[tuple[int, int, int, int, str]]) -> None:
    pixels = bytearray([0, 0, 0, 0] * width * height)
    for x, y, w, h, color in rects:
        r, g, b, a = rgba(color)
        for yy in range(max(0, y), min(height, y + h)):
            for xx in range(max(0, x), min(width, x + w)):
                index = (yy * width + xx) * 4
                pixels[index : index + 4] = bytes((r, g, b, a))

    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)
        raw.extend(pixels[y * stride : (y + 1) * stride])

    path.parent.mkdir(parents=True, exist_ok=True)
    png = bytearray(b"\x89PNG\r\n\x1a\n")
    png.extend(chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)))
    png.extend(chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
    png.extend(chunk(b"IEND", b""))
    path.write_bytes(png)


def chunk(kind: bytes, data: bytes) -> bytes:
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def creature(eyes_open: bool) -> list[tuple[int, int, int, int, str]]:
    rects = [
        (18, 30, 28, 24, "#9ed9c6"),
        (14, 34, 36, 16, "#bfe6d4"),
        (20, 18, 24, 22, "#d7fff0"),
        (16, 14, 8, 8, "#bfe6d4"),
        (40, 14, 8, 8, "#bfe6d4"),
        (30, 34, 4, 2, "#14171d"),
        (13, 35, 4, 4, "#f49d9d"),
        (47, 35, 4, 4, "#f49d9d"),
        (20, 54, 8, 4, "#7dbfae"),
        (36, 54, 8, 4, "#7dbfae"),
    ]
    if eyes_open:
        rects.extend([(24, 25, 4, 4, "#14171d"), (36, 25, 4, 4, "#14171d")])
    else:
        rects.extend([(23, 27, 6, 2, "#14171d"), (35, 27, 6, 2, "#14171d")])
    return rects


def room() -> list[tuple[int, int, int, int, str]]:
    rects = [
        (0, 0, 320, 160, "#10151a"),
        (8, 10, 304, 120, "#151e24"),
        (8, 116, 304, 34, "#1b2a2d"),
        (8, 116, 304, 1, "#2b5555"),
        (14, 16, 292, 1, "#6fb7a8"),
        (14, 147, 292, 1, "#6fb7a8"),
        (14, 16, 1, 132, "#6fb7a8"),
        (305, 16, 1, 132, "#6fb7a8"),
    ]
    for x in range(24, 300, 32):
        rects.append((x, 116, 1, 34, "#2b5555"))
    for y in (22, 44, 66, 88):
        rects.append((16, y, 288, 1, "#20313a"))
    return rects


def icon_rects(kind: str) -> list[tuple[int, int, int, int, str]]:
    specs: dict[str, list[tuple[int, int, int, int, str]]] = {
        "status": [(3, 3, 10, 10, "#6fb7a8"), (5, 5, 6, 2, "#10151a"), (5, 9, 6, 2, "#10151a")],
        "feed": [(3, 9, 10, 3, "#f1c453"), (4, 6, 8, 3, "#f6dfa0"), (7, 3, 2, 3, "#d7fff0")],
        "play": [(4, 4, 3, 3, "#f49d9d"), (9, 4, 3, 3, "#9ca7d9"), (4, 9, 3, 3, "#f1c453"), (9, 9, 3, 3, "#6fb7a8")],
        "teach": [(3, 3, 10, 10, "#9ca7d9"), (5, 5, 6, 1, "#10151a"), (5, 8, 5, 1, "#10151a"), (5, 11, 4, 1, "#10151a")],
        "talk": [(3, 4, 10, 7, "#d7fff0"), (5, 11, 3, 2, "#d7fff0"), (5, 6, 6, 1, "#10151a"), (5, 8, 4, 1, "#10151a")],
        "care": [(5, 4, 2, 2, "#f49d9d"), (9, 4, 2, 2, "#f49d9d"), (4, 6, 8, 2, "#f49d9d"), (5, 8, 6, 2, "#f49d9d"), (6, 10, 4, 2, "#f49d9d")],
        "discipline": [(7, 2, 2, 12, "#f1c453"), (3, 7, 10, 2, "#f1c453"), (5, 5, 6, 1, "#10151a"), (5, 10, 6, 1, "#10151a"), (5, 5, 1, 6, "#10151a"), (10, 5, 1, 6, "#10151a")],
        "observe": [(2, 6, 12, 4, "#d7fff0"), (5, 4, 6, 8, "#d7fff0"), (7, 6, 2, 4, "#10151a")],
        "archive": [(3, 4, 10, 9, "#f6dfa0"), (4, 3, 8, 2, "#f1c453"), (5, 7, 6, 1, "#10151a"), (5, 10, 5, 1, "#10151a")],
        "door": [(4, 2, 8, 12, "#3d2f49"), (10, 8, 1, 1, "#f1c453")],
        "menu": [(3, 4, 10, 2, "#d7fff0"), (3, 7, 10, 2, "#d7fff0"), (3, 10, 10, 2, "#d7fff0")],
        "save": [(3, 3, 10, 10, "#6fb7a8"), (5, 3, 5, 3, "#10151a"), (5, 9, 6, 4, "#d7fff0")],
        "load": [(3, 5, 10, 8, "#9ca7d9"), (4, 3, 5, 3, "#c4caed"), (7, 7, 2, 4, "#10151a"), (5, 9, 6, 2, "#10151a")],
        "lang": [(2, 3, 12, 10, "#d7fff0"), (4, 5, 4, 1, "#10151a"), (4, 7, 5, 1, "#10151a"), (9, 9, 3, 1, "#10151a"), (10, 6, 1, 6, "#10151a")],
        "debug": [(4, 4, 8, 8, "#f49d9d"), (6, 2, 1, 3, "#f49d9d"), (9, 2, 1, 3, "#f49d9d"), (6, 7, 1, 1, "#10151a"), (9, 7, 1, 1, "#10151a"), (7, 10, 2, 1, "#10151a")],
    }
    return specs[kind]


def scale_rects(rects: list[tuple[int, int, int, int, str]], scale: float) -> list[tuple[int, int, int, int, str]]:
    return [
        (
            round(x * scale),
            round(y * scale),
            max(1, round(w * scale)),
            max(1, round(h * scale)),
            color,
        )
        for x, y, w, h, color in rects
    ]


def main() -> int:
    write_png(ROOT / "art/creature/mimotchi_idle.png", 64, 64, creature(True))
    write_png(ROOT / "art/creature/mimotchi_blink.png", 64, 64, creature(False))
    write_png(ROOT / "art/room/room_base.png", 320, 160, room())
    write_png(ROOT / "art/room/door_closed.png", 32, 64, [
        (5, 5, 22, 54, "#2f2437"),
        (8, 9, 16, 46, "#3d2f49"),
        (21, 31, 3, 3, "#f1c453"),
        (4, 58, 24, 3, "#171019"),
    ])
    write_png(ROOT / "art/room/props_base.png", 96, 32, [
        (5, 21, 18, 6, "#8fd6c8"),
        (9, 15, 10, 6, "#6fb7a8"),
        (34, 19, 21, 8, "#f1c453"),
        (38, 16, 13, 3, "#f6dfa0"),
        (68, 11, 17, 16, "#9ca7d9"),
        (72, 7, 9, 4, "#c4caed"),
    ])
    icon_base = [
        (0, 0, 128, 128, "#10151a"),
        (14, 14, 100, 4, "#6fb7a8"), (14, 110, 100, 4, "#6fb7a8"),
        (14, 14, 4, 100, "#6fb7a8"), (110, 14, 4, 100, "#6fb7a8"),
        (42, 60, 44, 38, "#9ed9c6"), (34, 66, 60, 24, "#bfe6d4"),
        (44, 34, 40, 36, "#d7fff0"), (36, 26, 14, 14, "#bfe6d4"),
        (78, 26, 14, 14, "#bfe6d4"), (52, 48, 7, 7, "#14171d"),
        (70, 48, 7, 7, "#14171d"), (61, 64, 8, 4, "#14171d"),
    ]
    for size in (128, 144, 180, 256, 512):
        suffix = "" if size == 128 else f"_{size}"
        write_png(ROOT / f"art/icon/mimotchi_icon{suffix}.png", size, size, scale_rects(icon_base, size / 128))
    for name in ("status", "feed", "play", "teach", "talk", "care", "discipline", "observe", "archive", "door", "menu", "save", "load", "lang", "debug"):
        write_png(ROOT / f"art/ui/actions/{name}.png", 16, 16, icon_rects(name))
    print("Generated CC0 runtime PNG sprites.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
