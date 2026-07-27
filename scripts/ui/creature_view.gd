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

extends Control

const ROOM_TEXTURE: Texture2D = preload("res://art/room/room_base.png")
const DOOR_TEXTURE: Texture2D = preload("res://art/room/door_closed.png")
const PROPS_TEXTURE: Texture2D = preload("res://art/room/props_base.png")
const CREATURE_IDLE: Texture2D = preload("res://art/creature/mimotchi_idle.png")
const CREATURE_BLINK: Texture2D = preload("res://art/creature/mimotchi_blink.png")

var blink := 0.0
var activity := "idle"
var activity_time := 0.0
var feedback_kind := ""
var feedback_time := 0.0
var feedback_duration := 0.0

func _ready() -> void:
	if not GameState.state_changed.is_connected(_on_game_state_changed):
		GameState.state_changed.connect(_on_game_state_changed)

func set_activity(next_activity: String) -> void:
	activity = next_activity
	activity_time = 0.0
	queue_redraw()

func pulse_effect(kind: String) -> void:
	feedback_kind = kind
	feedback_duration = 0.42
	match kind:
		"callback", "reset":
			feedback_duration = 0.72
		"success", "failure":
			feedback_duration = 0.56
		"door":
			feedback_duration = 0.62
	feedback_time = feedback_duration
	queue_redraw()

func _process(delta: float) -> void:
	var should_redraw := false
	if not GameState.settings.get("reduced_motion", false):
		blink = fmod(blink + delta, 3.0)
		activity_time += delta
		if activity != "idle" and activity_time > 4.0:
			activity = "idle"
		should_redraw = true
	if feedback_time > 0.0:
		feedback_time = maxf(0.0, feedback_time - delta)
		should_redraw = true
	if should_redraw:
		queue_redraw()

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var room_effects := _room_effects()
	draw_rect(rect, Color("#11161a"))
	draw_texture_rect(ROOM_TEXTURE, rect, false, _room_tint(room_effects))

	var floor_y := size.y - 22
	_draw_wall_memory_marks(room_effects, floor_y)
	_draw_floor_memory_marks(room_effects, floor_y)

	var door_rect := Rect2(Vector2(size.x - 48, floor_y - 64), Vector2(32, 64))
	draw_texture_rect(DOOR_TEXTURE, door_rect, false, _door_tint(room_effects))
	_draw_door_marks(room_effects, door_rect)

	var props_rect := Rect2(Vector2(18, floor_y - 32) + _props_offset(room_effects), Vector2(96, 32))
	draw_texture_rect(PROPS_TEXTURE, props_rect, false, _props_tint(room_effects))
	_draw_prop_marks(room_effects, props_rect)

	var effective_activity := _effective_activity()
	var creature_texture: Texture2D = CREATURE_IDLE
	if blink >= 2.82:
		creature_texture = CREATURE_BLINK
	var creature_size := Vector2(78, 78) * _phase_scale() * _activity_scale(effective_activity)
	var creature_center := Vector2(size.x * 0.5, floor_y - 54)
	creature_center += _activity_offset(effective_activity)
	creature_center += _feedback_offset()
	creature_center.y += sin(activity_time * 3.2) * _activity_bob(effective_activity)
	var creature_pos := creature_center - creature_size * 0.5
	draw_texture_rect(creature_texture, Rect2(creature_pos, creature_size), false, _activity_tint(effective_activity))
	_draw_activity_marks(effective_activity, creature_center, creature_size)
	_draw_feedback_effects(floor_y, creature_center)

func _on_game_state_changed() -> void:
	queue_redraw()

func _effective_activity() -> String:
	if activity != "idle":
		return activity
	var state: Dictionary = GameState.creature.get("state", {})
	if float(state.get("hunger", 0.0)) >= 76.0:
		return "hungry_idle"
	if float(state.get("energy", 100.0)) <= 24.0:
		return "tired_idle"
	if float(state.get("fear", 0.0)) >= 32.0:
		return "anxious_idle"
	if float(state.get("autonomy", 0.0)) >= 56.0:
		return "autonomy_idle"
	return "idle"

