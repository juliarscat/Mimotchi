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

signal save_completed(path)
signal save_loaded(path)
signal save_failed(message)

const DEFAULT_SAVE_NAME := "mimotchi.sav"
const DEFAULT_SAVE_PATH := "user://mimotchi.sav"

var save_path := DEFAULT_SAVE_PATH

func _ready() -> void:
	save_path = str(DataRegistry.config.get("save_path", DEFAULT_SAVE_PATH))

func load_save(path_override := "") -> Dictionary:
	var path := _resolve_save_path(path_override)
	save_path = path
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path).strip_edges()
	if text.is_empty():
		save_failed.emit("Save is empty: %s" % path)
		return {}
	var json := JSON.new()
	var error := json.parse(text)
	if error != OK:
		save_failed.emit("Save is not valid JSON: %s" % path)
		return {}
	var parsed = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		save_failed.emit("Save is not a JSON object.")
		return {}
	save_loaded.emit(path)
	return parsed

func save_game(save_data: Dictionary, path_override := "") -> bool:
	var path := _resolve_save_path(path_override)
	save_path = path
	_backup_existing_save(path)
	GameClock.mark_seen()
	var output_data := save_data.duplicate(true)
	output_data["clock"] = GameClock.to_dict()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		save_failed.emit("Could not write save: %s" % path)
		return false
	file.store_string(JSON.stringify(output_data, "\t"))
	file.close()
	save_completed.emit(path)
	return true

func export_save_text() -> String:
	return JSON.stringify(GameState.to_save_dict(), "\t")

func import_save_text(text: String) -> bool:
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		save_failed.emit("Imported save is not valid JSON.")
		return false
	GameState.load_from_save(parsed)
	return save_game(GameState.to_save_dict())

func get_default_save_path() -> String:
	return str(DataRegistry.config.get("save_path", DEFAULT_SAVE_PATH))

func _resolve_save_path(path_override := "") -> String:
	if not path_override.strip_edges().is_empty():
		return path_override
	if save_path.strip_edges().is_empty():
		return get_default_save_path()
	return save_path

func _backup_existing_save(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var old_text := FileAccess.get_file_as_string(path)
	var backup := FileAccess.open(path + ".backup", FileAccess.WRITE)
	if backup != null:
		backup.store_string(old_text)
		backup.close()
