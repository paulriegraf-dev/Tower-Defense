## Steuerung
- **1** Fabrik, **2** Erdwall, **3** Stellung, **4** Turm, **5** Batterie, **6** Tor, **7** Panzerung (2–7 ab Welle 2), **T** dreht die Batterie, **Esc** abwählen
- **Esc und Pausenmenü (alle Modi):** Esc schließt zuerst das Oberste (Werkzeug, Auswahl, Fabrikmenü, [I], [H], Lichtterminal, Ringfeld/Lichtsäule zielen, Pauls Zielmodus, Wurfziel, Bestätigung); ist nichts offen, öffnet Esc das Pausenmenü. Im Menü geht Esc eine Ebene zurück. **P** öffnet überall das Pausenmenü. Pausenmenü-Hauptseite mit „Vollbild: an/aus“ (nicht am Handy). Knopf „Menü [Esc]“ oben rechts in jedem Modus. Im Browser: Gehen Vollbild oder Mausfang während der Partie verloren (Esc in Firefox/Safari, langes Esc), öffnet sich das Pausenmenü; „Weiter“ fängt erst die Maus, dann das Vollbild. Wird das Menü in Ego/Schulter mit Esc geschlossen (keine Nutzergeste), steht das Spiel und unten steht klein „Klicken zum Weiterspielen“ (`hud.gd` `_wieder`); der Klick fängt die Maus und schießt nicht. `web/shell.html` sperrt Esc bei jedem Wechsel ins Vollbild (Keyboard Lock, Chrome/Edge). Das Startmenü gibt die Maus beim Öffnen frei. Test: `werkzeuge/esc_pausetest.gd`.
- **Linksklick** bauen (Erdwälle: Maustaste halten und ziehen)
- **Linksklick auf eine Fabrik** (ohne Werkzeug): Fabrikmenü öffnen – Truppe wählen (Technogunner / Scharfschütze / Plasmawerfer) und ausbauen, siehe unten. **T** dreht beim Bauen einer Batterie die Lage ihrer Pilotenfabrik.
- **Linksklick auf eine Truppe, einen Turm, eine Stellung oder eine Batterie** (ohne Werkzeug): Reichweite anzeigen.
  Rot schraffierte Felder liegen in Reichweite, können von dort aber nicht getroffen werden (Sicht versperrt).
  Bei einer leeren Stellung: innerer Kreis Technogunner, äußerer Scharfschütze.
- **Rechtsklick** abreißen (zwischen den Wellen; in derselben Bauphase Gebautes voll zurück, sonst 75 % – siehe „Abreißen und Erstattung“)
- **Leertaste** Welle starten, **F** Tempo ×1 / ×2 / ×3 (schaltet weiter), **Tab** (gedrückt halten) Schadensliste der Runde je Fabrik, Turmart und Batterie, **R** Neustart nach Niederlage

## Tutorial

Startest du im Menü ein **normales Spiel**, fragt Sonde 7 (Funkfenster im Hologramm-Stil wie in Terrain-Conquester), ob du das Tutorial möchtest („Tutorial starten“ / „Direkt spielen“). Das Tutorial läuft in einer echten Partie mit fester Basis (18,5) und festen Checkpoints (7,3) und (13,6): je Schritt ein Handgriff mit kurzem Warum, Ring und Pfeil zeigen auf Feld oder Knopf, es wartet, bis du es getan hast. Streng Schritt für Schritt (25.11., Paul: N4): Nur Erklärungen haben „Weiter“; Aufgaben und das Warten aufs Wellenende gehen von selbst weiter. Gebaut wird nur mit dem Werkzeug des Schritts, aufgewertet nur im Upgrade-Schritt; alles andere ist grau („Später im Tutorial.“), auch der Start-Knopf außerhalb der zwei Wellen-Schritte. Jede Kauf-Aufgabe stellt genau ihren Preis als Budget hin, Überschuss verfällt; nach dem Tutorial (auch beim Abbruch) bleibt der Rest, mindestens das Startbudget. Reißt du später etwas ab, das ein Schritt verlangt hat (Fabrik, Scharfschützen-Fabrik, Erdwälle, Stellung, Turm, Stufe 1), springt Sonde 7 mit einem kurzen Satz dorthin zurück und macht danach weiter, wo sie war. „Tutorial beenden“ geht jederzeit: blasser Text unten rechts über dem Start-Knopf, bewusst nicht im Funkfenster. Klick aufs Fenster zeigt den Text sofort ganz. Die Tabelle aller Schritte (Art, Bedingung, Werkzeuge, Budget) steht oben in `scripts/tutorial.gd`; Test: `werkzeuge/tutorialtest.gd`. Inhalt (31 Schritte, Runden 1–3): Spielprinzip, Weg und Checkpoints, Runde 20, zwei Fabriken in Runde 1 (die zweite als Scharfschütze), Truppenwahl, Welle und Tempo, Einkommen und Zinsen, Erdwälle, Stellungen, Sicht, Formtürme und [H], Turm- und Fabrik-Upgrades, Zielwahl und Zuweisung, Tor, Panzerung, Batterie, Brakk, Checkpoints, [I] Übersicht, Schadensliste, Abreißen. Am Ende fragt eine Tafel „Weiter ins echte Spiel?“ (27.11.): „Ja, weiterspielen“ (auch Esc) – die Partie läuft ohne Sonde 7 normal weiter; „Hauptmenü“ – wie Abbrechen, die Partie wird verworfen. Solange die Tafel offen ist, startet keine Welle. Code: `scripts/tutorial.gd`, Porträt `assets/sprites/tutorial/sonde7.png` (aus `faces.png` von Terrain-Conquester).

