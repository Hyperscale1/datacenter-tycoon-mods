# SLA Diagnose

*Mod für Data Center Tycoon (DCT ModKit) · Version 1.0.4 · [English](README.md)*

Zeigt, **warum** das SLA eines Cloud-Kunden bricht, statt dass man raten muss.
**Nur lesend:** ändert keine Spielwerte und nichts am Spielstand.

## Was sie zeigt

- **Automatisch** (Hinweis oben im Spiel, über das spieleigene Hinweissystem):
  - Cloud-Rack ausgefallen / gedrosselt, mit Ursache und Gerät, z. B.
    „Mainframe 09: Kühlkreislauf des Racks braucht Wartung – liefert 63 %“
  - Rack wieder voll da (mit Dauer)
  - Checkpoint verloren (wie viel Trainingsfortschritt neu gerechnet werden muss)
  - SLA in Gefahr / gebrochen / Vertrag gekündigt, mit Hauptursache
- **<kbd>F6</kbd>**: Bericht über alle laufenden und in dieser Sitzung beendeten Verträge
  (Hinweise im Spiel + UE4SS-Konsole + Datei in `reports\`): Verfügbarkeit gegen Ziel,
  erlaubte und verbrauchte Ausfallsekunden, Restzeit, jedes Rack mit Lieferanteil,
  Ausfallursachen in Sekunden, Warnungen des Spiels („betrifft Cloud-Rack“ markiert).

## Wie das Spiel SLAs rechnet (am Spiel nachgemessen)

- Verfügbarkeit = Mittelwert der Lieferanteile aller Vertrags-Racks, in 0,5-s-Schritten.
- Ein **gedrosseltes Rack gilt als „läuft“, kostet aber trotzdem SLA**, anteilig zur fehlenden Leistung
  (z. B. „keine Kühlung“ → liefert 32 % → zählt zu 68 % als Ausfall).
- 99,5 % auf 8,5 Minuten = nur 2,5 s Ausfall erlaubt.
- Bei Trainingsläufen kostet ein Ausfall zusätzlich einen Checkpoint (gemessen: 2:00 min Fortschritt).

## Einstellungen (`config.json`)

Optional: Ohne `config.json` nutzt die Mod dieselben Werte wie in der mitgelieferten Datei.

| Schlüssel | Bedeutung |
|---|---|
| `lang` | `auto` (Spielsprache), `en` oder `de` |
| `toasts` | Hinweise im Spiel an/aus |
| `toast_rack_down` / `toast_rack_up` | Hinweise bei Ausfall/Drosselung bzw. Erholung |
| `toast_gap_s` | höchstens ein Hinweis je Rack und Ursache in dieser Zeit (Sekunden, 5–300) |
| `report_toasts` | wie viele Verträge <kbd>F6</kbd> als Hinweis zeigt (0–10) |
| `report_file` | <kbd>F6</kbd> schreibt `reports\sla_report_*.txt` |
| `report_key` | Taste für den Bericht (Spielneustart nötig) |
| `sample_ms` | wie oft Verträge und Racks geprüft werden (Millisekunden, 250–10000, Standard 1000) |
| `dev` | Entwickler-Kanal `_dev\cmd.txt`, nur zum Entwickeln; auf `false` lassen (der Ordner `_dev` ist nicht im Repo) |

- Änderungen gelten ab dem nächsten Spielstart.
- Zahlen außerhalb des erlaubten Bereichs werden auf den nächsten erlaubten Wert gesetzt, alles, was keine
  Zahl ist, auf den Standardwert. Jede solche Korrektur steht als `WARN`-Zeile in `UE4SS.log`.

Der [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) ab 0.3.0 zeigt diese Einstellungen in einem
Einstellungsfenster an (sie sind in `mod.json` beschrieben); `sample_ms` und `dev` bleiben dort verborgen.

## Koop

`multiplayer: any`: Die Mod wirkt auch als Gast, weil sie nur liest. Als Gast sieht sie,
was das eigene Spiel über die Verträge weiß (die Cloud-Daten werden vom Host übertragen). Wer die Hinweise und den
Bericht will, installiert sie; sonst braucht sie niemand, und die Versionen dürfen verschieden sein.

Seit 1.0.4 bekommt ein Gast keine Hinweise zu Ereignissen von vor seinem Beitritt, und ein Rack, dessen Daten noch
nicht da sind, heißt *„keine Daten vom Host zu diesem Rack“* statt *„Rack gibt es nicht mehr“*. **Noch nicht mit echten Mitspielern getestet**, nur simuliert (`tests/`).

## Datenschutz-Hinweis

Die Berichtsdateien bleiben auf deinem PC. Wenn du einen teilst, schau ihn vorher durch: Er enthält deine Geräte- und Rack-Namen.

## Ausschalten / Entfernen

- Aus: in `DCTMods\load_order.txt` die Zeile `-SlaDiagnose` eintragen (bzw. `SlaDiagnose` zu `-SlaDiagnose` ändern), Spiel neu starten.
- Entfernen: Ordner `DCTMods\SlaDiagnose` löschen.

## Probleme

Vor Fehlermeldungen ans Spiel alle Mods ausschalten. Probleme mit dieser Mod: [GitHub-Issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) oder der
Kanal mod-support im Discord des Spiels.

## Lizenz

[MIT](../LICENSE)
