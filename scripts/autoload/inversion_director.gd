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

## Inversió: el moment en què Mimotchi deixa de ser només objecte de cura i
## comença a aplicar al jugador les regles que li va ensenyar ell.
##
## Tres condicions que no es poden relaxar:
##
## 1. La regla ha de ser **real**. Es tria de `GameState.memory.learned_rules`,
##    no d'una llista de textos bonics. Si el jugador no li ha ensenyat mai que
##    protegir permeti decidir per l'altre, Mimotchi no li tancarà la porta.
## 2. La inversió **cita** un episodi concret de la partida. Sense frase
##    citable la inversió no surt: perdria tot el sentit.
## 3. La inversió **no és sempre negativa**. Una criatura ben cuidada retorna
##    respecte, escolta i reparació amb el mateix mecanisme.
##
## No és necessàriament una escena final. És una fase avançada de la vida.

signal inversion_available(inversion_id)
signal inversion_resolved(inversion_id, response_id)

const DATA_PATH := "res://data/inversions/inversions.json"

const PHASE_ORDER := ["arrival", "dependency", "imitation", "questioning",
		"autonomy", "inversion", "legacy"]

## Distància mínima en episodis entre dues inversions. Si en surten massa
## seguides deixen de ser un moment i passen a ser una mecànica.
const MIN_EPISODES_BETWEEN := 4

var inversions: Array = []


func _ready() -> void:
	reload()


func reload() -> void:
	inversions = []
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("Falta %s" % DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		inversions = (parsed as Dictionary).get("inversions", [])


## Retorna la inversió que toca ara, o buit. Es consulta abans de resoldre una
## acció normal: la inversió té prioritat perquè és Mimotchi qui parla primer.
func select() -> Dictionary:
	if not _cooldown_passed():
		return {}
	var phase_index := PHASE_ORDER.find(GameState.get_phase())
	var autonomy := GameState.get_state_value("autonomy")
	var fired: Array = GameState.narrative.get("fired_inversions", [])

	var candidates := []
	for entry in inversions:
		if not entry is Dictionary:
			continue
		var inversion: Dictionary = entry
		if str(inversion.get("id", "")) in fired:
			continue
		if phase_index < PHASE_ORDER.find(str(inversion.get("phase_min", "questioning"))):
			continue
		if autonomy < float(inversion.get("autonomy_min", 0)):
			continue
		var rule_id := str(inversion.get("rule_id", ""))
		if RuleLearner.confidence_for(rule_id) < float(inversion.get("min_confidence", 0.5)):
			continue
		# Sense episodi citable no hi ha inversió: el que la fa terrible és
		# que Mimotchi et torni una frase teva, no que et bloquegi una porta.
		if MemorySystem.quote_params_for_query(inversion.get("quote_query", {})).is_empty():
			continue
		candidates.append(inversion)

	if candidates.is_empty():
		return {}
	# Guanya la regla més consolidada: la que Mimotchi té més clara.
	candidates.sort_custom(func(a, b):
		return RuleLearner.confidence_for(str(a.get("rule_id", ""))) \
			> RuleLearner.confidence_for(str(b.get("rule_id", ""))))
	return candidates[0]


## Text de presentació amb la cita real injectada.
func presentation(inversion: Dictionary) -> Dictionary:
	var params := MemorySystem.quote_params_for_query(inversion.get("quote_query", {}))
	return {
		"presentation": LocalizationManager.text(
			str(inversion.get("presentation_key", "")), params),
		"prompt": LocalizationManager.text(str(inversion.get("prompt_key", "")), params),
		"quote_params": params
	}


## Aplica la resposta del jugador. La regla es pot reforçar, debilitar o
## transformar-se, i pot néixer una metaregla sobre la reciprocitat.
func resolve(inversion: Dictionary, response: Dictionary) -> Dictionary:
	var rule_id := str(inversion.get("rule_id", ""))
	var before := RuleLearner.confidence_for(rule_id)

	# La regla invertida es mou pel seu compte: acceptar-la la confirma,
	# assenyalar-ne la contradicció l'afebleix.
	var delta := float(response.get("rule_delta", 0.0))
	if not is_zero_approx(delta):
		RuleLearner.adjust_rule(rule_id, delta)

	# Evidència addicional per a altres regles i per a la metaregla.
	var evidence: Dictionary = (response.get("rule_evidence", {}) as Dictionary).duplicate()
	for meta_id in response.get("meta_rule_evidence", {}):
		evidence[meta_id] = float(response["meta_rule_evidence"][meta_id])

	var after := RuleLearner.confidence_for(rule_id)
	var episode := MemorySystem.record_inversion(inversion, response, rule_id, before, after)
	if not evidence.is_empty():
		episode["rule_evidence"] = evidence
		RuleLearner.absorb_episode(episode)

	GameState.apply_state_deltas(response.get("state_deltas", {}))
	_mark_fired(str(inversion.get("id", "")))
	inversion_resolved.emit(str(inversion.get("id", "")), str(response.get("id", "")))
	return episode


func _mark_fired(inversion_id: String) -> void:
	var fired: Array = GameState.narrative.get("fired_inversions", [])
	if inversion_id not in fired:
		fired.append(inversion_id)
	GameState.narrative["fired_inversions"] = fired
	GameState.narrative["last_inversion_episode_count"] = \
		GameState.memory.get("episodes", []).size()


func _cooldown_passed() -> bool:
	var last := int(GameState.narrative.get("last_inversion_episode_count", -99))
	return GameState.memory.get("episodes", []).size() - last >= MIN_EPISODES_BETWEEN