## Regeln im Prototyp
- **Zone des Gegners** (linke drei Spalten, abgedunkelt): Dort kann nicht gebaut werden, und bis zur letzten Runde
  schützt ein Schild alles, was darin steht, vor Beschuss. Gegner kommen verteilt über
  die ganze Höhe heraus und nehmen dann den kürzesten Weg zur Basis rechts. Die kräftige gepunktete Linie zeigt den Weg
  ab der Mitte, die blassen den vom oberen und unteren Rand.
  **Wege (25.11.):** Je Startfeld der Welle eine Linie. Hauptweg (kräftig) ist der, auf dem die meisten Gegner kommen –
  bei Ausgängen im Phantom-Modus oder Eingängen einer Karte also nicht unbedingt die Mitte; die übrigen sind Nebenwege
  (schmaler, halbtransparent, `WEG_NEBEN_ANTEIL`). In der Welle bleibt ein Nebenweg sichtbar, solange noch Gegner
  kommen oder welche darauf laufen. Ändert sich der Weg in der Welle (Checkpoint eingenommen, Erdwall gesprengt), wird
  der neue der Hauptweg; der alte bleibt gepunktet, bis kein Gegner mehr darauf läuft. Code: `karte.gd` (`routen`,
  `alte_routen`), Startfelder `main.gd` → `weg_quellen()`; Test: `werkzeuge/wegetest.gd`.
- **Schleuder** (ab Runde 5, ab Runde 8 zwei) steht in der Zone und wirft auf Truppen in Stellungen, auf Fabriken
  und auf Batterien im pinken Kreis. Angreifbar sind sie erst in der letzten Runde.
- **Letzte Runde (Runde 20): Gegenangriff.** Der Schild fällt, Gegner kommen ohne Ende, jede Fabrik hält 5 statt 3 Truppen. Truppen ohne Stellung marschieren zum HQ des Die Bodentruppen treten durchs Schild in die Zone, jede auf ein eigenes Feld in Schussweite zum HQ, und schießen im Vorrücken.
  Gegners; die blaue Linie zeigt ihren Fußweg durch dein eigenes Labyrinth. Ohne Fußweg kommen sie nicht an.
  Sieg, wenn das HQ zerstört ist.
- Erdwälle lenken den Weg um, egal wie lang der Umweg wird. Nur wenn es gar keinen Weg mehr gibt, reißen die Gegner das rot markierte Feld ein.
- **Stellung** = Ausbau eines Erdwalls. Nur dort können Truppen hinauf: ein Platz je Stellung, mehr Reichweite,
  für Nahkämpfer unerreichbar.
- **Sicht von oben** (Stellungen und Türme): Über das eigene Wallstück – alle Erdwälle, die über Kanten mit dem
  eigenen zusammenhängen – wird hinweggeschossen. Jeder fremde Erdwall versperrt die Sicht. Fabriken und
  Batterien stehen am Boden und verdecken nichts.
