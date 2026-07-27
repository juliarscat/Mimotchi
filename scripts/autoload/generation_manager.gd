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

## Llegat entre generacions.
##
## Una partida no s'acaba només quan la criatura marxa. Cada Mimotchi deixa una
## herència relacional: no una còpia de la partida anterior, sinó una
## **destil·lació** — la regla que va acabar tenint més clara, la que va quedar
## a mitges, una frase que va conservar i un objecte.
##
## Regla de disseny: el llegat **modifica probabilitats, no determina**. La
## criatura nova ha de poder confirmar, rebutjar o reinterpretar el que hereta.
## Per això la força heretada es multiplica per `legacy_weight`, que mai no
## arriba a 1: es comença amb una predisposició, no amb una convicció.

signal generation_closed(generation_id)
signal legacy_created(legacy)

## Quant pesa l'herència sobre la criatura nova. Prou per notar-se, prou poc
## per poder-la contradir.
const LEGACY_WEIGHT := 0.35

## Objectes que poden passar a la generació següent. Res mecànic: són rastres.
const LEGACY_OBJECTS := ["small_blue_block", "worn_bowl", "folded_blanket",
		"chipped_lamp", "door_key_without_lock"]


func current_generation_id() -> String:
	return "gen_%03d" % int(GameState.generation.get("index", 1))


## Tanca la generació i en destil·la el llegat.
func close_generation(outcome := "left_autonomously") -> Dictionary:
	var legacy := {
		"generation": int(GameState.generation.get("index", 1)),
		"creature_id": str(GameState.creature.get("id", "")),
		"creature_name": str(GameState.creature.get("name", "Mimotchi")),
		"outcome": outcome,
		"age_days": int(GameState.creature.get("age_days", 1)),
		"dominant_rule": _dominant_rule(),
		"unresolved_rule": _unresolved_rule(),
		"preserved_phrase": _preserved_phrase(),
		"central_episode": _central_episode(),
		"inherited_object": _inherited_object(),
		"legacy_weight": LEGACY_WEIGHT
	}

	var chain: Array = GameState.generation.get("legacy_chain", [])
	chain.append(legacy)
	GameState.generation["legacy_chain"] = chain
	GameState.generation["pending_legacy"] = legacy

	generation_closed.emit(current_generation_id())
	legacy_created.emit(legacy)
	return legacy


## Comença la generació següent amb l'herència aplicada com a predisposició.
func begin_next_generation() -> Dictionary:
	var legacy: Dictionary = GameState.generation.get("pending_legacy", {})
	var chain: Array = GameState.generation.get("legacy_chain", [])
	var index := int(GameState.generation.get("index", 1)) + 1

	GameState.new_game()
	GameState.generation = {
		"index": index,
		"ancestor_id": str(legacy.get("creature_id", "")),
		"ancestor_name": str(legacy.get("creature_name", "")),
		"inherited_rules": [],
		"legacy_objects": [],
		"legacy_chain": chain,
		"inherited_from": legacy
	}

	if legacy.is_empty():
		return {}

	# La regla dominant no s'hereta sencera: se'n passa una part com a punt de
	# partida. La criatura nova no sap d'on ve, però comença una mica inclinada.
	var dominant: Dictionary = legacy.get("dominant_rule", {})
	var rule_id := str(dominant.get("id", ""))
	if not rule_id.is_empty():
		var seeded := float(dominant.get("strength", 0.0)) * LEGACY_WEIGHT
		RuleLearner.adjust_rule(rule_id, seeded)
		GameState.generation["inherited_rules"] = [rule_id]

	# La frase torna sense procedència: es reconeix, no es recorda.
	var phrase := str(legacy.get("preserved_phrase", ""))
	if not phrase.is_empty():
		GameState.remember_phrase(phrase, "inherited", false)

	var object_id := str(legacy.get("inherited_object", ""))
	if not object_id.is_empty():
		GameState.generation["legacy_objects"] = [object_id]

	GameState.state_changed.emit()
	return legacy


