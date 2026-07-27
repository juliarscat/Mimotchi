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

signal episode_recorded(episode_id)

func record_episode(event: Dictionary, choice: Dictionary, reason_id := "") -> Dictionary:
	var episode_id := GameState.next_episode_id()
	var phrase_key := ""
	if not reason_id.is_empty():
		phrase_key = "reason.%s" % reason_id

	var episode := {
		"id": episode_id,
		"event_id": event.get("id", ""),
		"game_day": int(GameState.creature.get("age_days", 1)),
		"period": GameClock.get_period(),
		"player_choice_id": choice.get("id", ""),
		"player_reason_id": reason_id,
		"rule_evidence": choice.get("rule_evidence", {}),
		"tags": choice.get("memory_tags", []),
		"state_deltas": choice.get("state_deltas", {}),
		"consequence_key": str(choice.get("consequence_key", "")),
		"quote_key": phrase_key,
		"quotable": not phrase_key.is_empty(),
		"unresolved": bool(choice.get("unresolved", false)),
		"repaired_by_episode_ids": []
	}

	GameState.add_episode(episode)
	_record_consequence(choice.get("consequence_key", ""), episode_id)
	_record_promise(choice.get("promise", {}), episode_id)
	_fulfill_promise(str(choice.get("fulfills_promise_id", "")), episode_id)
	_break_promise(str(choice.get("breaks_promise_id", "")), episode_id)
	_repair_unresolved(choice.get("repairs_tags", []), episode_id)
	if not phrase_key.is_empty():
		GameState.remember_phrase(phrase_key, episode_id, true)
	episode_recorded.emit(episode_id)
	return episode

func record_activity(activity_id: String, choice: Dictionary) -> Dictionary:
	var episode_id := GameState.next_episode_id()
	var consequence_key := str(choice.get("consequence_key", ""))
	var episode := {
		"id": episode_id,
		"event_id": "activity.%s" % activity_id,
		"game_day": int(GameState.creature.get("age_days", 1)),
		"period": GameClock.get_period(),
		"player_choice_id": choice.get("id", ""),
		"choice_key": choice.get("label_key", "action.%s" % activity_id),
		"player_reason_id": "",
		"rule_evidence": choice.get("rule_evidence", {}),
		"tags": choice.get("memory_tags", []),
		"state_deltas": choice.get("state_deltas", {}),
		"consequence_key": consequence_key,
		"quotable": false,
		"unresolved": bool(choice.get("unresolved", false)),
		"repaired_by_episode_ids": []
	}
	GameState.add_episode(episode)
	_record_consequence(consequence_key, episode_id)
	episode_recorded.emit(episode_id)
	return episode

## Episodi d'absència: el jugador no hi era, i això també és una acció.
##
## Es registra com qualsevol altre episodi perquè el sistema de regles, els
## rastres de cambra i les inversions posteriors el puguin fer servir sense
## saber que ve d'una absència i no d'una escena.
func record_absence(interpretation: Dictionary, facts: Dictionary) -> Dictionary:
	var episode_id := GameState.next_episode_id()
	var episode := {
		"id": episode_id,
		"event_type": "absence",
		"event_id": "absence.%s" % interpretation.get("id", "unknown"),
		"game_day": int(GameState.creature.get("age_days", 1)),
		"period": GameClock.get_period(),
		"player_choice_id": str(interpretation.get("id", "")),
		"choice_key": str(interpretation.get("reaction_key", "")),
		"player_reason_id": "",
		"rule_evidence": interpretation.get("rule_evidence", {}),
		"tags": interpretation.get("memory_tags", []),
		"state_deltas": interpretation.get("state_deltas", {}),
		"consequence_key": str(interpretation.get("consequence_key", "")),
		"quotable": false,
		"unresolved": bool(interpretation.get("unresolved", false)),
		"repaired_by_episode_ids": [],
		"absence": {
			"hours": int(facts.get("hours", 0)),
			"announced": bool(facts.get("announced", false)),
			"overdue_ratio": snappedf(float(facts.get("overdue_ratio", 1.0)), 0.01),
			"promise_broken": bool(facts.get("promise_broken", false)),
			"interpretation": str(interpretation.get("id", ""))
		}
	}
	GameState.add_episode(episode)
	_record_consequence(str(interpretation.get("consequence_key", "")), episode_id)
	episode_recorded.emit(episode_id)
	return episode


