# Glasfaser-Schrank

*Mod für Data Center Tycoon und das DCT ModKit · Version 2.1.0 · [English](README.md)*

*Inoffizielle Mod, nicht vom Entwickler von Data Center Tycoon geprüft.*

Ein Netzwerkschrank, der **ein echtes Rack des Spiels ist**: eine Kopie des Speicher-Arrays. Du baust ihn leer, öffnest
mit <kbd>E</kbd> das Rack-Menü des Spiels und setzt Netzteil, Uplink-Modul und bis zu sechs Port-Module ein, genau wie
Laufwerke. Jedes Port-Modul gibt dem Schrank vorn 8, 12 oder 16 Netzwerk-Buchsen für Racks oder Switches. Im
Koop braucht jeder Spieler die Mod (siehe [Koop](#koop)). Braucht das DCT ModKit 0.6.0 oder neuer.

<p align="center">
  <img src="../screenshots/fiber-cabinet-overview.jpg" alt="Ein Glasfaser-Schrank mit sechs Port-Modulen und Netzteil zwischen Speicher-Racks; sein Bildschirm zeigt Running" width="100%">
  <br><sub>Ein Glasfaser-Schrank mit sechs Port-Modulen (Spieloberfläche auf Englisch)</sub>
</p>

Getestet am 16. Dezember 2026 mit Spiel-Build 27393617, UE4SS 4.0.0 und DCT ModKit 0.6.1 und 0.8.1, im Einzelspiel.

## Teile

| Teil | Platz im Rack-Menü | Wirkung | Preis | Strom | ab Stufe |
|---|---|---|--:|--:|--:|
| Glasfaser-Schrank | Baumenü, Reiter *Kabelmanagement* | leeres Rack, Grundlast 250 W | 15.000 $ | 250 W | 5 |
| Netzteil | Netzteil | die sechs Netzteile des Spiels | 120 … 9.000 $ | – | 1 … 8 |
| Uplink-Modul 1G | Controller | Pflicht; Kapazitätsklasse 2 | 800 $ | 15 W | 5 |
| Uplink-Modul 10G | Controller | Kapazitätsklasse 3 | 30.000 $ | 25 W | 7 |
| Port-Modul 8 | Schacht 1–6 | 8 Buchsen (2 Reihen à 4) | 900 $ | 40 W | 5 |
| Port-Modul 12 | Schacht 1–6 | 12 Buchsen (2 Reihen à 6) | 2.400 $ | 70 W | 7 |
| Port-Modul 16 | Schacht 1–6 | 16 Buchsen (2 Reihen à 8) | 4.800 $ | 100 W | 8 |

<p align="center">
  <img src="../screenshots/fiber-cabinet-front.jpg" alt="Front eines Glasfaser-Schranks: sechs Port-Module mit je 16 Buchsen, nummeriert 1 bis 6" width="100%">
  <br><sub>Sechs Port-Module 16: 96 Buchsen</sub>
</p>

Ein voller Schrank hat bis zu 96 Buchsen. Preise und Strom sind das, was das Rack-Menü im Schrank berechnet (ein Schacht
des Speicher-Arrays nimmt zwei Laufwerke, darum steht in der Teile-Datei die Hälfte). Die Module fallen nie aus und
speichern nichts. Die Buchsen der Module 12 und 16 sind verkleinerte Buchsen des Spiels (2/3 und 1/2 Größe), damit sie
auf die Modulfront passen.

## Bedienung

1. Schrank bauen. Er ist leer: keine Module, keine Buchsen.
2. <kbd>E</kbd> am Schrank öffnet das Rack-Menü des Spiels. Netzteil, Uplink-Modul und Port-Module einsetzen. Das Menü des
   Schranks bietet nur diese an (und Netzteile); normale Speicher-Arrays bieten die Module des Schranks nicht an.
3. Stromkabel und Uplink hinten in die Buchsen des Schranks stecken, wie bei jedem Rack.
4. Vorn an einer Buchse ein Kabel nehmen (<kbd>E</kbd>) und in ein Rack oder einen Switch stecken.

### Strom-Regel

Läuft der Schrank nicht (ausgeschaltet, kein Strom, Netzteil überlastet, kein Uplink-Modul, Netzwerkstörung), zeigt
alles dahinter *Kein Netzwerk*. Das Rack-Menü zeigt den Grund des Spiels. Läuft er wieder, läuft auch alles dahinter.

### Kapazität

Der Schrank verhält sich wie ein Netzwerk-Switch: Wie viele Racks er trägt, hängt an seiner **Kapazitätsklasse**, den
Klassen, die ein Switch mit <kbd>U</kbd> erreicht. Uplink 1G = Klasse 2, Uplink 10G = Klasse 3. Wie viele Racks eine
Klasse trägt, steht in der Tabelle des Spiels (20 / 50 / 200 / 400 Racks für Klasse 1–4). Hängen zu viele Racks dahinter,
hält das Spiel Racks zurück wie an jedem Switch. Der Schrank selbst belegt einen dieser Plätze (er bekommt sein eigenes
Netzwerk daraus). <kbd>U</kbd> tut am Schrank nichts; das Uplink-Modul ist sein Aufrüsten.

**Mit Power Strip Plus:** Diese Mod ändert die Tabelle des Spiels für **alle** Verteiler, auch Netzwerk-Switches. Der
Glasfaser-Schrank wählt nur die Klasse und folgt damit der Tabelle: Mit den Standardwerten von Power Strip Plus
(20 / 50 / 200 / 1200) ändert sich für Klasse 2 und 3 nichts; mit höheren Werten (z. B. 200 / 500 / 2000 / 4000) trägt der
Schrank mit 1G 500 Racks und mit 10G 2000. Beide Mods laufen mit und ohne einander.

### Module tauschen und ausbauen

Module tauschst und baust du im Rack-Menü aus wie Laufwerke: Das Spiel erstattet den Preis (bzw. berechnet die Differenz).
Ein Kabel bleibt an einer Buchse, solange es die Buchse gibt. Wird ein Port-Modul ausgebaut oder gegen eines mit weniger
Buchsen getauscht, werden die Kabel an den weggefallenen Buchsen abgezogen, wie beim Abbau eines Switches: Die Racks dort
zeigen *Kein Netzwerk*.

### Umsetzen und verkaufen

- <kbd>G</kbd> setzt den Schrank um wie jedes Rack; Buchsen, Module und Kabel kommen mit.
- <kbd>X</kbd> halten: Das Spiel fragt *Rack mit Inhalt verkaufen?* und erstattet den vollen Preis von Schrank, Modulen und
  Netzteil. Die Buchsen verschwinden mit, die Racks dahinter gehen offline.
- Beides geht auch, wenn du auf eine Buchse zielst: Es wirkt auf den Schrank. (Die Karte an einer Buchse zeigt weiter den
  Spieltext *Kann nicht entfernt werden*; <kbd>X</kbd> trotzdem halten. Die Mod folgt den Standardtasten G und X.)

### Störungen

Der Schrank hat die Störungen seiner Rack-Art, des Speicher-Arrays, und das sind **keine**: Speicher-Arrays bekommen im
Spiel keine Netzwerkstörungen (sie haben kein Netzwerk-Panel, gemessen), und Port- und Uplink-Module fallen nie aus. Meldet
das Spiel doch einmal eine Netzwerkstörung am Schrank, gehen die Racks dahinter offline, bis sie vorbei ist, wie ohne Strom.

## Mod entfernen (Abbau-Schalter)

Ohne die Mod verliert ein Spielstand seine Glasfaser-Schränke **ohne Erstattung** (das Spiel kann sie nicht laden), und die
Racks dahinter verlieren ihr Netzwerk. Darum vor dem Entfernen:

1. **Abbau-Schalter: alle Schränke verkaufen** einschalten (Einstellungen im ModRack Launcher oder `"remove_all": true` in
   `config.json`).
2. Spielstand laden. Die Mod verkauft jeden Glasfaser-Schrank mit Modulen und Netzteil zum vollen Preis und sagt, wie viel
   zurückkam. Solange der Schalter an ist, gilt das für jeden geladenen Spielstand, und neu gebaute Schränke werden ebenfalls
   verkauft.
3. Speichern, beenden, Mod entfernen.

## Einstellungen

| Einstellung | Standard | Bedeutung |
|---|---|---|
| `lang` | `auto` | Sprache der Namen und Beschreibungen (`auto` = wie im Spiel, `en`, `de`); beim Spielstart gelesen |
| `remove_all` | `false` | Abbau-Schalter (siehe oben); bei jedem Laden gelesen |

## So funktioniert es (kurz)

Racks haben im Spiel keine Ausgänge. Darum steckt in jedem Schrank ein unsichtbarer Netzwerk-Switch, der *Kern*: ohne
Modell, ohne Kollision, nie im Baumenü, nicht einzeln umsetzbar, verkaufbar oder aufrüstbar. Seine Ausgänge sind die Buchsen
auf den Port-Modulen; der Uplink in der Buchse des Schranks wird in den Kern umgehängt, solange der Schrank läuft. Der Kern
zieht mit dem Schrank um und verschwindet mit ihm. Einmal je geladener Welt schreibt die Mod eine **Selbstprüfung** in
`UE4SS.log` (Definitionen, Teile, Freischaltstufen, Kapazitätstabelle, jeder Schrank mit Kern, Buchsen, Uplink und
Klasse): `self-check: OK` oder die Probleme.

## Koop

`multiplayer: any`. **Jeder Spieler braucht die Mod in derselben Version**, denn Schrank und Module gibt es nur dort, wo
die Mod geladen ist. Der Host steuert die Schränke: Er legt den versteckten Switch an und verbindet ihn, prüft Teile,
Strom und Kapazität, benennt und verkauft. Die Mod eines Gasts stellt nur Aussehen und Buchsen auf diesem PC ein und
ändert nie den Zustand des Spiels.

**Noch nicht mit echten Mitspielern getestet**, nur simuliert (`tests/`). Nicht bekannt: was ein Gast ohne Mod sieht und ob das Spiel Gäste alle
96 Buchsen benutzen lässt. Ein falsches Teil wirft der Host nach etwa zwei Sekunden wieder aus, egal wer es eingebaut
hat. Die Zusatzhilfe an der Netzwerkbuchse des Schranks reagiert nur auf den eigenen Spieler des Hosts, und <kbd>X</kbd>
an einer Buchse kann bei Gästen abgelehnt werden: dann auf den Schrank selbst zielen. Ist ein Mitspieler im Spiel,
bekommt der Host pro Welt einen Hinweis. Für den Koop wird nichts zusätzlich gespeichert.

## Grenzen

- **Ohne die Mod sind die Schränke weg:** Ein Spielstand, der ohne die Mod geladen wird, verliert seine Glasfaser-Schränke
  samt Modulen und Netzteil ohne Erstattung, und die Racks dahinter verlieren ihr Netzwerk. Vorher den Abbau-Schalter
  nutzen (siehe oben).
- Die Module sehen aus wie Laufwerksschlitten (das ModKit kopiert ein Teil mit dem Aussehen seiner Basis).
- Das Rack-Menü sagt weiter *Controller* und *Schacht*; der Teilefilter des Menüs ist eine Notlösung (Zeilen können kurz
  aufblitzen). Landet trotzdem ein falsches Teil in einem Rack, wird es mit Erstattung wieder ausgebaut.
- Zielst du auf eine Buchse, zeigt die Karte den Spieltext *Kann nicht entfernt werden*, und beim ersten Druck auf <kbd>X</kbd>
  kann derselbe Hinweis kurz aufblitzen. <kbd>X</kbd> halten verkauft trotzdem den Schrank.
- <kbd>G</kbd> und <kbd>X</kbd> an einer Buchse folgen den Standardtasten. Hast du diese Tasten im Spiel umgelegt, ziele
  stattdessen auf den Schrank selbst.
- Der Schrank belegt selbst einen Platz seiner Kapazitätsklasse (siehe *Kapazität*).
- Das Bild auf der Baukarte des Schranks nutzt Interna des ModKits (geprüft mit 0.6.0, 0.6.1 und 0.8.1). Ändert ein späteres
  ModKit sie, fehlt nur das Bild; das Log sagt es dann.
- Koop: nicht mit echten Mitspielern getestet, siehe [Koop](#koop).
- Ein Spiel-Update kann ändern, worauf die Mod baut. Die Selbstprüfung in `UE4SS.log` zeigt dann, was nicht stimmt.

## Dank

Gebaut auf dem DCT ModKit von MajinBarx (Teile, Bau-Einträge, zusätzliche Ausgänge).
