## Erfolge (18.11.)

22 Erfolge (19.11.: dazu Baumeister, Ausbilder und der versteckte Deutsche Sparer – sie schalten Anführer frei, siehe unten) als heimliches Tutorial: Sie lenken auf Mechaniken, die man sonst übersieht (Formtürme, Wachposten, Checkpoints zurückholen, Panzerung, Feldlazarett, Kuppel, Zuweisung, Zinsen, Klonmaschine …). Drei sind versteckt („???“): Schildträger von hinten, Runde 20 ohne Lebensverlust, Sieg ohne Fabrik (Batterien zählen nicht). Freischalten zeigt oben eine Einblendung mit Symbol und spielt einen Ton; im Profil (Startmenü oben rechts) steht die Tafel „Erfolge x/19“. In der Sandbox gibt es keine Erfolge. Gespeichert im Profil (`user://profil.json`, Schlüssel `erfolge` und `formen`). Liste und Texte: `scripts/erfolge.gd`. Belohnungen sind vorbereitet: Jeder Eintrag hat ein leeres Feld `belohnung`, ausgegeben wird in `Erfolge._gib_belohnung()`.

**Neuordnung (Prompt AB):** 23 Erfolge, je Modus und größerem System einer; 4 versteckt (Unberührt, Ohne Nachschub,
Befehl 24, Der Feind meines Feindes); Deutscher Sparer ist jetzt sichtbar, weil er einen Anführer freischaltet.
Raus: Formenlehre, Einsamer Posten, Im letzten Moment, Doppelt hält besser, Aufgespießt, Feldlazarett, Kuppelschlag,
Fester Platz, Sparfuchs, Doppelgänger, Von hinten. Ihre IDs bleiben im Profil liegen, `Erfolge.melde` übergeht sie,
Zähler und Tafel nehmen nur `Erfolge.LISTE`. Ihre alten Aufrufe im Code sind damit wirkungslos.
Neu: Plopparade (3 PliPlops zugleich, `main.gd` beim Bau), Seite an Seite (Sieg mit Sonde 7, `_erfolge_zum_sieg`),
Pauls Liebling (`Erfolge.SERIE_AUFTRAEGE` 6 Aufträge in Folge, `paul.gd erfuellt`), Elitejäger (`elitewellen.boss_gefallen`),
Bollwerk (`Online.lade_bericht`, „gehalten“ > 0), Brakk Classic (Classic-Sieg, wo `rogue_frei` gesetzt wird), Bossbezwinger
(`NemesisHerausforderer._besiegt`, nicht in der Bossarena), Kartenbauer (`main._szenario_ergebnis` auf eigener Karte,
auch im Editor-Test – meldet direkt, nicht über `erfolg()`), Herausgefordert (Sieg in Herausforderung oder Szenario).
Geändert: Spiegelbild = erstes Phantom hochgeladen, Einbrecher = erster gewonnener Angriff, Kommandant = `Erfolge.KOMMANDANT_KILLS` 500.
**Nachtragen:** `Profil._erfolge_nachtragen` beim Laden still (ohne Einblendung), nur mit Beleg: Spiegelbild (`stat.phantome`),
Einbrecher (`stat.geknackt`), Kommandant (`kills.brakk`), Classic (`e_rogue_frei`), Herausgefordert (`e_medaille:` einer
Nicht-eigenen Karte), Kartenbauer (`e_medaille:`/`e_rekord:` einer eigenen Karte).
Abzeichen der neuen Erfolge: PixelLab im Stil der alten, `assets/neu/ui/abzeichen/<id>.png` (48) und `_24.png`; das alte
Kommandant-Abzeichen mit „50“ liegt in `kandidaten/`. Prüfen: `werkzeuge/erfolge_ab_test.gd` (eigener Benutzerordner!).

**Rang-1-Verzierung (Prompt AB):** `scripts/ui/rang_verzierung.gd` – Platz 1 der Online-Rangliste (`Online.listen`, erster
Eintrag, nur online): Angriff = gekreuzte Goldklingen über dem Portrait, Verteidigung = cyanes Schildwappen darunter,
leicht glimmend; Hinweis „Platz 1 – Angriff/Verteidigung“ beim Überfahren. Am Gegenüber-Portrait im Phantom-Spiel
(`hud.gd`), am eigenen Profil-Portrait, klein in den Ranglistenzeilen und auf der Spielerkarte. Bilder
`assets/neu/ui/rang1_angriff.png`, `rang1_verteidigung.png` (48×24).
