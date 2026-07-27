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

const SAMPLE_RATE := 22050
const PLAYER_COUNT := 8
const BASE_VOLUME_DB := -17.0
const SFX_DEFS := {
	"ui.click": [
		{"freq": 760.0, "duration": 0.028, "wave": "square", "volume": 0.16}
	],
	"ui.choice": [
		{"freq": 620.0, "duration": 0.035, "wave": "triangle", "volume": 0.15},
		{"freq": 820.0, "duration": 0.045, "wave": "triangle", "volume": 0.12}
	],
	"ui.confirm": [
		{"freq": 520.0, "duration": 0.04, "wave": "triangle", "volume": 0.14},
		{"freq": 740.0, "duration": 0.05, "wave": "triangle", "volume": 0.16}
	],
	"ui.cancel": [
		{"freq": 420.0, "duration": 0.035, "wave": "square", "volume": 0.12},
		{"freq": 280.0, "duration": 0.055, "wave": "triangle", "volume": 0.11}
	],
	"ui.event": [
		{"freq": 360.0, "duration": 0.05, "wave": "triangle", "volume": 0.12},
		{"freq": 520.0, "duration": 0.07, "wave": "triangle", "volume": 0.14}
	],
	"ui.callback": [
		{"freq": 260.0, "duration": 0.09, "wave": "sine", "volume": 0.13, "slide": -42.0},
		{"freq": 390.0, "duration": 0.12, "wave": "sine", "volume": 0.10, "slide": -28.0}
	],
	"action.status": [
		{"freq": 480.0, "duration": 0.04, "wave": "triangle", "volume": 0.13}
	],
	"action.feed": [
		{"freq": 360.0, "duration": 0.045, "wave": "triangle", "volume": 0.13},
		{"freq": 560.0, "duration": 0.05, "wave": "triangle", "volume": 0.15}
	],
	"action.play": [
		{"freq": 560.0, "duration": 0.04, "wave": "square", "volume": 0.12},
		{"freq": 720.0, "duration": 0.04, "wave": "square", "volume": 0.12},
		{"freq": 900.0, "duration": 0.05, "wave": "triangle", "volume": 0.13}
	],
	"action.teach": [
		{"freq": 440.0, "duration": 0.055, "wave": "sine", "volume": 0.14},
		{"freq": 660.0, "duration": 0.055, "wave": "sine", "volume": 0.13}
	],
	"action.talk": [
		{"freq": 520.0, "duration": 0.045, "wave": "triangle", "volume": 0.12},
		{"freq": 610.0, "duration": 0.045, "wave": "triangle", "volume": 0.12},
		{"freq": 540.0, "duration": 0.04, "wave": "triangle", "volume": 0.10}
	],
	"action.care": [
		{"freq": 320.0, "duration": 0.07, "wave": "sine", "volume": 0.12},
		{"freq": 410.0, "duration": 0.08, "wave": "sine", "volume": 0.11}
	],
	"action.discipline": [
		{"freq": 230.0, "duration": 0.075, "wave": "square", "volume": 0.11, "slide": -35.0}
	],
	"action.observe": [
		{"freq": 700.0, "duration": 0.035, "wave": "sine", "volume": 0.10},
		{"freq": 940.0, "duration": 0.055, "wave": "sine", "volume": 0.10}
	],
	"action.archive": [
		{"freq": 300.0, "duration": 0.035, "wave": "noise", "volume": 0.08},
		{"freq": 500.0, "duration": 0.055, "wave": "triangle", "volume": 0.10}
	],
	"action.door": [
		{"freq": 190.0, "duration": 0.09, "wave": "triangle", "volume": 0.13, "slide": -18.0},
		{"freq": 520.0, "duration": 0.035, "wave": "sine", "volume": 0.09}
	],
	"save.ok": [
		{"freq": 440.0, "duration": 0.045, "wave": "triangle", "volume": 0.13},
		{"freq": 660.0, "duration": 0.045, "wave": "triangle", "volume": 0.14},
		{"freq": 880.0, "duration": 0.06, "wave": "triangle", "volume": 0.13}
	],
	"save.fail": [
		{"freq": 260.0, "duration": 0.08, "wave": "square", "volume": 0.12},
		{"freq": 190.0, "duration": 0.12, "wave": "triangle", "volume": 0.10}
	],
	"minigame.token": [
		{"freq": 520.0, "duration": 0.035, "wave": "square", "volume": 0.10},
		{"freq": 780.0, "duration": 0.04, "wave": "triangle", "volume": 0.10}
	],
	"minigame.success": [
		{"freq": 520.0, "duration": 0.045, "wave": "triangle", "volume": 0.13},
		{"freq": 700.0, "duration": 0.045, "wave": "triangle", "volume": 0.15},
		{"freq": 980.0, "duration": 0.08, "wave": "sine", "volume": 0.14}
	],
	"minigame.failure": [
		{"freq": 420.0, "duration": 0.05, "wave": "square", "volume": 0.12},
		{"freq": 260.0, "duration": 0.09, "wave": "triangle", "volume": 0.11}
	],
	"outcome.good": [
		{"freq": 460.0, "duration": 0.04, "wave": "sine", "volume": 0.12},
		{"freq": 610.0, "duration": 0.06, "wave": "sine", "volume": 0.13}
	],
	"outcome.tense": [
		{"freq": 300.0, "duration": 0.08, "wave": "triangle", "volume": 0.11},
		{"freq": 240.0, "duration": 0.10, "wave": "sine", "volume": 0.10}
	],
	"outcome.neutral": [
		{"freq": 390.0, "duration": 0.045, "wave": "triangle", "volume": 0.10}
	],
	"reset": [
		{"freq": 860.0, "duration": 0.035, "wave": "square", "volume": 0.09},
		{"freq": 620.0, "duration": 0.04, "wave": "square", "volume": 0.10},
		{"freq": 420.0, "duration": 0.07, "wave": "triangle", "volume": 0.11}
	],
	"voice.happy": [
		{"freq": 620.0, "duration": 0.035, "wave": "triangle", "volume": 0.11},
		{"freq": 820.0, "duration": 0.045, "wave": "triangle", "volume": 0.10},
		{"freq": 760.0, "duration": 0.035, "wave": "sine", "volume": 0.08}
	],
	"voice.curious": [
		{"freq": 520.0, "duration": 0.04, "wave": "sine", "volume": 0.09, "slide": 45.0},
		{"freq": 690.0, "duration": 0.055, "wave": "sine", "volume": 0.09, "slide": 65.0}
	],
	"voice.tense": [
		{"freq": 390.0, "duration": 0.055, "wave": "triangle", "volume": 0.10, "slide": -45.0},
		{"freq": 310.0, "duration": 0.07, "wave": "sine", "volume": 0.08, "slide": -35.0}
	],
	"voice.sleepy": [
		{"freq": 280.0, "duration": 0.12, "wave": "sine", "volume": 0.08, "slide": -30.0},
		{"freq": 250.0, "duration": 0.10, "wave": "sine", "volume": 0.07, "slide": -18.0}
	],
	"voice.door": [
		{"freq": 360.0, "duration": 0.05, "wave": "sine", "volume": 0.09},
		{"freq": 540.0, "duration": 0.06, "wave": "sine", "volume": 0.08},
		{"freq": 420.0, "duration": 0.05, "wave": "triangle", "volume": 0.07}
	],
	"voice.repair": [
		{"freq": 430.0, "duration": 0.06, "wave": "triangle", "volume": 0.09},
		{"freq": 570.0, "duration": 0.06, "wave": "sine", "volume": 0.09},
		{"freq": 640.0, "duration": 0.08, "wave": "sine", "volume": 0.08}
	],
	"voice.secret": [
		{"freq": 480.0, "duration": 0.035, "wave": "noise", "volume": 0.04},
		{"freq": 610.0, "duration": 0.055, "wave": "sine", "volume": 0.08},
		{"freq": 360.0, "duration": 0.05, "wave": "triangle", "volume": 0.06}
	]
}

