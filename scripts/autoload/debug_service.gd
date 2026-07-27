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

func jump_to_autonomy() -> void:
	var state: Dictionary = GameState.creature.get("state", {})
	state["autonomy"] = maxf(70.0, float(state.get("autonomy", 0.0)))
	GameState.creature["state"] = state
	GameState.set_phase("autonomy")
	GameState.state_changed.emit()

func add_demo_rule_strength(rule_id: String, amount: float) -> void:
	var episode := {
		"id": GameState.next_episode_id(),
		"event_id": "debug_rule_injection",
		"game_day": int(GameState.creature.get("age_days", 1)),
		"period": GameClock.get_period(),
		"player_choice_id": "debug",
		"player_reason_id": "",
		"rule_evidence": {rule_id: amount},
		"tags": ["debug"],
		"quotable": false
	}
	GameState.add_episode(episode)
	RuleLearner.absorb_episode(episode)
	SaveManager.save_game(GameState.to_save_dict())
