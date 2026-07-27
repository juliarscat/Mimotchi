# Mimotchi

> Què passa quan algú que t'estima aprèn a estimar com tu?

Criatura virtual relacional feta amb Godot 4. El jugador alimenta Mimotchi, hi juga, li ensenya paraules, li posa límits, fa promeses i decideix quan protegir-la, quan deixar-la actuar sola i quan reparar el que ha fet malament.

La diferència amb una mascota virtual clàssica és que Mimotchi no aprèn accions: aprèn **una gramàtica de la cura**. No memoritza «em van obligar a menjar»; consolida regles com «quan algú afirma que et protegeix, el consentiment deixa de ser necessari». I quan creix prou, aplica al jugador les mateixes lògiques que ha rebut d'ell.

El joc no acusa ningú. Ensenya la genealogia d'una conducta: situació, decisió, justificació, patró, regla consolidada, conducta derivada, inversió.

## Estat

Sistema complet i jugable, pendent de prova àmplia.

- 19 escenes narratives amb 57 opcions
- 4 minijocs reals
- 13 regles apreses, 12 conductes visibles
- 5 finals, tots assolibles
- 5 inversions: Mimotchi aplica al jugador una regla seva, citant un episodi real
- 8 lectures diferents de l'absència del jugador
- Llegat entre generacions
- Català i anglès complets
- Sense LLM, sense xarxa, sense telemetria, sense comptes

## Executar

1. Instal·la Godot 4.7 o posterior.
2. Obre Godot.
3. Importa aquesta carpeta com a projecte.
4. Prem `F5`.

Escena principal: `scenes/main/main.tscn`.

## Validar

```powershell
python tools\validate_data.py
python tools\sync_lang_from_pot.py --check
python tools\simulate_endings.py
python tools\add_license_headers.py --check .
python -m unittest discover tests
```

`validate_data.py` comprova que les dades siguin **correctes**.
`simulate_endings.py` comprova que el joc sigui **jugable**: que cap final quedi inassolible, que el marge entre l'evidència màxima i el llindar d'un final no sigui tan estret que arribar-hi depengui d'encertar-ho gairebé tot, i que cap regla acumuli evidència sense desembocar en un final, una inversió o una conducta.

## Estructura

```text
project.godot              configuració del projecte
scenes/main/main.tscn      escena principal
scripts/autoload/          estat, memòria, regles, absència, inversions, llegat
scripts/ui/                interfície i cambra reactiva
data/events/               escenes narratives
data/rules/                regles que Mimotchi pot aprendre
data/behaviours/           com actua segons el que ha après
data/inversions/           quan aplica al jugador una regla seva
data/absence/              com interpreta que el jugador hagi marxat
data/minigames/            activitats
data/endings/              finals
LANG/                      traduccions en format PO
art/                       sprites base i icona
tools/                     validació i generadors, sense xarxa
packaging/                 notes de publicació per plataforma
```

## Afegir contingut

Res del que segueix requereix tocar codi.

**Un idioma nou:** copia `LANG/mimotchi.ca.pot` a `LANG/xx.po`, tradueix-lo i executa `python tools/sync_lang_from_pot.py --check`. El carregador escaneja `res://LANG` en arrencar. Una entrada sense traduir recorre al català automàticament.

**Una escena nova:** afegeix-la a `data/events/events.json` i valida. Si l'opció pot deixar tensió, posa-hi `unresolved: true`; si repara, `repairs_tags`; si crea una promesa, `promise`.

**Una interpretació d'absència nova:** afegeix-la a `data/absence/absence_interpretations.json`. Es proven en ordre i guanya la primera que encaixi, així que van de la més específica a la més general. L'última no ha de tenir condicions: és el cas per defecte.

## Exportar

`export_presets.cfg` no s'inclou al repositori perquè conté rutes locals. Vegeu `packaging/README.md` per als criteris de cada plataforma.

## Llicència

Autoria: Júlia Rosell Saldaña.

