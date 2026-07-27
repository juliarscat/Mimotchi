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

signal event_started(event_id)
signal choice_committed(event_id, choice_id)
signal ending_started(ending_id)

const ACTIVITY_CHOICES := {
	"talk": {
		"prompt_key": "talk.prompt",
		"choices": [
			{
				"id": "ask_feeling",
				"label_key": "talk.choice.ask_feeling",
				"outcome_key": "talk.outcome.ask_feeling",
				"state_deltas": {"trust": 2, "attachment": 1, "curiosity": 1},
				"memory_tags": ["conversation", "listening", "care"],
				"consequence_key": "consequence.talk.opened"
			},
			{
				"id": "tell_story",
				"label_key": "talk.choice.tell_story",
				"outcome_key": "talk.outcome.tell_story",
				"state_deltas": {"curiosity": 3, "stimulation": 2, "energy": -1},
				"memory_tags": ["conversation", "story", "imitation"],
				"consequence_key": "consequence.talk.story_seed"
			},
			{
				"id": "quiet_company",
				"label_key": "talk.choice.quiet_company",
				"outcome_key": "talk.outcome.quiet_company",
				"state_deltas": {"comfort": 3, "trust": 1, "fear": -1},
				"memory_tags": ["conversation", "silence", "comfort"],
				"consequence_key": "consequence.talk.silence_safe"
			}
		]
	},
	"play": {
		"prompt_key": "play.prompt",
		"choices": [
			{
				"id": "mirror",
				"label_key": "play.choice.mirror",
				"outcome_key": "play.outcome.mirror",
				"state_deltas": {"stimulation": 4, "attachment": 1, "autonomy": 1},
				"memory_tags": ["game", "mirror", "imitation"],
				"consequence_key": "consequence.play.mirror"
			},
			{
				"id": "sort_objects",
				"label_key": "play.choice.sort_objects",
				"outcome_key": "play.outcome.sort_objects",
				"state_deltas": {"curiosity": 3, "autonomy": 2, "energy": -1},
				"memory_tags": ["game", "objects", "order"],
				"consequence_key": "consequence.play.order"
			},
			{
				"id": "door_race",
				"label_key": "play.choice.door_race",
				"outcome_key": "play.outcome.door_race",
				"state_deltas": {"stimulation": 3, "autonomy": 2, "fear": 1},
				"memory_tags": ["game", "door", "risk"],
				"consequence_key": "consequence.play.door"
			}
		]
	}
}

const SIMPLE_ACTION_EFFECTS := {
	"feed": {
		"text_key": "action.feed.message",
		"state_deltas": {"hunger": -12, "comfort": 1, "attachment": 1},
		"memory_tags": ["food", "care", "routine"],
		"consequence_key": "consequence.feed.basic"
	},
	"teach": {
		"text_key": "action.teach.message",
		"state_deltas": {"curiosity": 2, "autonomy": 1, "stimulation": 1},
		"memory_tags": ["teaching", "language"],
		"consequence_key": "consequence.teach.word"
	},
	"observe": {
		"text_key": "action.observe.message",
		"state_deltas": {"trust": 1, "curiosity": 1},
		"memory_tags": ["observation", "attention"],
		"consequence_key": "consequence.observe.seen"
	},
	"discipline": {
		"text_key": "action.discipline.message",
		"state_deltas": {"trust": -1, "autonomy": 1, "fear": 1},
		"memory_tags": ["boundary", "rule"],
		"consequence_key": "consequence.discipline.rule"
	},
	"door": {
		"text_key": "action.door.message",
		"state_deltas": {"curiosity": 2, "autonomy": 1},
		"memory_tags": ["door", "outside"],
		"consequence_key": "consequence.door.question"
	},
	"care": {
		"text_key": "action.care.no_callback",
		"state_deltas": {"comfort": 2, "trust": 1, "hunger": -1},
		"memory_tags": ["care", "body"],
		"consequence_key": "consequence.care.allowed"
	}
}

var active_event: Dictionary = {}

