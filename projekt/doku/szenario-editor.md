## Szenario-Editor (18.11.)

Startmenü → **Sandbox** → „Sandbox spielen“ (wie bisher) oder **„Szenario bauen“**. Der Editor läuft in der Draufsicht ohne Wellen (HD-2D wird dafür vorübergehend abgeschaltet, die Einstellung bleibt). Links das **Mod-HUD** (`scripts/ui/modleiste.gd`, eine frei bestückbare Leiste im Stil der Sandbox-Leiste, auch für spätere Modi gedacht) mit vier Reitern:
- **Karte:** Werkzeug wählen, auf der Karte malen (Klick und Ziehen), **Rechtsklick radiert**. Fels, Wasser, Erdwall (vorgebaut), Mauer fest (lila, nur für die Herausforderung „Mauern fest“), Turm (auf einem Erdwall der Karte, die Form bestimmt die Art), Fabrik (nochmal klicken wechselt die Truppe), Basis (fest oder zufällig), Checkpoint 1/2 (fest: Klick; Bereich: Rechteck ziehen). In der Zone des Gegners wird nichts gemalt. Kartengröße 20×10 / 28×14 / 36×16: Zone, Schleuderplätze, Ausgänge, Zonenbauten-Zeilen, Basis und Checkpoint-Bereiche werden aus der Größe berechnet (`Werte.karten_vorlage`, bei 28×14 genau wie PaulLand); Gelände bleibt, soweit es passt.
- **Regeln:** Name, Beschreibung (steht in der Kartenwahl), Einführung (Fenster zu Spielbeginn), Startbudget (±10, Umschalt ±50), Startleben, Runden, erlaubte Bauten (an/aus je Bauwerk), voreingestellte Herausforderung.
- **Wellen:** Runde wählen, „Planer zeigen“ öffnet den Taktikplaner aus dem Phantom-Angriff (ohne Budgetgrenze). Runden ohne eigenen Plan laufen mit der entworfenen Welle. Eigene Wellen kommen wie im Phantom-Modus geschlossen über ihren Ausgang; Würfe zielen selbst.
- **Datei:** Prüfen, Speichern, **Szenario testen** (startet eine Partie; „Hauptmenü“ in der Partie führt zurück in den Editor), Exportieren (im Browser als Download, am PC in den Download-Ordner), Neu, Laden (Rechtsklick löscht, mit Rückfrage), Hauptmenü.
- **Prüfung vor dem Speichern:** Von oberem Rand, Mitte und unterem Rand der Zone muss ein Weg durch die Checkpoints zur Basis führen, nur über Gelände (Fels, Wasser, Erdwälle und Fabriken der Karte sperren – nichts wird eingerissen); mit „Mauer fest“ wird zusätzlich mit dieser Mauer geprüft. Checkpoints nicht auf Fels/Wasser/Mauern, Basis (3×2) muss passen. Bei Checkpoint-Bereichen darf kein Feld des Bereichs abgeschlossen sein, bei zufälliger Basis kein Feld der Karte. Fehler pulsieren rot auf der Karte, die Gründe stehen in der Leiste.
- **Speicherort:** `user://karten/eigen_<name>.json` (gleiches Format wie `karten/`). Eigene Karten erscheinen unter **Herausforderungen** in der Kartenwahl („(eigene)“) und bringen ihre Herausforderung mit; sie zählen nicht für Rangliste und Phantome. Der Zwischenstand merkt sich die Karte.
- **Teilen:** Exportierte Datei ins Fenster ziehen = Import (im Editor und im Startmenü, PC und Browser, `files_dropped`). Die Datei wird geprüft (`Werte.karte_gueltig`) und als neue eigene Karte abgelegt.
- Code: `scripts/szenario_editor.gd` (Editor, Prüfung, Datei), `scripts/ui/modleiste.gd` (Mod-HUD und Fenster `ModLeiste.Tafel`), Regeln im Spiel: `main.gd` → `BAUTEN`, `herausforderung_sperrt`, `_kartenbauten_einrichten`, `_zeige_einfuehrung`, `naechste_welle`.

### Eingänge, Modus, Startlage und Szenarien (20.11., Schritt 4/5)

