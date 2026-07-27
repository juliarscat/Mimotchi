#!/usr/bin/env python3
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
"""Comprova que els finals de Mimotchi són realment assolibles.

Un contingut pot ser vàlid i alhora impossible. `validate_data.py` comprova que
les dades siguin correctes; això comprova que el joc sigui **jugable**:

- Cada regla pot arribar al llindar que li demana algun final?
- Amb quin marge? Un final que necessita el 98% de l'evidència existent no és
  difícil, és inaccessible per accident.
- Hi ha regles que acumulen molta evidència i no porten a cap final?
- Quantes opcions deixen dany sense reparar, comparat amb les que reparen?

Simula jugadors amb intencions diferents (protector, reparador, que dona tria,
que justifica) i mira on acaben.

Ús:
    python tools/simulate_endings.py
    python tools/simulate_endings.py --check    # falla si hi ha problemes
"""
from __future__ import annotations

import argparse
import collections
import json
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

PHASES = ["arrival", "dependency", "imitation", "questioning", "autonomy",
          "inversion", "legacy"]

# Marge mínim entre l'evidència màxima assolible i el llindar d'un final.
# Per sota d'això, arribar-hi depèn de encertar gairebé totes les opcions.
MIN_HEADROOM = 1.35


def load(name: str):
    return json.loads((ROOT / "data" / name).read_text(encoding="utf-8"))


def rule_sources() -> tuple[list, list, list]:
    events = load("events/events.json")["events"]
    minigames = load("minigames/minigames.json")["minigames"]
    behaviours = load("behaviours/behaviours.json")["behaviours"]
    return events, minigames, behaviours


def extra_sources() -> tuple[list, list]:
    """Fonts d'evidència que no són escenes.

    Les regles d'absència no s'aprenen jugant: s'aprenen de com marxa el
    jugador. Les d'inversió, de com respon quan se li aplica una norma seva.
    Sense comptar-les, semblarien regles òrfenes.
    """
    absences = load("absence/absence_interpretations.json")["interpretations"]
    inversions = load("inversions/inversions.json")["inversions"]
    return absences, inversions


def max_evidence(events, minigames) -> collections.Counter:
    """Evidència màxima acumulable en una sola vida.

    Per cada escena només se'n pot triar una opció, així que se suma la millor
    de cada escena. Els minijocs poden sortir més d'una vegada, però es compten
    una sola vegada per no inflar el sostre.
    """
    total = collections.Counter()
    for event in events:
        best = collections.defaultdict(float)
        for choice in event.get("choices", []):
            for rule, value in (choice.get("rule_evidence") or {}).items():
                best[rule] = max(best[rule], float(value))
        for rule, value in best.items():
            total[rule] += value
    for game in minigames:
        for outcome in ("success", "failure"):
            for rule, value in ((game.get(outcome) or {}).get("rule_evidence") or {}).items():
                total[rule] += float(value)

    # Absències: se'n poden viure diverses per partida, però se'n compta una
    # de cada tipus per no inflar el sostre amb repeticions.
    absences, inversions = extra_sources()
    for absence in absences:
        for rule, value in (absence.get("rule_evidence") or {}).items():
            total[rule] += max(0.0, float(value))
    for inversion in inversions:
        best = collections.defaultdict(float)
        for response in inversion.get("responses", []):
            for rule, value in (response.get("rule_evidence") or {}).items():
                best[rule] = max(best[rule], float(value))
            for rule, value in (response.get("meta_rule_evidence") or {}).items():
                best[rule] = max(best[rule], float(value))
            delta = float(response.get("rule_delta", 0.0))
            if delta > 0:
                rule = str(inversion.get("rule_id", ""))
                best[rule] = max(best[rule], delta)
        for rule, value in best.items():
            total[rule] += value
    return total


