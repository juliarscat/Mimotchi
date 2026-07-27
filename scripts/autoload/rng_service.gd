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

extends Node

var rng := RandomNumberGenerator.new()

func set_seed(seed_value: int) -> void:
	rng.seed = seed_value

func pick(items: Array):
	if items.is_empty():
		return null
	return items[rng.randi_range(0, items.size() - 1)]

func rollf() -> float:
	return rng.randf()
