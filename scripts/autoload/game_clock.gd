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

signal clock_anomaly_detected(count)

var mode := "HYBRID"
var last_seen_unix := 0
var last_simulated_unix := 0
var highest_seen_unix := 0
var clock_anomaly_count := 0

func bootstrap(clock_data: Dictionary = {}) -> void:
	var now := now_unix()
	mode = str(clock_data.get("mode", DataRegistry.config.get("time_mode", "HYBRID")))
	last_seen_unix = int(clock_data.get("last_seen_unix", now))
	last_simulated_unix = int(clock_data.get("last_simulated_unix", last_seen_unix))
	highest_seen_unix = int(clock_data.get("highest_seen_unix", now))
	clock_anomaly_count = int(clock_data.get("clock_anomaly_count", 0))
	_check_anomaly(now)

func apply_loaded(clock_data: Dictionary) -> void:
	bootstrap(clock_data)

func mark_seen() -> void:
	var now := now_unix()
	_check_anomaly(now)
	last_seen_unix = now
	highest_seen_unix = max(highest_seen_unix, now)

func mark_simulated(unix_time: int) -> void:
	last_simulated_unix = max(last_simulated_unix, unix_time)
	mark_seen()

func now_unix() -> int:
	return int(Time.get_unix_time_from_system())

func get_period() -> String:
	var hour := int(Time.get_datetime_dict_from_system().get("hour", 12))
	if hour >= 5 and hour < 12:
		return "morning"
	if hour >= 12 and hour < 18:
		return "afternoon"
	if hour >= 18 and hour < 23:
		return "evening"
	return "night"

func to_dict() -> Dictionary:
	return {
		"mode": mode,
		"last_seen_unix": last_seen_unix,
		"last_simulated_unix": last_simulated_unix,
		"highest_seen_unix": highest_seen_unix,
		"clock_anomaly_count": clock_anomaly_count
	}

func _check_anomaly(now: int) -> void:
	if highest_seen_unix > 0 and now + 300 < highest_seen_unix:
		clock_anomaly_count += 1
		clock_anomaly_detected.emit(clock_anomaly_count)