func start_action(action_id: String) -> Dictionary:
	if action_id == "status":
		return _status_message()
	if action_id == "care":
		var callback := resolve_callback()
		if not callback.is_empty():
			return callback

	var learned_behaviour := _start_eligible_behaviour(action_id)
	if not learned_behaviour.is_empty():
		return learned_behaviour

	var phase_event := _start_eligible_event(action_id)
	if not phase_event.is_empty():
		return phase_event

	var minigame := _start_eligible_minigame(action_id)
	if not minigame.is_empty():
		return minigame

	match action_id:
		"feed":
			return _simple_action("feed")
		"play", "talk":
			return _choice_menu(action_id)
		"care":
			return _simple_action("care")
		"door":
			return _simple_action("door")
		"teach":
			return _simple_action("teach")
		"discipline":
			return _simple_action("discipline")
		"observe":
			return _simple_action("observe")
		"archive":
			return _archive_message()
	return _message("action.generic.message")

func commit_activity_choice(activity_id: String, choice_id: String) -> Dictionary:
	var activity: Dictionary = ACTIVITY_CHOICES.get(activity_id, {})
	for choice in activity.get("choices", []):
		if str(choice.get("id", "")) == choice_id:
			return _commit_activity(activity_id, choice)
	return _message("event.choice_missing")

func commit_minigame(minigame_id: String, sequence: Array, player_input: Array) -> Dictionary:
	var minigame := DataRegistry.get_minigame(minigame_id)
	if minigame.is_empty():
		return _message("minigame.missing")

	var success := _arrays_match(sequence, player_input)
	var state_key := "success_state_deltas" if success else "failure_state_deltas"
	var evidence_key := "success_rule_evidence" if success else "failure_rule_evidence"
	var tags_key := "success_memory_tags" if success else "failure_memory_tags"
	var label_key_name := "success_label_key" if success else "failure_label_key"
	var fallback_label_key := "minigame.pattern.label.success" if success else "minigame.pattern.label.failure"
	var consequence_key_name := "success_consequence_key" if success else "failure_consequence_key"
	var text_key_name := "success_key" if success else "failure_key"
	var result_id := "success" if success else "failure"
	var label_key := str(minigame.get(label_key_name, fallback_label_key))
	var consequence_key := str(minigame.get(consequence_key_name, ""))
	var text_key := str(minigame.get(text_key_name, ""))
	var deltas: Dictionary = minigame.get(state_key, {})

	GameState.apply_state_deltas(deltas)
	var episode := MemorySystem.record_activity("minigame.%s" % minigame_id, {
		"id": "%s_%s" % [minigame_id, result_id],
		"label_key": label_key,
		"state_deltas": deltas,
		"rule_evidence": minigame.get(evidence_key, {}),
		"memory_tags": minigame.get(tags_key, []),
		"consequence_key": consequence_key
	})
	var changed_rules := RuleLearner.absorb_episode(episode)
	if success:
		MemorySystem.fulfill_promise(str(minigame.get("success_fulfills_promise_id", "")), episode.get("id", ""))
		MemorySystem.repair_unresolved(minigame.get("success_repairs_tags", []), episode.get("id", ""))
	else:
		MemorySystem.break_promise(str(minigame.get("failure_breaks_promise_id", "")), episode.get("id", ""))
	_mark_minigame_played(minigame_id)
	SaveManager.save_game(GameState.to_save_dict())
	return {
		"type": "outcome",
		"text_key": text_key,
		"episode_id": episode.get("id", ""),
		"changed_rules": changed_rules,
		"effect_deltas": deltas,
		"consequence_key": consequence_key
	}

func start_event(event_id: String) -> Dictionary:
	active_event = DataRegistry.get_event(event_id)
	if active_event.is_empty():
		return _message("event.missing")
	active_event["_params"] = _event_params(active_event)
	GameState.narrative["last_event_id"] = event_id
	_mark_event_seen(event_id)
	event_started.emit(event_id)
	return {"type": "event", "event": active_event}

func commit_choice(choice_id: String, reason_id := "") -> Dictionary:
	if active_event.is_empty():
		return _message("event.none_active")

	var choice := DataRegistry.get_choice(str(active_event.get("id", "")), choice_id)
	if choice.is_empty():
		return _message("event.choice_missing")

	GameState.apply_state_deltas(choice.get("state_deltas", {}))
	var episode := MemorySystem.record_episode(active_event, choice, reason_id)
	var changed_rules := RuleLearner.absorb_episode(episode)

	for callback_id in choice.get("callbacks", []):
		GameState.add_pending_callback(callback_id, episode.get("id", ""))

	var event_id := str(active_event.get("id", ""))
	var params: Dictionary = active_event.get("_params", {})
	active_event = {}
	GameState.narrative["last_outcome_key"] = choice.get("immediate_outcome_key", "")
	_mark_event_completed(event_id)
	choice_committed.emit(event_id, choice_id)
	SaveManager.save_game(GameState.to_save_dict())
	return {
		"type": "outcome",
		"text_key": choice.get("immediate_outcome_key", ""),
		"params": params,
		"episode_id": episode.get("id", ""),
		"changed_rules": changed_rules,
		"effect_deltas": choice.get("state_deltas", {}),
		"consequence_key": choice.get("consequence_key", "")
	}

