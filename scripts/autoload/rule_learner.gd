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

signal rule_strength_changed(rule_id, old_value, new_value)
signal behaviour_unlocked(behaviour_id)

func absorb_episode(episode: Dictionary) -> Dictionary:
	var changed := {}
	for rule_id in episode.get("rule_evidence", {}).keys():
		var delta := float(episode["rule_evidence"][rule_id])
		var entry := GameState.get_rule_entry(rule_id).duplicate(true)
		var old_strength := float(entry.get("strength", 0.0))
		var new_strength := old_strength + delta
		var source_ids: Array = entry.get("source_episode_ids", [])
		if not source_ids.has(episode.get("id", "")):
			source_ids.append(episode.get("id", ""))

		entry["strength"] = new_strength
		entry["confidence"] = _confidence_for(rule_id, new_strength)
		entry["source_episode_ids"] = source_ids
		entry["contradicting_episode_ids"] = entry.get("contradicting_episode_ids", [])
		GameState.set_rule_entry(rule_id, entry)
		changed[rule_id] = entry
		rule_strength_changed.emit(rule_id, old_strength, new_strength)
		_emit_unlocked_behaviours(rule_id, old_strength, new_strength)
	return changed

## Mou una regla directament, sense passar per un episodi amb evidència.
##
## Ho fa servir la inversió: quan el jugador rebutja una norma que ell mateix
## va ensenyar, la regla no rep evidència nova — es debilita. Una regla també
## pot baixar, i abans no hi havia cap manera de fer-ho.
func adjust_rule(rule_id: String, delta: float) -> Dictionary:
	var entry := GameState.get_rule_entry(rule_id).duplicate(true)
	var old_strength := float(entry.get("strength", 0.0))
	var new_strength: float = maxf(0.0, old_strength + delta)
	entry["strength"] = new_strength
	entry["confidence"] = _confidence_for(rule_id, new_strength)
	GameState.set_rule_entry(rule_id, entry)
	rule_strength_changed.emit(rule_id, old_strength, new_strength)
	if delta > 0.0:
		_emit_unlocked_behaviours(rule_id, old_strength, new_strength)
	return entry


func confidence_for(rule_id: String) -> float:
	return _confidence_for(rule_id, GameState.get_rule_strength(rule_id))


func stage_for(rule_id: String) -> String:
	var rule := DataRegistry.get_rule(rule_id)
	var thresholds: Dictionary = rule.get("thresholds", {})
	var strength := GameState.get_rule_strength(rule_id)
	if strength >= float(thresholds.get("dominant", 1.0e20)):
		return "dominant"
	if strength >= float(thresholds.get("learned", 1.0e20)):
		return "learned"
	if strength >= float(thresholds.get("noticed", 1.0e20)):
		return "noticed"
	return "absent"

func _confidence_for(rule_id: String, strength: float) -> float:
	var thresholds: Dictionary = DataRegistry.get_rule(rule_id).get("thresholds", {})
	var dominant: float = maxf(1.0, float(thresholds.get("dominant", 6.0)))
	return clamp(strength / dominant, 0.0, 0.95)

func _emit_unlocked_behaviours(rule_id: String, old_strength: float, new_strength: float) -> void:
	var rule := DataRegistry.get_rule(rule_id)
	var learned := float(rule.get("thresholds", {}).get("learned", 3.0))
	if old_strength >= learned or new_strength < learned:
		return
	# La font de veritat és behaviours.json, que porta rule_id. La llista dins
	# de la regla és un reflex generat: si algun dia divergeixen, mana el
	# fitxer de conductes i no la llista.
	for behaviour in DataRegistry.behaviours:
		if behaviour is Dictionary and str(behaviour.get("rule_id", "")) == rule_id:
			behaviour_unlocked.emit(str(behaviour.get("id", "")))