func _phase_scale() -> float:
	match GameState.get_phase():
		"imitation":
			return 1.04
		"questioning":
			return 1.08
		"autonomy":
			return 1.12
	return 1.0 + clamp(float(int(GameState.creature.get("age_days", 1)) - 1) * 0.01, 0.0, 0.06)

func _phase_tint() -> Color:
	match GameState.get_phase():
		"arrival":
			return Color("#f5fff6")
		"imitation":
			return Color("#d8fff4")
		"questioning":
			return Color("#d7f3ff")
		"autonomy":
			return Color("#f0ffe0")
	return Color.WHITE

func _activity_tint(effective_activity: String) -> Color:
	var tint := _phase_tint()
	match effective_activity:
		"hungry_idle":
			return tint.lerp(Color("#fff0ba"), 0.22)
		"tired_idle":
			return tint.lerp(Color("#c3d0e9"), 0.26)
		"anxious_idle", "discipline":
			return tint.lerp(Color("#ffd0d5"), 0.22)
		"care":
			return tint.lerp(Color("#ffe1e7"), 0.18)
		"play":
			return tint.lerp(Color("#fff3a8"), 0.16)
		"door":
			return tint.lerp(Color("#d7f3ff"), 0.18)
	return tint

func _activity_scale(effective_activity: String) -> Vector2:
	var bounce: float = absf(sin(activity_time * 5.4))
	match effective_activity:
		"play":
			return Vector2(1.0 + bounce * 0.05, 1.0 - bounce * 0.04)
		"feed":
			return Vector2(1.06, 0.94)
		"care":
			return Vector2(1.03, 1.03)
		"discipline", "anxious_idle":
			return Vector2(0.96 + bounce * 0.02, 1.04)
		"tired_idle":
			return Vector2(1.05, 0.9)
		"reset":
			return Vector2(1.0 + sin(activity_time * 12.0) * 0.04, 1.0 + cos(activity_time * 12.0) * 0.04)
	return Vector2.ONE

func _activity_offset(effective_activity: String) -> Vector2:
	var pulse := sin(activity_time * 5.0)
	match effective_activity:
		"play":
			return Vector2(pulse * 16.0, 0.0)
		"feed":
			return Vector2(-12.0 + pulse * 2.0, 5.0)
		"teach":
			return Vector2(0.0, -6.0)
		"talk":
			return Vector2(pulse * 2.0, -2.0)
		"care":
			return Vector2(0.0, 3.0)
		"discipline":
			return Vector2(-pulse * 3.0, 0.0)
		"observe":
			return Vector2(-22.0, 2.0)
		"archive":
			return Vector2(10.0, 0.0)
		"door":
			return Vector2(52.0, 0.0)
		"hungry_idle":
			return Vector2(-4.0 + pulse * 1.4, 4.0)
		"tired_idle":
			return Vector2(0.0, 9.0)
		"anxious_idle":
			return Vector2(pulse * 3.0, 0.0)
		"autonomy_idle":
			return Vector2(8.0 + pulse * 1.5, -2.0)
		"reset":
			return Vector2(sin(activity_time * 12.0) * 5.0, -3.0)
	return Vector2.ZERO

func _activity_bob(effective_activity: String) -> float:
	if effective_activity in ["idle", "care", "feed", "hungry_idle", "tired_idle"]:
		return 1.0
	if effective_activity == "play":
		return 5.0
	if effective_activity == "reset":
		return 4.0
	return 2.0

func _feedback_amount() -> float:
	if feedback_time <= 0.0 or feedback_duration <= 0.0:
		return 0.0
	return clampf(feedback_time / feedback_duration, 0.0, 1.0)

func _feedback_offset() -> Vector2:
	var amount := _feedback_amount()
	if amount <= 0.0 or GameState.settings.get("reduced_motion", false):
		return Vector2.ZERO
	match feedback_kind:
		"failure":
			return Vector2(sin(feedback_time * 72.0) * amount * 4.0, 0.0)
		"success":
			return Vector2(0.0, -sin((1.0 - amount) * PI) * 5.0)
		"door":
			return Vector2(sin(feedback_time * 16.0) * amount * 2.0, 0.0)
		"reset":
			return Vector2(sin(feedback_time * 32.0) * amount * 3.0, cos(feedback_time * 28.0) * amount * 2.0)
	return Vector2.ZERO