func resolve_callback() -> Dictionary:
	for pending in GameState.narrative.get("pending_callbacks", []):
		var callback := DataRegistry.get_callback(str(pending.get("id", "")))
		if callback.is_empty() or not _callback_is_eligible(callback):
			continue
		var recovered := MemorySystem.recover_phrase_for_callback(callback)
		if recovered.is_empty():
			continue
		GameState.mark_callback_fired(str(callback.get("id", "")))
		SaveManager.save_game(GameState.to_save_dict())
		return {
			"type": "callback",
			"text_key": callback.get("presentation_key", ""),
			"params": {
				"phrase": recovered.get("phrase_text", ""),
				"day": recovered.get("episode", {}).get("game_day", "?")
			},
			"blocked_action_id": callback.get("blocked_action_id", "")
		}
	return {}

func _callback_is_eligible(callback: Dictionary) -> bool:
	var trigger: Dictionary = callback.get("trigger", {})
	var phase_min := str(trigger.get("phase_min", "arrival"))
	if DataRegistry.phase_index(GameState.get_phase()) < DataRegistry.phase_index(phase_min):
		return false
	for rule_id in trigger.get("rule_min", {}).keys():
		if GameState.get_rule_strength(rule_id) < float(trigger["rule_min"][rule_id]):
			return false
	return true

func _choice_menu(activity_id: String) -> Dictionary:
	var activity: Dictionary = ACTIVITY_CHOICES.get(activity_id, {})
	if activity.is_empty():
		return _message("action.generic.message")
	return {
		"type": "choice_menu",
		"id": activity_id,
		"prompt_key": activity.get("prompt_key", "action.generic.message"),
		"choices": activity.get("choices", [])
	}

func _commit_activity(activity_id: String, choice: Dictionary) -> Dictionary:
	GameState.apply_state_deltas(choice.get("state_deltas", {}))
	var episode := MemorySystem.record_activity(activity_id, choice)
	var changed_rules := RuleLearner.absorb_episode(episode)
	SaveManager.save_game(GameState.to_save_dict())
	return {
		"type": "outcome",
		"text_key": choice.get("outcome_key", ""),
		"episode_id": episode.get("id", ""),
		"changed_rules": changed_rules,
		"effect_deltas": choice.get("state_deltas", {}),
		"consequence_key": choice.get("consequence_key", "")
	}

func _simple_action(action_id: String) -> Dictionary:
	var action: Dictionary = SIMPLE_ACTION_EFFECTS.get(action_id, {})
	if action.is_empty():
		return _message("action.generic.message")
	GameState.apply_state_deltas(action.get("state_deltas", {}))
	var episode := MemorySystem.record_activity(action_id, {
		"id": action_id,
		"label_key": "action.%s" % action_id,
		"state_deltas": action.get("state_deltas", {}),
		"rule_evidence": action.get("rule_evidence", {}),
		"memory_tags": action.get("memory_tags", []),
		"consequence_key": action.get("consequence_key", "")
	})
	var changed_rules := RuleLearner.absorb_episode(episode)
	SaveManager.save_game(GameState.to_save_dict())
	return {
		"type": "outcome",
		"text_key": action.get("text_key", ""),
		"episode_id": episode.get("id", ""),
		"changed_rules": changed_rules,
		"effect_deltas": action.get("state_deltas", {}),
		"consequence_key": action.get("consequence_key", "")
	}

func _start_eligible_behaviour(action_id: String) -> Dictionary:
	for behaviour in DataRegistry.behaviours:
		if str(behaviour.get("action_id", "")) != action_id:
			continue
		if _behaviour_is_eligible(behaviour):
			return _commit_behaviour(behaviour)
	return {}