- **Eingänge** (Reiter Karte → Werkzeug „Eingang“): Klick auf ein Randfeld setzt Eingang E1/E2 (auch oben, unten, rechts; ein dritter ersetzt den ältesten), Rechtsklick entfernt. Mit Eingängen kommen die Gegner-Trupps reihum nur dort heraus; ein eingenommener Checkpoint geht weiter vor. Weganzeige: Hauptweg ab E1, Nebenweg ab E2. Die Prüfung verlangt von jedem Eingang einen Weg zur Basis. Ohne Eingänge alles wie bisher (PaulLand, Felsenpass). Datei: `eingaenge`, Code: `Werte.EINGAENGE`, `main._spawn_zelle`/`_naechster_eingang`, `karte.start_zelle`/`aktualisiere_pfad`.
- **Regelpaket** (Reiter Regeln): **Modus** Normal / Brakk-Ego (`regeln.modus` – die Karte startet dann im Brakk-Mode, Anführer Brakk), **Startlage**: Einkommen an/aus (`einkommen` – aus: kein Rundenbonus, keine Zinsen, kein Checkpoint-Bonus, keine Prämien/Erzadern), Checkpoints schon beim Gegner (`cp_feind`), erste Welle läuft sofort (`sofort`), Leben der Erdwälle der Karte in Runde 1 (`mauer_leben` 100/75/50/25 %, danach heilen sie wie alles). Runden jetzt auch 8. Code: `main._spiel_nach_regeln`, `_startlage_einrichten`, `einkommen()`.
- **Fünf Szenarien** (`karten/szenario_*.json`, Liste `Werte.SZENARIEN`), im Menü unter **Herausforderungen → Szenarien** (rechts der Steckbrief), im Editor als **„Neu aus Vorlage“** (Reiter Datei; gespeichert wird als neue eigene Karte). Zählen nicht für Rangliste und Phantome.
  - **Belagert:** 1500 Budget, kein Einkommen, 8 Runden überleben.
  - **Zange:** Eingänge links und rechts, Basis in der Mitte, Checkpoints fest.
  - **Alarmstart:** zwei Mauerlinien der Karte mit Lücken, angesprengt (50 %), zwei vorgebaute Fabriken, die erste Welle läuft sofort.
  - **Letzter Posten:** Brakk-Mode, keine Fabriken und Batterien, 15 Runden.
  - **Rückeroberung:** Basis nah am HQ, beide Checkpoints (hinter der Basis) schon beim Gegner.
  Die Szenarien sind erste Entwürfe zum Ausprobieren – Balance nur grob.

**Schritt 5b (20.11.) – Szenarien ausgebaut.** Alle Zahlen stehen als Startwerte im Regelpaket der Karte.
- **Wellen aus dem Pool** (`wellen` in der Karten-Datei): Eine Runde kann statt einer Trupp-Liste auf einen Plan aus `WELLEN` verweisen:
  `{"plan": 9, "name": "Köder", "ansage": "…", "leben": 2.0}`. Die Gegner kommen dann verteilt wie im normalen Spiel. Checkpoints,
  Schleudern, Wurf-Schleuder, Sprenger-Ziele und Grund-Leben richten sich nach der Nummer des Plans (`Werte.plan_runde`), die Laser
  nach der echten Runde. Die Ansage steht in der Bauphase davor (`Werte.ansage`). `regeln.endkampf_leben` und `regeln.hq_leben`
  legen den HQ-Sturm fest.
- **Belagert:** 1500 Budget, kein Einkommen, 8 Runden: Vorhut (Plan 6, ×1,6) · Sprengtrupp (8, ×1,8) · Köder (9, ×2,0) ·
  Über die Mauer (10, ×2,2) · Dunst (11, ×2,4) · Der Turm (13, ×2,6) · Fahnensturm (15, ×2,8) · Sturm auf das HQ (Plan 20,
  Gegner ×1,6, HQ 1000). Im Brakk-Mode (Modus Brakk-Ego im Editor): `brakk_stufe` 5, `brakk_alle_faehigkeiten`, `brakk_stufen: false`
  (keine Erfahrung). Ringe kauft man aus den 1500.
