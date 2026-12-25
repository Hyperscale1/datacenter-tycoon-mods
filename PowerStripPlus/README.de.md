# Power Strip Plus

*Mod für Data Center Tycoon (DCT ModKit) · Version 1.2.0 · [English](README.md)*

Stromverteiler (Steckdosenleisten) schaffen mehr: Die größte Größe nimmt **1200 kW statt 400 kW**,
und jede Größe ist einstellbar. Optional und standardmäßig aus: **bis zu 10 Eingänge an Strom-, MS- und
HS-Kombinierern** und **höhere Grenzen für Trafos und Umspannwerke**. Ändert Spielwerte: Im Koop zählen
die Einstellungen des Hosts (siehe [Koop](#koop)). Braucht das DCT ModKit 0.6.0 oder neuer.

> [!IMPORTANT]
> **Erst das DCT ModKit aktualisieren** (DCT Launcher: *Update ModKit*), dann diese Mod. Mit einem älteren ModKit
> lädt Version 1.1.0 gar nicht: Deine Verteiler fallen dann auf die 400 kW des Spiels zurück, bis das ModKit neu ist.

## Was sie macht

### Verteiler

Im Spiel rüstet man einen Verteiler auf eine von vier Größen auf. Jede Größe hat eine Grenze; darüber ist der
Verteiler überlastet und hält Racks zurück. Die Mod setzt diese vier Grenzen:

| Größe | Spiel | Mod-Standard | Erlaubt in den Einstellungen |
|---|---|---|---|
| 1 | 20 kW | 20 kW | 20 – 200 kW |
| 2 | 50 kW | 50 kW | 50 – 500 kW |
| 3 | 200 kW | 200 kW | 200 – 2000 kW |
| 4 | 400 kW | **1200 kW** | 400 – 4000 kW |

Die Upgrade-Kosten bleiben wie im Spiel.

> [!IMPORTANT]
> **Das Spiel nutzt eine Tabelle für alle Arten von Verteilern.** Der neue Wert gilt deshalb auch für
> Netzwerk-Switches derselben Größe (gemessen) und vermutlich auch für Kühl- und Wasserverteiler dieser Größe
> (nicht gemessen). Mit den Standardwerten ändert sich nur Größe 4.

### Kombinierer (neu in 1.1.0)

Strom-, MS- und HS-Kombinierer nehmen im Spiel fünf Quellen. Mit `combiner_inputs` bekommen sie bis zu
**10 Eingänge** (Standard 5 = wie im Spiel). Luft- und Wasser-Kombinierer behalten fünf.

- Eingang 1–5 bleiben vorne. **Eingang 6 und 7 sitzen an den beiden Enden, 8 und 9 hinten außen, 10 hinten
  neben dem Ausgang.** An den Enden und hinter dem Kombinierer Platz lassen, sonst findet das Kabel keinen Weg
  („No way: … blocks it“).
- Das Spiel behandelt die Zusatz-Eingänge wie seine eigenen: Sie heißen „Power Combiner · input 6“ usw., der
  Kombinierer zählt ihre Leistung mit, sein Bildschirm zeigt z. B. „1 / 10 IN“, sie ziehen beim Umbauen mit um,
  verschwinden beim Verkauf und ihre Kabel bleiben im Spielstand.
- **Eine kW-Grenze des Kombinierers** gibt es im Spielcode nicht, und im Test gab er die Summe seiner Quellen weiter
  (ohne Last gemessen, bis 100 kW). Deshalb gibt es für Kombinierer keine kW-Einstellung: Was die Leistung dahinter
  begrenzt, ist das nächste Gerät, z. B. ein Trafo oder Umspannwerk (nächster Abschnitt).

### Trafos und Umspannwerke (neu in 1.1.0)

| Gerät | Spiel | Mod-Standard | Erlaubt in den Einstellungen |
|---|---|---|---|
| Trafo 50 kW | 50 kW | 50 kW | 50 – 500 kW |
| Trafo 160 kW | 160 kW | 160 kW | 160 – 1600 kW |
| Umspannwerk | 800 kW | 800 kW | 800 – 8000 kW |

Die Standardwerte sind die des Spiels; es ändert sich also nichts, bis man sie erhöht.

## Wie das Spiel das macht (am Spiel nachgemessen)

**Verteiler (12.12.2026):**

- Die Grenzen sind `DCTCableSettings.SplitterSizes` = 20 / 50 / 200 / 400 kW. Ein Verteiler hat keinen
  eigenen kW-Wert; er speichert nur seine Größe (1 bis 4).
- Das Spiel liest die Tabelle sofort:
  - Größe 4 auf **100 kW**: Eine Kette mit 157 kW war überlastet (Warnung des Spiels, 6 Racks zurückgehalten).
  - Auf **1200 kW**: wieder frei, und der Verteiler zeigt 1200 kW als Grenze an.
  - Auf 1 kW: Auch ein Netzwerk-Switch der Größe 4 hielt Racks zurück, bei 100 kW nicht. Daher wissen wir,
    dass die Tabelle auch für Netzwerk-Switches gilt (in deren eigener Einheit).
- Ein Spielstand speichert nur die Größe jedes Verteilers, nicht die kW: Die Verteiler-Grenzen werden nie gespeichert.

**Kombinierer (15.12.2026, Spiel-Build 27393617):**

- Jeder Eingang eines Kombinierers ist ein eigenes kleines Objekt (`ADCTCombinerInlet`). Das Spiel legt beim Start
  des Kombinierers fünf davon an, je eines für fünf feste Plätze. Die Mod legt Eingang 6–10 auf dieselbe Weise an
  und setzt sie an eigene Plätze.
- Ein Dieselgenerator an Eingang 6 eines Strom-Kombinierers: Der Kombinierer gab seine 3 kW weiter. Zwei Gasturbinen
  (je 50 kW) an Eingang 1 und Eingang 6 eines MS-Kombinierers: 100 kW. Mit den Eingängen der Mod: Generator und
  Turbine an Eingang 7, gespeichert, neu geladen: beide Kabel steckten wieder (3 kW und 100 kW).
- Mit der Größe-1-Grenze auf 1 kW bot der Strom-Kombinierer trotzdem die vollen 3 kW seines Generators an. Wie alle
  Kombinierer-Messungen war das **ohne Last**: Eine Grenze, die erst unter Last greift, sähe man hier nicht.
- Ein im laufenden Spiel gebauter HS-Kombinierer hatte sofort seine 10 Eingänge; beim Verkauf verschwanden alle 10
  (voller Preis zurück).
- **Ohne die Mod** (und mit weniger Eingängen) lädt das Spiel einen solchen Spielstand ohne Probleme, die Kombinierer
  haben wieder fünf Eingänge, und **Kabel an Eingang 6–10 sind ausgesteckt** (die Generatoren bleiben stehen).
  Geprüft durch Laden desselben Spielstands mit abgeschalteter Mod.

**Trafos (15.12.2026):** Ein Trafo gibt höchstens seine eigene `CapacityKW` weiter. Ein 50-kW-Trafo hinter zwei
Gasturbinen (100 kW) bot 50 kW an; auf 80 kW gesetzt sofort 80 kW, auf 200 kW die vollen 100 kW. Der Wert wird nicht
gespeichert; die Mod setzt ihn nach dem Laden neu (im Spiel gesehen) und sucht alle zwei Sekunden nach neuen Trafos
(nicht eigens getestet).

**Nicht getestet:** eine echte Last über den alten Grenzen (im Test-Spielstand gibt es kaum Racks, der Trafo wurde
nur an der angebotenen Leistung gemessen, nicht unter Last), der große Trafo und das Umspannwerk selbst (gleiche
Geräteart wie der Trafo, aber zu groß für den Testraum), Einstellungen per <kbd>Strg</kbd>+<kbd>F7</kbd> im laufenden
Spiel ändern, Koop mit anderen Spielern und **große Spielstände mit mehr als 5 Kombinierer-Eingängen**: Die Mod hört
dann auf einen Aufruf, den das Spiel bei jedem Bauen für jeden Verteiler macht, auch beim Laden. Getestet nur in einem
kleinen Spielstand; große Spielstände laden damit womöglich länger.

## Einstellungen (`config.json`)

Optional: Ohne `config.json` nutzt die Mod dieselben Werte wie in der mitgelieferten Datei.

| Schlüssel | Bedeutung |
|---|---|
| `tier1_kw` … `tier4_kw` | Grenze von Verteiler-Größe 1 bis 4 in kW (Standard 20 / 50 / 200 / 1200) |
| `combiner_inputs` | Eingänge von Strom-, MS- und HS-Kombinierern, 5–10 (Standard 5) |
| `transformer_kw` | Grenze des Trafos 50 kW (Standard 50) |
| `transformer_large_kw` | Grenze des Trafos 160 kW (Standard 160) |
| `substation_kw` | Grenze des Umspannwerks (Standard 800) |

- Werte außerhalb des erlaubten Bereichs (Tabellen oben) werden auf den nächsten erlaubten Wert gesetzt; Eingänge
  sind ganze Zahlen.
- Eine Verteiler-Größe ist nie kleiner als die darunter (sonst würde ein Upgrade die Grenze senken).
- Jede solche Korrektur steht als `WARN`-Zeile in `UE4SS.log`.
- <kbd>Strg</kbd>+<kbd>F7</kbd> (DCT ModKit) liest `config.json` ohne Spielneustart neu ein. Mehr Kombinierer-Eingänge
  kommen sofort dazu; weniger wirken erst nach dem Laden eines Spielstands (im laufenden Spiel nimmt die Mod keine
  Eingänge weg).
- Nach dem Laden eines Spielstands zeigt `UE4SS.log`, was das Spiel wirklich nutzt, z. B.
  `[PowerStripPlus] game uses 20 / 50 / 200 / 1200 kW; combiners: 2, 10 inputs each, extra inputs made while loading 10, now 0; transformers set: 1`
  (mit 5 Eingängen: `combiners as in the game (5 inputs)`).

Der [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) ab 0.3.0 zeigt diese Einstellungen in einem
Einstellungsfenster an (sie sind in `mod.json` beschrieben).

## Koop

`multiplayer: any`. Der Host braucht sie, Gäste sollten sie auch haben (gleiche Version). **Die Einstellungen des Hosts
ändern Spielwerte für alle in der Sitzung**, also vorher den Mitspielern Bescheid sagen.

| | Was passiert |
|---|---|
| Host | Entscheidet und rechnet: Grenzen, Trafos, zusätzliche Kombinierer-Eingänge. |
| Gast mit Mod | Zeigt die Grenzen des Hosts und setzt die Eingänge 6–10 auf diesem PC an ihren Platz. Seine eigenen Einstellungen gelten nicht; ohne Einstellungen vom Host bleibt alles wie im Spiel. |
| Gast ohne Mod | Kann mitspielen, sieht aber evtl. die Grenzen des Spiels und die Eingänge 6–10 vermutlich dort, wo Eingang 5 sitzt (laut Spielcode). |

**Noch nicht mit echten Mitspielern getestet**, nur simuliert (`tests/`). In den ersten Sekunden nach dem Beitritt gelten beim Gast evtl. noch seine eigenen Grenzen.
Bis das getestet ist, im Koop bei 5 Kombinierer-Eingängen bleiben. Ist ein Mitspieler im Spiel, bekommt der Host pro
Welt einen Hinweis (Toast und Logzeile).

Wer später oder erneut beitritt, bekommt die Einstellungen beim Beitritt. Ob eine Änderung des Hosts während des Spiels sofort ankommt, ist nicht gemessen; neu beitreten hilft.

Im Koop bekommt der Spielstand des Hosts einen zusätzlichen Texteintrag (`Mod_PowerStripPlus_Coop1_…`), der die Einstellungen an Gäste gibt. Namen, die das Spiel nicht kennt, behält es einfach; der Spielstand läuft also auch ohne die Mod. Im Einzelspiel entsteht der Eintrag nie.

## Ausschalten / entfernen

- Aus: in `DCTMods\load_order.txt` die Zeile `-PowerStripPlus` eintragen, Spiel neu starten.
- Entfernen: Ordner `DCTMods\PowerStripPlus` löschen.
- Ohne die Mod gelten wieder die Grenzen des Spiels (400 kW für Größe 4, 50 / 160 / 800 kW für Trafos und
  Umspannwerke). Verteiler und Trafos, an denen mehr hängt, sind dann überlastet; vorher die Last verteilen oder
  Racks ausschalten.
- **Kombinierer haben wieder fünf Eingänge.** Kabel an Eingang 6–10 sind nach dem Laden ausgesteckt. Diese Quellen
  vorher an andere Kombinierer hängen oder danach neu einstecken.

## Probleme

Vor Fehlermeldungen ans Spiel alle Mods ausschalten. Probleme mit dieser Mod: [GitHub-Issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) oder der
Kanal mod-support im Discord des Spiels.

## Lizenz

[MIT](../LICENSE)