var muted := false
var streams: Dictionary = {}
var players: Array = []
var next_player := 0

func _ready() -> void:
	_build_players()
	_build_streams()

func _exit_tree() -> void:
	for player in players:
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
	players.clear()
	streams.clear()

func set_muted(value: bool) -> void:
	muted = value

func is_muted() -> bool:
	return muted

func play_ui(kind := "click") -> void:
	play("ui.%s" % kind)

func play_action(action_id: String) -> void:
	play("action.%s" % action_id)

func play_save(success: bool) -> void:
	play("save.ok" if success else "save.fail")

func play_token(token_id: String, progress: int, total: int) -> void:
	var pitch := 0.92 + clampf(float(progress) / maxf(float(total), 1.0), 0.0, 1.0) * 0.32
	match token_id:
		"door":
			pitch *= 0.82
		"light", "up":
			pitch *= 1.15
		"down":
			pitch *= 0.75
		"bowl", "left":
			pitch *= 0.94
		"notice":
			pitch *= 0.88
		"name":
			pitch *= 1.05
		"return":
			pitch *= 1.12
		"rest":
			pitch *= 0.78
	play("minigame.token", 0.0, pitch)

func play_minigame_result(success: bool) -> void:
	play("minigame.success" if success else "minigame.failure")
	play_voice("happy" if success else "tense", -3.0)