- **Zange:** `zone2` = zweite Gegnerzone (`rechteck` und `ausgaenge`, hier rechts unten). Jeder Trupp wird nach Köpfen halbiert,
  die zweite Hälfte kommt gleichzeitig aus Zone 2 und läuft nur über Checkpoint 2, die linke Hälfte nur über Checkpoint 1.
  Einzelne (Belagerungsturm) wechseln sich ab. Code: `main._zange_teilen`/`_zange_route`, `Gegner.ohne_cp`, `Werte.ZONE2`.
- **Alarmstart:** `formation` ("" = Zufall unter Zahnreihe, Kernwerk, Zahnreihe mit Kern, Sperre und Serpentine, Doppelserpentine) legt die
  Formation aus [H] mit ihren Checkpoints auf die Karte, dazu `alarm_fabriken` (6, Stufe 1, reihum spezialisiert) und
  `alarm_stellungen` (4, auf den Wallfeldern mit der größten Wegabdeckung). `gesprengt` (6) blanke Erdwälle am Weg sind weg.
  `trupp_unterwegs` (Schildträger, Fahne, 5 Hunde) steht beim Start schon auf einem Drittel des Wegs. Keine Bauphase vor Runde 1,
  keine neuen Erdwälle, 10 Runden (Pool 6–15, ×1,2 bis ×2,8, HQ-Sturm ×1,4 und HQ 1000). Code: `main._alarmstart_einrichten`,
  `_trupp_unterwegs`.
