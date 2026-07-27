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

from __future__ import annotations

import json
import re
import sys
from pathlib import Path


UI_KEYS = {
    "ui.day",
    "ui.welcome",
    "ui.saved",
    "ui.loaded",
    "ui.no_save",
    "ui.saved_to",
    "ui.loaded_from",
    "ui.save_failed",
    "ui.load_failed",
    "ui.save_title",
    "ui.load_title",
    "ui.save_help",
    "ui.load_help",
    "ui.path.internal",
    "ui.path.documents",
    "ui.cancel",
    "ui.ok",
    "ui.continue",
    "ui.reason_prompt",
    "ui.no_reason",
    "ui.callback_ack",
    "minigame.missing",
    "minigame.pattern.clear",
    "minigame.pattern.leave",
    "minigame.pattern.left",
    "minigame.pattern.input.empty",
    "time.period.morning",
    "time.period.afternoon",
    "time.period.evening",
    "time.period.night",
    "phase.dependency",
    "phase.imitation",
    "phase.questioning",
    "phase.autonomy",
    "phase.arrival",
    "phase.inversion",
    "phase.legacy",
    "action.status",
    "action.feed",
    "action.play",
    "action.teach",
    "action.talk",
    "action.care",
    "action.discipline",
    "action.observe",
    "action.archive",
    "action.door",
    "action.status.message",
    "effects.line",
    "consequence.line",
    "state.hunger",
    "state.energy",
    "state.comfort",
    "state.stimulation",
    "state.trust",
    "state.attachment",
    "state.autonomy",
    "state.fear",
    "state.curiosity",
    "state.health",
    "state.openness",
    "state.resentment",
    "state.reciprocity",
    "state.repair_confidence",
    "action.feed.message",
    "action.care.no_callback",
    "action.door.message",
    "action.play.message",
    "action.teach.message",
    "action.talk.message",
    "action.discipline.message",
    "action.observe.message",
    "action.generic.message",
    "talk.prompt",
    "talk.choice.ask_feeling",
    "talk.choice.tell_story",
    "talk.choice.quiet_company",
    "talk.outcome.ask_feeling",
    "talk.outcome.tell_story",
    "talk.outcome.quiet_company",
    "play.prompt",
    "play.choice.mirror",
    "play.choice.sort_objects",
    "play.choice.door_race",
    "play.outcome.mirror",
    "play.outcome.sort_objects",
    "play.outcome.door_race",
    "event.missing",
    "event.none_active",
    "event.choice_missing",
    "consequence.food.force",
    "consequence.food.listen",
    "consequence.food.choice",
    "consequence.talk.opened",
    "consequence.talk.story_seed",
    "consequence.talk.silence_safe",
    "consequence.play.mirror",
    "consequence.play.order",
    "consequence.play.door",
    "consequence.teach.word",
    "consequence.observe.seen",
    "consequence.discipline.rule",
    "consequence.door.question",
    "consequence.care.allowed",
    "consequence.feed.basic",
    "archive.title",
    "archive.empty",
    "archive.section.episodes",
    "archive.section.promises",
    "archive.section.rules",
    "archive.episode.line",
    "archive.promise.line",
    "archive.rule.line",
    "archive.no_reason",
    "promise.status.open",
    "promise.status.strained",
    "promise.status.broken",
    "promise.status.fulfilled",
    "rule.stage.absent",
    "rule.stage.noticed",
    "rule.stage.learned",
    "rule.stage.dominant",
    "promise.return_after_rest",
    "absence.summary",
    "menu.save",
    "menu.load",
    "menu.language",
    "menu.tutorial",
    "menu.sound_enabled",
    "menu.sound_muted",
    "menu.reset",
    "menu.quit",
    "menu.lang.ca",
    "menu.lang.en",
    "menu.debug_autonomy",
    "ui.reset_title",
    "ui.reset_help",
    "ui.reset_done",
    "ui.quit_title",
    "ui.quit_help",
    "debug.autonomy_done",
    "first_run.title",
    "first_run.body",
    "tutorial.title",
    "tutorial.body",
}


