# Fast Feet

*Mod für Data Center Tycoon (DCT ModKit) · Version 1.1.0 · [English](README.md)*

Deine eigene Figur läuft und rennt schneller. Standard **x1,5** (Gehen 160 → 240 cm/s, Rennen 400 → 600 cm/s),
einstellbar von x1,0 bis x2,0. Geändert wird nur die Figur, die du selbst steuerst; als Koop-Host kannst du Gäste
genauso schnell laufen lassen (Einstellung `coop_guests`).

## Was sie macht

| Tempo | Spiel | Mod-Standard (x1,5) | Am Maximum (x2,0) |
|---|---|---|---|
| Gehen | 160 cm/s | 240 cm/s | 320 cm/s |
| Rennen | 400 cm/s | 600 cm/s | 800 cm/s |

- Der Getränke-Schub wirkt zusätzlich (Kaffee ist im Spiel x1,2, mit Kaffee also x1,5 × 1,2).
- In den Spielstand wird nichts geschrieben.
- <kbd>F8</kbd> schaltet die Mod im Spiel an und aus, zum Vergleichen (wird nicht gespeichert: Nach einem Neustart ist sie wieder an).
  F10 ist nicht belegt, weil es die UE4SS-Konsole öffnet.

## Einstellungen (`config.json`)

Optional: Ohne `config.json` nutzt die Mod dieselben Werte wie die mitgelieferte Datei.

| Schlüssel | Bedeutung | Standard | Erlaubt |
|---|---|---|---|
| `speed_factor` | Wie viel schneller du läufst und rennst | `1.5` | 1,0 – 2,0 |
| `coop_host` | Auch als Koop-Host aktiv. Aus: nur, solange niemand sonst in deinem Spiel ist | `true` | `true` / `false` |
| `coop_guests` | Zählt nur auf dem PC des Hosts: Gäste laufen so schnell wie du. Jeder Gast braucht diese Mod (gleiche Version) | `false` | `true` / `false` |
| `toggle_key` | Taste, die die Mod im Spiel an/aus schaltet | `F8` | ein UE4SS-Tastenname (der Launcher bietet F1–F12, Buchstaben, Ziffern und ein paar weitere) |

