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

signal data_loaded
signal data_error(message)

var config: Dictionary = {}
var events: Array = []
var behaviours: Array = []
var minigames: Array = []
var rules: Array = []
var callbacks: Array = []
var endings: Array = []

var events_by_id: Dictionary = {}
var behaviours_by_id: Dictionary = {}
var minigames_by_id: Dictionary = {}
var rules_by_id: Dictionary = {}
var callbacks_by_id: Dictionary = {}
var endings_by_id: Dictionary = {}

func _ready() -> void:
	reload()

func reload() -> bool:
	config = _load_json_dict("res://data/config/game_config.json")
	events = _load_json_dict("res://data/events/events.json").get("events", [])
	behaviours = _load_json_dict("res://data/behaviours/behaviours.json").get("behaviours", [])
	minigames = _load_json_dict("res://data/minigames/minigames.json").get("minigames", [])
	rules = _load_json_dict("res://data/rules/learned_rules.json").get("rules", [])
	callbacks = _load_json_dict("res://data/callbacks/callbacks.json").get("callbacks", [])
	endings = _load_json_dict("res://data/endings/endings.json").get("endings", [])

	events_by_id = _index_by_id(events)
	behaviours_by_id = _index_by_id(behaviours)
	minigames_by_id = _index_by_id(minigames)
	rules_by_id = _index_by_id(rules)
	callbacks_by_id = _index_by_id(callbacks)
	endings_by_id = _index_by_id(endings)

	var ok := validate_references()
	data_loaded.emit()
	return ok

func get_event(event_id: String) -> Dictionary:
	return events_by_id.get(event_id, {})

func get_choice(event_id: String, choice_id: String) -> Dictionary:
	for choice in get_event(event_id).get("choices", []):
		if str(choice.get("id", "")) == choice_id:
			return choice
	return {}

func get_rule(rule_id: String) -> Dictionary:
	return rules_by_id.get(rule_id, {})

func get_behaviour(behaviour_id: String) -> Dictionary:
	return behaviours_by_id.get(behaviour_id, {})

func get_minigame(minigame_id: String) -> Dictionary:
	return minigames_by_id.get(minigame_id, {})

func get_callback(callback_id: String) -> Dictionary:
	return callbacks_by_id.get(callback_id, {})

func phase_index(phase: String) -> int:
	var order: Array = config.get("phase_order", [])
	return order.find(phase)

func validate_references() -> bool:
	var ok := true
	for event in events:
		for choice in event.get("choices", []):
			for rule_id in choice.get("rule_evidence", {}).keys():
				if not rules_by_id.has(rule_id):
					ok = false
					data_error.emit("Choice %s references missing rule %s" % [choice.get("id", ""), rule_id])
			for callback_id in choice.get("callbacks", []):
				if not callbacks_by_id.has(callback_id):
					ok = false
					data_error.emit("Choice %s references missing callback %s" % [choice.get("id", ""), callback_id])
	for behaviour in behaviours:
		var rule_id := str(behaviour.get("rule_id", ""))
		if not rule_id.is_empty() and not rules_by_id.has(rule_id):
			ok = false
			data_error.emit("Behaviour %s references missing rule %s" % [behaviour.get("id", ""), rule_id])
	for minigame in minigames:
		for evidence_key in ["success_rule_evidence", "failure_rule_evidence"]:
			for rule_id in minigame.get(evidence_key, {}).keys():
				if not rules_by_id.has(rule_id):
					ok = false
					data_error.emit("Minigame %s references missing rule %s" % [minigame.get("id", ""), rule_id])
	return ok

func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		data_error.emit("Missing JSON: %s" % path)
		return {}

	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		data_error.emit("Invalid JSON object: %s" % path)
		return {}
	return parsed

func _index_by_id(items: Array) -> Dictionary:
	var indexed := {}
	for item in items:
		var id := str(item.get("id", ""))
		if not id.is_empty():
			indexed[id] = item
	return indexed
