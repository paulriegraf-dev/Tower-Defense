# Helden im Normalmodus (Brakk, Sonde 7, Irrtürmer, Paul)

Gilt für Normalspiel, Sandbox und Phantom-Verteidigung. Im Brakk-Modus gibt es nichts davon: Dort ist `Kommandant.stufen` und bei Brakk auch `Kommandant.kit` leer.

**Steuerung** (`held_steuerung.gd`, Anschluss in `main.gd`)
- WASD bewegt immer die Kamera. Held wählen: Klick auf ihn (er leuchtet unter der Maus auf; das Klickfeld reicht über die Füße hinaus, solange er nicht gewählt ist und dort weder Gebäude noch Truppe steht), aufs Emblem oder **[C]**; zweimal [C] = Kamera zu ihm. Das Heldenmenü öffnet nur das Emblem, nicht der Klick auf die Figur.
- Führen (`held_steuerung._fuehre`): Linke Taste halten oder ziehen, der Held läuft der Maus nach, bis man loslässt; erst das Loslassen lässt ihn auf einen Erdwall klettern. Solange er gewählt ist, schwenkt Linksziehen darum nicht die Kamera (mittlere Taste oder WASD). Am Handy: ruhig halten oder vom Helden weg ziehen führt, sofortiges Wischen schwenkt.
- Gewählt: Klick auf den Boden = hinlaufen (wird sein Posten), auf einen Erdwall = hinlaufen und hochklettern, auf ein Gebäude = Gebäude wählen. Am Handy Tippen, ohne Joystick. Ohne Befehl kämpft er selbst um seinen Posten. Der Boden antwortet einmal je Befehl (0,6 s): grüner Ring mit Pfeilen nach innen, Pfeil nach oben = klettern, rot mit Kreuz = geht nicht. Keine Reichweite am Ziel.
- Q/E/R gehen auch ohne Auswahl, nur in der Welle. Gezieltes: Taste → Zielmodus (Wirkkreis oder Linie, Reichweite), Linksklick wirkt, Rechtsklick/Esc bricht ab. Pauls [R] 0,8 s halten.

**Stufen 1–10** (`held_stufen.gd`, Zahlen `Werte.HELD_STUFEN`)
- EXP = Prämie des Gegners × (0,6 × Anteil seines Lebens, den der Held weggeschossen hat, + 0,4 bei Kill in seiner Reichweite), dazu 6 je überlebter Runde. Gefallene bekommen nichts.
- Frei: 1 Normalangriff · 3 Q und E · 5 Aura · 7 R. Helden-Karten (`HELD_STUFEN["karte"]`): 2 Angriff · 4 Q · 6 E · 8 Aura · 9 R · 10 Meisterstück. Je Stufe +10 % Schaden, +8 % Leben; Grundschaden +20 %.
- Freie Karten sammeln sich und drängen nicht: Das Emblem öffnet immer die Übersicht mit „Ausbilden“, die Karten liegen hinter ihrem Schild bzw. Knopf.
- „Ausbilden“ im Heldenmenü kauft die nächste Stufe; der Preis sinkt mit der gesammelten EXP, höchstens auf 10 %.
- Erwartung ohne Gold (Held ab Runde 3): Stufe 7 in Runde 12–14, Stufe 10 in Runde 17–19 (`heldtest` rechnet das nach).

**Auren** (`held_aura.gd`, `Werte.HELD_AURA`, ab Stufe 5, Radius 3): Brakk „Kommando“ Truppen 15 % schneller · Sonde 7 „Sondennetz“ 15 % weniger Schaden · Irrtürmer „Wartung“ Türme +0,6 Reichweite und Reparatur · Paul „Kleingeld“ +20 % Beute. Ein Zeichenknoten für Ring, Schimmer und Zeichen an den Füßen; in HD-2D auf der Bodenschicht (`SCHICHT_KARTE`), weil halbdurchsichtige Farben nur dort stimmen.

**Fähigkeiten** (Kits `figur_brakk.gd`, `figur_sonde.gd`, `figur_irrtuermer.gd`, `figur_paul.gd`; Zahlen `Werte.FIGUR_*`)
- Brakk: Q Ladeschuss · E Lichtsäule · R Klonmaschine (Pause `KLON_ABKLINGZEIT_RUNDEN`).
- Sonde 7: Q Schrotflinte · E Heilpuls · R Schweben mit Granaten.
- Irrtürmer: Q Überladung auf einen Turm · E PliPlop rufen · R Großer Plop.
- Paul: Q Tempo-Boost · E Geldregen · R Reality Shift, alle 5 Runden.

**Helden-Karten** (`Werte.HELD_MEISTER`): ab der Stufe ihres Platzes in der Bauphase eine von zwei Karten, endgültig für die Partie. Abfrage im Kit mit `hat("id")` und `perk("id")`. Kopien und Hologramme: `held_kopie.gd`.

