# Auto Counteroffer (Auto-Gegenangebot)

*Mod für Data Center Tycoon und das DCT ModKit · Version 1.0.1 · [English](README.md)*
*Inoffizielle Mod, nicht vom Entwickler von Data Center Tycoon geprüft.*

Will eine Rivalenfirma einen deiner Mitarbeiter abwerben, zeigt das Spiel ein Banner und lässt dir 90 Sekunden zur
Antwort. Diese Mod antwortet für dich mit dem **Gegenangebot** des Spiels, so als hättest du auf „Gegenangebot"
geklickt.

## Was sie macht

- Jede Sekunde (nur Host) schaut sie auf das offene Abwerbe-Angebot des Spiels. Ein neues Angebot beantwortet sie
  **einmal** mit dem Gegenangebot. Eine Sekunde später prüft sie, dass das Angebot weg ist, und meldet, wer bleibt und
  wie hoch das Gehalt jetzt ist (Hinweis im Spiel und `UE4SS.log`).
- Ist das Angebot nach der Antwort noch offen, fragt sie einmal nach und überlässt es dir dann (mit Hinweis).
- Mehr tut sie nicht: kein Gehaltslimit, keine Auswahl der Mitarbeiter. Jedes Angebot bekommt das Gegenangebot.

**Was es kostet (Regeln des Spiels, nichts dazuerfunden):** Das Gehalt des Mitarbeiters steigt um den Aufschlag des
Spiels (`PoachCounterRaise` 0,25 = **+25 %**), **jedes Mal** und dauerhaft. Das Stimmungsziel steigt um 10, und das
Spiel markiert ihn 60 Minuten als loyal. Bei vielen Angeboten wachsen die Löhne schnell.
Willst du selbst entscheiden, schalte die Mod aus (Einstellung oder Taste).

## Einstellungen

Im DCT Launcher (ab 0.3.0) oder in `config.json`:

| Einstellung | Standard | |
|---|---|---|
| `enabled` | an | Angebote automatisch beantworten. Aus: die Mod tut nichts. |
| `notify` | an | Hinweis mit Name und neuem Gehalt nach jedem Gegenangebot. |
| `toggle_key` | <kbd>F9</kbd> | Schaltet die automatische Antwort im Spiel an und aus (wird nicht gespeichert). |
| `lang` | auto | `auto` (wie das Spiel), `en` oder `de`. |

## Was gemessen wurde, und was nicht

Spiel-Build 27393617, DCT ModKit 0.8.3, Einzelspiel (als Host), 17. Dezember 2026.

- Ohne Angebot hat das `Poach` des Spiels `EmployeeId -1`. Die Frist des Angebots läuft auf der Uhr der Belegschaft.
- `ServerAnswerPoach(true)` am Controller des Hosts ist das Gegenangebot. Gemessen mit einem Test-Angebot: Das
  Gehalt wurde das angebotene `CounterSalary` (182 -> 227,50, danach 227,50 -> 284,38 mit laufender Mod), das
  Stimmungsziel stieg um 10, die Loyalität wurde 3600 s nach vorn gesetzt, und das Angebot war sofort wieder leer.
- Die in das laufende Spiel geladene Mod beantwortete ein solches Test-Angebot innerhalb von 2 Sekunden, genau einmal,
  und schrieb es ins Log.
- **Nicht gemessen:** die eigenen Angebote des Spiels. Die Test-Angebote hat ein Skript in das Angebotsfeld des Spiels
  geschrieben, weil in den Minuten, die ich gewartet habe, kein echtes kam (im Mittel 25 Minuten Abstand). Die Mod
  liest dasselbe Feld und sollte sich gleich verhalten, gesehen wurde das aber nicht mit einem echten Angebot.
- **Nicht gemessen:** was passiert, wenn das Spiel das Gegenangebot ablehnt (etwa bei zu wenig Geld), und der Text auf
  dem Bildschirm (der Aufruf für den Hinweis meldete keinen Fehler).
- Im Koop nicht getestet.

## Koop

`multiplayer: host_only`. Nur der Host braucht die Mod; als Gast tut sie nichts. Sie antwortet mit dem Controller des
**Hosts**; ein Gast kann das Banner zwar noch von Hand beantworten, die Mod war aber meist schneller. War ein Gast
schneller und das Gehalt ist gleich geblieben, bekommt der Host einen Hinweis. **Noch nicht mit echten Mitspielern getestet**, nur simuliert (`tests/`).

## Ausschalten / Entfernen

- Aus: Einstellung `enabled`, die Taste, oder `-AutoCounter` in `DCTMods\load_order.txt` eintragen und das Spiel neu
  starten.
- Entfernen: Ordner `DCTMods\AutoCounter` löschen. Im Spielstand wird nichts gespeichert. Erhöhte Gehälter bleiben.

## Probleme

Vor Fehlermeldungen ans Spiel alle Mods ausschalten. Probleme mit dieser Mod:
[GitHub-Issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) oder der Kanal mod-support im Discord
des Spiels. Bitte die Zeilen mit `AutoCounter` aus der `UE4SS.log` mitschicken.

Braucht UE4SS 4.0.0 und das DCT ModKit 0.6.0 oder neuer. MIT-Lizenz.
