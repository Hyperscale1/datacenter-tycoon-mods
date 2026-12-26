# Big UPS

> **Inoffiziell, nicht geprüft.** Eine Community-Mod für Data Center Tycoon (UE4SS + DCT ModKit). Nicht vom
> Entwickler des Spiels gemacht oder geprüft.

Die beiden USV-Typen bekommen einen größeren Kapazitätswert und laden schneller.

| | Spiel | Diese Mod (Standard) |
|---|---|---|
| USV 8 kW, Kapazität (`CapacityKW`) | 8 kW | 40 kW |
| USV 30 kW, Kapazität (`CapacityKW`) | 30 kW | 150 kW |
| Ladeleistung (`ChargeKW`) | 1 kW / 3 kW | ×5 (je Typ, Einstellung) = 5 kW / 15 kW |

**Nicht verändert:** die Überbrückungszeit (`BackupSeconds`, 90 s / 120 s) und der Batterieverschleiß.

## Was gemessen wurde

Spiel-Build 27393617, DCT ModKit 0.8.2, Einzelspiel, 17. Dezember 2026. Werte aus dem laufenden Spiel gelesen:

- **Die Werte werden live gesetzt:** Kapazität 8 -> 40 und 30 -> 150, Ladeleistung 1 -> 5 und 3 -> 15 (die eigenen
  Spielwerte wurden aus den Klassen-Standardwerten gelesen: 8 / 1 und 30 / 3).
- **Die Kapazität teilt die Entladung.** Die Batterie verliert pro Sekunde `Batteriebezug / CapacityKW / BackupSeconds`
  ihrer Ladung (drei Messungen bei 40 kW Kapazität: 0,3 kW, 8,2e-5 pro Sekunde gemessen, 8,3e-5 gerechnet; 2,9 kW,
  8,16e-4 gemessen, 8,06e-4 gerechnet; 8,8 kW, 2,61e-3 gemessen, 2,44e-3 gerechnet). Bei gleicher Last hält die Batterie daher **5-mal so lange** wie mit den
  8 kW des Spiels (bei 30 -> 150 kW ebenso). Maßgeblich ist die aus der Batterie gezogene Leistung, nicht die ganze Last.
- **Laden wird nicht 5-mal so schnell.** ×5 Ladeleistung brachte etwa **×2,5**: 6,8e-4 pro Sekunde bei 5 kW gegen
  2,76e-4 pro Sekunde bei 1 kW. Das Spiel hört bei einer Ladung von etwa 0,999 auf („voll“). Gemessen sind nur zwei
  Punkte, die genaue Formel ist unbekannt: Der Faktor ist nicht „× Ladegeschwindigkeit“.
- Eine USV zieht aus der Batterie, wenn die Last größer ist als das, was der Eingang liefert. Beispiel: Dieselgenerator
  mit 3 kW und 5,9 kW Last: 3,0 kW vom Generator, 2,9 kW aus der Batterie.
- **Last über den 8 kW des Spiels:** Mit 40 kW Kapazität trug die kleine USV 11,8 kW (8,8 kW aus der Batterie, 3 kW vom
  Generator). Die Racks dahinter liefen normal, das Spiel zeigte keine Überlast-Warnung. Die Entladung lag bei
  2,61e-3 pro Sekunde; die Formel oben ergibt 2,44e-3, sie stimmt also auf etwa 8 %, nicht genau.
- **Leere Batterie unter dieser Last:** Nach 168 s war die Ladung bei 0,0045 und die USV schaltete sich ab (nicht erst
  bei 0). Sie lud nicht wieder, solange die Last größer war als das, was der Generator liefert. Der Generator (3 kW)
  war dann überlastet und die Racks wurden gedrosselt, wie im Spiel ohne USV.

## Noch nicht gemessen

- **Ob `CapacityKW` auch die Überlastgrenze der USV ist.** Bei 40 kW zeigte das Spiel bei 11,8 kW keine Überlast,
  aber dieselbe Last wurde nicht mit den 8 kW des Spiels versucht (der Vergleich wurde nicht beendet). Ob das Spiel sie
  überlastet hätte, ist also nicht bekannt. Die Kapazität gilt nur als Teiler der Entladung.
- **Dass die Werte Speichern und Laden überstehen.** Die Mod setzt sie nach dem Laden und alle zwei Sekunden neu; das
  wurde nicht getestet.
- **Koop** und die **große USV (30 kW) unter echter Last:** Von ihr wurden nur die Werte gelesen, sie hatte keinen
  Eingang und keine Last.

## Einstellungen

`ups_kw`, `ups_large_kw` (nie unter dem Spielwert, höchstens das Zehnfache), `ups_charge_factor`,
`ups_large_charge_factor` (1 bis 10, 1 = Spiel). Änderbar im DCT-Launcher oder in `config.json`; Strg+F7 lädt neu.

## Koop

`multiplayer: any`. Der Host entscheidet und rechnet, die Werte gelten also für alle. Der Host braucht die Mod, Gäste
sollten sie auch haben (gleiche Version): Die Mod des Gasts zeigt dann die Kapazität des **Hosts**, seine eigenen
Einstellungen gelten nicht. Ein Gast ohne Mod kann mitspielen, sieht aber evtl. noch 8 / 30 kW (nicht gemessen). Ist ein
Mitspieler im Spiel, bekommt der Host pro Welt einen Hinweis (Toast und Logzeile). **Noch nicht mit echten Mitspielern getestet**, nur simuliert (`tests/`).

Wer später oder erneut beitritt, bekommt die Einstellungen beim Beitritt. Ob eine Änderung des Hosts während des Spiels sofort ankommt, ist nicht gemessen; neu beitreten hilft.

Im Koop bekommt der Spielstand des Hosts einen zusätzlichen Texteintrag (`Mod_BigUPS_Coop1_…`), der die Einstellungen an Gäste gibt. Namen, die das Spiel nicht kennt, behält es einfach; der Spielstand läuft also auch ohne die Mod. Im Einzelspiel entsteht der Eintrag nie.

## Hinweise

- Die Werte stehen nicht im Spielstand. Die Mod setzt sie nach dem Laden neu.
- Verteiler hinter der USV behalten ihre eigene Grenze (20 / 50 / 200 / 400 kW). Bei großer USV lohnt sich
  evtl. auch *Power Strip Plus* (nicht nötig).
- Die Mod schreibt, was sie findet und setzt, in die `UE4SS.log` (Zeile "Big UPS: ..."). Hat eine USV einen anderen
  Wert als im Spiel, meldet sie das (WARN).
- Mod entfernen: alles wie im Spiel.

Benötigt DCT ModKit 0.6.0 oder neuer. MIT-Lizenz.