func _draw_activity_marks(effective_activity: String, center: Vector2, creature_size: Vector2) -> void:
	match effective_activity:
		"feed":
			var bowl := Rect2(center + Vector2(-48, 24), Vector2(26, 8))
			draw_rect(bowl, Color("#f2c85b"))
			draw_rect(Rect2(bowl.position + Vector2(5, -5), Vector2(16, 5)), Color("#fff0b0"))
		"play":
			var colors := [Color("#ff9a9a"), Color("#f4d35e"), Color("#7bdff2")]
			for i in range(3):
				var x := center.x - 44.0 + float(i * 18)
				var y := center.y - 48.0 + sin(activity_time * 5.0 + float(i)) * 8.0
				draw_rect(Rect2(Vector2(x, y), Vector2(8, 8)), colors[i])
		"teach":
			var book := Rect2(center + Vector2(28, -42), Vector2(26, 18))
			draw_rect(book, Color("#a9b8ee"))
			draw_line(book.position + Vector2(13, 2), book.position + Vector2(13, 16), Color("#31405f"), 1.0)
		"talk":
			var bubble := Rect2(center + Vector2(30, -52), Vector2(34, 18))
			draw_rect(bubble, Color("#d9fff4"))
			draw_rect(Rect2(bubble.position + Vector2(6, 6), Vector2(20, 2)), Color("#20343c"))
		"care":
			draw_circle(center + Vector2(38, -30), 6.0 + sin(activity_time * 4.0) * 1.0, Color("#ff9da8"))
			draw_rect(Rect2(center + Vector2(34, -31), Vector2(8, 2)), Color("#ffd7db"))
			draw_rect(Rect2(center + Vector2(37, -34), Vector2(2, 8)), Color("#ffd7db"))
		"discipline":
			draw_line(center + Vector2(-42, -38), center + Vector2(42, -38), Color("#f2c85b"), 2.0)
		"observe":
			draw_line(center + Vector2(-creature_size.x * 0.25, -10), center + Vector2(-62, 20), Color("#d9fff4"), 1.0)
		"archive":
			var card := Rect2(center + Vector2(34, -42), Vector2(24, 28))
			draw_rect(card, Color("#e9df9d"))
			draw_rect(Rect2(card.position + Vector2(5, 7), Vector2(14, 2)), Color("#25313a"))
			draw_rect(Rect2(card.position + Vector2(5, 13), Vector2(10, 2)), Color("#25313a"))
		"door":
			draw_line(center + Vector2(22, 0), Vector2(size.x - 32, size.y - 56), Color("#d9fff4"), 1.0)
		"hungry_idle":
			var bowl := Rect2(center + Vector2(-50, 26), Vector2(22, 7))
			draw_rect(bowl, Color("#3d4a54"))
			draw_rect(Rect2(bowl.position + Vector2(3, -2), Vector2(16, 2)), Color("#f2c85b"))
		"tired_idle":
			for i in range(3):
				var pos := center + Vector2(32 + float(i * 8), -46 - float(i * 5))
				draw_rect(Rect2(pos, Vector2(6, 2)), Color("#a9b8ee"))
		"anxious_idle":
			draw_line(center + Vector2(-38, -44), center + Vector2(-28, -54), Color("#ff9da8"), 1.0)
			draw_line(center + Vector2(-26, -43), center + Vector2(-16, -53), Color("#ff9da8"), 1.0)
		"autonomy_idle":
			draw_line(center + Vector2(28, -28), Vector2(size.x - 34, size.y - 62), Color("#d9fff4"), 1.0)
			draw_rect(Rect2(Vector2(size.x - 38, size.y - 66), Vector2(8, 8)), Color("#f4d35e"))
		"reset":
			for i in range(4):
				var angle := activity_time * 5.0 + float(i) * TAU / 4.0
				var pos := center + Vector2(cos(angle), sin(angle)) * 48.0
				draw_rect(Rect2(pos, Vector2(5, 5)), Color("#d7fff0"))