- **Turmupgrades** (Turm anklicken, nur zwischen den Wellen): Stufe 2 (125) fest, Stufe 3 (300) eine von zwei Fähigkeiten. Geschütz: starke Kanone (22 Schaden, alle 0,65 s, 4 Felder) → Doppelschuss (zwei Ziele) oder Schwere Munition (55 Schaden, alle 1,1 s). Frost: bremst 2,4 s auf 55 % → Schockfrost (alle 6 s 0,5 s komplett eingefroren) oder Sprödes Eis (gebremste Gegner nehmen 15 % mehr Schaden). Funk: Umkreis 3,5, Stellungen 30 % schneller → Verstärker (40 % schneller) oder Peilsender (Stellungen im Umkreis sehen durch Rauch). Lanze: 80 Schaden → Durchschlag (durch Erdwälle, 8 Felder, alle 5 s) oder Doppelstrahl (zwei Strahlen kurz nacheinander). Heil: heilt 14 → Feldlazarett (eine gefallene Truppe im Umkreis steht pro Runde mit halbem Leben wieder auf) oder Instandsetzung (lahmgelegte Türme im Umkreis laufen nach 8 s wieder). Goldene Punkte am Turm zeigen die Stufe. Beim Abriss zählen die Stufen wie bei Fabriken zur Erstattung.
- **Kommandant Brakk** ([8], 500, einmal pro Partie, ab Welle 2): auf ein freies Feld stellen; er kämpft selbst, gesteuert wird mit Klicks. Steuerung, Stufen, Aura, Fähigkeiten und Meister-Karten aller Helden: `doku/helden-normal.md`. [R] Klonmaschine auf das freie Feld unter der Maus, sie steht bis Rundenende: Wer hindurchgeht, wird einmal geklont (aktuelles Leben) – eigene Truppen wie Gegner; Klone geben keine Prämie. **Abklingzeit (25.11.):** nach dem Einsatz die nächsten 2 Runden gesperrt, in der dritten wieder frei (`KLON_ABKLINGZEIT_RUNDEN`); der Rest steht in der Kachel [8], in Brakks Hinweisen und am Touch-Knopf und übersteht das Fortsetzen. Eigene Klone zählen zum Truppenlimit ihrer Fabrik. Im Brakk-Mode beides wie bisher (einmal pro Runde, Klone zählen nicht mit). Test: `werkzeuge/klontest.gd`. Auf einem verlorenen Checkpoint holt er ihn 4-mal so schnell zurück. Fällt er, kommt er zur nächsten Runde an der Basis zurück.
- **Gestaffelt:** Hat ein Trupp Schildträger, gehen sie 4 Sekunden vor dem Rest los und fangen vorne die Schüsse ab.
- **Battlesphäre:** Solange sie schießt, läuft sie nur mit 35 % ihres Tempos weiter – sie rennt nicht mehr durch die Verteidigung.
- **Checkpoints tragen Nummern** (1 = der erste auf dem Weg der Gegner, 2 = der zweite).
- **Eingenommene Checkpoints:** Ist ein Checkpoint schon beim Gegner, läuft niemand mehr extra darüber; die Gegner gehen direkt zum nächsten offenen Checkpoint. **Der letzte Checkpoint ist Pflicht:** Zur Basis geht es immer über ihn, auch wenn er schon eingenommen ist (auch für geworfene Gegner).
- **Reservierte Stellungen:** Eine per Pfeil zugewiesene Stellung gehört nur dieser Fabrik. Truppen anderer Fabriken gehen nicht hinein; sitzt beim Zuweisen eine fremde Truppe darin, räumt sie den Platz.
- **Werte je Bauwerk:** Ein Klick auf einen Turm, eine Batterie oder einen Schildgenerator zeigt seine Werte über die ganze Partie: Schaden und Kills, beim Frostturm gebremste Gegner, beim Heilturm Heilung/Gerettete/Instandsetzungen, beim Generator abgefangenen Schaden und abgewehrte Steine, bei der Batterie zusätzlich, was ihr Energieschild abgefangen hat.
- **Gebündelte Trupps:** Jeder Trupp startet an einem Fleck in der Zone und wartet dort (im Schildbereich), bis er vollständig ist; dann läuft er gemeinsam los. Fahnenträger haben 190 Leben (vorher 135), Battlesphären machen an Truppen 22 Schaden (an Gebäuden weiter 16).
- **Neue Gegner:** Schildträger (ab Runde 9, Frontschild: alles von vorn nur 25 % Schaden, auch Batterie/Plasma/Lanze; Fläche und Strahlen von vorn fängt er auch für Gegner bis 2 Felder direkt hinter ihm ab; Provokation: Truppen, Türme und Batterien nehmen ihn zuerst ins Visier, Brakk nicht; geht 1,5 s vor seinem Trupp los), Sanitäter (ab Runde 14, heilt alle 1,5 s die Gegner im Umkreis 2,5 um 8 Leben), Schwarmgeist (ab Runde 12, 270 Leben, zäh und langsam, zerfällt beim Tod in 3 Myr-Drohnen (dieselbe Einheit wie die Myr-Drohne des Belagerungsturms, hier am Boden)).
- **Panzerung bei Gegnern:** Belagerungsturm (4), Schildträger (3) und Schwarmgeist (3) tragen eine Stahlplakette am Fuß. Jeder Treffer macht so viel weniger Schaden, höchstens die Hälfte geht verloren. Kleine Treffer (Plasmawerfer, Gunner) verlieren spürbar, schwere (Scharfschütze, Lanze, Batterie) kaum; Laser und Brandfeld gehen ganz durch.
- **Lockere Formation:** Einige Trupps ab Runde 11 (vor allem Sphären und große Hunderudel) gehen mit mehr Abstand los und halten ihn unterwegs – ein Einschlag trifft dann weniger von ihnen.
- **Zielwahl und Zuweisung** (Fabrik anklicken): Truppen schießen grundsätzlich auf den vordersten Gegner (am weitesten auf dem Weg), Türme ebenso. Im Fabrikmenü lässt sich je Fabrik „Erste / Letzte / Stärkste“ wählen; im Batteriemenü zusätzlich „Gruppe“ (dichteste Gruppe, Standard). Maus von der Fabrik auf eine Stellung ziehen weist sie fest zu (gelber Pfeil, nur sichtbar, solange die Fabrik angeklickt ist); dann besetzen ihre Truppen nur noch die zugewiesenen Stellungen. Nochmal ziehen löst die Zuweisung.
- **Wachposten** = Stellung auf einem einzelnen Erdwall ohne Nachbarwälle (Streubau): +1 Reichweite für jede Truppe darauf, zusätzlich zum Bonus der Stellung.
- **Formtürme** = Ausbau eines Erdwalls. Welcher Turm entsteht, bestimmt die Form der Erdwälle drumherum: **Kreuzung** (4 Nachbarwälle) = Funkturm – schießt nicht, Truppen in Stellungen im Umkreis von 2,5 Feldern feuern 25 % schneller (Welle und Klang alle 2,7 s, `Werte.FUNK_PULS_SEK`; angewählt zeigt er seinen Wirkbereich und ein kleines Funkzeichen über jeder verstärkten Truppe, 2.12.); **T-Stück** (3) = Geschützturm – der bisherige Turm; **lange Ecke** (Turm im Knick, beide Arme mindestens 2 Erdwälle lang) = Frostturm – Frostpuls alle 1,5 s ohne Schaden, verlangsamt alle Gegner in Reichweite 1,6 s auf 65 % Tempo (Stufe 2: 2,4 s); **Klammer** (drei Erdwälle in einer Linie, an beiden Enden biegt die Mauer zur selben Seite ab: ⊐) = Lanzenturm – alle 4 s ein Strahl in gerader Linie (6 Felder), der alles in der Linie trifft; **Treppe** (drei Erdwälle schräg hintereinander, Turm in der Mitte; andere Erdwälle daneben stören nicht, solange keine andere Form passt) = Heilturm – schießt nicht, heilt alle 2 s eigene Truppen im Umkreis um 8 Leben. Ein schlichtes gerades Stück oder eine kurze Ecke trägt keinen Turm. Alle Erdwälle der Form sind Stützen (lange Ecke und Klammer je 4, Treppe 2): Fällt einer, schweigt der Turm. Jeder Erdwall stützt höchstens einen Turm, und auf einer Stütze darf kein anderer Turm stehen. Alle Türme kosten 75; [I] zeigt die Formen. Spiegel und Magnet sind vorerst herausgenommen.
- **Turmwahl (25.11.):** Ein Klick auf eine Turmart in der Turmformen-Leiste wählt sie: Dann entsteht nur dieser Turm, wenn seine Form mit einem Teil der freien Nachbarwälle passt (die übrigen bleiben frei), sonst kommt ein Hinweis und kein anderer Turm. Mit dem Bau endet die Wahl; [4], Rechtsklick, Esc oder ein anderes Werkzeug heben sie auf. Ohne Wahl gilt die Rangfolge der Formen. Die Turmart steht im Spielstand (Feld 8 eines Walls), im Bauprotokoll (`art`) und in neuen Phantomen; ältere Stände ohne sie laden wie bisher. Test: `werkzeuge/turmwahltest.gd`.
- **Panzerung [7]** (30) = Ausbau eines Erdwalls, auch zusätzlich zu Stellung, Turm oder Tor: Die erste Sprengung nimmt nur die Panzerung, erst der zweite Sprenger bringt den Erdwall zu Fall. Eine Sprengung in die Tiefe endet an einem gepanzerten Erdwall.
  Die Stützfelder sind in der Farbe ihres Turms eingefärbt. Fällt eine Stütze, schweigt der Turm, bis der Wall wieder steht.