- **Letzter Posten:** nur Erdwälle und Türme (und Brakk).
- Prüfen: `godot --headless --path . --fixed-fps 60 -s werkzeuge/szenariotest.gd -- szenario_belagert …` spielt mit einem einfachen
  Bot bis zum Ende (schreibt in user:// – vorher sichern).

### Menü und Editor (20.11., Schritt 5b)
- **Brakk-Mode** im Startmenü hat jetzt zwei Unterpunkte: **Classic** (der bisherige Brakk-Mode) und **Rogue · Order 24**. Die Szenarien
  stehen weiter unter Herausforderungen (Paul, 20.11.).
- **Editor, Reiter „Szenarien“** (erster Reiter, der Editor öffnet darin – Sandbox → Szenario bauen = zwei Klicks): „Neu aus Vorlage“
  als Karten (Name, ein Satz, Kurzzeilen zu Regeln und Truppenverhalten), „Eigene“ (Klick öffnet zum Bearbeiten) und
  „Stellschrauben“. Dort stehen die Regelpaket-Werte der offenen Karte als Zahlfelder mit Tipp: für Order 24 Zeit, Jagd, Karte,
  Med-Kits und Prämien, für Alarmstart Formation, Fabriken, Stellungen, gesprengte Felder und Hunde im Trupp, für Belagert
  Startgeld, je Welle Plan und Zähigkeit sowie den HQ-Sturm. Gespeichert wird mit der Karte (Reiter Datei). Die Pool-Wellen bleiben
  beim Speichern erhalten.

### Gelände mit Wirkung (18.11., Etappe 2)

Im Editor unter „Gelände mit Wirkung“ (Reiter Karte), nur auf eigenen Karten. Alles ist begehbar; die Wege der Gegner ändern sich dadurch nicht (Sumpf kostet nur Zeit). Das gilt auch für Kommandant Brakk: Anhöhe (+1 Reichweite), Sumpf und Eis (Tempo beim Gehen, auch per WASD), Ruine (Deckung gegen Fernschaden). Werte in `werte.gd`, Abschnitt nach `MAUERN_FEST` (`ANHOEHE_BONUS`, `SUMPF_TEMPO` …), in der Karten-Datei je Art eine Felderliste (`anhoehe`, `sumpf`, `bruecke`, `ruine`, `wald`, `erz`). In der Übersicht [I] → Regeln → „Gelände“.
- **Anhöhe:** +1 Reichweite für Truppen am Boden, Stellungen und Türme darauf (auch Funk- und Heilumkreis) – und für Gegner. Batterien nicht. Bebaubar.
- **Sumpf:** Gegner und eigene Truppen laufen mit 70 % Tempo; zusammen mit Frost oder Plasmagel nie unter 45 % (Langsameres bleibt). Nicht bebaubar.
- **Brücke:** nur auf Wasser malbar, begehbar, nicht bebaubar – ein Durchgang, den niemand zumauert.
- **Ruine:** Truppen darauf nehmen 25 % weniger Schaden von Battlesphären, Schleudern und Lasern (Nahkampf voll). Nur Erdwälle, die kosten dort 5 (Abriss: 75 % davon).
- **Wald:** versperrt die Sicht wie Fels; hineinschießen geht. Truppen im Wald sieht eine Battlesphäre erst aus 2 Feldern. Nicht bebaubar.
- **Erzader:** eine Fabrik oder ein Turm darauf bringt +10 Budget je Runde (mit „Doppeltes Geld“ doppelt).
- **Eis:** Gegner und eigene Truppen laufen mit 125 % Tempo. Bebaubar.
- **Minenfeld:** Der erste Gegner am Boden darauf nimmt einmal 40 Schaden (`MINE_SCHADEN`); zur nächsten Runde liegt die Mine wieder. Nicht bebaubar.
- **Rückgängig:** [Strg+Z] oder Knopf im Reiter Karte – jeder Pinselstrich und jeder Klick in der Leiste ist ein Schritt (bis 60). Änderungen im Taktikplaner zählen nicht.
- **Symmetrie-Pinsel** (Reiter Karte): malt jedes Feld gespiegelt an der Mittelzeile mit (oben = unten), auch Radieren, Türme und Fabriken; Basis und Checkpoints nicht.
- **Kartenbild:** In der Kartenwahl (Herausforderungen) steht rechts eine Vorschau der gewählten Karte – Gelände, Mauern, Basis, Checkpoint-Bereiche – mit Größe, Runden, Budget und Leben.
- Schnelles Ziehen malt lückenlos (die Felder zwischen zwei Mauspositionen werden mitgemalt).
- Darstellung: in 2D gemalt; in HD-2D zusätzlich die Anhöhe als flacher Hügel, Blockbäume im Wald und Mauerreste auf der Ruine.

### Mods: Werte und Spielziele (18.11.)

Reiter **Mods** im Szenario-Editor, nur für eigene Karten (PaulLand, Rangliste und Phantome bleiben unberührt). Gespeichert im Regelpaket der Karten-Datei: `regeln.mods`, `regeln.ziel`, `regeln.bauzeit`. Es läuft kein fremder Code – nur diese Zahlen, darum auch im Browser und zum Teilen geeignet.
- **Werte-Mods** (`Werte.MODS`): Gegner Leben / Tempo / Schaden (in %), Truppen Leben / Schaden (%) und Reichweite (+ Felder), Türme Schaden (%) und Reichweite (+), Einkommen (% auf Rundenbonus, Prämien und Erzadern; Zinsen nicht), Truppen je Fabrik (+). Umschalt+Klick = 5 Schritte. Preise bleiben fest (sonst gäbe der Abriss leicht Geld zurück) – Einkommen wirkt gleich.
- **Spielziel** (`Werte.ZIELE`):
  - **Gegenangriff** – Standard.
  - **Überleben** – alle Runden überstehen, dann Sieg; kein Gegenangriff, keine Laser in der Zone, die letzte Runde ist eine normale Welle.
  - **Endlos** – keine letzte Runde; nach Runde 19 kehren die Pläne 10–19 wieder, die Gegner werden je Runde weiter zäher. Die Anzeige zeigt „Runde N · endlos“.
  - **Checkpoints halten** – wie Überleben, aber gehören am Rundenende beide Checkpoints dem Gegner (ab Runde 5), ist die Partie verloren.
- **Bauzeit** (unbegrenzt / 30 / 60 / 90 s): Nach Ablauf startet die Welle von selbst (auch ohne Fabrik). Die Restzeit steht oben in der Rundenanzeige; Pause hält sie an.
- Code: `werte.gd` (`MODS`, `mod()`, `gegner_daten()`, `ZIELE`, `wellen_plan`), `main.gd` (`einkommen()`, `_gewonnen()`, `_verloren()`, `_bauzeit_tick()`), Editor `_leiste_mods()`.