func _draw_feedback_effects(floor_y: float, center: Vector2) -> void:
	var amount := _feedback_amount()
	if amount <= 0.0:
		return
	var pulse := sin((1.0 - amount) * PI)
	match feedback_kind:
		"success":
			var colors := [Color("#d9fff4"), Color("#f4d35e"), Color("#7bdff2")]
			for i in range(6):
				var angle := float(i) * TAU / 6.0 + activity_time * 1.2
				var radius := 24.0 + pulse * 22.0 + float(i % 2) * 5.0
				var pos := center + Vector2(cos(angle), sin(angle)) * radius
				draw_rect(Rect2(pos - Vector2(2, 2), Vector2(4, 4)), _with_alpha(colors[i % colors.size()], amount * 0.75))
		"failure":
			for i in range(5):
				var x := center.x - 46.0 + float(i * 23)
				var y := floor_y - 34.0 + sin(activity_time * 8.0 + float(i)) * 4.0
				draw_line(Vector2(x, y), Vector2(x + 10.0, y + 7.0), _with_alpha(Color("#ff9da8"), amount * 0.65), 1.0)
		"door":
			var door_center := Vector2(size.x - 32.0, floor_y - 32.0)
			for i in range(3):
				var radius := 10.0 + pulse * 28.0 + float(i * 8)
				draw_arc(door_center, radius, -PI * 0.65, PI * 0.65, 18, _with_alpha(Color("#d7f3ff"), amount * (0.42 - float(i) * 0.08)), 1.0)
		"archive":
			for i in range(4):
				var y := floor_y - 77.0 + float(i * 9)
				draw_line(Vector2(28.0, y), Vector2(size.x - 54.0, y + pulse * 3.0), _with_alpha(Color("#e9df9d"), amount * 0.35), 1.0)
		"save", "load":
			var x := size.x - 64.0
			var y := 16.0 + pulse * 5.0
			draw_rect(Rect2(Vector2(x, y), Vector2(30, 18)), _with_alpha(Color("#d9fff4"), amount * 0.20))
			draw_line(Vector2(x + 7.0, y + 10.0), Vector2(x + 13.0, y + 15.0), _with_alpha(Color("#d9fff4"), amount * 0.78), 1.0)
			draw_line(Vector2(x + 13.0, y + 15.0), Vector2(x + 24.0, y + 4.0), _with_alpha(Color("#d9fff4"), amount * 0.78), 1.0)
		"callback":
			draw_rect(Rect2(Vector2.ZERO, size), _with_alpha(Color("#e0c8ff"), amount * 0.08))
			for i in range(3):
				var y := floor_y - 90.0 + float(i * 14)
				draw_line(Vector2(26.0, y), Vector2(size.x - 52.0, y), _with_alpha(Color("#e0c8ff"), amount * 0.32), 1.0)
		"reset":
			for i in range(5):
				var radius := 18.0 + pulse * 45.0 + float(i * 7)
				draw_arc(center, radius, 0.0, TAU, 24, _with_alpha(Color("#d7fff0"), amount * (0.32 - float(i) * 0.04)), 1.0)
		"token":
			draw_circle(center + Vector2(0, -38), 4.0 + pulse * 12.0, _with_alpha(Color("#f4d35e"), amount * 0.22))
		"choice":
			draw_line(center + Vector2(24, -42), center + Vector2(45 + pulse * 7.0, -48), _with_alpha(Color("#d9fff4"), amount * 0.55), 1.0)
		_:
			draw_rect(Rect2(Vector2.ZERO, size), _with_alpha(Color("#d9fff4"), amount * 0.04))