- Fabriken bauen während der Welle ihre gewählte Einheit. Jede geht zur nächsten freien Stellung (Fußweg ab Fabrik).
  Wer keine Stellung findet, geht dem Gegner entgegen und schießt nur bei freier Sicht.
  Eine nähere Einheit übernimmt eine Stellung, zu der eine andere noch weit unterwegs ist.
  Der Weg zur Stellung ist ein Nebenauftrag: Unterwegs schießt die Einheit auf Gegner in Reichweite und Sicht,
  und sie läuft nicht durch Gegner hindurch. Sie nimmt einen sicheren Umweg oder wartet, bis der Weg frei ist.
  Fällt eine Einheit in ihrer Stellung, rückt die nächste Bodentruppe nach.
- Sicht am Boden: Wälle versperren sie, auch an den Kanten und in der Lücke zwischen zwei Wällen, die sich nur an den
  Ecken berühren.
- Battlesphären (ab Welle 3) sind Fernkämpfer: Sie beschießen im Laufen Truppen in Stellungen und sichtbare Bodentruppen.
  Türme sind vorerst unangreifbar.
- Gegner kommen in Trupps. Ein Trupp läuft im Tempo seines langsamsten Mitglieds: Hunde als Vorhut, Battlesphäre dahinter.
- Fabriken: erste Einheit kurz nach Wellenbeginn, dann eine alle 5 Sekunden, solange weniger als 3 eigene leben.
  Gefallene werden kostenlos ersetzt.
- **Checkpoints** (ab Welle 5; Steinplatten mit Fahne). Ihre Felder liegen in jeder Partie woanders (je ein
  zufälliges Feld im linken und im rechten Mittelfeld), stehen aber ab Runde 1 fest und sind als Rahmen sichtbar: Der Gegnerweg führt der Reihe nach durch alle hindurch.
  Gegner bleiben auf einem Checkpoint stehen und müssen ihn 3 Sekunden halten (pinker Balken). Stirbt der Halter,
  läuft der Balken wieder ab. Ist er voll, wird die Fahne pink, und die nächste Welle startet dort.
  Truppen ohne Stellung holen ihn zurück, wenn sie 4 Sekunden darauf stehen. Sie gehen aber erst hin, wenn
  dort gerade kein Gegner in der Nähe ist –
  das geht nur, solange die Welle läuft.
- Nach jeder Welle gibt es Budget, die Truppen kehren zurück, Wälle werden repariert. Zerstörtes bleibt zerstört.
- Das Grundtempo steht in `scripts/werte.gd` (`SPIELTEMPO`, derzeit 0.7).

## Eigene Truppen und Gebäude
- **Technogunner:** Allrounder. **Scharfschütze:** weit, langsam, hoher Schaden (38 je Schuss, 65 Leben). **Plasmawerfer:** kurze Reichweite,
  trifft alle Gegner rund um das Ziel.
- Reichweite am Boden / in der Stellung: Technogunner 3 / 4, Scharfschütze 5 / 6,5, Plasmawerfer 2,6 / 2,6.
  Der Plasmawerfer gewinnt in der Stellung keine Reichweite, schießt von dort aber über Wälle hinweg.