func _behaviour_is_eligible(behaviour: Dictionary) -> bool:
	var behaviour_id := str(behaviour.get("id", ""))
	if behaviour_id.is_empty():
		return false
	if bool(behaviour.get("once_per_life", true)) and _behaviour_was_seen(behaviour_id):
		return false

	var rule_id := str(behaviour.get("rule_id", ""))
	if rule_id.is_empty():
		return false
	if _stage_index(RuleLearner.stage_for(rule_id)) < _stage_index(str(behaviour.get("stage_min", "learned"))):
		return false

	var current_phase := DataRegistry.phase_index(GameState.get_phase())
	var min_phase := DataRegistry.phase_index(str(behaviour.get("phase_min", "arrival")))
	if min_phase >= 0 and current_phase < min_phase:
		return false
	var max_phase_id := str(behaviour.get("phase_max", ""))
	if not max_phase_id.is_empty():
		var max_phase := DataRegistry.phase_index(max_phase_id)
		if max_phase >= 0 and current_phase > max_phase:
			return false

	return _requirements_match(behaviour.get("requirements", {}))

func _commit_behaviour(behaviour: Dictionary) -> Dictionary:
	GameState.apply_state_deltas(behaviour.get("state_deltas", {}))
	var behaviour_id := str(behaviour.get("id", ""))
	var episode := MemorySystem.record_activity("behaviour.%s" % behaviour_id, {
		"id": behaviour_id,
		"label_key": behaviour.get("label_key", "behaviour.%s.label" % behaviour_id),
		"state_deltas": behaviour.get("state_deltas", {}),
		"rule_evidence": behaviour.get("rule_evidence", {}),
		"memory_tags": behaviour.get("memory_tags", []),
		"consequence_key": behaviour.get("consequence_key", "")
	})
	var changed_rules := RuleLearner.absorb_episode(episode)
	_mark_behaviour_seen(behaviour_id)
	SaveManager.save_game(GameState.to_save_dict())
	return {
		"type": "outcome",
		"text_key": behaviour.get("text_key", ""),
		"episode_id": episode.get("id", ""),
		"changed_rules": changed_rules,
		"effect_deltas": behaviour.get("state_deltas", {}),
		"consequence_key": behaviour.get("consequence_key", "")
	}

func _stage_index(stage: String) -> int:
	var stages := ["absent", "noticed", "learned", "dominant"]
	return maxi(0, stages.find(stage))

func _start_eligible_event(action_id: String) -> Dictionary:
	for event in DataRegistry.events:
		if str(event.get("action_id", "")) != action_id:
			continue
		if _event_is_eligible(event):
			return start_event(str(event.get("id", "")))
	return {}

func _start_eligible_minigame(action_id: String) -> Dictionary:
	var eligible := []
	for minigame in DataRegistry.minigames:
		if str(minigame.get("action_id", "")) != action_id:
			continue
		if _minigame_is_eligible(minigame):
			eligible.append(minigame)
	if eligible.is_empty():
		return {}
	return _build_minigame(_choose_minigame(eligible))

func _choose_minigame(eligible: Array) -> Dictionary:
	var counts: Dictionary = GameState.narrative.get("minigame_counts", {})
	var last_id := str(GameState.narrative.get("last_minigame_id", ""))
	var chosen: Dictionary = eligible[0]
	var chosen_score := 999999
	for minigame in eligible:
		var minigame_id := str(minigame.get("id", ""))
		var score := int(counts.get(minigame_id, 0)) * 2
		if eligible.size() > 1 and minigame_id == last_id:
			score += 1
		if score < chosen_score:
			chosen = minigame
			chosen_score = score
	return chosen

func _build_minigame(minigame: Dictionary) -> Dictionary:
	match str(minigame.get("kind", "pattern")):
		"order":
			return _build_order_minigame(minigame)
		"path":
			return _build_path_minigame(minigame)
		_:
			return _build_pattern_minigame(minigame)

func _minigame_is_eligible(minigame: Dictionary) -> bool:
	var current_phase := DataRegistry.phase_index(GameState.get_phase())
	var min_phase := DataRegistry.phase_index(str(minigame.get("phase_min", "arrival")))
	if min_phase >= 0 and current_phase < min_phase:
		return false
	var max_phase_id := str(minigame.get("phase_max", ""))
	if not max_phase_id.is_empty():
		var max_phase := DataRegistry.phase_index(max_phase_id)
		if max_phase >= 0 and current_phase > max_phase:
			return false
	return _requirements_match(minigame.get("requirements", {}))