**Meisterstücke** (Platz `finale`, Stufe 10, eins von zweien; `HeldStufen.KARTEN_PLAETZE` = die fünf Plätze plus `finale`)
- Brakk: **Doppelgänger** (`held_doppel.gd`: steht schräg hinter ihm, schaut und läuft wie er und wechselt beim Umdrehen die Seite, Blaster auf ein eigenes Ziel in Brakks Blickrichtung, Ladeschuss und Lichtsäule mit halber Kraft, nicht angreifbar, geht mit Brakks Tod) · **Oberbefehl** (`HeldAura.wirkt` ist überall wahr; der „Sammelruf“ holt weiter nur Truppen aus Radius 3).
- Sonde 7: **Feuersturm** (im Schweben doppelte Schussrate, Granaten heilen 20 im Umkreis 1,8) · **Schutzengel** (erster Heilpuls der Runde mit Gefallenen: alle stehen dort auf, wo sie fielen; Klone, Piloten und Koloss nicht).
- Irrtürmer: **Plop-Armee** (`held_zwilling.gd`, je PliPlop ein Zwilling, halber Schaden, eigenes Ziel) · **Überlast** (Überladung auf alle Türme der Aura, auch mit „Sicherung raus“; „Überspannung“ springt nur vom angeklickten Turm weiter).
- Paul: **Jackpot** (jede 10. Münze, 5-facher Schaden, Radius 1,5) · **Goldene Runde** (Startknopf im Heldenmenü in der Bauphase, einmal je Partie; `HeldAura.gold_mal()` verdreifacht Prämien, Trinkgeld und aufgehobene Münzen dieser Runde; im Protokoll Taste `gold`, im Spielstand `gold_welle`).

**Oberfläche:** `ui/held_emblem.gd` (unten links, bei Paul rechts über dem Start, außer die offene Sandbox-Leiste deckt den Platz ab), `ui/held_menue.gd`, gemeinsame Texte, Farben, Metallrahmen und Symbole in `ui/held_stil.gd`. Symbolblatt `assets/neu/ui/symbole_held.png` (28 × 32 px: 20 Fähigkeiten, 8 Meisterstücke; aus `werkzeuge/heldensymbole.py`). Emblem: oben Leben, darunter EXP (Stufe 10 voll und golden), Schild „n Karten frei“ öffnet die Wahl. Das Meisterstück hat eine eigene Seite mit zwei großen Karten; der Knopf neben der Überschrift wechselt zwischen ihr und den Helden-Karten. Emblem und Menü dürfen Bauleiste und Klappe nie überdecken: reicht die Höhe über dem Emblem nicht (Paul, Handy), steht das Menü daneben.

**Bilder:** Effektblätter `assets/neu/anfuehrer/held_fx/` (erzeugt von `werkzeuge/held_fx.py`). Figuren `brakk.png`, `brakk_links.png` (Scope am linken Auge), `sonde7_held.png`, `irrtuermer_held.png`, `paul_held.png`: Zelle 88, zusammengesetzt mit `werkzeuge/heldenblatt.py`. Der Block `"normal"` in `FIGUR_*` gilt nur hier; die alten Blätter nutzt weiter der Brakk-Modus. Der Doppelgänger hat `brakk_holo.png` und `brakk_holo_links.png` (aus `werkzeuge/brakk_holo.py`; nach Änderungen an Brakks Blättern neu erzeugen). Im Bild `schuss_bilder` fällt der Schuss, `muendung` ist die Laufspitze.

**Tod und Rückkehr** (`kommandant._sterben`, `_zurueckkommen`): Sterbebewegung, Holo-Marke bis zur nächsten Bauphase, dann Beam an der Basis; er läuft selbst zum Posten.

**Speichern:** `Kommandant.stand()` / `lade_stand()` (Stufe, EXP, Karten, Posten) im Spielstand und je Runde im Phantom.

**Tests:** `werkzeuge/heldtest.gd` (`TEIL=brakk|sonde7|irrtuermer|paul`), `figurtest.gd`, Fensterbilder `werkzeuge/heldbild.gd` (`TEIL=hud` = nur Oberfläche und Klickmarke, meldet Überlappungen; `TEIL=meister` = die Meisterstücke im Kampf; `TEIL=sandbox` = Ausbilden und alle Karten nehmen mit echten Klicks; `TEIL=uebersicht` = Seiten in [I]; `TEIL=fuehren` = Führen und Doppelgänger; `FENSTER=915x412 TD_TOUCH=1` = Handy), Browser `web_ersteinsatz.mjs --faelle "brakk hd normal"` (Ablauf `web_ablauf_helden.gd`).