- Ein Faktor außerhalb von 1,0 – 2,0 wird auf den nächsten erlaubten Wert gesetzt und als `WARN`-Zeile in `UE4SS.log` geschrieben.
- <kbd>Strg</kbd>+<kbd>F7</kbd> (DCT ModKit) liest `config.json` ohne Spielneustart neu ein. Die Taste wird nur beim Spielstart gebunden.
- Der [DCT Launcher](https://github.com/MajinBarx/DCT-Launcher) ab 0.3.0 zeigt diese Einstellungen in einem
  Einstellungsfenster (beschrieben in `mod.json`).

## Wie sie funktioniert (aus dem Spielcode gelesen, am 14.12.2026 im Spiel bestätigt)

Die `UDCTCharacterMovementComponent` des Spiels mischt `MaxWalkSpeed` (Gehen, 160) und `SprintSpeed` (Rennen, 400),
und multipliziert dann mit einem Seitwärts-/Rückwärts-Faktor und dem Getränke-Schub. Der Tick der Figur liest dieselben
zwei Werte für das Kopfwippen und das Sichtfeld beim Rennen. Die Mod multipliziert genau diese beiden Werte an deiner
eigenen Figur einmal pro Sekunde mit `speed_factor`, damit alles zusammenpasst.

- Ändert das Spiel einen Wert selbst, wird der neue Wert die Basis, der Faktor stapelt sich also nie.
- Beim Ausschalten (Taste, `coop_host` aus und jemand sonst im Spiel, Koop-Gast) kommen die Spielwerte zurück.
- Bei x1,5 zeigt `UE4SS.log` `[FastFeet] own character: walking 160 -> 240, sprinting 400 -> 600 cm/s (x1.5)`;
  nach Aus und An kam dieselbe Zeile, die Spielwerte kommen also zurück.

## Koop

`multiplayer: any`. So wie ausgeliefert braucht sie nur der Host: Die Mod ändert nur **deine eigene** Figur, und als
Koop-Gast tut sie nichts.

Als Host ist sie standardmäßig an (`coop_host`: `true`), **du läufst also schneller als deine Gäste**; sag deinen
Koop-Mitspielern Bescheid, bevor du sie nutzt. Mit `coop_host` auf `false` wirkt sie nur, solange niemand sonst in
deinem Spiel ist.

**Gäste so schnell wie du (`coop_guests`, neu in 1.1.0, standardmäßig aus):** Der Host schaltet es ein, und **jeder** Gast
braucht die Mod in derselben Version. Der Host rechnet auch das Laufen der Gäste und korrigiert sie, wenn das Tempo nicht
passt. Ein Gast kann also nicht allein schneller sein, und ein Gast *ohne* die Mod würde beim Laufen zurückgesetzt, wenn
das an ist. Es zählt das Tempo des Hosts (höchstens x2,0); `speed_factor` und Taste eines Gasts tun nichts. **Noch nicht mit echten Mitspielern getestet**, nur simuliert (`tests/`).
Mit `coop_guests` bekommt der Spielstand des Hosts einen zusätzlichen Texteintrag (`Mod_FastFeet_Coop1_…`), der die
beiden Geschwindigkeiten an Gäste gibt; Namen, die das Spiel nicht kennt, behält es einfach, der Spielstand läuft also
auch ohne die Mod.

Wie „jemand sonst im Spiel“ erkannt wird: Das Sitzungs-Flag des Spiels ist im Einzelspiel auch wahr, und das Einzelspiel
hat zwei Spieler-Zustände (beide Host, einer ohne Figur); beides unterscheidet Einzelspiel und Koop also nicht. Die Mod
sucht deshalb einen Spieler-Zustand mit `bIsHost = false` oder eine Figur, die nicht lokal gesteuert wird. Im Einzelspiel
ist das gemessen (`game ready: … others present=false`). **Mit einem echten Gast noch nicht getestet.** Lässt es sich nicht
lesen, zählt es als „jemand ist da“.

## Noch nicht geprüft

- Wie die Lauf-Animation bei hohen Faktoren aussieht (Außenansicht, Koop-Ansicht).
- Koop mit anderen Spielern (Host und Gast), auch die Einstellungen `coop_host` und `coop_guests` mit echtem Gast.
- Ob das Spiel die beiden Werte beim Spielen selbst setzt. Die Mod folgt so einer Änderung und schreibt sie ins Log
  (höchstens 6 Zeilen `the game changed a speed value itself`).

## Installation

Braucht UE4SS 4.0.0 und DCT ModKit ab 0.2.1 (siehe die [Haupt-README](../README.md#installation)).

1. Den Ordner nach `DataCenter Tycoon\DCTMods\FastFeet` kopieren, sodass `DCTMods\FastFeet\mod.json` existiert.
2. Das Spiel neu starten (Lua-Code wird bei laufendem Spiel nicht neu geladen).
3. `ue4ss\UE4SS.log` zeigt `[FastFeet] Fast Feet 1.0.0 loaded`, und nach dem Laden eines Spielstands `own character: walking 160 -> 240 …`.

## Ausschalten / entfernen

- Im Spiel aus: <kbd>F8</kbd>.
- Dauerhaft aus: in `DCTMods\load_order.txt` die Zeile `-FastFeet` eintragen, Spiel neu starten.
- Entfernen: den Ordner `DCTMods\FastFeet` löschen. Das Spieltempo ist sofort wieder wie im Spiel, im Spielstand steht nichts.

## Probleme

Vor Fehlermeldungen ans Spiel alle Mods ausschalten. Probleme mit dieser Mod: [GitHub-Issues](https://github.com/shinobiofgloom/datacenter-tycoon-mods/issues) oder der Kanal
mod-support im Discord des Spiels.

## Lizenz

[MIT](../LICENSE)