func _room_effects() -> Dictionary:
	var effects := {
		"order": 0.0,
		"disorder": 0.0,
		"pattern": 0.0,
		"door": 0.0,
		"control": 0.0,
		"repair": 0.0,
		"object": 0.0,
		"secret": 0.0,
		"sleep": 0.0,
		"boundary": 0.0,
		"inversion": 0.0,
		"promise_open": 0.0,
		"promise_strained": 0.0,
		"promise_broken": 0.0,
		"promise_fulfilled": 0.0
	}

	for consequence in GameState.memory.get("consequences", []):
		var key := str(consequence.get("key", ""))
		match key:
			"consequence.minigame.room_order.success":
				_add_room_effect(effects, "order", 1.0)
			"consequence.minigame.room_order.failure":
				_add_room_effect(effects, "disorder", 1.0)
			"consequence.minigame.pattern.success":
				_add_room_effect(effects, "pattern", 1.0)
			"consequence.minigame.pattern.failure":
				_add_room_effect(effects, "disorder", 0.5)
			"consequence.minigame.door_path.success":
				_add_room_effect(effects, "door", 1.2)
			"consequence.minigame.door_path.failure":
				_add_room_effect(effects, "door", 0.4)
				_add_room_effect(effects, "disorder", 0.4)
			"consequence.minigame.promise_threads.success":
				_add_room_effect(effects, "repair", 1.2)
				_add_room_effect(effects, "promise_fulfilled", 1.0)
			"consequence.minigame.promise_threads.failure":
				_add_room_effect(effects, "promise_strained", 0.8)
				_add_room_effect(effects, "disorder", 0.4)
			"consequence.name.given_softly", "consequence.name.waited":
				_add_room_effect(effects, "object", 0.25)
			"consequence.name.repeated":
				_add_room_effect(effects, "control", 0.25)
				_add_room_effect(effects, "disorder", 0.25)
			"consequence.sleep.stayed", "consequence.sleep.lamp":
				_add_room_effect(effects, "sleep", 0.8)
			"consequence.sleep.closed":
				_add_room_effect(effects, "sleep", 0.4)
				_add_room_effect(effects, "control", 0.6)
			"consequence.no.respected", "consequence.no.alternative":
				_add_room_effect(effects, "boundary", 0.8)
			"consequence.no.overridden":
				_add_room_effect(effects, "control", 0.6)
				_add_room_effect(effects, "boundary", 0.25)
			"consequence.object.kept", "consequence.object.archived":
				_add_room_effect(effects, "object", 1.0)
			"consequence.object.used_reward":
				_add_room_effect(effects, "object", 0.4)
				_add_room_effect(effects, "control", 0.5)
			"consequence.secret.respected", "consequence.secret.opened_together":
				_add_room_effect(effects, "secret", 1.0)
				_add_room_effect(effects, "boundary", 0.4)
			"consequence.secret.opened_alone":
				_add_room_effect(effects, "secret", 0.7)
				_add_room_effect(effects, "control", 0.7)
			"consequence.disobedience.asked", "consequence.disobedience.limit":
				_add_room_effect(effects, "boundary", 0.8)
				_add_room_effect(effects, "order", 0.4)
			"consequence.disobedience.punished":
				_add_room_effect(effects, "control", 0.7)
				_add_room_effect(effects, "disorder", 0.5)
			"consequence.inversion.accepted_rest":
				_add_room_effect(effects, "inversion", 1.0)
				_add_room_effect(effects, "control", 0.6)
			"consequence.inversion.choice_returned", "consequence.inversion.rule_named":
				_add_room_effect(effects, "inversion", 0.8)
				_add_room_effect(effects, "repair", 1.0)
				_add_room_effect(effects, "boundary", 0.5)
			"consequence.questioning.touch_door", "consequence.door.question":
				_add_room_effect(effects, "door", 0.7)
			"consequence.questioning.forbid_door", "consequence.autonomy.take_over", "consequence.behaviour.protective_pause":
				_add_room_effect(effects, "control", 0.8)
			"consequence.repair.specific", "consequence.behaviour.offers_repair":
				_add_room_effect(effects, "repair", 1.0)
			"consequence.repair.avoided":
				_add_room_effect(effects, "disorder", 0.5)
			_:
				pass

	for episode in GameState.memory.get("episodes", []):
		var tags: Array = episode.get("tags", [])
		if tags.has("repair"):
			_add_room_effect(effects, "repair", 0.25)
		if tags.has("secret"):
			_add_room_effect(effects, "secret", 0.22)
		if tags.has("object"):
			_add_room_effect(effects, "object", 0.22)
		if tags.has("sleep"):
			_add_room_effect(effects, "sleep", 0.16)
		if tags.has("boundary") or tags.has("no"):
			_add_room_effect(effects, "boundary", 0.16)
		if tags.has("inversion"):
			_add_room_effect(effects, "inversion", 0.30)
		if tags.has("pattern"):
			_add_room_effect(effects, "pattern", 0.2)
		if tags.has("door"):
			_add_room_effect(effects, "door", 0.15)
		if tags.has("order"):
			_add_room_effect(effects, "order", 0.15)
		if tags.has("mistake") or tags.has("pressure"):
			_add_room_effect(effects, "disorder", 0.15)
		if tags.has("control") or tags.has("protection"):
			if bool(episode.get("unresolved", false)) and episode.get("repaired_by_episode_ids", []).is_empty():
				_add_room_effect(effects, "control", 0.45)
			else:
				_add_room_effect(effects, "control", 0.12)

	for promise in GameState.memory.get("promises", []):
		match str(promise.get("status", "")):
			"open":
				_add_room_effect(effects, "promise_open", 1.0)
			"strained":
				_add_room_effect(effects, "promise_strained", 1.0)
			"broken":
				_add_room_effect(effects, "promise_broken", 1.0)
			"fulfilled":
				_add_room_effect(effects, "promise_fulfilled", 1.0)

	_add_room_effect(effects, "control", GameState.get_rule_strength("protection_overrides_consent") * 0.12)
	_add_room_effect(effects, "repair", GameState.get_rule_strength("harm_can_be_repaired") * 0.1)
	_add_room_effect(effects, "order", GameState.get_state_value("autonomy") * 0.01)
	return effects

