# Helden im Normalmodus (Brakk, Sonde 7, Irrtürmer, Paul)

Gilt für Normalspiel, Sandbox und Phantom-Verteidigung. Im Brakk-Modus gibt es nichts davon: Dort ist `Kommandant.stufen` und bei Brakk auch `Kommandant.kit` leer.

**Steuerung** (`held_steuerung.gd`, Anschluss in `main.gd`)
- WASD bewegt immer die Kamera. Held wählen: Klick auf ihn (großes Klickfeld, Vorrang vor Truppen), aufs Emblem oder **[C]**; zweimal [C] = Kamera zu ihm.
- Gewählt: Klick auf den Boden = hinlaufen (wird sein Posten), auf einen Erdwall = hinlaufen und hochklettern, auf ein Gebäude = Gebäude wählen. Am Handy Tippen, ohne Joystick. Ohne Befehl kämpft er selbst um seinen Posten.
- Q/E/R gehen auch ohne Auswahl, nur in der Welle. Gezieltes: Taste → Zielmodus (Wirkkreis oder Linie, Reichweite), Linksklick wirkt, Rechtsklick/Esc bricht ab. Pauls [R] 0,8 s halten.

**Stufen 1–10** (`held_stufen.gd`, Zahlen `Werte.HELD_STUFEN`)
- EXP = Prämie des Gegners × (0,6 × Anteil seines Lebens, den der Held weggeschossen hat, + 0,4 bei Kill in seiner Reichweite), dazu 6 je überlebter Runde. Gefallene bekommen nichts.
- Frei: 1 Normalangriff · 3 Q und E · 5 Aura · 7 R · 10 Meister. Je Stufe +10 % Schaden, +8 % Leben; Grundschaden +20 %.
- „Ausbilden“ im Heldenmenü kauft die nächste Stufe; der Preis sinkt mit der gesammelten EXP, höchstens auf 10 %.
- Erwartung ohne Gold (Held ab Runde 3): Stufe 7 in Runde 12–14, Stufe 10 in Runde 17–19 (`heldtest` rechnet das nach).

**Auren** (`held_aura.gd`, `Werte.HELD_AURA`, ab Stufe 5, Radius 3): Brakk „Kommando“ Truppen 15 % schneller · Sonde 7 „Sondennetz“ 15 % weniger Schaden · Irrtürmer „Wartung“ Türme +0,6 Reichweite und Reparatur · Paul „Kleingeld“ +20 % Beute. Ein Zeichenknoten für Ring, Schimmer und Zeichen an den Füßen; in HD-2D auf der Bodenschicht (`SCHICHT_KARTE`), weil halbdurchsichtige Farben nur dort stimmen.

**Fähigkeiten** (Kits `figur_brakk.gd`, `figur_sonde.gd`, `figur_irrtuermer.gd`, `figur_paul.gd`; Zahlen `Werte.FIGUR_*`)
- Brakk: Q Ladeschuss · E Lichtsäule · R Klonmaschine (Pause `KLON_ABKLINGZEIT_RUNDEN`).
- Sonde 7: Q Schrotflinte · E Heilpuls · R Schweben mit Granaten.
- Irrtürmer: Q Überladung auf einen Turm · E PliPlop rufen · R Großer Plop.
- Paul: Q Tempo-Boost · E Geldregen · R Reality Shift, alle 5 Runden.

**Meister** (`Werte.HELD_MEISTER`): auf Stufe 10 in der Bauphase je Platz eine von zwei Karten, endgültig für die Partie. Abfrage im Kit mit `hat("id")` und `perk("id")`. Kopien und Hologramme: `held_kopie.gd`.

**Oberfläche:** `ui/held_emblem.gd` (unten links, bei Paul rechts über dem Start), `ui/held_menue.gd`, gemeinsame Texte, Farben und Symbole in `ui/held_stil.gd`.

**Bilder:** Effektblätter `assets/neu/anfuehrer/held_fx/` (erzeugt von `werkzeuge/held_fx.py`). Figuren `brakk.png`, `brakk_links.png` (Scope am linken Auge), `sonde7_held.png`, `irrtuermer_held.png`, `paul_held.png`: Zelle 88, zusammengesetzt mit `werkzeuge/heldenblatt.py`. Der Block `"normal"` in `FIGUR_*` gilt nur hier; die alten Blätter nutzt weiter der Brakk-Modus. Im Bild `schuss_bilder` fällt der Schuss, `muendung` ist die Laufspitze.

**Tod und Rückkehr** (`kommandant._sterben`, `_zurueckkommen`): Sterbebewegung, Holo-Marke bis zur nächsten Bauphase, dann Beam an der Basis; er läuft selbst zum Posten.

**Speichern:** `Kommandant.stand()` / `lade_stand()` (Stufe, EXP, Karten, Posten) im Spielstand und je Runde im Phantom.

**Tests:** `werkzeuge/heldtest.gd` (`TEIL=brakk|sonde7|irrtuermer|paul`), `figurtest.gd`, Fensterbilder `werkzeuge/heldbild.gd`, Browser `web_ersteinsatz.mjs --faelle "brakk hd normal"` (Ablauf `web_ablauf_helden.gd`).