- **Spawnschutz (25.11.):** Eine frisch produzierte oder im Feldlazarett aufgestandene Truppe ist unverwundbar, bis ihr erster eigener Treffer sitzt, längstens 1,5 Sekunden (`SPAWNSCHUTZ_SEK`). Zu sehen ist davon nichts (2.12., Paul). Gegner behalten ihr Ziel. Nicht im Brakk-Mode, nicht für Klone, Brakk und den ausrückenden Werkschutz. Test: `werkzeuge/spawnschutztest.gd`.
- **Pilot:** kämpft nicht. Piloten bemannen Batterien, immer den nächsten freien Platz nach Fußweg, und warten
  sonst an ihrer Fabrik. Kampftruppen gehen nicht in Batterien, Piloten nicht in Stellungen.
- **Tor** (Taste 6, 40 Budget): Ausbau eines Erdwalls. Für den Gegner bleibt es ein Erdwall (Weg, Sicht, Sprenger),
  eigene Truppen gehen hindurch. So kommen Truppen aus einem eingemauerten Kern heraus. Im Tor bleiben sie nicht stehen: Sie laufen erst ganz hindurch und entscheiden dann neu.
- **Railgun-Batterie** (Taste 5, 250, jede weitere 20 % mehr – seit 10.12., vorher 290): wird zusammen mit ihrer Pilotenfabrik gebaut (drei Felder, seit 02.12.: zwei für die Batterie, eins für die Fabrik), versperrt den Weg wie eine Fabrik. Einschlag mit Radius 0,8 Feldern: in der Mitte voller Schaden, zum Rand nur noch die Hälfte. Feuert alle 5 Sekunden (40 Schaden). Ausbau in drei Pfaden, siehe Runde 10.12.
  Geschütz und Pilotenfabrik stehen auf einer gemeinsamen Bodenplatte mit Kabeln (`karte._zeichne_batterieplatte`). Im Ausbaumenü hat jeder Pfad eine Zeile (`Fabrikmenue._pfad_zeilen`, auch beim PliPlop): Stufenfelder (gefüllt = gebaut, Goldrand = als Nächstes, Strich = nicht möglich), Rolle (Hauptpfad, Nebenpfad, gesperrt) und die nächste Stufe mit Preis, ein Klick auf die Zeile kauft; der Tooltip nennt alle Stufen. Die Übersicht [I] zeigt dieselben drei Zeilen mit einem Bild je Stufe.
  Die Kästchen zeigen die Besatzung. Sie feuert nur mit drei Piloten, dann weit, über Wälle hinweg und flächig.
  Wer darin sitzt, kann nicht getroffen werden; Schleuder und Battlesphären können aber das Gebäude für die Runde ausschalten.

## Verhalten der Bodentruppen (ohne Stellung)
1. Wer einen Gegner in Reichweite und Sicht hat, bleibt stehen und schießt.
2. Sonst: zu einem verlorenen Checkpoint, wenn dort gerade kein Gegner in der Nähe ist. Dafür wird pro Checkpoint eine Truppe eingeteilt; das geht vor dem Besetzen einer Stellung (auch wer gerade zu einer Stellung läuft, dreht um). Ein Held (Brakk, Paul, Sonde 7, Irrtürmer) wird dafür nie eingeteilt, auch wenn er näher steht; steht er selbst auf dem Checkpoint, holt er ihn mit (Brakk 4-mal so schnell). Kommt die eingeteilte Truppe nicht mehr hin (eingemauert), übernimmt eine andere. Gilt im Normal- und Brakk-Modus, nicht in Befehl 24 (`main._held_holt_nicht`, Test `werkzeuge/cpheldtest.gd`).
3. Sonst in der letzten Runde zum HQ des Gegners.
4. Sonst der Spitze des Gegners auf der Hauptlinie entgegen, erst danach zu Gegnern abseits davon.

## Wer nichts baut, wird trotzdem getroffen
- **Fabrikpreis:** Jede weitere Fabrik kostet 25 % mehr als die vorige (50, 65, 80, 100, 120, 155, 190, 240, 300, 375 …).
- **Haufen am Boden:** Stehen mindestens 3 Bodentruppen dicht beieinander und ist keine Stellung in Reichweite, wirft die Stein-Schleuder auf den Haufen (Flächentreffer). Rauchwerfer nebeln ohne Stellungen ebenfalls den dichtesten Haufen ein.
- **Sprenger ohne lohnenden Erdwall** laufen zur nächsten Fabrik und sprengen sie: Sie fällt für die Runde aus, Bodentruppen daneben werden getroffen.
- **Abstand zur Zone:** Eigene Truppen bleiben 2 Felder vor der Zone stehen (ein Checkpoint näher an der Zone wird trotzdem verteidigt) (außer in der letzten Runde), damit die Gegner herauskommen.