func _add_room_effect(effects: Dictionary, key: String, amount: float) -> void:
	effects[key] = float(effects.get(key, 0.0)) + amount

func _effect_strength(effects: Dictionary, key: String, scale := 4.0) -> float:
	return clampf(float(effects.get(key, 0.0)) / scale, 0.0, 1.0)

func _room_tint(effects: Dictionary) -> Color:
	var tint := Color.WHITE
	var order := _effect_strength(effects, "order", 5.0)
	var disorder := _effect_strength(effects, "disorder", 4.0)
	var control := _effect_strength(effects, "control", 4.0)
	var secret := _effect_strength(effects, "secret", 3.0)
	var inversion := _effect_strength(effects, "inversion", 3.0)
	tint = tint.lerp(Color("#d9fff4"), order * 0.12)
	tint = tint.lerp(Color("#fff0ba"), disorder * 0.12)
	tint = tint.lerp(Color("#e0c8ff"), control * 0.10)
	tint = tint.lerp(Color("#b7c2ff"), secret * 0.10)
	tint = tint.lerp(Color("#ffc6d0"), inversion * 0.12)
	return tint

func _door_tint(effects: Dictionary) -> Color:
	var tint := Color.WHITE
	tint = tint.lerp(Color("#d7f3ff"), _effect_strength(effects, "door", 4.0) * 0.25)
	tint = tint.lerp(Color("#ffc6d0"), _effect_strength(effects, "control", 4.0) * 0.18)
	tint = tint.lerp(Color("#f6f0b8"), _effect_strength(effects, "promise_fulfilled", 2.0) * 0.16)
	return tint

func _props_tint(effects: Dictionary) -> Color:
	var tint := Color.WHITE
	tint = tint.lerp(Color("#d9fff4"), _effect_strength(effects, "order", 4.0) * 0.18)
	tint = tint.lerp(Color("#ffe5a8"), _effect_strength(effects, "disorder", 3.0) * 0.20)
	tint = tint.lerp(Color("#f4d35e"), _effect_strength(effects, "object", 3.0) * 0.18)
	return tint

func _props_offset(effects: Dictionary) -> Vector2:
	var disorder := _effect_strength(effects, "disorder", 3.0)
	var order := _effect_strength(effects, "order", 4.0)
	return Vector2(sin(activity_time * 1.7) * disorder * 2.0, disorder * 2.0 - order * 1.0)

