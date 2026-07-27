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

signal state_changed
signal phase_changed(old_phase, new_phase)

const BUILD_VERSION := "0.1.0"

var schema_version := 1
var game: Dictionary = {}
var creature: Dictionary = {}
var memory: Dictionary = {}
var generation: Dictionary = {}
var settings: Dictionary = {}
var narrative: Dictionary = {}
var flags: Dictionary = {}

func new_game() -> void:
	var seed := int(Time.get_unix_time_from_system()) % 10000000
	game = {
		"project_id": DataRegistry.config.get("project_id", "project_n1"),
		"build_version": BUILD_VERSION,
		"seed": seed
	}
	GameClock.bootstrap({})
	creature = _default_creature()
	memory = _default_memory()
	generation = {
		"index": 1,
		"ancestor_id": null,
		"inherited_rules": [],
		"legacy_objects": []
	}
	settings = {
		"locale": DataRegistry.config.get("default_locale", "ca"),
		# Fals fins que la persona tria idioma explícitament a la primera
		# arrencada. Serveix per no tornar-li a preguntar mai més.
		"locale_chosen": false,
		"audio_muted": false,
		"tutorial_seen": false,
		"reduced_motion": false,
		"intensity_mode": "standard"
	}
	narrative = {
		"pending_callbacks": [],
		"fired_callbacks": [],
		"seen_events": [],
		"completed_events": [],
		"seen_behaviours": [],
		"last_minigame_id": "",
		"minigame_counts": {},
		"phase_flags": {},
		"last_event_id": "",
		"last_outcome_key": "ui.welcome"
	}
	flags = {}
	RNGService.set_seed(seed)
	state_changed.emit()

func load_from_save(save_data: Dictionary) -> void:
	schema_version = int(save_data.get("schema_version", 1))
	game = save_data.get("game", {})
	GameClock.apply_loaded(save_data.get("clock", {}))
	creature = _merge_dict(_default_creature(), save_data.get("creature", {}))
	_refresh_phase_from_growth()
	memory = _merge_dict(_default_memory(), save_data.get("memory", {}))
	generation = save_data.get("generation", {})
	settings = _merge_dict({
		"locale": "ca",
		"locale_chosen": false,
		"audio_muted": false,
		"tutorial_seen": false,
		"reduced_motion": false,
		"intensity_mode": "standard"
	}, save_data.get("settings", {}))
	narrative = _merge_dict({
		"pending_callbacks": [],
		"fired_callbacks": [],
		"seen_events": [],
		"completed_events": [],
		"seen_behaviours": [],
		"last_minigame_id": "",
		"minigame_counts": {},
		"phase_flags": {},
		"last_event_id": "",
		"last_outcome_key": "ui.loaded"
	}, save_data.get("narrative", {}))
	flags = save_data.get("flags", {})
	RNGService.set_seed(int(game.get("seed", 1)))
	state_changed.emit()

func to_save_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"game": game,
		"clock": GameClock.to_dict(),
		"creature": creature,
		"memory": memory,
		"generation": generation,
		"settings": settings,
		"narrative": narrative,
		"flags": flags
	}

func get_phase() -> String:
	return str(creature.get("phase", "dependency"))

func set_phase(new_phase: String) -> void:
	var old_phase := get_phase()
	if old_phase == new_phase:
		return
	creature["phase"] = new_phase
	phase_changed.emit(old_phase, new_phase)
	state_changed.emit()

func add_age_days(days: int) -> void:
	creature["age_days"] = max(1, int(creature.get("age_days", 1)) + days)
	_refresh_phase_from_growth()
	state_changed.emit()

func get_state_value(key: String) -> float:
	return float(creature.get("state", {}).get(key, 0.0))

func apply_state_deltas(deltas: Dictionary) -> void:
	var state: Dictionary = creature.get("state", {})
	for key in deltas.keys():
		state[key] = clamp(float(state.get(key, 0.0)) + float(deltas[key]), 0.0, 100.0)
	creature["state"] = state
	_refresh_phase_from_growth()
	state_changed.emit()

func get_phase_label_key() -> String:
	return "phase.%s" % get_phase()

func next_episode_id() -> String:
	return "ep_%06d" % (memory.get("episodes", []).size() + 1)

func add_episode(episode: Dictionary) -> void:
	memory["episodes"].append(episode)
	state_changed.emit()

func remember_phrase(phrase_key: String, source_episode_id: String, can_invert := true) -> void:
	for phrase in memory.get("phrases", []):
		if phrase.get("phrase_key", "") == phrase_key:
			phrase["times_heard"] = int(phrase.get("times_heard", 0)) + 1
			return
	memory["phrases"].append({
		"phrase_key": phrase_key,
		"source_episode_id": source_episode_id,
		"times_heard": 1,
		"can_invert": can_invert
	})

func get_rule_entry(rule_id: String) -> Dictionary:
	return memory.get("learned_rules", {}).get(rule_id, {})

func set_rule_entry(rule_id: String, entry: Dictionary) -> void:
	memory["learned_rules"][rule_id] = entry
	state_changed.emit()

func get_rule_strength(rule_id: String) -> float:
	return float(get_rule_entry(rule_id).get("strength", 0.0))

func add_pending_callback(callback_id: String, source_episode_id: String) -> void:
	for pending in narrative.get("pending_callbacks", []):
		if pending.get("id", "") == callback_id and pending.get("source_episode_id", "") == source_episode_id:
			return
	narrative["pending_callbacks"].append({
		"id": callback_id,
		"source_episode_id": source_episode_id,
		"created_unix": GameClock.now_unix()
	})

func mark_callback_fired(callback_id: String) -> void:
	narrative["fired_callbacks"].append({
		"id": callback_id,
		"fired_unix": GameClock.now_unix()
	})
	narrative["pending_callbacks"] = narrative.get("pending_callbacks", []).filter(
		func(item): return item.get("id", "") != callback_id
	)

func _default_creature() -> Dictionary:
	return {
		"id": "N0001",
		"name": "Mimotchi",
		"phase": "arrival",
		"age_days": 1,
		"state": {
			"hunger": 44,
			"energy": 72,
			"comfort": 54,
			"stimulation": 32,
			"health": 88,
			"trust": 28,
			"attachment": 36,
			"autonomy": 8,
			"fear": 18,
			"resentment": 0,
			"curiosity": 46,
			"openness": 12,
			"reciprocity": 10,
			"repair_confidence": 8
		}
	}

func _default_memory() -> Dictionary:
	return {
		"episodes": [],
		"learned_rules": {},
		"phrases": [],
		"promises": [],
		"consequences": []
	}

func _refresh_phase_from_growth() -> void:
	var day := int(creature.get("age_days", 1))
	var autonomy := get_state_value("autonomy")
	var new_phase := "arrival"
	if day >= 14 or autonomy >= 66.0:
		new_phase = "autonomy"
	elif day >= 9 or autonomy >= 48.0:
		new_phase = "questioning"
	elif day >= 6 or autonomy >= 34.0:
		new_phase = "imitation"
	elif day >= 2:
		new_phase = "dependency"
	var old_phase := get_phase()
	if old_phase != new_phase:
		creature["phase"] = new_phase
		phase_changed.emit(old_phase, new_phase)

func _merge_dict(base: Dictionary, extra: Dictionary) -> Dictionary:
	var merged := base.duplicate(true)
	for key in extra.keys():
		if typeof(extra[key]) == TYPE_DICTIONARY and typeof(merged.get(key)) == TYPE_DICTIONARY:
			merged[key] = _merge_dict(merged[key], extra[key])
		else:
			merged[key] = extra[key]
	return merged
