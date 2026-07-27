# Changelog

## 0.1.0 — Primera versió pública

- Criatura virtual relacional amb memòria episòdica persistent.
- 19 escenes narratives amb 57 opcions, seleccionades per acció, fase, estat,
  promeses obertes i conseqüències ja viscudes.
- 4 minijocs vinculats a memòria, promeses i cambra.
- 13 regles apreses amb etapes `noticed`, `learned` i `dominant`.
- 12 conductes visibles: Mimotchi actua diferent segons el que ha après.
- 5 finals, tots assolibles jugant competentment.
- **Inversió:** Mimotchi aplica al jugador una regla que li va ensenyar ell,
  citant un episodi real de la partida. El jugador pot acceptar-la, rebutjar-la,
  assenyalar-ne la contradicció, justificar-se o demanar que pari. Rebutjar una
  norma pròpia genera la metaregla `rules_change_when_applied_to_player`.
- **Aprenentatge de l'absència:** vuit lectures diferents del mateix retorn
  segons si es va anunciar, en quin estat va quedar la criatura i si hi havia
  conflicte obert. Absència no és sempre abandonament.
- **Llegat:** en tancar una generació es destil·la la regla dominant, la que va
  quedar a mitges, una frase conservada i un objecte. La generació següent ho
  hereta amb pes 0,35: predisposició, no convicció.
- Cambra reactiva derivada de la memòria, sense estat visual separat.
- Sons procedurals sense assets externs.
- Selector d'idioma bilingüe a la primera arrencada, abans del tutorial.
- Català i anglès complets.
- Validació automàtica: dades, catàlegs, assolibilitat i capçaleres de llicència.
