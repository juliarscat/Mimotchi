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

## Què aprèn Mimotchi de la manera com el jugador marxa.
##
## El joc ja sabia quant temps havia passat; això no és el mateix que saber
## què ha significat. Les mateixes vint hores poden ensenyar «puc estar sola
## sense haver estat abandonada» o «és més segur no necessitar ningú», i el que
## ho decideix no és el rellotge: és si es va anunciar l'absència, en quin estat
## va quedar la criatura i si hi havia un conflicte obert.
##
## Principi que sosté tot el fitxer: **absència no és sempre abandonament**.
##
## La taula d'interpretacions viu a `data/absence/absence_interpretations.json`
## perquè afegir-ne una de nova no hagi de tocar codi.

signal absence_interpreted(interpretation_id)

const DATA_PATH := "res://data/absence/absence_interpretations.json"

## Per sota d'això no es considera que hi hagi hagut absència relacional.
const MIN_RELEVANT_SECONDS := 21600

var interpretations: Array = []


func _ready() -> void:
	reload()


func reload() -> void:
	interpretations = []
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("Falta %s" % DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		interpretations = (parsed as Dictionary).get("interpretations", [])


## Es crida en sortir o en desar. Guarda en quines condicions marxa el jugador,
## que és la meitat de la informació que caldrà per entendre'n el retorn.
func record_departure() -> Dictionary:
	var promise := _open_return_promise()
	var context := {
		"timestamp": GameClock.now_unix(),
		"announced": not promise.is_empty(),
		"promised_return_unix": int(promise.get("due_unix", 0)),
		"player_phrase_key": str(promise.get("text_key", "")),
		"creature_state": {
			"hunger": GameState.get_state_value("hunger"),
			"fear": GameState.get_state_value("fear"),
			"trust": GameState.get_state_value("trust"),
			"autonomy": GameState.get_state_value("autonomy")
		},
		"recent_conflict": _has_recent_conflict(),
		"creature_requested_space": _recent_tag(["space", "boundary", "no"]),
		"creature_requested_company": _recent_tag(["company", "presence", "night"])
	}
	GameState.narrative["departure"] = context
	return context


## Es crida en tornar. Retorna l'episodi d'absència, o buit si no n'hi ha hagut.
func interpret_return(elapsed_seconds: int) -> Dictionary:
	if elapsed_seconds < MIN_RELEVANT_SECONDS:
		return {}

	var context: Dictionary = GameState.narrative.get("departure", {})
	var facts := _facts(context, elapsed_seconds)
	var chosen := _match(facts)
	if chosen.is_empty():
		return {}

	var episode := MemorySystem.record_absence(chosen, facts)
	GameState.apply_state_deltas(chosen.get("state_deltas", {}))
	# El context de sortida ja s'ha consumit: guardar-lo faria que la propera
	# absència s'interpretés amb dades velles.
	GameState.narrative.erase("departure")
	absence_interpreted.emit(str(chosen.get("id", "")))
	return episode


## Tradueix el context brut a les magnituds amb què raona la taula.
func _facts(context: Dictionary, elapsed_seconds: int) -> Dictionary:
	var hours := float(elapsed_seconds) / 3600.0
	var promised := int(context.get("promised_return_unix", 0))
	var departure := int(context.get("timestamp", 0))
	var overdue_ratio := 1.0
	if promised > departure:
		var expected := float(promised - departure)
		overdue_ratio = float(elapsed_seconds) / maxf(1.0, expected)
	var state: Dictionary = context.get("creature_state", {})
	return {
		"hours": hours,
		"announced": bool(context.get("announced", false)),
		"overdue_ratio": overdue_ratio,
		"promise_broken": overdue_ratio > 2.0 and bool(context.get("announced", false)),
		"recent_conflict": bool(context.get("recent_conflict", false)),
		"creature_requested_space": bool(context.get("creature_requested_space", false)),
		"creature_requested_company": bool(context.get("creature_requested_company", false)),
		"trust": float(state.get("trust", GameState.get_state_value("trust"))),
		"had_context": not context.is_empty()
	}


## Guanya la primera interpretació que encaixi. L'ordre del fitxer va de la més
## específica a la més general, i l'última no té condicions.
func _match(facts: Dictionary) -> Dictionary:
	for entry in interpretations:
		if entry is Dictionary and _conditions_met(entry.get("conditions", {}), facts):
			return entry
	return {}


func _conditions_met(conditions: Dictionary, facts: Dictionary) -> bool:
	for key in conditions:
		var expected: Variant = conditions[key]
		match key:
			"min_hours":
				if facts["hours"] < float(expected):
					return false
			"max_hours":
				if facts["hours"] > float(expected):
					return false
			"announced":
				# Sense context de sortida no es pot afirmar que fos anunciada.
				if bool(expected) and not facts["announced"]:
					return false
				if not bool(expected) and facts["announced"]:
					return false
			"min_overdue_ratio":
				if facts["overdue_ratio"] < float(expected):
					return false
			"max_overdue_ratio":
				if facts["overdue_ratio"] > float(expected):
					return false
			"recent_conflict":
				if bool(expected) != facts["recent_conflict"]:
					return false
			"creature_requested_space":
				if bool(expected) != facts["creature_requested_space"]:
					return false
			"creature_requested_company":
				if bool(expected) != facts["creature_requested_company"]:
					return false
			"min_trust":
				if facts["trust"] < float(expected):
					return false
			"max_trust":
				if facts["trust"] > float(expected):
					return false
	return true


func _open_return_promise() -> Dictionary:
	for promise in GameState.memory.get("promises", []):
		if promise is Dictionary and str(promise.get("status", "")) in ["open", "strained"]:
			return promise
	return {}


## Un conflicte recent és un episodi sense resoldre en els últims moviments.
func _has_recent_conflict() -> bool:
	var episodes: Array = GameState.memory.get("episodes", [])
	var start: int = maxi(0, episodes.size() - 3)
	for i in range(start, episodes.size()):
		if bool((episodes[i] as Dictionary).get("unresolved", false)):
			return true
	return false


func _recent_tag(tags: Array) -> bool:
	var episodes: Array = GameState.memory.get("episodes", [])
	var start: int = maxi(0, episodes.size() - 3)
	for i in range(start, episodes.size()):
		for tag in (episodes[i] as Dictionary).get("tags", []):
			if str(tag) in tags:
				return true
	return false