## Episodi d'inversió: Mimotchi ha aplicat al jugador una regla que li va
## ensenyar ell, i el jugador ha respost.
func record_inversion(inversion: Dictionary, response: Dictionary,
		rule_id: String, confidence_before: float, confidence_after: float) -> Dictionary:
	var episode_id := GameState.next_episode_id()
	var episode := {
		"id": episode_id,
		"event_type": "inversion",
		"event_id": str(inversion.get("id", "")),
		"game_day": int(GameState.creature.get("age_days", 1)),
		"period": GameClock.get_period(),
		"player_choice_id": str(response.get("id", "")),
		"choice_key": str(response.get("label_key", "")),
		"player_reason_id": "",
		"rule_evidence": response.get("rule_evidence", {}),
		"tags": response.get("memory_tags", []),
		"state_deltas": response.get("state_deltas", {}),
		"consequence_key": str(response.get("consequence_key", "")),
		"quotable": false,
		"unresolved": bool(response.get("unresolved", false)),
		"repaired_by_episode_ids": [],
		"inversion": {
			"rule_id": rule_id,
			"rule_confidence_before": snappedf(confidence_before, 0.01),
			"rule_confidence_after": snappedf(confidence_after, 0.01),
			"mimotchi_action": str(inversion.get("mimotchi_action", "")),
			"player_response": str(response.get("id", "")),
			"reciprocity_result": str(response.get("reciprocity_result", "accepted"))
		}
	}
	GameState.add_episode(episode)
	_record_consequence(str(response.get("consequence_key", "")), episode_id)
	_repair_unresolved(response.get("repairs_tags", []), episode_id)
	episode_recorded.emit(episode_id)
	return episode


func find_episodes(query: Dictionary) -> Array:
	var matches := []
	var tags_any: Array = query.get("tags_any", [])
	var require_quotable := bool(query.get("quotable", false))
	for episode in GameState.memory.get("episodes", []):
		if require_quotable and not bool(episode.get("quotable", false)):
			continue
		if not tags_any.is_empty() and not _has_any_tag(episode.get("tags", []), tags_any):
			continue
		matches.append(episode)

	var max_results := int(query.get("max_results", matches.size()))
	if matches.size() > max_results:
		matches = matches.slice(matches.size() - max_results, matches.size())
	return matches

func recover_phrase_for_callback(callback: Dictionary) -> Dictionary:
	var episodes := find_episodes(callback.get("source_memory_query", {}))
	if episodes.is_empty():
		return {}
	var episode: Dictionary = episodes.back()
	var phrase_key := str(episode.get("quote_key", ""))
	return {
		"episode": episode,
		"phrase_key": phrase_key,
		"phrase_text": LocalizationManager.text(phrase_key)
	}

func quote_params_for_query(query: Dictionary) -> Dictionary:
	var episodes := find_episodes(query)
	if episodes.is_empty():
		return {}
	var episode: Dictionary = episodes.back()
	var phrase_key := str(episode.get("quote_key", ""))
	return {
		"phrase": LocalizationManager.text(phrase_key),
		"day": episode.get("game_day", "?"),
		"episode_id": episode.get("id", "")
	}

func archive_lines(limit := 5) -> Array:
	var lines := []
	var episodes: Array = GameState.memory.get("episodes", [])
	var start: int = maxi(0, episodes.size() - limit)
	if episodes.size() > 0:
		lines.append(LocalizationManager.text("archive.section.episodes"))
	for i in range(start, episodes.size()):
		var episode: Dictionary = episodes[i]
		var choice_key := str(episode.get("choice_key", ""))
		if choice_key.is_empty():
			choice_key = "choice.%s" % episode.get("player_choice_id", "")
		var reason_key := "reason.%s" % episode.get("player_reason_id", "")
		var line := LocalizationManager.text(
			"archive.episode.line",
			{
				"day": episode.get("game_day", "?"),
				"choice": LocalizationManager.text(choice_key),
				"reason": LocalizationManager.text(reason_key, {}, LocalizationManager.text("archive.no_reason"))
			}
		)
		var consequence_key := str(episode.get("consequence_key", ""))
		if not consequence_key.is_empty():
			line = "%s · %s" % [line, LocalizationManager.text(consequence_key)]
		lines.append(line)
	var promises: Array = GameState.memory.get("promises", [])
	if promises.size() > 0:
		lines.append(LocalizationManager.text("archive.section.promises"))
	var promise_start := maxi(0, promises.size() - 4)
	for i in range(promise_start, promises.size()):
		var promise: Dictionary = promises[i]
		var status := str(promise.get("status", "open"))
		lines.append(LocalizationManager.text("archive.promise.line", {
			"day": promise.get("created_day", "?"),
			"promise": LocalizationManager.text(str(promise.get("text_key", ""))),
			"status": LocalizationManager.text("promise.status.%s" % status)
		}))
	var rule_lines := _archive_rule_lines(4)
	if not rule_lines.is_empty():
		lines.append(LocalizationManager.text("archive.section.rules"))
		lines.append_array(rule_lines)
	return lines

func _archive_rule_lines(limit := 4) -> Array:
	var entries := []
	for rule_id in GameState.memory.get("learned_rules", {}).keys():
		var entry: Dictionary = GameState.get_rule_entry(str(rule_id))
		var strength := float(entry.get("strength", 0.0))
		if strength <= 0.0:
			continue
		entries.append({
			"rule_id": str(rule_id),
			"strength": strength,
			"evidence_count": entry.get("source_episode_ids", []).size()
		})
	entries.sort_custom(func(left, right): return float(left.get("strength", 0.0)) > float(right.get("strength", 0.0)))
	var lines := []
	for i in range(mini(limit, entries.size())):
		var item: Dictionary = entries[i]
		var rule_id := str(item.get("rule_id", ""))
		lines.append(LocalizationManager.text("archive.rule.line", {
			"rule": LocalizationManager.text("rule.%s" % rule_id),
			"stage": LocalizationManager.text("rule.stage.%s" % RuleLearner.stage_for(rule_id)),
			"count": int(item.get("evidence_count", 0))
		}))
	return lines