func _draw_wall_memory_marks(effects: Dictionary, floor_y: float) -> void:
	var pattern := _effect_strength(effects, "pattern", 4.0)
	if pattern > 0.0:
		var colors := [Color("#ff9a9a"), Color("#f4d35e"), Color("#7bdff2"), Color("#d9fff4")]
		var mark_count := mini(6, int(ceil(float(effects.get("pattern", 0.0)))))
		for i in range(mark_count):
			var pos := Vector2(22 + float(i * 12), 13 + sin(activity_time * 1.6 + float(i)) * 1.5)
			draw_rect(Rect2(pos, Vector2(7, 7)), _with_alpha(colors[i % colors.size()], 0.35 + pattern * 0.35))

	var order := _effect_strength(effects, "order", 5.0)
	if order > 0.0:
		for i in range(5):
			var x := 22.0 + float(i * 34)
			draw_line(Vector2(x, floor_y - 4.0), Vector2(x + 22.0, floor_y - 4.0), _with_alpha(Color("#7fb7aa"), 0.15 + order * 0.35), 1.0)

	var repair := _effect_strength(effects, "repair", 3.0)
	if repair > 0.0:
		for i in range(4):
			var x := size.x * 0.5 - 34.0 + float(i * 18)
			var y := floor_y - 84.0 + sin(activity_time * 2.0 + float(i)) * 1.2
			draw_line(Vector2(x, y), Vector2(x + 8.0, y + 5.0), _with_alpha(Color("#d9fff4"), 0.25 + repair * 0.45), 1.0)
			draw_line(Vector2(x + 8.0, y), Vector2(x, y + 5.0), _with_alpha(Color("#d9fff4"), 0.25 + repair * 0.45), 1.0)

	var secret := _effect_strength(effects, "secret", 3.0)
	if secret > 0.0:
		var box_pos := Vector2(size.x - 92.0, floor_y - 89.0)
		draw_rect(Rect2(box_pos, Vector2(18, 12)), _with_alpha(Color("#b7c2ff"), 0.22 + secret * 0.35))
		draw_rect(Rect2(box_pos + Vector2(6, -5), Vector2(6, 5)), _with_alpha(Color("#b7c2ff"), 0.18 + secret * 0.28))
		draw_rect(Rect2(box_pos + Vector2(8, 5), Vector2(3, 3)), _with_alpha(Color("#f4d35e"), 0.35 + secret * 0.45))

	var sleep := _effect_strength(effects, "sleep", 3.0)
	if sleep > 0.0:
		for i in range(3):
			var pos := Vector2(size.x * 0.5 + 34.0 + float(i * 9), floor_y - 104.0 - float(i * 5))
			draw_rect(Rect2(pos, Vector2(7, 2)), _with_alpha(Color("#a9b8ee"), 0.20 + sleep * 0.45))

	var inversion := _effect_strength(effects, "inversion", 3.0)
	if inversion > 0.0:
		draw_line(Vector2(16.0, 12.0), Vector2(size.x - 16.0, 12.0), _with_alpha(Color("#ffc6d0"), 0.18 + inversion * 0.28), 1.0)
		draw_line(Vector2(16.0, floor_y - 96.0), Vector2(size.x - 16.0, floor_y - 96.0), _with_alpha(Color("#ffc6d0"), 0.16 + inversion * 0.24), 1.0)

func _draw_floor_memory_marks(effects: Dictionary, floor_y: float) -> void:
	var door := _effect_strength(effects, "door", 3.0)
	if door > 0.0:
		var start := Vector2(size.x * 0.5 + 4.0, floor_y - 26.0)
		var end := Vector2(size.x - 34.0, floor_y - 48.0)
		var steps := 5
		for i in range(steps):
			var t := float(i) / float(steps - 1)
			var pos := start.lerp(end, t)
			draw_rect(Rect2(pos - Vector2(2, 2), Vector2(4, 4)), _with_alpha(Color("#d7f3ff"), 0.22 + door * 0.42))

	var disorder := _effect_strength(effects, "disorder", 3.0)
	if disorder > 0.0:
		for i in range(6):
			var x := 16.0 + float((i * 37) % 190)
			var y := floor_y - 11.0 - float((i * 5) % 18)
			draw_rect(Rect2(Vector2(x, y), Vector2(5, 3)), _with_alpha(Color("#f4d35e"), 0.16 + disorder * 0.30))

	var boundary := _effect_strength(effects, "boundary", 3.0)
	if boundary > 0.0:
		var y := floor_y - 18.0
		for i in range(4):
			var x := size.x * 0.5 - 44.0 + float(i * 24)
			draw_line(Vector2(x, y), Vector2(x + 14.0, y - 5.0), _with_alpha(Color("#d9fff4"), 0.18 + boundary * 0.34), 1.0)

