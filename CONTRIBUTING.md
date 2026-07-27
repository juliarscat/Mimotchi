# Com contribuir

Mimotchi accepta contribucions de tres tipus, amb requisits diferents.

## Traduccions

És la contribució més útil i la de menys fricció.

1. Copia `LANG/mimotchi.ca.pot` a `LANG/<codi>.po`.
2. Tradueix-ne les entrades amb Poedit, Weblate o un editor de text.
3. Executa `python tools/sync_lang_from_pot.py --check`.

El **català és la llengua canònica**: en cas de dubte sobre el significat, preval
l'original. Una entrada sense traduir no és cap problema: el joc hi recorre al
català automàticament.

Les traduccions es publiquen amb `CC BY-SA 4.0` i el teu nom consta a `CREDITS.md`.

## Contingut narratiu

Escenes, regles, conductes, inversions i interpretacions d'absència són JSON i no
requereixen tocar codi.

Abans d'obrir una PR, aquestes dues han de passar:

```bash
python tools/validate_data.py
python tools/simulate_endings.py
```

`simulate_endings.py` comprova coses que no són òbvies: que cap final quedi
inassolible, que el marge no sigui tan estret que arribar-hi depengui
d'encertar-ho gairebé tot, i que cap regla acumuli evidència sense desembocar en
un final, una inversió o una conducta. Si es queixa, no és un fals positiu.

Convencions al escriure una opció:

- Si pot deixar tensió sense resoldre: `unresolved: true` i tags útils.
- Si repara alguna cosa: `repairs_tags`.
- Si crea una promesa: `promise`. Si en compleix una: `fulfills_promise_id`.
  Si en trenca una: `breaks_promise_id`.

## Codi

- GDScript tipat, indentació amb tabuladors.
- **Cap text visible dins del codi.** Tot passa per `LocalizationManager.text()`
  amb una clau del catàleg.
- Tot fitxer nou ha de portar capçalera SPDX:
  `python tools/add_license_headers.py .`
- Les regles i les escenes noves han d'anar acompanyades de les seves claus a
  `LANG/mimotchi.ca.pot`, `LANG/ca.po` i `LANG/en.po`.

## El que no s'acceptarà

Aquestes restriccions són de disseny, no de gust:

- Cap LLM en temps d'execució. Cap servei extern. Cap connexió.
- Telemetria, anuncis, comptes d'usuari o recopilació de dades personals.
- Accés a càmera, micròfon, contactes o fitxers personals.
- Mort de la criatura per absència del jugador.
- Simular alertes reals del sistema operatiu. Mimotchi pot alterar la interfície
  **dins del marc del joc**, mai fora.
- Opcions etiquetades com a «bona», «neutral» i «dolenta».
- Mostrar les mètriques internes o fer servir diagnòstics psicològics reals com a
  etiquetes.
- Finals que depenguin d'una sola elecció en comptes d'un patró.

## Llicència de les contribucions

En contribuir acceptes que la teva aportació es publiqui amb la llicència del
projecte: `GPL-3.0-or-later` per al codi i `CC BY-SA 4.0` per a textos i
traduccions.