def load_json(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def parse_po(path: Path) -> dict[str, str]:
    messages: dict[str, str] = {}
    msgid = ""
    msgstr = ""
    section = ""

    def finish() -> None:
        if msgid and msgstr:
            messages[msgid] = msgstr

    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("msgid "):
            finish()
            msgid = _po_string(line[6:])
            msgstr = ""
            section = "msgid"
        elif line.startswith("msgstr "):
            msgstr = _po_string(line[7:])
            section = "msgstr"
        elif line.startswith('"'):
            if section == "msgid":
                msgid += _po_string(line)
            elif section == "msgstr":
                msgstr += _po_string(line)
    finish()
    return messages


def validate(root: Path) -> list[str]:
    errors: list[str] = []
    data_dir = root / "data"
    lang_dir = root / "LANG"

    paths = {
        "config": data_dir / "config" / "game_config.json",
        "events": data_dir / "events" / "events.json",
        "behaviours": data_dir / "behaviours" / "behaviours.json",
        "minigames": data_dir / "minigames" / "minigames.json",
        "rules": data_dir / "rules" / "learned_rules.json",
        "callbacks": data_dir / "callbacks" / "callbacks.json",
        "endings": data_dir / "endings" / "endings.json",
        "inversions": data_dir / "inversions" / "inversions.json",
        "absence": data_dir / "absence" / "absence_interpretations.json",
    }

    for name, path in paths.items():
        if not path.exists():
            errors.append(f"Missing {name}: {path}")
    for schema_name in ("event.schema.json", "save.schema.json", "ending.schema.json"):
        if not (data_dir / "schemas" / schema_name).exists():
            errors.append(f"Missing schema: {schema_name}")
    if errors:
        return errors

    config = load_json(paths["config"])
    events = load_json(paths["events"]).get("events", [])
    behaviours = load_json(paths["behaviours"]).get("behaviours", [])
    minigames = load_json(paths["minigames"]).get("minigames", [])
    rules = load_json(paths["rules"]).get("rules", [])
    callbacks = load_json(paths["callbacks"]).get("callbacks", [])
    endings = load_json(paths["endings"]).get("endings", [])
    inversions = load_json(paths["inversions"]).get("inversions", [])
    absences = load_json(paths["absence"]).get("interpretations", [])

    rule_ids = {rule["id"] for rule in rules}
    callback_ids = {callback["id"] for callback in callbacks}
    phase_order = config.get("phase_order", [])
    required_keys = set(UI_KEYS)

    for event in events:
        if event.get("phase_min") not in phase_order:
            errors.append(f"Unknown phase_min in event {event['id']}: {event.get('phase_min')}")
        phase_max = event.get("phase_max")
        if phase_max and phase_max not in phase_order:
            errors.append(f"Unknown phase_max in event {event['id']}: {phase_max}")
        if not event.get("action_id"):
            errors.append(f"Event {event['id']} is missing action_id")
        required_keys.add(event["presentation_key"])
        required_keys.add(event["prompt_key"])
        for choice in event.get("choices", []):
            required_keys.add(choice["label_key"])
            required_keys.add(choice["immediate_outcome_key"])
            if choice.get("consequence_key"):
                required_keys.add(choice["consequence_key"])
            if choice.get("promise"):
                required_keys.add(choice["promise"].get("text_key", ""))
            for reason_id in choice.get("reason_options", []):
                required_keys.add(f"reason.{reason_id}")
            for rule_id in choice.get("rule_evidence", {}):
                if rule_id not in rule_ids:
                    errors.append(f"Choice {choice['id']} references missing rule {rule_id}")
            for callback_id in choice.get("callbacks", []):
                if callback_id not in callback_ids:
                    errors.append(f"Choice {choice['id']} references missing callback {callback_id}")

    for rule in rules:
        required_keys.add(rule["label_key"])

    for behaviour in behaviours:
        required_keys.add(behaviour["label_key"])
        required_keys.add(behaviour["text_key"])
        if behaviour.get("consequence_key"):
            required_keys.add(behaviour["consequence_key"])
        rule_id = behaviour.get("rule_id", "")
        if rule_id not in rule_ids:
            errors.append(f"Behaviour {behaviour['id']} references missing rule {rule_id}")
        if behaviour.get("phase_min") not in phase_order:
            errors.append(f"Unknown phase_min in behaviour {behaviour['id']}: {behaviour.get('phase_min')}")
        phase_max = behaviour.get("phase_max")
        if phase_max and phase_max not in phase_order:
            errors.append(f"Unknown phase_max in behaviour {behaviour['id']}: {phase_max}")

    for minigame in minigames:
        if minigame.get("phase_min") not in phase_order:
            errors.append(f"Unknown phase_min in minigame {minigame['id']}: {minigame.get('phase_min')}")
        phase_max = minigame.get("phase_max")
        if phase_max and phase_max not in phase_order:
            errors.append(f"Unknown phase_max in minigame {minigame['id']}: {phase_max}")
        required_keys.add(minigame["prompt_key"])
        required_keys.add(minigame["input_key"])
        required_keys.add(minigame["success_key"])
        required_keys.add(minigame["failure_key"])
        required_keys.add(minigame["success_label_key"])
        required_keys.add(minigame["failure_label_key"])
        for optional_key in ("clear_key", "leave_key", "left_key", "empty_input_key"):
            if minigame.get(optional_key):
                required_keys.add(minigame[optional_key])
        if minigame.get("success_consequence_key"):
            required_keys.add(minigame["success_consequence_key"])
        if minigame.get("failure_consequence_key"):
            required_keys.add(minigame["failure_consequence_key"])
        token_ids = {token["id"] for token in minigame.get("tokens", [])}
        for token in minigame.get("tokens", []):
            required_keys.add(token["label_key"])
        for token_id in minigame.get("target_order", []):
            if token_id not in token_ids:
                errors.append(f"Minigame {minigame['id']} target_order references missing token {token_id}")
        for evidence_key in ("success_rule_evidence", "failure_rule_evidence"):
            for rule_id in minigame.get(evidence_key, {}):
                if rule_id not in rule_ids:
                    errors.append(f"Minigame {minigame['id']} references missing rule {rule_id}")

    for callback in callbacks:
        required_keys.add(callback["presentation_key"])
        trigger = callback.get("trigger", {})
        if trigger.get("phase_min") not in phase_order:
            errors.append(f"Unknown phase_min in callback {callback['id']}: {trigger.get('phase_min')}")
        for rule_id in trigger.get("rule_min", {}):
            if rule_id not in rule_ids:
                errors.append(f"Callback {callback['id']} references missing rule {rule_id}")

    for ending in endings:
        for rule_id in ending.get("requirements", {}).get("rules_min", {}):
            if rule_id not in rule_ids:
                errors.append(f"Ending {ending['id']} references missing rule {rule_id}")
        for key in ending.get("components", {}).values():
            required_keys.add(key)

    # --- Inversions ---
    # Una inversió que apunta a una regla inexistent no falla: simplement no
    # surt mai, i això és pitjor que un error perquè no es nota.
    for inversion in inversions:
        rule_id = inversion.get("rule_id", "")
        if rule_id not in rule_ids:
            errors.append(
                f"Inversion {inversion['id']} targets unknown rule: {rule_id}")
        if inversion.get("phase_min") not in phase_order:
            errors.append(
                f"Unknown phase_min in inversion {inversion['id']}: "
                f"{inversion.get('phase_min')}")
        required_keys.add(inversion["presentation_key"])
        required_keys.add(inversion["prompt_key"])
        if not inversion.get("responses"):
            errors.append(f"Inversion {inversion['id']} has no responses")
        for response in inversion.get("responses", []):
            required_keys.add(response["label_key"])
            required_keys.add(response["outcome_key"])
            if response.get("consequence_key"):
                required_keys.add(response["consequence_key"])
            for evidence_rules in ("rule_evidence", "meta_rule_evidence"):
                for evidence_rule in response.get(evidence_rules, {}):
                    if evidence_rule not in rule_ids:
                        errors.append(
                            f"Inversion {inversion['id']}/{response['id']} references "
                            f"unknown rule: {evidence_rule}")

    # --- Interpretacions d'absència ---
    # L'última entrada ha de ser el cas per defecte: sense condicions. Si no,
    # hi hauria retorns que el joc no sabria interpretar i es perdrien.
    for absence in absences:
        required_keys.add(absence["reaction_key"])
        required_keys.add(absence["consequence_key"])
        for evidence_rule in absence.get("rule_evidence", {}):
            if evidence_rule not in rule_ids:
                errors.append(
                    f"Absence {absence['id']} references unknown rule: {evidence_rule}")
    if absences and absences[-1].get("conditions"):
        errors.append(
            "The last absence interpretation must have no conditions: it is the "
            "fallback and without it some returns would be silently ignored.")

    pot_file = lang_dir / "mimotchi.ca.pot"
    if not pot_file.exists():
        errors.append("Missing Catalan POT base: LANG/mimotchi.ca.pot")

    po_files = sorted(lang_dir.glob("*.po"))
    mo_files = sorted(lang_dir.glob("*.mo"))
    if not po_files and not mo_files:
        errors.append("LANG must contain at least one .po or .mo file.")

    if pot_file.exists():
        pot_messages = parse_po(pot_file)
        missing_from_pot = sorted(required_keys - pot_messages.keys())
        if missing_from_pot:
            errors.append(f"mimotchi.ca.pot missing source keys: {', '.join(missing_from_pot)}")

    for po_file in po_files:
        messages = parse_po(po_file)
        missing = sorted(required_keys - messages.keys())
        if missing:
            errors.append(f"{po_file.name} missing translation keys: {', '.join(missing)}")

    return errors


def _po_string(value: str) -> str:
    value = value.strip()
    if not re.match(r'^".*"$', value):
        return value
    return json.loads(value)


def main() -> int:
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.cwd()
    errors = validate(root)
    if errors:
        for error in errors:
            print(f"ERROR: {error}")
        return 1
    print("Data validation passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