func _draw_door_marks(effects: Dictionary, door_rect: Rect2) -> void:
	var door := _effect_strength(effects, "door", 3.0)
	if door > 0.0:
		var glow := _with_alpha(Color("#d7f3ff"), 0.20 + door * 0.38)
		draw_line(door_rect.position + Vector2(-4, 4), door_rect.position + Vector2(-4, door_rect.size.y - 4), glow, 1.0)
		draw_rect(Rect2(door_rect.position + Vector2(door_rect.size.x - 6, 19), Vector2(4, 5)), _with_alpha(Color("#f4d35e"), 0.55 + door * 0.35))

	var control := _effect_strength(effects, "control", 3.5)
	if control > 0.0:
		var bar_color := _with_alpha(Color("#ff9da8"), 0.24 + control * 0.42)
		draw_rect(Rect2(door_rect.position + Vector2(4, 38), Vector2(24, 4)), bar_color)
		draw_rect(Rect2(door_rect.position + Vector2(13, 31), Vector2(7, 7)), _with_alpha(Color("#1b1019"), 0.45 + control * 0.35))

	var strained := _effect_strength(effects, "promise_strained", 2.0)
	var broken := _effect_strength(effects, "promise_broken", 2.0)
	var open := _effect_strength(effects, "promise_open", 2.0)
	var fulfilled := _effect_strength(effects, "promise_fulfilled", 2.0)
	if open + strained + broken + fulfilled > 0.0:
		var thread_color := Color("#f2c85b")
		if strained > 0.0:
			thread_color = Color("#ff9da8")
		elif broken > 0.0:
			thread_color = Color("#a9b8ee")
		elif fulfilled > 0.0:
			thread_color = Color("#d9fff4")
		var promise_strength: float = maxf(maxf(open, strained), maxf(broken, fulfilled))
		draw_line(door_rect.position + Vector2(25, 23), door_rect.position + Vector2(-26, 62), _with_alpha(thread_color, 0.30 + promise_strength * 0.45), 1.0)
		if broken > 0.0:
			var c := door_rect.position + Vector2(-28, 62)
			draw_line(c + Vector2(-4, -4), c + Vector2(4, 4), _with_alpha(thread_color, 0.6), 1.0)
			draw_line(c + Vector2(4, -4), c + Vector2(-4, 4), _with_alpha(thread_color, 0.6), 1.0)

func _draw_prop_marks(effects: Dictionary, props_rect: Rect2) -> void:
	var order := _effect_strength(effects, "order", 4.0)
	if order > 0.0:
		for i in range(3):
			var y := props_rect.position.y + 27.0
			var x := props_rect.position.x + 8.0 + float(i * 27)
			draw_line(Vector2(x, y), Vector2(x + 18.0, y), _with_alpha(Color("#d9fff4"), 0.20 + order * 0.40), 1.0)

	var disorder := _effect_strength(effects, "disorder", 3.0)
	if disorder > 0.0:
		for i in range(4):
			var pos := props_rect.position + Vector2(8 + float(i * 21), -7.0 - sin(activity_time + float(i)) * 2.0)
			draw_rect(Rect2(pos, Vector2(7, 5)), _with_alpha(Color("#fff0ba"), 0.16 + disorder * 0.38))

	var object := _effect_strength(effects, "object", 3.0)
	if object > 0.0:
		var pos := props_rect.position + Vector2(43.0, -11.0 + sin(activity_time * 2.1) * 1.5)
		draw_rect(Rect2(pos, Vector2(16, 6)), _with_alpha(Color("#f4d35e"), 0.24 + object * 0.45))
		draw_line(pos + Vector2(2, 7), pos + Vector2(14, 7), _with_alpha(Color("#d9fff4"), 0.20 + object * 0.34), 1.0)

func _with_alpha(color: Color, alpha: float) -> Color:
	color.a = clampf(alpha, 0.0, 1.0)
	return color