## Truppen sind knapp
- **Eine Fabrik hält 2 Truppen.** Stufe 1 (125) legt sie auf eine Truppe fest und gibt die dritte. Stufe 2 kostet 200, Stufe 3 450 (19.11.: vorher 75/175). Batterie: Hauptpfad 100 / 200 / 450, Nebenpfad 120 / 240.
- **Entgegenlaufen, nie hinterher:** Bodentruppen suchen ein Feld auf dem Weg eines Gegners, an dem sie vor ihm ankommen (auch durch ein Tor), höchstens zwei je Feld. Wer nicht mehr abzufangen ist, gehört den Stellungen, Türmen und Batterien weiter hinten.
- **Aufräumen am Rundenende:** Kommt nichts mehr nach, steigen Truppen ohne Ziel nur für Gegner aus der Stellung, die 3 s feststehen oder 8 s von niemandem getroffen wurden – höchstens 2 Truppen je solchem Gegner.
- **Runden 1 und 2:** Alle Gegner kommen über die Hauptlinie, nichts verteilt sich.
- **Reservepilot (Batterie, Bodenpersonal ab Stufe 1):** Der vierte Pilot läuft zu ausgefallenen Fabriken, Batterien und lahmgelegten Türmen und repariert sie in 5 Sekunden.
- **Sprengung einer Fabrik** legt sie 25 Sekunden lahm (Beschuss durch Sphären und Schleudern weiter bis zum Rundenende).
- **Runde 20:** Niemand geht mehr in eine Stellung, alle greifen an. Das HQ hat 1500 Leben, zwischen zwei Durchgängen der Gegner liegen 6 Sekunden. Ausgefallene Gebäude laufen dort nach 25 Sekunden von selbst wieder an. Während des Gegenangriffs darfst du weiterbauen und ausbauen – alles außer neuen Erdwällen.

## Die 20 Wellen
Jede Runde hat einen Plan mit Namen; die Vorschau zeigt ihn („Nebelwand: 3 Rauch · 6 Sphäre …“). Ein Plan legt fest, welche Trupps in welcher Reihenfolge kommen, was geworfen wird und wann. Alle Pläne stehen in `scripts/werte.gd` unter `WELLEN` (Vorlage: `wellen-entwurf-20.xlsx`).

| Runde | Plan | Stufe | Idee |
|---|---|---|---|
| 1–2 | Erste Rudel, Rudel | Einführung | nur Hunde |
| 3 | Späher | Einführung | eine Battlesphäre allein am Schluss |
| 4 | Feuerschutz | Kombination | Sphären im Schutz eines Rudels |
| 5 | Vorstoß | Einführung | Checkpoints, Stein-Schleuder |
| 6 | Die Fahne | Einführung | ein Fahnentrupp |
| 7 | Kleiner Fahnensturm | Kombination | zwei Fahnentrupps direkt hintereinander |
| 8 | Sprengmeister | Einführung | zwei Sprenger allein und gut sichtbar |
| 9 | Köder | Kombination | dickes Rudel, 20 s später die Sprenger |
| 10 | Über die Mauer | Einführung | Wurf-Schleuder, nur Hunde |
| 11 | Dunst | Einführung | Rauchwerfer |
| 12 | Nebelwand | Kombination | 3 Rauchwerfer voraus, 6 Sphären dahinter |
| 13 | Der Turm | Einführung | Belagerungsturm, keine Sprenger |
| 14 | Abrisskommando | Kombination | nur Sprenger, Rauchwerfer, Sphären – kein Hund |
| 15 | Fahnensturm | Prüfung | drei Fahnentrupps in Folge plus ein geworfener |
| 16 | Zange | Kombination | Turm dockt an → Fahnenwurf weit weg; nach 2 Myr-Drohnen → 4 Hunde auf die Verteidiger am Turm |
| 17 | Köder und Abriss | Prüfung | Köder, dann Sprenger zu Fuß und geworfen |
| 18 | Doppelbelagerung | Prüfung | zwei Türme, Rauch voraus |
| 19 | Generalprobe | Prüfung | alles gestaffelt |
| 20 | Gegenangriff | Finale | Wettlauf: je Durchgang 4 Sprenger, ein Belagerungsturm, zwei weitere jeden 3. Durchgang, HQ hat 1500 Leben, Bauen außer Erdwällen erlaubt |

Die Gegner werden je Runde um 0,20 zäher (Runde 19: ×4,6); in Runde 20 hat die erste Welle die Leben von Runde 19, der Gegenangriff danach ×2,2.

**Runde 20 wie die Generalprobe (25.11., Paul):** Ein Durchgang von Runde 20 kostet so viel wie Runde 19 (2015 statt 1295, Runde 19: 2025 – Preise wie im Phantom-Modus): dazu ein Belagerungsturm, 6 Sphären und 3 Schwarmgeister, in jedem Durchgang. Dafür wird jede Schleife des Gegenangriffs langsamer: Schleifenpause und Truppabstand wachsen je Durchgang um 25 % (`ENDKAMPF_PAUSE_ZUWACHS`; Durchgang 2: 7,5 s / 2,5 s, 3: 9 s / 3 s, 4: 10,5 s / 3,5 s). Der Phantom-Angreifer hat damit in Runde 20 2135 Budget. Das Brakk-Finale bleibt beim alten Stand (Trupps mit `nicht_brakk`, gleiche Pausen). Karten mit 10 oder 15 Runden nutzen dieselbe Finalwelle. Test: `werkzeuge/finaletest.gd`.

