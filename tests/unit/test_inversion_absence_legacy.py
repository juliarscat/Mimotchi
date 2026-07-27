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

"""Proves dels tres sistemes nous: absència, inversió i llegat.

No poden executar Godot, així que comproven els contractes de dades: que cap
regla quedi orfe, que cada tipus d'absència produeixi una interpretació
diferent i que les inversions estiguin lligades a regles reals.
"""
from __future__ import annotations

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def load(relative: str):
    return json.loads((ROOT / "data" / relative).read_text(encoding="utf-8"))


class AbsenceLearningTests(unittest.TestCase):
    def setUp(self) -> None:
        self.absences = load("absence/absence_interpretations.json")["interpretations"]
        self.rules = {r["id"] for r in load("rules/learned_rules.json")["rules"]}

    def test_at_least_five_distinct_interpretations(self) -> None:
        """El criteri d'acceptació demana cinc tipus d'absència diferents."""
        self.assertGreaterEqual(len(self.absences), 5)
        ids = [a["id"] for a in self.absences]
        self.assertEqual(len(ids), len(set(ids)), "hi ha identificadors repetits")

    def test_announced_and_respected_is_not_abandonment(self) -> None:
        """Una absència anunciada i respectada no s'ha de llegir com abandonament."""
        reliable = next(a for a in self.absences if a["id"] == "reliable_return")
        self.assertTrue(reliable["conditions"]["announced"])
        self.assertGreater(reliable["state_deltas"]["trust"], 0)
        self.assertNotIn("safer_to_need_no_one", reliable["rule_evidence"])

    def test_broken_promise_produces_a_rule(self) -> None:
        broken = next(a for a in self.absences if a["id"] == "promise_broken")
        self.assertIn("promises_reassure_not_describe", broken["rule_evidence"])
        self.assertTrue(broken.get("unresolved"))

    def test_every_absence_rule_exists(self) -> None:
        for absence in self.absences:
            for rule_id in absence.get("rule_evidence", {}):
                self.assertIn(rule_id, self.rules, f"{absence['id']} -> {rule_id}")

    def test_last_interpretation_is_the_fallback(self) -> None:
        self.assertEqual(self.absences[-1].get("conditions", {}), {})


class InversionTests(unittest.TestCase):
    def setUp(self) -> None:
        self.inversions = load("inversions/inversions.json")["inversions"]
        self.rules = {r["id"] for r in load("rules/learned_rules.json")["rules"]}

    def test_every_inversion_targets_a_real_rule(self) -> None:
        """La inversió ha d'usar una regla real, no un text triat a l'atzar."""
        for inversion in self.inversions:
            self.assertIn(inversion["rule_id"], self.rules, inversion["id"])

    def test_every_inversion_quotes_the_partida(self) -> None:
        """Sense episodi citable la inversió perd tot el sentit."""
        for inversion in self.inversions:
            query = inversion.get("quote_query", {})
            self.assertTrue(query.get("tags_any"), inversion["id"])
            self.assertTrue(query.get("quotable"), inversion["id"])

    def test_player_can_always_reject_or_repair(self) -> None:
        for inversion in self.inversions:
            response_ids = {r["id"] for r in inversion["responses"]}
            self.assertTrue(
                response_ids & {"point_contradiction", "push_past_it", "deflect_it"},
                f"{inversion['id']} no deixa rebutjar la norma")

    def test_rejection_weakens_the_rule(self) -> None:
        """Rebutjar una norma quan se t'aplica l'ha de debilitar, no reforçar."""
        for inversion in self.inversions:
            for response in inversion["responses"]:
                if response["id"] in ("point_contradiction", "push_past_it"):
                    self.assertLess(response["rule_delta"], 0, inversion["id"])

    def test_meta_rule_is_generated_by_double_standard(self) -> None:
        meta = "rules_change_when_applied_to_player"
        self.assertIn(meta, self.rules)
        found = any(
            meta in response.get("meta_rule_evidence", {})
            for inversion in self.inversions
            for response in inversion["responses"])
        self.assertTrue(found, "cap resposta genera la metaregla de reciprocitat")

    def test_inversion_is_not_always_negative(self) -> None:
        """Una criatura ben cuidada també ha de poder retornar cura."""
        positive = {"harm_can_be_repaired", "boundaries_can_survive_love",
                    "care_can_include_choice"}
        targeted = {i["rule_id"] for i in self.inversions}
        self.assertTrue(targeted & positive)

    def test_absence_rule_can_reach_an_inversion(self) -> None:
        """Criteri d'acceptació: una regla apresa per absència ha de poder
        aparèixer després en una inversió."""
        absence_rules = {
            r["id"] for r in load("rules/learned_rules.json")["rules"]
            if r.get("learned_from") == "absence"}
        targeted = {i["rule_id"] for i in self.inversions}
        self.assertTrue(absence_rules & targeted)


class LegacyTests(unittest.TestCase):
    def test_endings_and_rules_stay_consistent(self) -> None:
        rules = {r["id"] for r in load("rules/learned_rules.json")["rules"]}
        for ending in load("endings/endings.json")["endings"]:
            for rule_id in ending["requirements"].get("rules_min", {}):
                self.assertIn(rule_id, rules, ending["id"])


if __name__ == "__main__":
    unittest.main()