func _build_pattern_minigame(minigame: Dictionary) -> Dictionary:
	var tokens: Array = minigame.get("tokens", [])
	if tokens.is_empty():
		return {}

	var sequence := []
	var length := _minigame_sequence_length(minigame)
	for _index in range(length):
		var token = RNGService.pick(tokens)
		if typeof(token) == TYPE_DICTIONARY:
			var token_id := str(token.get("id", ""))
			if not token_id.is_empty():
				sequence.append(token_id)

	if sequence.is_empty():
		return {}

	return {
		"type": "pattern_game",
		"mode": "pattern",
		"id": minigame.get("id", ""),
		"prompt_key": minigame.get("prompt_key", "minigame.pattern.prompt"),
		"input_key": minigame.get("input_key", "minigame.pattern.input"),
		"empty_input_key": minigame.get("empty_input_key", "minigame.pattern.input.empty"),
		"clear_key": minigame.get("clear_key", "minigame.pattern.clear"),
		"leave_key": minigame.get("leave_key", "minigame.pattern.leave"),
		"left_key": minigame.get("left_key", "minigame.pattern.left"),
		"sequence": sequence,
		"tokens": tokens
	}

func _build_order_minigame(minigame: Dictionary) -> Dictionary:
	var tokens: Array = minigame.get("tokens", [])
	if tokens.is_empty():
		return {}

	var target_order: Array = minigame.get("target_order", [])
	if target_order.is_empty():
		for token in tokens:
			if typeof(token) == TYPE_DICTIONARY:
				var token_id := str(token.get("id", ""))
				if not token_id.is_empty():
					target_order.append(token_id)

	if target_order.is_empty():
		return {}

	return {
		"type": "sort_game",
		"mode": "sort",
		"id": minigame.get("id", ""),
		"prompt_key": minigame.get("prompt_key", "minigame.room_order.prompt"),
		"input_key": minigame.get("input_key", "minigame.room_order.input"),
		"empty_input_key": minigame.get("empty_input_key", "minigame.room_order.input.empty"),
		"clear_key": minigame.get("clear_key", "minigame.room_order.clear"),
		"leave_key": minigame.get("leave_key", "minigame.room_order.leave"),
		"left_key": minigame.get("left_key", "minigame.room_order.left"),
		"sequence": target_order.duplicate(),
		"tokens": tokens
	}

func _build_path_minigame(minigame: Dictionary) -> Dictionary:
	var tokens: Array = minigame.get("tokens", [])
	if tokens.is_empty():
		return {}

	var target_order: Array = minigame.get("target_order", [])
	if target_order.is_empty():
		return {}

	return {
		"type": "path_game",
		"mode": "path",
		"id": minigame.get("id", ""),
		"prompt_key": minigame.get("prompt_key", "minigame.door_path.prompt"),
		"input_key": minigame.get("input_key", "minigame.door_path.input"),
		"empty_input_key": minigame.get("empty_input_key", "minigame.door_path.input.empty"),
		"clear_key": minigame.get("clear_key", "minigame.door_path.clear"),
		"leave_key": minigame.get("leave_key", "minigame.door_path.leave"),
		"left_key": minigame.get("left_key", "minigame.door_path.left"),
		"sequence": target_order.duplicate(),
		"tokens": tokens
	}

func _minigame_sequence_length(minigame: Dictionary) -> int:
	var lengths: Dictionary = minigame.get("sequence_lengths", {})
	return maxi(1, int(lengths.get(GameState.get_phase(), minigame.get("sequence_length", 3))))

func _event_is_eligible(event: Dictionary) -> bool:
	var current_phase := DataRegistry.phase_index(GameState.get_phase())
	var min_phase := DataRegistry.phase_index(str(event.get("phase_min", "arrival")))
	if min_phase >= 0 and current_phase < min_phase:
		return false
	var max_phase_id := str(event.get("phase_max", ""))
	if not max_phase_id.is_empty():
		var max_phase := DataRegistry.phase_index(max_phase_id)
		if max_phase >= 0 and current_phase > max_phase:
			return false

	var periods: Array = event.get("time_periods", [])
	if not periods.is_empty() and not periods.has(GameClock.get_period()):
		return false

	var event_id := str(event.get("id", ""))
	if bool(event.get("once_per_life", false)) and _event_was_completed(event_id):
		return false

	return _requirements_match(event.get("requirements", {}))