def simulate(events, minigames, target_rule: str, runs: int = 200,
             seed: int = 5) -> collections.Counter:
    """Jugador centrat en una regla: a cada escena tria l'opció que més la
    reforça, i a l'atzar quan la regla no hi és en joc."""
    rng = random.Random(seed)
    totals = collections.Counter()
    for _ in range(runs):
        scores = collections.Counter()
        for event in events:
            choices = event.get("choices", [])
            if not choices:
                continue
            best = max(float((c.get("rule_evidence") or {}).get(target_rule, 0.0))
                       for c in choices)
            tied = [c for c in choices
                    if float((c.get("rule_evidence") or {}).get(target_rule, 0.0)) == best]
            chosen = rng.choice(tied)
            for rule, value in (chosen.get("rule_evidence") or {}).items():
                scores[rule] += float(value)
        for rule, value in scores.items():
            totals[rule] += value / runs
    return totals


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()

    events, minigames, behaviours = rule_sources()
    rules = load("rules/learned_rules.json")["rules"]
    endings = load("endings/endings.json")["endings"]

    rule_ids = [r["id"] for r in rules]
    ceiling = max_evidence(events, minigames)
    problems: list[str] = []

    print(f"Escenes: {len(events)}   minijocs: {len(minigames)}   "
          f"regles: {len(rule_ids)}   finals: {len(endings)}   "
          f"conductes: {len(behaviours)}")

    # --- Regles sense final ---
    ruled_endings = collections.defaultdict(list)
    for ending in endings:
        for rule in (ending["requirements"].get("rules_min") or {}):
            ruled_endings[rule].append(ending["id"])

    absences, inversions = extra_sources()
    inverted = {str(i.get("rule_id", "")) for i in inversions}
    with_behaviour = {str(b.get("rule_id", "")) for b in behaviours}

    print("\nRegla                            sostre   on desemboca")
    for rule in rule_ids:
        routes = []
        if ruled_endings.get(rule):
            routes.append("final:" + ",".join(ruled_endings[rule]))
        if rule in inverted:
            routes.append("inversió")
        if rule in with_behaviour:
            routes.append("conducta")
        label = "  ".join(routes) if routes else "— res —"
        flag = "" if routes else "   <-- no porta enlloc"
        print(f"  {rule:32} {ceiling[rule]:5.2f}   {label}{flag}")
        if not routes:
            problems.append(
                f"la regla '{rule}' acumula fins a {ceiling[rule]:.2f} d'evidència "
                f"i no desemboca ni en un final, ni en una inversió, ni en una conducta")

    orphan = sorted(set(ceiling) - set(rule_ids))
    for rule in orphan:
        problems.append(f"hi ha evidència per a la regla no declarada '{rule}'")

    # --- Marge de cada final ---
    print("\nFinals:")
    for ending in endings:
        print(f"\n  {ending['id']}  (prioritat {ending['priority']})")
        for rule, need in (ending["requirements"].get("rules_min") or {}).items():
            top = ceiling[rule]
            headroom = (top / need) if need else 99.0
            mark = "OK " if headroom >= MIN_HEADROOM else "!! "
            print(f"    {mark}{rule}: cal {need}, sostre {top:.2f}  "
                  f"(marge ×{headroom:.2f})")
            if headroom < 1.0:
                problems.append(
                    f"'{ending['id']}' és INASSOLIBLE: {rule} necessita {need} "
                    f"i el màxim és {top:.2f}")
            elif headroom < MIN_HEADROOM:
                problems.append(
                    f"'{ending['id']}' penja d'un fil: {rule} necessita {need} "
                    f"sobre un màxim de {top:.2f} (marge ×{headroom:.2f}); "
                    f"cal encertar gairebé totes les opcions")

    # --- Dany contra reparació ---
    unresolved = sum(1 for e in events for c in e.get("choices", [])
                     if c.get("unresolved"))
    repairs = sum(1 for e in events for c in e.get("choices", [])
                  if c.get("repairs_tags"))
    print(f"\nOpcions que deixen dany sense resoldre: {unresolved}")
    print(f"Opcions que reparen: {repairs}")
    if repairs and unresolved / repairs > 3.0:
        problems.append(
            f"proporció dany/reparació de {unresolved}:{repairs}. El joc "
            f"canalitza cap als finals durs per aritmètica, no per disseny")

    # --- Escenes per fase ---
    per_phase = collections.Counter(e.get("phase_min", "?") for e in events)
    print("\nEscenes per fase:")
    for phase in PHASES:
        count = per_phase.get(phase, 0)
        flag = "   <-- buida" if count == 0 else ""
        print(f"  {phase:14} {count}{flag}")
        # 'inversion' i 'legacy' no viuen a events.json: tenen sistema propi
        # (data/inversions/ i GenerationManager). Es comproven a part.
        if count == 0 and phase not in ("inversion", "legacy"):
            problems.append(f"la fase '{phase}' no té cap escena")

    absences, inversions = extra_sources()
    print(f"\nInterpretacions d'absència: {len(absences)}   inversions: {len(inversions)}")
    if len(absences) < 5:
        problems.append(
            f"només hi ha {len(absences)} tipus d'absència; el disseny en demana cinc")
    if not inversions:
        problems.append("no hi ha cap inversió definida")
    absence_rules = {r["id"] for r in load("rules/learned_rules.json")["rules"]
                     if r.get("learned_from") == "absence"}
    inverted = {i.get("rule_id") for i in inversions}
    if not (absence_rules & inverted):
        problems.append(
            "cap regla apresa per absència pot aparèixer després en una inversió")

    # --- Jugadors amb intenció ---
    print("\nJugador centrat en cada regla (mitjana de 200 partides):")
    for rule in rule_ids:
        result = simulate(events, minigames, rule)
        reached = [e["id"] for e in endings
                   if all(result[r] >= v
                          for r, v in (e["requirements"].get("rules_min") or {}).items())]
        print(f"  {rule:32} -> {result[rule]:5.2f}   "
              f"finals oberts per regles: {reached if reached else '— cap —'}")

    if problems:
        print(f"\n{len(problems)} PROBLEMES:")
        for problem in problems:
            print(f"  - {problem}")
        return 1 if args.check else 0

    print("\nCap problema d'assolibilitat.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