func has_open_promise(promise_id: String) -> bool:
	return not get_open_promise(promise_id).is_empty()

func get_open_promise(promise_id: String) -> Dictionary:
	for promise in GameState.memory.get("promises", []):
		if str(promise.get("id", "")) != promise_id:
			continue
		if str(promise.get("status", "")) in ["open", "strained"]:
			return promise
	return {}

func has_unresolved_tags(tags_any: Array) -> bool:
	for episode in GameState.memory.get("episodes", []):
		if not bool(episode.get("unresolved", false)):
			continue
		if not episode.get("repaired_by_episode_ids", []).is_empty():
			continue
		if _has_any_tag(episode.get("tags", []), tags_any):
			return true
	return false

func count_consequence(consequence_key: String) -> int:
	var total := 0
	for consequence in GameState.memory.get("consequences", []):
		if str(consequence.get("key", "")) == consequence_key:
			total += 1
	return total

func count_promises_by_status(status: String) -> int:
	var total := 0
	for promise in GameState.memory.get("promises", []):
		if str(promise.get("status", "")) == status:
			total += 1
	return total

func fulfill_promise(promise_id: String, episode_id: String) -> void:
	_fulfill_promise(promise_id, episode_id)

func break_promise(promise_id: String, episode_id: String) -> void:
	_break_promise(promise_id, episode_id)

func repair_unresolved(tags_any: Array, repair_episode_id: String) -> void:
	_repair_unresolved(tags_any, repair_episode_id)

func mark_due_promises_after_absence() -> void:
	var current_day := int(GameState.creature.get("age_days", 1))
	for promise in GameState.memory.get("promises", []):
		if str(promise.get("status", "")) != "open":
			continue
		if int(promise.get("due_day", current_day)) < current_day:
			promise["status"] = "strained"
			promise["strained_day"] = current_day

func _record_consequence(consequence_key: String, episode_id: String) -> void:
	if consequence_key.is_empty():
		return
	if not GameState.memory.has("consequences"):
		GameState.memory["consequences"] = []
	GameState.memory["consequences"].append({
		"key": consequence_key,
		"episode_id": episode_id,
		"game_day": int(GameState.creature.get("age_days", 1)),
		"unix": GameClock.now_unix()
	})

func _record_promise(promise_data: Dictionary, episode_id: String) -> void:
	if promise_data.is_empty():
		return
	var promise_id := str(promise_data.get("id", ""))
	if promise_id.is_empty() or has_open_promise(promise_id):
		return
	var current_day := int(GameState.creature.get("age_days", 1))
	GameState.memory["promises"].append({
		"id": promise_id,
		"text_key": str(promise_data.get("text_key", "promise.%s" % promise_id)),
		"created_episode_id": episode_id,
		"created_day": current_day,
		"due_day": current_day + int(promise_data.get("due_day_offset", 1)),
		"status": "open",
		"fulfilled_episode_id": "",
		"repair_episode_id": ""
	})

func _fulfill_promise(promise_id: String, episode_id: String) -> void:
	if promise_id.is_empty():
		return
	for promise in GameState.memory.get("promises", []):
		if str(promise.get("id", "")) == promise_id and str(promise.get("status", "")) in ["open", "strained"]:
			promise["status"] = "fulfilled"
			promise["fulfilled_episode_id"] = episode_id
			promise["fulfilled_day"] = int(GameState.creature.get("age_days", 1))
			return

func _break_promise(promise_id: String, episode_id: String) -> void:
	if promise_id.is_empty():
		return
	for promise in GameState.memory.get("promises", []):
		if str(promise.get("id", "")) == promise_id and str(promise.get("status", "")) in ["open", "strained"]:
			promise["status"] = "broken"
			promise["broken_episode_id"] = episode_id
			promise["broken_day"] = int(GameState.creature.get("age_days", 1))
			return

func _repair_unresolved(tags_any: Array, repair_episode_id: String) -> void:
	if tags_any.is_empty():
		return
	for episode in GameState.memory.get("episodes", []):
		if not bool(episode.get("unresolved", false)):
			continue
		if not _has_any_tag(episode.get("tags", []), tags_any):
			continue
		var repairs: Array = episode.get("repaired_by_episode_ids", [])
		if not repairs.has(repair_episode_id):
			repairs.append(repair_episode_id)
		episode["repaired_by_episode_ids"] = repairs

func _has_any_tag(tags: Array, tags_any: Array) -> bool:
	for tag in tags_any:
		if tags.has(tag):
			return true
	return false