- Codi: `GPL-3.0-or-later`, vegeu `COPYING`.
- Textos, escenes, regles i traduccions: `CC BY-SA 4.0`.
- Sprites base d'`art/`: `CC0 1.0`.

Vegeu `LICENSE.md` per al detall.

## Assets externs

Cap. Els sprites base i els sons són generats pel projecte i es poden reproduir des de `tools/`.

---------------------------------------------------

# Mimotchi

> What happens when someone who loves you learns to love the way you do?

A relational virtual creature made with Godot 4. The player feeds Mimotchi, plays with it, teaches it words, sets limits, makes promises, and decides when to protect it, when to let it act alone, and when to repair what they got wrong.

What sets it apart from a classic virtual pet is that Mimotchi does not learn actions: it learns **a grammar of care**. It does not memorise "they made me eat"; it consolidates rules such as "when someone claims they are protecting you, consent stops being necessary". And once it has grown enough, it applies to the player the same logic it received from them.

The game accuses no one. It shows the genealogy of a behaviour: situation, decision, justification, pattern, consolidated rule, derived behaviour, inversion.

## Status

Complete, playable system, pending wider testing.

* 19 narrative scenes with 57 options
* 4 real minigames
* 13 learnable rules, 12 visible behaviours
* 5 endings, all reachable
* 5 inversions: Mimotchi applies one of its rules to the player, quoting a real episode
* 8 different readings of the player's absence
* Legacy between generations
* Catalan and English both complete
* No LLM, no network, no telemetry, no accounts

## Running the Game

1. Install Godot 4.7 or later.
2. Open Godot.
3. Import this folder as a project.
4. Press `F5`.

Main scene: `scenes/main/main.tscn`.

## Validating

```bash
python tools/validate_data.py
python tools/sync_lang_from_pot.py --check
python tools/simulate_endings.py
python tools/add_license_headers.py --check .
python -m unittest discover tests
```

`validate_data.py` checks that the data is **correct**.
`simulate_endings.py` checks that the game is **playable**: that no ending is unreachable, that the headroom between maximum evidence and an ending's threshold is not so tight that reaching it depends on getting almost every choice right, and that no rule accumulates evidence without leading to an ending, an inversion or a behaviour.

## Project Structure

```text
project.godot              project configuration
scenes/main/main.tscn      main scene
scripts/autoload/          state, memory, rules, absence, inversions, legacy
scripts/ui/                interface and reactive room
data/events/               narrative scenes
data/rules/                rules Mimotchi can learn
data/behaviours/           how it acts on what it has learned
data/inversions/           when it applies one of its rules to the player
data/absence/              how it reads the player having left
data/minigames/            activities
data/endings/              endings
LANG/                      translations in PO format
art/                       base sprites and icon
tools/                     validation and generators, offline
packaging/                 per-platform release notes
```

## Adding Content

None of the following requires touching code.

**A new language:** copy `LANG/mimotchi.ca.pot` to `LANG/xx.po`, translate it and run `python tools/sync_lang_from_pot.py --check`. The loader scans `res://LANG` at startup. Untranslated entries fall back to Catalan automatically.

**A new scene:** add it to `data/events/events.json` and validate. If a choice can leave tension, set `unresolved: true`; if it repairs, use `repairs_tags`; if it creates a promise, use `promise`.

**A new absence reading:** add it to `data/absence/absence_interpretations.json`. They are tested in order and the first match wins, so they run from most specific to most general. The last one must have no conditions: it is the fallback.

## Exporting

`export_presets.cfg` is not committed because it contains local paths. See `packaging/README.md` for per-platform criteria.

## Licence

By Júlia Rosell Saldaña.

* Code: `GPL-3.0-or-later`; see `COPYING`.
* Text, scenes, rules and translations: `CC BY-SA 4.0`.
* Base sprites in `art/`: `CC0 1.0`.

See `LICENSE.md` for details.

## External Assets

None. Base sprites and sounds are generated by the project and can be reproduced from `tools/`.
