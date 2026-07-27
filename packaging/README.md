# Plantilles d'exportació

`export_presets.cfg` **no es publica** al repositori: conté rutes locals de la
màquina on s'ha exportat. Aquest document recull els criteris perquè es pugui
reconstruir.

## Comú

- Versió inicial: `0.1.0`.
- Nom públic: `Mimotchi`.
- Identificador base: `cat.juliarosell.mimotchi`.
- Icona: `art/icon/`.
- Les sortides van a `builds/`, ignorat per Git.
- Cal instal·lar les export templates de la mateixa versió de Godot.

## Abans de qualsevol exportació

```bash
python tools/validate_data.py
python tools/sync_lang_from_pot.py --check
python tools/simulate_endings.py
python -m unittest discover tests
```

Si has afegit claus de text noves, han d'estar als tres catàlegs
(`mimotchi.ca.pot`, `ca.po`, `en.po`) abans d'exportar.

## Filtres de contingut

Els `.json` de `data/` i els `.po` de `LANG/` no són recursos que Godot inclogui
per defecte. Cal afegir-los al filtre de no-recursos del preset:

```text
data/*.json,data/**/*.json,LANG/*.po,LANG/*.pot
```

Sense això, el joc s'exporta sense escenes ni idiomes tot i funcionar
perfectament a l'editor.

## Web

- Sortida: `builds/web/index.html`.
- PWA activada.
- `canvas_resize_policy` adaptatiu.

Publica **tota** la carpeta, no només l'HTML.

És la plataforma que més cal provar: el desament va a `user://`, que al navegador
és IndexedDB, i la ruta externa de `.sav` pot estar limitada.

## Windows

- Sortida: `builds/windows/Mimotchi.exe`.
- PCK incrustat.

## Linux

- Sortida: `builds/linux/mimotchi-linux.x86_64`.
- Recorda `chmod +x`.

## macOS

- Sortida: `builds/macos/Mimotchi.zip`.
- Arquitectura universal.
- Sense notaritzar, macOS avisarà en obrir-lo: cal clic dret i «Obre».

## Comprovació posterior

El build és correcte si en obrir-lo:

- Surt el popup d'idioma bilingüe (`Idioma · Language`).
- Després surt el recordatori de tutorial.
- El primer `ALIMENTAR` obre l'escena del primer bol.