## Gegnertypen (entworfene Runden, Ansage in der Bauphase davor)
| Runde | Neu | Regel |
|---|---|---|
| 3 | Battlesphäre | Fernkämpfer, schießt im Laufen |
| 5 | Checkpoints, Schleuder | siehe oben |
| 5 (vorher 6) | Fahnenträger | Die anderen in seinem Trupp werden 30 % schneller; er selbst läuft ohne Bonus und fällt dadurch zurück. Er kämpft nicht und nimmt Checkpoints doppelt so schnell ein. Er hinterlässt für 3 Sekunden eine Spur: Gegner, die ihr folgen, werden ebenfalls 30 % schneller. |
| 8 | Sprenger, zweite Schleuder | Sprenger kommen so, wie es der Plan der Runde vorsieht (siehe „Die 20 Wellen“). Läuft ein Rauchwerfer in Reichweite, nebelt er zuerst die Stellungen an der Sprengstelle ein. Sie sprengen Erdwälle mit großer Abkürzung, frühestens nach sechs Schritten Anmarsch. Die Sprengung geht in die Tiefe, aber nur durch dicke Riegel: Mitgerissen werden bis zu 3 weitere blanke Erdwälle in gerader Linie dahinter, und nur, wenn jeder davon quer zur Sprengrichtung einen Erdwall-Nachbarn hat (also zu einer Mauerlage gehört). Stellungen, Tore und Türme stoppen die Sprengung; eine Linie, die in Sprengrichtung verläuft, verliert nur das getroffene Feld. Am Ziel zündet er 1,7 Sekunden lang und steht dabei still (ein Ring über dem Warnzeichen füllt sich); fällt er vorher, gibt es keine Sprengung. Die Ziele werden nicht mehr vorab markiert: erst in der Welle blinkt das Ziel, und der Sprenger trägt ein Warnzeichen. |
| 10 | Wurf-Schleuder | Wirft Trupps zu vier über die Wälle – nicht nur Hunde, je nach Runde auch Fahnenträger, Sprenger oder Rauchwerfer. Die Vorschau sagt nur, WAS geworfen wird („Wurf: Fahne, Sprenger“), nicht wohin; erst in der Welle markiert ein roter Kreis den Landepunkt. Ziel ist die Stelle hinter der Wallgruppe, die den Gegnern den größten Umweg abverlangt, gern nahe an einem Checkpoint. Gibt es keine echte Mauer, wirft sie weiter (blasser Kreis, 8 Felder) in Taschen zwischen Erdwällen. In einen rundum geschlossenen Kern wirft sie nicht; der normale Wurf reicht 6 Felder. Findet sie gar kein Landefeld (alles bebaut oder hinter Wällen bzw. einem geschlossenen Tor eingeschlossen), läuft der Trupp zu Fuß; hängt eine Welle `WURF_STAU_SEK` (15 s) lang nur noch an Würfen, die nicht fliegen, laufen alle restlichen Wurf-Trupps zu Fuß (2.12., Patt in Runde 19 mit „noch 12“; Test `werkzeuge/wurfstautest.gd`). Bei einer sehr dicken Mauer kommt ein Rudel Hunde zusätzlich. Dockt ein Belagerungsturm an, wirft sie sofort auf die andere Seite. Ab Runde 14 gibt es eine zweite. |
| 11 | Rauchwerfer | Wirft Rauch auf die dichteste Gruppe von Stellungen. Truppen im Rauch schießen einige Sekunden nicht, Türme schon; in den Rauch hinein kann geschossen werden. Scharfschützen ab Stufe 2 (Klarsicht) schießen auch im Rauch, ein markiertes Ziel treffen alle. |
| 13 | Belagerungsturm | Dockt am ersten erreichbaren Erdwall nach der Zone an, an dem eine Stellung oder ein Turm höchstens 3 Wallschritte entfernt ist (sonst am nächsten Wall mit irgendeinem Ziel, sonst am nächsten Wall). Solange er steht (höchstens 40 Sekunden), setzt er alle 3 Sekunden eine Myr-Drohne ab, bis zu sechs zugleich. Sie laufen auf zusammenhängenden Wällen, greifen Stellungen im Nahkampf an und legen Türme für den Rest der Runde lahm. Ohne Ziel springen sie ab und laufen zur Basis. **Vorstoß (25.11.):** Nach den 40 Sekunden – oder wenn sein Wall fällt und kein anderer erreichbar ist – dockt er ab (Staubwolke, danach rot getönt mit rotem Lauflicht) und läuft den Gegnerweg wie ein Nahkämpfer: +25 % seines Maximums an Leben (höchstens 125 %, `BELAGERUNG_VORSTOSS_BONUS`), 18 Schaden alle 1,4 s gegen Truppen (`vorstoss_schaden`), nimmt Checkpoints ein, keine Drohnen mehr; Panzerung, Tempo und Prämie bleiben. Erdwälle reißt er nur ein, wenn es gar keinen Weg gibt (wie alle, mit dem alten schwachen Schlag). Würfe und das Aufräumen warten nicht auf ihn. Im Brakk-Mode zerfällt er wie bisher. Test: `werkzeuge/belagerungtest.gd`. |
| 15 | Letzte Runde | Gegenangriff auf das HQ. Drei Laser verteidigen die Zone (flach, nur gegen Bodentruppen, Wälle geben Deckung), Gegner kommen in dichter Folge. |

