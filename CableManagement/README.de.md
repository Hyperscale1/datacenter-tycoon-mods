# Cable Management

*Mod für Data Center Tycoon (DCT ModKit) · Version 1.1.0 · [English](README.md)*

Mehr Kabel pro Regal und stapelbare Bodenregale. Idee von Ben2610 aus dem Discord des Spiels.
Ändert Spielwerte: Im Koop zählen die Einstellungen des Hosts (siehe [Koop](#koop)).

![Zwei gestapelte Boden-Kabelregale, Kabel auf dem unteren und dem oberen Regal](../screenshots/cable-management-tower.jpg)

## Was sie macht

1. **Mehr Kabel pro Regal** (Kabel- und Rohrregale, Boden und Wand): Kabelspur je Regalfeld
   20 → 25 cm (so breit wie das Regal) und kein Abstand mehr zwischen den Kabeln (0,4 → 0 cm).
   Gerechnet aus den Spielwerten: Strom etwa 6 → 8, Rohre 3 → 4 je 25-cm-Feld und Ebene (+33 %).
   **Nicht bis zum Limit nachgemessen**, siehe unten.
2. **Bodenregale stapelbar** (Kabelregal, Rohrregal, je auch 25 cm): eins auf ein anderes, **höchstens 2 hoch**.
3. **Kabel aufs obere Regal**: Auf ein Kabel auf einem Turm schauen und <kbd>Bild auf</kbd> drücken → das
   Kabelstück liegt auf dem oberen Regal. <kbd>Bild ab</kbd> → zurück aufs untere. Das Spiel selbst legt Kabel
   nur aufs untere Regal; das obere geht nur über diese Taste. Unter dem ganzen Kabelstück muss ein
   gleich hoher Turm stehen, sonst kommt ein Hinweis.
4. **Warnung**: Wird das obere Regal eines Turms abgebaut, zeigt die Mod einen Hinweis (siehe Bekannte Haken).
   Diese Warnung ist eingebaut, aber noch nicht im Spiel gesehen worden.

## Wie das Spiel Regale und Kabel behandelt (am 12.12.2026 am Spiel gemessen)

- **Regal-Limit = Spurbreite**: `DCTCableSettings.ShelfLaneWidth` 3 statt 20 → kein Kabel passt mehr aufs
  Regal; 6,4 cm → nur noch 2 Stromkabel nebeneinander. **Nicht** das Limit: `TrayCapacity`
  (mit 2 passten weiter Kabel drauf) und `ShelfMaxRows` (6 Reihen änderten bei 6,4 cm nichts).
- 40 cm Spur ging auch und sah gut aus, kurz danach stürzte das Spiel aber **im eigenen Code** ab.
  Verdacht (nicht bewiesen): Die Spur ist dann breiter als das 25-cm-Raster des Spiels. Darum 25 cm.
- **Stapeln**: Das Bau-Zielen nutzt den Sichtkanal, die Hülle (`Bounds`) eines Bodenregals ignoriert ihn,
  und als Untergrund zählt nur feste Welt. Die Mod lässt die Hülle den Sichtkanal blocken, **aber nur
  solange ein Bodenregal zum Platzieren in der Hand ist**. Sonst gehen keine Kabel mehr auf Regale
  (das Kabelwerkzeug zielt mit demselben Kanal). Dazu `bAllowStacking`/`bSupportsBuilding` an,
  `bRequireGround` aus für die vier Bodenregal-Definitionen.
- **Höhengrenze**: Das oberste Regal eines vollen Turms blockt den Sichtkanal nicht, dann gibt es
  nichts zum Draufbauen. (Umschalten von `bAllowStacking` beim Zielen hat nicht gereicht.)
- **Kabel im Turm**: Das Spiel führt pro Stelle nur *ein* Regal. Seine Kabelplanung nutzt das untere,
  angehobene Kabelpunkte behält es (werden auch gespeichert). **Gezeichnet** werden Kabel aber auf der
  nächsten Höhe, die das Spiel kennt: Bodenregal-Ebenen 6/22/38 cm, Wandregale 94/204 cm plus diese
  Ebenen. Ein Kabel auf 70,6 cm wurde deshalb auf ~1 m gezeichnet. Die Mod hängt 48 cm als zusätzliche
  Wandregal-Höhe an (`WallShelfHeights` 94, 204 → 94, 204, 48); dann liegt es sichtbar richtig.
  Ein mittleres Regal (3er-Turm) kann das Spiel nicht sauber darstellen, deshalb höchstens 2.
- **Warum das so ist** (12.12.2026 in der exe nachgelesen und im Spielspeicher gemessen): Das Kabel-Subsystem
  führt eine Feld-Tabelle mit Schlüssel (x, y, Ebenen-Slot). Slots 0–1 sind Deckentrassen, 3–5 die drei
  Bodenregal-Ebenen, ab 6 je drei Slots pro Eintrag in `WallShelfHeights` (Reihenfolge der Liste!). Ein
  Bodenregal hat immer die Slots 3–5, egal wie hoch es steht. Das obere Regal eines Turms **überschreibt**
  deshalb beim Bauen die Einträge des unteren, und beim Abbau löscht das Spiel sie (gemessen: alle 12 Einträge
  des unteren Regals gehörten dem oberen).

## Bekannte Haken

- **1×1-Bodenregale** behandelt die Mod erst seit 1.0.3 wie die großen (vorher erkannte sie ihre Klasse nicht).
  Getestet am 16.12.2026 mit per Skript gebauten und gestapelten 1×1-Kabelregalen; das Zielen auf ein 1×1-Regal im
  Baumodus und das Umlegen von Kabeln auf einem 1×1-Turm wurden nicht von Hand probiert, 1×1-Rohrregale gar nicht.
- **Oberes Regal abbauen** → das Spiel legt alle Kabel dieser Stelle auf den Boden, auch die vom unteren Regal,
  und das untere Regal gilt für Kabel als „nicht da“. **Abhilfe: einmal speichern und neu laden**, dann nimmt das
  Spiel das untere Regal wieder (nachgeprüft). Die herabgefallenen Kabel muss man neu verlegen (Kabelwerkzeug,
  <kbd>Q</kbd> halten = automatische Route). Bodenkabel können im Spiel Stolpern/Störungen machen.
- **Kabel neu planen** (Kabelwerkzeug, Ecken verschieben, automatische Route) kann ein oberes Kabel
  wieder nach unten holen. Dann einfach erneut <kbd>Bild auf</kbd>.
- Nebenwirkung der Wandregal-Höhe 48 cm: Wandregale lassen sich vermutlich auch auf 48 cm bauen (nicht geprüft).
  In der Entwicklung (bis 0.10.1) wurde 48 **vorne** einsortiert (48, 94, 204). Weil das Spiel Wandregal-Slots nach dem Listen-Index
  vergibt und Wandregale sich beim Laden vor „game ready“ registrieren, zeigten die Slots der 94-cm-Wandregale
  danach auf 48 cm (Auswirkung nicht gemessen). Seit 0.11.0 (und in allen 1.x-Versionen) wird 48 **hinten angehängt** (94, 204, 48) und schon
  beim Mod-Start gesetzt.
- Der Mehr-Kabel-Wert ist **gerechnet**, nicht bis zum Limit gemessen.
- Mit DCT ModKit 0.2.0 hat das ModKit beim Spielstart zweimal **gar keine Mods** gefunden (seine
  Ordnerauflistung über `cmd` kam leer zurück). Behoben in DCT ModKit 0.2.1, das die Ordner ohne `cmd` liest:
  Steht im UE4SS-Log „DCT ModKit ready“ ohne „loaded …“-Zeilen, das ModKit aktualisieren.

## Spielstand ohne Mod

Am 12.12.2026 an einer Kopie nachgeprüft:

- Gestapelte Regale **bleiben stehen** (aus dem Spielstand geladen auf 0,6 und 48,6 cm).
- Kabel auf dem unteren Regal liegen normal.
- Kabel auf dem oberen Regal behalten ihre Punkte, werden ohne Mod aber auf **etwa 1 m Höhe gezeichnet**
  (schweben über dem Turm). Nur Optik; mit Mod liegen sie wieder richtig.
- Ohne Mod kann man nicht mehr stapeln und keine Kabel hochlegen; die Regale haben wieder 20 cm Spur.
- Ein Regal, das mit Mod voller belegt wurde als ohne Mod erlaubt, wurde **nicht** getestet.

## Koop

`multiplayer: any`. Der Host braucht sie, und Gäste sollten sie auch haben (gleiche Version): Baut ein Gast ein Regal
oder legt ein Kabel, prüft zuerst sein PC die Regeln und dann noch einmal der Host, beide brauchen also dieselben Werte.
**Die Einstellungen des Hosts ändern Spielwerte für alle in der Sitzung**, deshalb Mitspieler vorher Bescheid geben.

| | Was passiert |
|---|---|
| Host | Alles wie im Einzelspiel. |
| Gast mit Mod | Nutzt Spurbreite, Abstand und Stapelregeln des Hosts und zeichnet angehobene Kabel auf dem oberen Regal. Seine eigenen Einstellungen gelten nicht; ohne Einstellungen vom Host ändert sich nichts. |
| Gast ohne Mod | Kann mitspielen und sieht Türme, kann aber vermutlich nicht stapeln und sieht angehobene Kabel auf ~1 m (wie „ohne Mod“). |

Nur der Host kann Kabel mit <kbd>Bild auf</kbd>/<kbd>Bild ab</kbd> umlegen; es ist kein getesteter Weg bekannt, wie die
Mod eines Gasts den Host darum bitten kann. Baut ein Gast das obere Regal eines Turms ab, fallen dessen Kabel auf den
Boden. Ist ein Mitspieler im Spiel, bekommt der Host pro Welt einen Hinweis (Toast und Logzeile). **Noch nicht mit echten Mitspielern getestet**, nur simuliert (`tests/`).

Wer später oder erneut beitritt, bekommt die Einstellungen beim Beitritt. Ob eine Änderung des Hosts während des Spiels sofort ankommt, ist nicht gemessen; neu beitreten hilft.

Im Koop bekommt der Spielstand des Hosts einen zusätzlichen Texteintrag (`Mod_CableManagement_Coop1_…`), der die Einstellungen an Gäste gibt. Namen, die das Spiel nicht kennt, behält es einfach; der Spielstand läuft also auch ohne die Mod. Im Einzelspiel entsteht der Eintrag nie.

## Einstellungen (`config.json`)

Optional: Ohne `config.json` nutzt die Mod dieselben Werte wie in der mitgelieferten Datei.

| Schlüssel | Bedeutung |
|---|---|
| `more_cables` | Teil 1 an/aus |
| `cable_values` | feste Werte für `DCTCableSettings`: nur `ShelfLaneWidth` (20–25, Standard 25) und `BundleGap` (0–0,4, Standard 0); andere Schlüssel werden ignoriert |
| `stacking`, `max_stack` | Teil 2 an/aus, höchstens so viele übereinander (1–2, Standard 2) |
| `stack_wall_heights` | Höhen der oberen Regale als Wandregal-Höhen anhängen (richtige Kabelhöhe) |
| `stack_levels` | gescheiterter Versuch (mehr Ebenen pro Regal), nur mit `true` aktiv; auf `false` lassen |
| `cable_lift`, `lift_up_key`, `lift_down_key` | Teil 3 an/aus, Tasten (UE4SS-Namen, Standard `PAGE_UP`/`PAGE_DOWN`) |
| `lang` | Hinweise: `auto` (Spielsprache), `de`, `en` |
| `dev` | Entwickler-Kanal `_dev\cmd.txt`, nur zum Entwickeln; auf `false` lassen (Ordner `_dev` mit den Messskripten ist nicht im Repo) |

<kbd>Strg</kbd>+<kbd>F7</kbd> lädt `config.json` neu (ModKit-Taste). Tasten-Änderungen brauchen einen Spielneustart.

- Zahlen außerhalb des erlaubten Bereichs werden auf den nächsten erlaubten Wert gesetzt, alles, was keine Zahl ist,
  auf den Standardwert. Jede solche Korrektur steht als `WARN`-Zeile in `UE4SS.log`. Auch eine von Hand geänderte
  `config.json` kann die Kabelspur also nicht mehr breiter als 25 cm machen.
- `cable_levers` / `cable_factor` sind seit 1.0.2 entfernt (damit ließ sich jeder Kabelwert vervielfachen, auch die Spurbreite).

Der [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) ab 0.3.0 zeigt diese Einstellungen in einem
Einstellungsfenster an (sie sind in `mod.json` beschrieben); `max_stack`, `stack_wall_heights`, `stack_levels` und `dev`
bleiben dort verborgen.

## Ausschalten / Entfernen

- Aus: in `DCTMods\load_order.txt` die Zeile `-CableManagement` eintragen (bzw. `CableManagement` zu `-CableManagement` ändern), Spiel neu starten.
- Entfernen: Ordner `DCTMods\CableManagement` löschen. Spielstände bleiben ladbar (siehe oben).

## Hinweis für Modder

Der Code prüft auf einen optionalen Code-Patch (`patches/tower_levels.json`, DCT ModKit 0.2.0), der **nicht** in
diesem Repo liegt. Ohne ihn verhält sich die Mod genau wie hier beschrieben.

## Probleme

Vor Fehlermeldungen ans Spiel alle Mods ausschalten. Probleme mit dieser Mod: [GitHub-Issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) oder der
Kanal mod-support im Discord des Spiels.

## Lizenz

[MIT](../LICENSE)
