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

signal absence_simulated(summary_id)

const MIN_OFFLINE_SECONDS := 21600
const MAX_OFFLINE_AGE_DAYS_PER_LOAD := 3

func apply_elapsed() -> Dictionary:
	var now := GameClock.now_unix()
	var elapsed: int = maxi(0, now - GameClock.last_simulated_unix)
	if elapsed < MIN_OFFLINE_SECONDS:
		GameClock.mark_seen()
		return {}

	var hours := int(elapsed / 3600)
	var elapsed_days := mini(int(elapsed / 86400), MAX_OFFLINE_AGE_DAYS_PER_LOAD)
	if elapsed_days > 0:
		GameState.add_age_days(elapsed_days)
		MemorySystem.mark_due_promises_after_absence()
	var hunger_delta: float = minf(18.0, float(hours) * 1.5)
	GameState.apply_state_deltas({
		"hunger": hunger_delta,
		"energy": 4,
		"comfort": -3,
		"autonomy": 2
	})

	# Fins aquí només s'han mogut necessitats. El que segueix és el que
	# converteix l'absència en una cosa de la qual Mimotchi pot aprendre:
	# no quantes hores han passat, sinó què han significat.
	var episode := AbsenceInterpreter.interpret_return(elapsed)
	var interpretation := ""
	var reaction_key := "absence.summary"
	if not episode.is_empty():
		RuleLearner.absorb_episode(episode)
		interpretation = str(episode.get("absence", {}).get("interpretation", ""))
		reaction_key = str(episode.get("choice_key", reaction_key))

	GameClock.mark_simulated(now)
	absence_simulated.emit("absence_%d" % now)
	return {
		"summary_id": "absence_%d" % now,
		"hours": hours,
		"days": elapsed_days,
		"interpretation": interpretation,
		"episode_id": str(episode.get("id", "")),
		"summary_key": reaction_key
	}