## Línies del resum de llegat. Entre tres i cinc elements, narratius i no una
## pantalla d'estadístiques.
func legacy_lines(legacy: Dictionary) -> Array:
	var lines := []
	var creature_name := str(legacy.get("creature_name", "Mimotchi"))

	var dominant: Dictionary = legacy.get("dominant_rule", {})
	if not dominant.is_empty():
		lines.append(LocalizationManager.text("legacy.learned", {
			"rule": LocalizationManager.text(str(dominant.get("label_key", "")))}))

	var unresolved: Dictionary = legacy.get("unresolved_rule", {})
	if not unresolved.is_empty():
		lines.append(LocalizationManager.text("legacy.never_understood", {
			"rule": LocalizationManager.text(str(unresolved.get("label_key", "")))}))

	var phrase := str(legacy.get("preserved_phrase", ""))
	if not phrase.is_empty():
		lines.append(LocalizationManager.text("legacy.preserved_phrase", {
			"phrase": LocalizationManager.text(phrase)}))

	var object_id := str(legacy.get("inherited_object", ""))
	if not object_id.is_empty():
		lines.append(LocalizationManager.text("legacy.object", {
			"object": LocalizationManager.text("object.%s" % object_id)}))

	lines.append(LocalizationManager.text("legacy.next_will_remember",
		{"name": creature_name}))
	return lines


func has_pending_legacy() -> bool:
	return not (GameState.generation.get("pending_legacy", {}) as Dictionary).is_empty()


# --- Destil·lació ----------------------------------------------------------

func _dominant_rule() -> Dictionary:
	var best := {}
	var best_strength := 0.0
	for rule_id in GameState.memory.get("learned_rules", {}).keys():
		var id := str(rule_id)
		var strength := GameState.get_rule_strength(id)
		if strength > best_strength:
			best_strength = strength
			best = {
				"id": id,
				"label_key": str(DataRegistry.get_rule(id).get("label_key", "")),
				"strength": strength,
				"confidence": RuleLearner.confidence_for(id)
			}
	return best


## La regla que va quedar a mitges: prou present per haver-la notada, no prou
## per haver-la entès. És la que la criatura següent hereta com a pregunta.
func _unresolved_rule() -> Dictionary:
	var best := {}
	var best_distance := 99.0
	for rule_id in GameState.memory.get("learned_rules", {}).keys():
		var id := str(rule_id)
		if RuleLearner.stage_for(id) != "noticed":
			continue
		var thresholds: Dictionary = DataRegistry.get_rule(id).get("thresholds", {})
		var learned := float(thresholds.get("learned", 3.0))
		var distance: float = absf(learned - GameState.get_rule_strength(id))
		if distance < best_distance:
			best_distance = distance
			best = {
				"id": id,
				"label_key": str(DataRegistry.get_rule(id).get("label_key", "")),
				"strength": GameState.get_rule_strength(id)
			}
	return best


func _preserved_phrase() -> String:
	var phrases: Array = GameState.memory.get("phrases", [])
	for i in range(phrases.size() - 1, -1, -1):
		var entry: Dictionary = phrases[i]
		if bool(entry.get("quotable", true)):
			return str(entry.get("key", ""))
	return ""


func _central_episode() -> Dictionary:
	# Una inversió pesa més que qualsevol altra cosa: és el moment en què la
	# relació es va veure des de l'altre costat.
	var episodes: Array = GameState.memory.get("episodes", [])
	for i in range(episodes.size() - 1, -1, -1):
		var episode: Dictionary = episodes[i]
		if str(episode.get("event_type", "")) == "inversion":
			return {"id": str(episode.get("id", "")),
					"event_id": str(episode.get("event_id", "")),
					"game_day": int(episode.get("game_day", 1)), "kind": "inversion"}
	for i in range(episodes.size() - 1, -1, -1):
		var episode: Dictionary = episodes[i]
		if bool(episode.get("unresolved", false)):
			return {"id": str(episode.get("id", "")),
					"event_id": str(episode.get("event_id", "")),
					"game_day": int(episode.get("game_day", 1)), "kind": "unresolved"}
	return {}


func _inherited_object() -> String:
	var index := int(GameState.creature.get("age_days", 1)) % LEGACY_OBJECTS.size()
	return LEGACY_OBJECTS[index]


func dominant_rules() -> Array:
	var result := []
	for rule_id in GameState.memory.get("learned_rules", {}).keys():
		if RuleLearner.stage_for(str(rule_id)) == "dominant":
			result.append(str(rule_id))
	return result
