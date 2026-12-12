# Power Strip Plus

*Mod für Data Center Tycoon (DCT ModKit) · Version 1.0.0 · [English](README.md)*

Stromverteiler (Steckdosenleisten) schaffen mehr: Die größte Größe nimmt **1200 kW statt 400 kW**,
und jede Größe ist einstellbar. Ändert Spielwerte, wirkt deshalb nur als Host oder im Einzelspiel
(`multiplayer: host_only`).

## Was sie macht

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

## Wie das Spiel Verteiler begrenzt (am Spiel nachgemessen, 12.12.2026)

- Die Grenzen sind `DCTCableSettings.SplitterSizes` = 20 / 50 / 200 / 400 kW. Ein Verteiler hat keinen
  eigenen kW-Wert; er speichert nur seine Größe (1 bis 4).
- Das Spiel liest die Tabelle sofort:
  - Größe 4 auf **100 kW**: Eine Kette mit 157 kW war überlastet (Warnung des Spiels, 6 Racks zurückgehalten).
  - Auf **1200 kW**: wieder frei, und der Verteiler zeigt 1200 kW als Grenze an.
  - Auf 1 kW: Auch ein Netzwerk-Switch der Größe 4 hielt Racks zurück, bei 100 kW nicht. Daher wissen wir,
    dass die Tabelle auch für Netzwerk-Switches gilt (in deren eigener Einheit).
- Ein Spielstand speichert nur die Größe jedes Verteilers, nicht die kW. Die Mod schreibt nichts in den Spielstand.

**Nicht getestet:** eine echte Last über 400 kW an einem Verteiler (im Test-Spielstand lagen höchstens
157 kW an einer Kette) und Koop mit anderen Spielern.

## Einstellungen (`config.json`)

Optional: Ohne `config.json` nutzt die Mod dieselben Werte wie in der mitgelieferten Datei.

| Schlüssel | Bedeutung |
|---|---|
| `tier1_kw` … `tier4_kw` | Grenze von Größe 1 bis 4 in kW (Standard 20 / 50 / 200 / 1200) |

- Werte außerhalb des erlaubten Bereichs (Tabelle oben) werden auf den nächsten erlaubten Wert gesetzt.
- Eine Größe ist nie kleiner als die darunter (sonst würde ein Upgrade die Grenze senken).
- Jede solche Korrektur steht als `WARN`-Zeile in `UE4SS.log`.
- <kbd>Strg</kbd>+<kbd>F7</kbd> (DCT ModKit) liest `config.json` ohne Spielneustart neu ein.
- Nach dem Laden eines Spielstands zeigt `UE4SS.log` die Werte, die das Spiel wirklich nutzt, z. B.
  `[PowerStripPlus] game uses 20 / 50 / 200 / 1200 kW`.

Der [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) ab 0.3.0 zeigt diese Einstellungen in einem
Einstellungsfenster an (sie sind in `mod.json` beschrieben).

## Koop

`multiplayer: host_only`. Nur der Host braucht sie; als Gast macht die Mod nichts. **Sie ändert Spielwerte für
alle in der Sitzung**, also vorher den Mitspielern Bescheid sagen. **Noch nicht mit anderen Spielern getestet.**

## Ausschalten / entfernen

- Aus: in `DCTMods\load_order.txt` die Zeile `-PowerStripPlus` eintragen, Spiel neu starten.
- Entfernen: Ordner `DCTMods\PowerStripPlus` löschen.
- Ohne die Mod gelten wieder die Grenzen des Spiels (400 kW für Größe 4). Verteiler, an denen mehr hängt, sind
  dann überlastet und halten Racks zurück; vorher die Last verteilen oder Racks ausschalten.

## Probleme

Vor Fehlermeldungen ans Spiel alle Mods ausschalten. Probleme mit dieser Mod: [GitHub-Issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) oder der
Kanal mod-support im Discord des Spiels.

## Lizenz

[MIT](../LICENSE)
