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

signal locale_changed(locale)

const LANG_DIR := "res://LANG"

## Noms natius de les llengües. Es fan servir al selector d'idioma i NO passen
## per traducció: «Català» ha de llegir-se igual tant si el joc està en català
## com en anglès, perquè és l'única pista que té qui encara no ha triat res.
const NATIVE_NAMES := {
	"ca": "Català",
	"en": "English",
	"es": "Español",
	"fr": "Français",
	"de": "Deutsch",
	"it": "Italiano",
	"pt": "Português",
	"gl": "Galego",
	"eu": "Euskara",
	"oc": "Occitan",
	"nl": "Nederlands",
	"la": "Latina",
}

## Ordre de preferència al selector. El català va primer perquè és la llengua
## original del joc; la resta, alfabèticament.
const PREFERRED_FIRST := "ca"

var available_locales: Dictionary = {}
var current_locale := "ca"

func _ready() -> void:
	reload()
	set_locale(current_locale)

func reload() -> void:
	available_locales.clear()
	var dir := DirAccess.open(LANG_DIR)
	if dir == null:
		push_warning("LANG directory not found: %s" % LANG_DIR)
		return

	for file_name in dir.get_files():
		var extension := file_name.get_extension().to_lower()
		if extension == "po" or extension == "mo":
			_load_translation_file(LANG_DIR.path_join(file_name), extension)

func set_locale(locale: String) -> void:
	current_locale = locale
	TranslationServer.set_locale(locale)
	locale_changed.emit(locale)

## Llengües carregades, amb el català primer. Qualsevol .po nou a LANG/ hi
## apareix sol: la interfície no ha de tenir cap llista d'idiomes escrita.
func sorted_locales() -> Array:
	var locales := available_locales.keys()
	locales.sort()
	if PREFERRED_FIRST in locales:
		locales.erase(PREFERRED_FIRST)
		locales.push_front(PREFERRED_FIRST)
	return locales


## Nom d'una llengua en la seva pròpia llengua. Si no la coneixem, es mostra el
## codi en majúscules: lleig, però honest i diagnosticable.
func native_name(locale: String) -> String:
	return str(NATIVE_NAMES.get(locale, locale.to_upper()))


func text(key: String, params: Dictionary = {}, fallback := "") -> String:
	var value := tr(key)
	if value == key:
		value = fallback if not fallback.is_empty() else key
	for param_key in params.keys():
		value = value.replace("{{%s}}" % param_key, str(params[param_key]))
	return value

func _load_translation_file(path: String, extension: String) -> void:
	var loaded := load(path)
	if loaded is Translation:
		TranslationServer.add_translation(loaded)
		available_locales[loaded.locale] = path
		return

	if extension == "po":
		var parsed := _parse_po(path)
		if parsed != null:
			TranslationServer.add_translation(parsed)
			available_locales[parsed.locale] = path
	else:
		push_warning("MO file could not be imported by Godot: %s" % path)

func _parse_po(path: String) -> Translation:
	if not FileAccess.file_exists(path):
		return null

	var content := FileAccess.get_file_as_string(path)
	var locale := _locale_from_path(path)
	var translation := Translation.new()
	translation.locale = locale

	var msgid := ""
	var msgstr := ""
	var section := ""
	for raw_line in content.split("\n"):
		var line := raw_line.strip_edges()
		if line.begins_with("#") or line.is_empty():
			continue
		if line.begins_with("msgid "):
			_add_po_message(translation, msgid, msgstr)
			msgid = _po_unquote(line.substr(6))
			msgstr = ""
			section = "msgid"
		elif line.begins_with("msgstr "):
			msgstr = _po_unquote(line.substr(7))
			section = "msgstr"
		elif line.begins_with("\""):
			if section == "msgid":
				msgid += _po_unquote(line)
			elif section == "msgstr":
				msgstr += _po_unquote(line)

	_add_po_message(translation, msgid, msgstr)
	return translation

func _add_po_message(translation: Translation, msgid: String, msgstr: String) -> void:
	if msgid.is_empty() or msgstr.is_empty():
		return
	translation.add_message(msgid, msgstr)

func _po_unquote(value: String) -> String:
	var parsed = JSON.parse_string(value.strip_edges())
	if typeof(parsed) == TYPE_STRING:
		return parsed
	return value.strip_edges().trim_prefix("\"").trim_suffix("\"")

func _locale_from_path(path: String) -> String:
	var file_name := path.get_file()
	return file_name.get_basename().split(".")[0]