func play_outcome(effect_deltas: Dictionary, consequence_key := "") -> void:
	var key := str(consequence_key)
	if key.contains("failure") or key.contains("blocked") or key.contains("overridden") or key.contains("covered") or key.contains("avoided"):
		play("outcome.tense")
		play_voice("tense", -4.0)
		return
	if key.contains("success") or key.contains("repair") or key.contains("fulfilled") or key.contains("shared") or key.contains("respected"):
		play("outcome.good")
		play_voice("repair" if key.contains("repair") else "happy", -4.0)
		return
	if key.contains("door"):
		play_voice("door", -4.0)
		return
	if key.contains("secret") or key.contains("archive"):
		play_voice("secret", -5.0)
		return

	var mood := 0.0
	for state_key in effect_deltas.keys():
		var value := float(effect_deltas[state_key])
		match str(state_key):
			"hunger", "fear", "resentment":
				mood -= value
			"health", "comfort", "trust", "attachment", "curiosity", "openness", "reciprocity", "repair_confidence", "autonomy":
				mood += value
			_:
				mood += value * 0.25
	if mood < -0.5:
		play("outcome.tense")
		play_voice("tense", -4.0)
	elif mood > 0.5:
		play("outcome.good")
		play_voice("happy", -4.0)
	else:
		play("outcome.neutral")
		play_voice("curious", -6.0)

func play_voice(kind: String, volume_offset_db := 0.0, pitch := 1.0) -> void:
	var phase_pitch := 1.0
	match GameState.get_phase():
		"arrival":
			phase_pitch = 1.16
		"dependency":
			phase_pitch = 1.08
		"questioning":
			phase_pitch = 0.96
		"autonomy", "inversion":
			phase_pitch = 0.90
	play("voice.%s" % kind, volume_offset_db - 1.0, pitch * phase_pitch)

func play(key: String, volume_offset_db := 0.0, pitch := 1.0) -> void:
	if muted or not streams.has(key) or players.is_empty():
		return
	var player := players[next_player % players.size()] as AudioStreamPlayer
	next_player += 1
	player.stop()
	player.stream = streams[key]
	player.volume_db = BASE_VOLUME_DB + volume_offset_db
	player.pitch_scale = pitch
	player.play()

func _build_players() -> void:
	for i in range(PLAYER_COUNT):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		players.append(player)

func _build_streams() -> void:
	streams.clear()
	for key in SFX_DEFS.keys():
		streams[str(key)] = _build_stream(SFX_DEFS[key])

func _build_stream(notes: Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	for note in notes:
		_append_note(bytes, note)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	return stream

func _append_note(bytes: PackedByteArray, note: Dictionary) -> void:
	var duration := float(note.get("duration", 0.05))
	var sample_count := maxi(1, int(duration * float(SAMPLE_RATE)))
	var freq := float(note.get("freq", 440.0))
	var wave := str(note.get("wave", "sine"))
	var volume := float(note.get("volume", 0.12))
	var slide := float(note.get("slide", 0.0))
	for i in range(sample_count):
		var progress := float(i) / maxf(float(sample_count - 1), 1.0)
		var t := float(i) / float(SAMPLE_RATE)
		var current_freq := maxf(1.0, freq + slide * progress)
		var env := _envelope(t, duration, progress)
		var raw := _wave_sample(wave, current_freq, t, float(i))
		_append_s16(bytes, raw * volume * env)

func _envelope(t: float, duration: float, progress: float) -> float:
	var attack := 0.012
	var release := 0.026
	var attack_amp := clampf(t / attack, 0.0, 1.0)
	var release_amp := clampf((duration - t) / release, 0.0, 1.0)
	return minf(minf(attack_amp, release_amp), sin(progress * PI))

func _wave_sample(wave: String, freq: float, t: float, index: float) -> float:
	match wave:
		"square":
			return 1.0 if sin(t * freq * TAU) >= 0.0 else -1.0
		"triangle":
			var phase := fmod(t * freq, 1.0)
			return 4.0 * absf(phase - 0.5) - 1.0
		"noise":
			return _stable_noise(index + freq)
		_:
			return sin(t * freq * TAU)

func _stable_noise(seed_value: float) -> float:
	var value := sin(seed_value * 12.9898) * 43758.5453
	return (value - floor(value)) * 2.0 - 1.0

func _append_s16(bytes: PackedByteArray, sample: float) -> void:
	var value := int(clampf(sample, -1.0, 1.0) * 32767.0)
	if value < 0:
		value += 65536
	bytes.append(value & 0xff)
	bytes.append((value >> 8) & 0xff)