**Myriaden-Eliten (R6 Springer, R10 Rammbock, R14 Feldlazarett, R18 Bohrer; `Werte.ELITE_RUNDEN`):** nur im normalen Spiel, erster Durchgang (nicht Brakk-Modus, Phantom, Befehl 24, Herausforderungen). Angekündigt wird ruhig schon in der **Bauphase davor** (`scripts/eliteansage.gd`, Knoten `spiel.eliteansage`): Die Elite wartet sichtbar in der Myriaden-Zone mit Schild „SPRINGER / ELITE · Runde 6“ (gemeinsam mit den Elitewellen, `elitewellen.stelle_wartend`; Überfahren oder Antippen zeigt den kurzen Satz). Das Banner „ELITE: <Name>“ mit kurzem Satz (`Werte.ELITE_KURZ`) und Klang `elite_ankuendigung` kommt einmal je Runde, erst wenn nichts anderes läuft – Pauls Nachlauf und Tafeln (Abrechnung, Stempel, Beförderung, Koffer), Abrechnungskarte, andere Banner, Tutorial, Übersicht/Pause – und danach 1 s Ruhe war. Die Runde steht im Zwischenstand (`eliteansage`), nach dem Fortsetzen kommt es nicht noch einmal. „Neu“-Feld: „Elite: <Name> – <Satz> Nachlesen: [I]“; der lange Text mit Konter (`Werte.ELITE_ANSAGE`) steht in der **Übersicht [I] → Regeln → „Eliten“**, ein Klick aufs „Neu“-Feld vor einer Eliterunde öffnet sie. In der Welle nur der Hinweis „<Name> rückt aus“ (2 s) und das Namensschild über der Elite; wurde die Welle vor dem Banner gestartet, kommen Banner und Klang wie früher beim Auftauchen. Die Rundenleiste der Welleninsel zeigt die Eliterunden (kupfern, Tipp mit Name und Satz). Test: `werkzeuge/elite_ansagetest.gd` (Teil D).

## Preise
Erdwall 10, Stellung 25, Turm 75 (jede Form), Tor 40, Panzerung 30, Batterie mit Pilotenfabrik 290 (jede weitere 20 % mehr). Die erste Fabrik kostet 50, jede weitere 25 % mehr als die vorige (Pilotenfabriken zählen nicht mit). Stufe 1 (festlegen) 125, Stufe 2 200, Stufe 3 450; Batterie 125 / 175 / 450; Turm Stufe 2 125, Stufe 3 300.

**Übersicht [I]:** Karten für alle Gegner, eigenen Truppen und Bauten mit Werten, Verhalten und Gegenmitteln (Reiter unten, Karte anklicken). Die Texte stehen in `scripts/lexikon.gd`, die Zahlen kommen aus `werte.gd`. **Seit 01.12. (UI Block A2):** Holo-Stil wie die Einstellungen-Tafel; der Ausbaupfad ist ein Baum (Grund → St. 1 → vier Stufe-2-Karten mit Blatt, Kennfarbe und eigenen Werten → vier Stufe-3-Karten inkl. Besatzung); eine angeklickte Stufe-2-Karte hebt ihre passenden Stufe-3-Partner hervor (`STUFEN_PARTNER` = 1) und dämpft die Fallen (−1), umgekehrt genauso. Türme mit den v2-Blättern. Die Karten des Normalmodus zeigen immer die Zahlen des Standards (B2: Beute, Zinsstaffel, Nachschub) – auch im Startmenü und im Brakk-Modus; dafür lädt die Übersicht B2 kurz zum Lesen und nimmt es gleich zurück (`_baue_daten`). **Seit 02.12. (UI Block K):** alle Texte gestrafft (höchstens zwei kurze Sätze je Punkt); der Satz „Passt gut zu Stufe 2/3: …“ ist weg, Hervorheben im Baum und „Falle“ bleiben. Die Karte „Gelände“ gibt es nur, wenn die laufende Karte Gelände hat (`karte.boden`) oder der Szenario-Editor offen ist (`_mit_gelaende`). Brakk-Reiter: Porträt statt Stern (`ui/brakk_frei.png` = `portraet_brakk.png` ohne Hintergrund), Pistolen und Stufen stehen auf Brakks Karte (`_brakk_grundlagen`). Die Karten „Befehl 24 · …“ sind nicht mehr hier, sondern im Hangar. **Kurz halten:** Helden zeigen ihre Fähigkeiten als Symbole, darunter steht nur der Text des angeklickten (`_held_karte`). Passt ein Text nicht ins Feld, klappen seine Abschnitte zu und einer ist offen (`_male_text`). Ein Abschnitt mit 4. Feld (Bilder) und 5. Feld `"wahl"` ist eine Symbolreihe, sichtbar ist nur die Zeile des gewählten Symbols (Ringe je Fähigkeit, Outfit, Laden, Stufe 4). Textmenge je Karte: `werkzeuge/uebersicht_laenge.gd`. Bilder und alle Texte als JSON: `werkzeuge/uebersichtbild.gd`.
**Seit 30.11. gelten im Normalspiel andere Zahlen** (Economy B2, Stufen v2) – siehe „Standard im Normalmodus (30.11.)“.
Die Zahlen hier sind das alte Spiel (Brakk-Mode Classic, Befehl 24, Tutorial).
Truppen kosten nichts. Einkommen: Bonus nach jeder Runde (100 + 5 je Rundennummer) und Prämien je besiegtem Gegner.
**Zinsen:** Für je 100 Budget, das am Rundenende noch übrig ist, gibt es 10 dazu, höchstens 50. Die fünf Felder
unten neben den Bauknöpfen zeigen, wie viele Schritte du gerade erreicht hast.