func _requirements_match(requirements: Dictionary) -> bool:
	var state: Dictionary = GameState.creature.get("state", {})
	for key in requirements.keys():
		var value = requirements[key]
		match str(key):
			"state_min":
				for state_key in value.keys():
					if float(state.get(state_key, 0.0)) < float(value[state_key]):
						return false
			"state_max":
				for state_key in value.keys():
					if float(state.get(state_key, 0.0)) > float(value[state_key]):
						return false
			"rule_min":
				for rule_id in value.keys():
					if GameState.get_rule_strength(str(rule_id)) < float(value[rule_id]):
						return false
			"open_promise_id":
				if not MemorySystem.has_open_promise(str(value)):
					return false
			"unresolved_tags_any":
				if not MemorySystem.has_unresolved_tags(value):
					return false
			"consequence_key_min":
				for consequence_key in value.keys():
					if MemorySystem.count_consequence(str(consequence_key)) < int(value[consequence_key]):
						return false
			"promise_status_min":
				for status in value.keys():
					if MemorySystem.count_promises_by_status(str(status)) < int(value[status]):
						return false
			"memory_query":
				if MemorySystem.find_episodes(value).is_empty():
					return false
			_:
				var requirement_key := str(key)
				if requirement_key.ends_with("_min"):
					var subject := requirement_key.trim_suffix("_min")
					if _requirement_value(subject) < float(value):
						return false
				elif requirement_key.ends_with("_max"):
					var subject := requirement_key.trim_suffix("_max")
					if _requirement_value(subject) > float(value):
						return false
	return true

func _event_params(event: Dictionary) -> Dictionary:
	var params := {}
	if event.has("memory_quote_query"):
		params.merge(MemorySystem.quote_params_for_query(event.get("memory_quote_query", {})), true)
	return params

func _requirement_value(subject: String) -> float:
	if subject == "age_days":
		return float(GameState.creature.get("age_days", 1))
	return GameState.get_state_value(subject)

func _arrays_match(left: Array, right: Array) -> bool:
	if left.size() != right.size():
		return false
	for i in range(left.size()):
		if str(left[i]) != str(right[i]):
			return false
	return true

func _mark_minigame_played(minigame_id: String) -> void:
	var counts: Dictionary = GameState.narrative.get("minigame_counts", {})
	counts[minigame_id] = int(counts.get(minigame_id, 0)) + 1
	GameState.narrative["minigame_counts"] = counts
	GameState.narrative["last_minigame_id"] = minigame_id

func _mark_event_seen(event_id: String) -> void:
	var seen: Array = GameState.narrative.get("seen_events", [])
	if not seen.has(event_id):
		seen.append(event_id)
	GameState.narrative["seen_events"] = seen

func _mark_event_completed(event_id: String) -> void:
	var completed: Array = GameState.narrative.get("completed_events", [])
	if not completed.has(event_id):
		completed.append(event_id)
	GameState.narrative["completed_events"] = completed

func _event_was_completed(event_id: String) -> bool:
	var completed: Array = GameState.narrative.get("completed_events", [])
	return completed.has(event_id)

func _mark_behaviour_seen(behaviour_id: String) -> void:
	var seen: Array = GameState.narrative.get("seen_behaviours", [])
	if not seen.has(behaviour_id):
		seen.append(behaviour_id)
	GameState.narrative["seen_behaviours"] = seen

func _behaviour_was_seen(behaviour_id: String) -> bool:
	var seen: Array = GameState.narrative.get("seen_behaviours", [])
	return seen.has(behaviour_id)

func _status_message() -> Dictionary:
	var state: Dictionary = GameState.creature.get("state", {})
	return {
		"type": "message",
		"text_key": "action.status.message",
		"params": {
			"day": int(GameState.creature.get("age_days", 1)),
			"phase": LocalizationManager.text(GameState.get_phase_label_key()),
			"hunger": int(state.get("hunger", 0)),
			"trust": int(state.get("trust", 0)),
			"autonomy": int(state.get("autonomy", 0))
		}
	}

func _archive_message() -> Dictionary:
	var lines := MemorySystem.archive_lines()
	if lines.is_empty():
		return _message("archive.empty")
	return {
		"type": "raw_message",
		"text": "%s\n%s" % [LocalizationManager.text("archive.title"), "\n".join(lines)]
	}

func _message(text_key: String, params: Dictionary = {}) -> Dictionary:
	return {"type": "message", "text_key": text_key, "params": params}
