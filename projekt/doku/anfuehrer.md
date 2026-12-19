## Anführer (19.11., Schritt 2b – Gerüst)

Vor jeder Partie wird ein Anführer gewählt: **Spielen → Los** (und **Herausforderungen → Los**) öffnet die Anführerwahl mit vier Kacheln (Porträt als Platzhalter: Initiale auf Metallplatte, Name, Kurzbeschreibung, Perks, Nachteile; ← → oder Maus, Esc/Rechtsklick zurück). Seine Perks gelten ab Runde 1. Das **Tutorial läuft immer mit Brakk**, ebenso Sandbox und „Verteidigen“ gegen Angriffs-Phantome (vorerst). Im Brakk-Mode gibt es eine eigene Wahl (20.11., siehe „Weitere Anführer im Brakk-Mode“). Die letzte Wahl merkt sich das Profil.
- **Brakk** – alles wie bisher, keine Sonderfälle im Code. **Irrtürmer** (Türme) ← Erfolg „Baumeister“ (in einer Partie alle fünf Formtürme, einer auf Stufe 3). **Sonde 7** (Infanterie, MG-Nester) ← „Ausbilder“ (Tutorial bis zum Ende und ein Sieg mit mindestens 6 Fabriken, eine auf Stufe 3). **Paul** (Wirtschaft, Aufträge; Spaß, nicht ranglistenfähig) ← versteckt „Deutscher Sparer“ (seit 8.12.: im normalen Spiel eine Runde mit mindestens 1250 Budget begonnen und sie ohne Lebensverlust überstanden); in der Wahl steht bei ihm nur der Tipp.
- Gesperrte Anführer: Fragezeichen über dem Porträt, darunter der Erfolg. Slot **[8]** ist je Anführer eine eigene Figur (7.12., F1): Brakk nur mit Brakk, **Sonde 7** und **Irrtürmer** mit ihrem Anführer (siehe „Figuren Sonde 7 und Irrtürmer“); seit 8.12. auch **Paul** (150, siehe „Anführer Paul“).
- **Perks (20.11., Balance grob – Zahlen in `ANFUEHRER_WERTE`):**
  - **Irrtürmer:** Türme bis **Stufe 4** (800 × 0,75 = 600; im Normalmodus seit 7.12. eine **Verwandlung zur Wahl**, siehe „Irrtürmer: Turm-Stufe 4 als Wahl“; im Brakk-Mode und für alte Stände weiter das Wertepaket: +20 % Schaden, +0,5 Reichweite, beide Stufe-3-Fähigkeiten, doppelt so zäh gegen Drohnen – `TURM_STUFE_4`), **Truppenturm** (auf einem Erdwall mit genau zwei Nachbarwällen, wenn keine andere Form passt): im Normalmodus seit 7.12. (I2) 1 Technogunner + 1 Pilot, je Gunner ein Lauf, Werkstatt-Pilot als Ausbau (siehe „Truppenturm im Normalmodus“); im Brakk-Mode wie bisher: schießt nicht, hält 2 Werkschutz-Truppen (Technogunner, Stufe 2: 3 mit Wertepaket; Stufe 3: schneller Nachschub oder schwere Rüstung), Punkte am Turm zeigen, wie viele leben – `TURMARTEN.truppen`; Turm-Stufen 25 % billiger, Türme schießen auch ohne Stütze, 7 Erdwälle je Runde statt 5 (seit 7.12.; vorher 12 Gratis-Erdwälle, die im Brakk-Mode bleiben). Nachteile: höchstens 3 Fabriken, Fabrik-Stufen 20 % teurer.
  - **Sonde 7:** alle Fabriken 50 % billiger, **MG-Stellungen** (jede Stellung: Truppe darin +50 % Schussrate, +0,5 Reichweite, darf sie wie sonst verlassen – `MG_STELLUNG`), Fabrik-Stufen 25 % billiger, Fabrik-**Stufe 4 = Elite** (1065 × 0,75 = 800: +50 % Leben, +40 % Schaden, größer, golden mit Krone – `ELITE`). Nachteile: je Fabrik genau 1 Truppe (auch spezialisiert und im Gegenangriff), Türme nur bis Stufe 2, kein Schildgenerator.
  - **Paul:** seit 8.12. umgebaut, siehe „Anführer Paul (8.12.)“. Prämien ×1,5, Abriss gibt 75 % zurück (Perk Abrissprofi bis 100 %). Nachteile: 10 statt 15 Leben, Plünderung. Erdwälle normal. Nicht ranglistenfähig.
- **Sonde 7: MG-Stellung mit Feuerstoß (7.12., Paul, Block S1)** – nur Normalspiel, Sandbox und Phantom-Verteidigung
  (`MgStellung.stoss_an()`); im Brakk-Mode (auch mit Sonde 7) und im Phantom-Angriff schießt das Nest wie bisher
  (`MG_NEST`/`MG_AUSBAU`/`MG_SONDER` unverändert, alter Pfad in `mg_stellung.gd`).
  - **Keine Gratis-Stellung:** Anführer-Schlüssel `nachschub_stellungen` (Standard = `NACHSCHUB_STELLUNGEN` des Modells,
    Sonde 7 = 0), abgefragt mit `Werte.nachschub_stellungen()` in `main._nachschub`; Banner dann ohne „· 0 Stellung“.
  - **Stoß und Abkühlen** (`Werte.MG_STOSS`, Platzhalter): je Nest bereit → Stoß (6 s, alle 0,24 s 9 Schaden) → Abkühlen
    (8 s) → bereit. Der Stoß beginnt mit dem ersten Ziel; 1 s ohne Ziel (Rauch zählt als ohne) beendet ihn, Abkühlen dann
    anteilig = Stoßzeit bis zum letzten Ziel / Stoßdauer × Abkühlzeit, mindestens 1 s. Funkturm, Losschlagen, Rauch,
    Ausguck, Peilsender wie bisher. Rundenstart: alle bereit (`MgStellung.tick`, aus `main.gd` je Kampfschritt).
  - **Ausbau:** Stufe 1 behält die Schlüssel `takt`/`wucht`: „Langer Gurt“ Stoß +50 %, „Schnellwechsel“ Abkühlen −40 %
    (`MG_AUSBAU_STOSS`). Kühlkreislauf: das Nest selbst und Nester bis 1,5 Felder kühlen 30 % schneller ab (Funkturm
    doppelt); Ladeschuss feuert aus `tick`, auch beim Abkühlen (`MG_SONDER_STOSS`). `Werte.mg_ausbau()`/`mg_sonder_wahl(…, stoss)`.
  - **Aussehen** (`scripts/mg_bild.gd`, Blatt `assets/neu/tuerme/mg_stellung.png`, gebaut von `werkzeuge/mg_stellung_bild.py`): der Sockel
    wächst je Stufe, Geschütz und Anbauteile folgen der Wahl (15 Stände, `MgBild.STAENDE`). Im Nest steht die echte Grundfigur der
    Truppenart in Spielgröße, auch wenn sie ausgebaut ist. Ebenen: Sockel, Truppe, Rand mit Anbauteilen, Geschütz (HD-2D: Meta `hd_vor`).
  - **Bewegung und Klang:** Nest und Truppe wenden sich zum Ziel, Schüsse beginnen an der Mündung. Schuss = Rückstoß, Mündungsfeuer,
    Hülse, Schussbewegung der Truppe (auf der Lafette stärker); Einstieg = Sprung ins Nest; Ausbau = Nachfedern mit Staub. Klänge
    `mg_schuss`, `mg_schuss_schwer` (Lafette), `mg_einstieg`, `mg_ausbau`. Nur Anzeige, die Spiellogik rechnet weiter mit der Feldmitte.
    Bilder aller Stände: `werkzeuge/mgbild.gd`.
  - **Besatzung bringt ihre Truppe mit** (`MgStellung.besatzung_mod`, `MG_BESATZUNG`): Technogunner Stoß +2 s,
    Scharfschütze +1 Reichweite und im Stoß das Ziel mit dem höchsten Maximalleben (`nest_ziel`), Plasmawerfer am
    Stoßende Entladung um das letzte Ziel (1,2 Felder, 3 × Nest-Schuss). Stufe-2-Karte über den Treffer-Kontext
    (`stufenwerk.beginne_nest`, Art „mg“) wie Spalte „Geschützturm“ (`MG_BESATZUNG_KARTE`); Verbund-Karten wie bisher als
    Stellung. Grundpaket +10 % und Elite +40 % Schaden gelten für die Nest-Schüsse.
  - **Reichweite:** Im Stoß-Modus zielt das Nest mit seiner eigenen Reichweite (`mg_reichweite`). Vorher suchte die
    Truppe ihr Ziel mit der eigenen Reichweite + Stellungsbonus (Technogunner 4, Scharfschütze 6,5, Plasmawerfer 2,6),
    das Nest traf dann alles.
  - **Anzeige** (`MgStellung.richte_bild`, nur Code): Hitzebalken cyan → rot im Stoß, beim Abkühlen zurück; Dampf beim
    Abkühlen, Klang „abkuehlen“ am Stoßende; Kopf der Besatzung mit Helmkamm und Akzentstreifen in der Truppenfarbe,
    Mündungsfeuer und Geschoss ebenso. Nest-Menü: vier Zeilen (`nest_text`). In HD-2D nicht geprüft.
  - **Test:** `werkzeuge/mgstosstest.gd`.
- **Sonde 7: Namhafte Truppen (7.12., Paul, Block S2)** – nur Normalspiel mit Sonde 7 (Anführer-Schlüssel `namhafte`,
  `Namhaft.an()`: nicht Brakk-Mode, nicht Phantom-Angriff, nicht Befehl 24). Logik in `scripts/namhaft.gd` (Kindknoten
  `spiel.namhaft`), Werte `NAMHAFT_MARKEN`, `NAMHAFT_MAX_GLEICHZEITIG`, `NAMHAFT`, `ELITE_FAEHIGKEIT_TRUPPE` (Platzhalter).
  - **Marken:** In `main.einheit_gefallen` bekommt jede lebende Fabriktruppe bis 3 Felder um die Gefallene 1 Marke (auch
    MG-Besatzung; Piloten, Kommandant, Werkschutz, Klone nicht). Marken und Name hängen an der Fabrik
    (`fabriken[z]["marken"]`, `["namhaft"]`). Fällt die Truppe einer Fabrik, beginnt die nächste bei 0.
  - **Aufstieg:** ab 6 Marken, solange weniger als 3 Namhafte leben (sonst wartet sie, die meisten Marken zuerst). Name
    aus `Nemesis.EIGENNAMEN` (gleiche Auswahl wie `Nemesis._eigenname`, in der Partie nie doppelt), Meldung, Namensschild
    über der Figur (Umriss wie die Benannten in Befehl 24). Tod: Name weg, Eintrag in `gefallene` → Gedenkzeilen der
    Endtafel (`schlussbild.gd`, höchstens vier).
  - **Frontbuff** draußen (am Boden, nicht Nest/Turm/Batterie): +30 % Schaden und Maximalleben (anteilig umgerechnet),
    eigene Truppen außerhalb von Nestern bis 2 Felder feuern 10 % schneller (`takt_faktor`, kein Stapeln). Winkel am
    Schild: cyan = an, grau = ruht.
  - **Rundenende:** `_naechste_bauphase` löscht die Fabriktruppen nicht (`bleibt`), sondern `runde_ende` holt sie aus
    Stellung/Nest/Turm, heilt sie voll und lässt sie im normalen Tempo vor das HQ laufen (Reihen nach links, namhafte vorn,
    Blick nach rechts). Wellenstart: `welle_beginnt` schickt sie wie frisch gebaute Truppen los. Die Fabrik baut nicht nach,
    solange ihre Truppe lebt. Ausbau/Elite/Umstellen in der Bauphase: die Truppe tritt am selben Platz mit den neuen
    Werten neu an (`_passt`/`_neu_antreten`). Fabrik abgerissen: Truppe weg. Zwischenstand: Feld `namhaft`
    (Marken, Namen, wer lebt, Gefallene; beim Laden stehen sie gleich am HQ). Bot-Labor: `BotApi.sichern/laden` nehmen
    die Truppen mit.
  - **Elite nur mit Namhaftem:** `werte_auf` und Fabrikmenü sperren Stufe 4 ohne lebende namhafte Truppe („Braucht eine
    namhafte Truppe dieser Fabrik.“); oben im Menü das Abzeichen „Name · namhaft“ bzw. „Marken n/6“. Gekaufte Elite
    bleibt der Fabrik. Elite-Fähigkeiten draußen: Technogunner „Bollwerk“ (Pause ×0,5, Truppen bis 1 Feld hinter ihm
    −40 % Schaden), Scharfschütze „Phantomschütze“ (Durchschuss bis zur Reichweite, nach einem Kill 2 s getarnt:
    `fernziel`/`naechste_bodeneinheit` übergehen ihn), Plasmawerfer „Inferno“ (alle 5 s Mörser auf die dichteste Gruppe,
    3 s Brandteppich). Zeichen am Schild: Schild/Raute/Flamme.
  - **Test:** `werkzeuge/namhafttest.gd`. Nur headless geprüft, keine Sichtprüfung, HD-2D nicht geprüft.
- **Irrtürmer: Turm-Stufe 4 als Wahl (7.12., Block I1; nur Normalmodus, Sandbox, Phantom-Verteidigung):**
  - **Erdwälle:** Schlüssel `nachschub_waelle` (Standard = `NACHSCHUB_WAELLE`, Irrtürmer 7) über `Werte.nachschub_waelle()` in `main._nachschub()`. Das alte Startpaket 12 gilt nur noch im Brakk-Mode (`startpaket_waelle_brakk`, `Werte.startpaket_waelle(brakk_modus)`).
  - **Wahl:** Auf Stufe 3 zeigt das Turmmenü zwei Kacheln (`Werte.TURM_STUFE_4_WAHL[art]`, Preis 600). Je Turmart höchstens **zwei** verwandelte Türme (`STUFE_4_JE_ART`, Paul 7.12. 20:56); ist er erreicht, sind die Kacheln gesperrt mit Hinweis. Seit I2 auch der Truppenturm (Kaserne / Wandelturm, siehe unten). Aus: Brakk-Mode, Befehl 24, Anführer ohne Stufe 4 (`main.stufe4_wahl_an`).
  - **Die zehn:** Geschütz → **Gatling-Kranz** (trifft alle in Reichweite, 6 Schaden alle 0,3 s) / **Kratermacher** (Granate alle 8 s, 14 Felder, 140 Fläche, 10 s Krater). Frost → **Kryo-Kern** (stirbt ein Gebremster, frieren Nachbarn 1 s ein; je Gegner höchstens alle 3 s) / **Gletscher** (bremst nicht, alle 12 s ein Eisblock vor der Spitze, 8 s, höchstens 2). Lanze → **Orbitallanze** (alle 15 s, ganze Karte, stärkstes Ziel, 0,6 s Ansage, 300; Elite/Boss höchstens 20 % des Lebens) / **Laserzaun** (Strahl zum nächsten Erdwall in Reichweite, wenn er den Gegnerweg kreuzt, 40/s nach der Zeit im Strahl, blockiert nicht; fehlt der Erdwall, sagt es eine Meldung beim Kauf; EMP stellt ihn ab, Überladung beschleunigt ihn). Funk → **Kommandozentrale** (Türme im Umkreis: Stufe 1 rechnet als 2, ab Stufe 2 +30 %, auch der Laserzaun) / **Störsender** (alle 9 s laufen Gegner im Umkreis 2 s zurück, Große/Eliten 2 s auf 50 %; kein Tempo-Bonus mehr). Werkstatt → **Wiederaufbereiter** (Truppe fällt: steht mit halbem Leben auf, je Truppe alle 10 s; lahmgelegte Türme sofort wieder an) / **Entzugspuls** (heilt nicht, 12 Leben je Puls von Gegnern, Elite höchstens 1 %, als Schild auf Truppen und Türme, höchstens 40).
  - **Hindernisse** (Krater, Eis) sind nur Gewicht im Wegnetz (`karte.hindernis`, zählt wie ein Erdwall), entstehen nur, wenn der Weg offen bleibt (dieselbe Prüfung wie bei der Erdwall-Warnung), nie auf Basis, Zone oder Checkpoint, Eis nicht unter einem Gegner. Danach eine Wegsuche plus `plane_neu()` aller Gegner (gemessen 1–2 ms mit 60 Gegnern). Rundenende räumt alles.
  - **Freischalten:** 1,5 s Verwandlung am Turm, Banner, Klang „ringwechsel“, 0,6 s Zeitlupe (nicht headless, nicht im Labor); danach ein Ring am Turm, angewählt das Wirkfeld.
  - **Speichern:** `karte.turm_stufe4` (Zelle → Schlüssel); im Stand (Zwischenstand, Phantom) Feld 9 jedes Turms, im Bauprotokoll `stufe4` bei „upgrade“. Fehlt es, gilt das alte Wertepaket.
  - **Code:** `scripts/turm_stufe4.gd` (`spiel.turm_stufe4`): Wirkungen, Zeichnung, Freischalten; Werte in `karte.turm_wert` über `_stufe4_wert`; Haken in `turmfeuer.gd` (übernimmt das Feuern), `gegner.gd` (`stoeren`, Rückwärtslauf), `einheit.gd` (`entzug_schild`), `main.gd`. Was aus der Stufe-3-Fähigkeit wird, steht je Verwandlung unter `s3`. Test: `werkzeuge/stufe4test.gd`.
- **Truppenturm im Normalmodus (Normalmodus, Sandbox, Phantom-Verteidigung; Brakk-Mode und Befehl 24 behalten den alten Werkschutz in `turmfeuer._truppenturm`):**
  - **Grundturm:** je Technogunner im Turm ein Lauf, der schießt wie ein Technogunner; leer schweigt er. Ausfall zum bedrohten Checkpoint (4 Felder), Gefallene kommen nach.
  - **Drei Pfade** (`Werte.TRUPPENTURM_PFADE`, Aufbau wie bei Batterie und PliPlop): ein Hauptpfad bis Stufe 3, dazu ein Nebenpfad bis Stufe 2 (`TRUPPENTURM_NEBEN_MAX`), der dritte bleibt zu. Höchstens zwei Truppentürme je dritte Stufe.
    - **Sturmtrupp:** mehr Läufe, schneller Nachschub, zuletzt 5 Technogunner, die gemeinsam bis 6 Felder ausrücken.
    - **Koloss:** +60 % Leben, Stampfen (Schaden und kurzes Bremsen), zuletzt steigt der Turm vom Wall und kämpft bis 8 Felder weit an bedrohten Checkpoints.
    - **Werkstatt:** Reparatur-Pilot über die Erdwälle (4 Felder), dann Reparaturstrahl: draußen reicht er 3 Felder weit, auch über den Gegnerweg, und heilt Truppen; zuletzt zwei Piloten (Leitwerk), die heile Türme 25 % schneller machen.
  - **Speichern:** `turm_stufe` = Hauptstufe + 1, `turm_faehigkeit` = Pfad, `pp_neben` = {pfad, stufe}, `turm_stufe4` = kaserne / wandel / leitwerk. Alte Stände und Phantome deutet `truppenturm.deute_um()` um (`TRUPPENTURM_UMDEUTUNG`).
  - **Bilder:** `assets/neu/tuerme/truppen_{s,k,w}{1,2,3}.png` je Hauptstufe, `truppen_neben_*` für den Nebenpfad (`TurmBild.truppen_bild`), `koloss.png` (96er Blatt) für Aufstehen, Gehen, Stampfen, Wrack. Beim Absprung gibt `hd_wallhoehe` der HD-Ansicht die Höhe zwischen Wall und Boden.
  - **Code:** `scripts/truppenturm.gd`, Menü `fabrikmenue._baue_truppenturm`, Übersicht `lexikon._truppenturm_karte`. Test: `werkzeuge/truppenturmtest.gd`.
- **Gesperrtes im Ausbaumenü** steht als eine Zeile mit Schloss und Grund (`Fabrikmenue._gesperrt`), die Einzelheiten nur beim Überfahren.
- **Pauls Aufträge** (`scripts/auftraege.gd`): ab Runde 2 je Bauphase einer (nie zweimal derselbe), oben in der Rundenanzeige und als Meldung. **Angebote** bringen Budget (Großeinkauf: 250 ausgeben, Turmfieber, Gründerzeit, Modernisierung, Mauerbau, Gut gepanzert, Umzug: Fabrik abreißen +150, Saubere Arbeit: kein Leben verlieren, Grundbesitz: beide Checkpoints halten). **Pflichten** strafen, wenn man sie verfehlt (Abrissbirne: 4 Erdwälle abreißen, Sparverbot: Welle mit höchstens 100 Budget starten, Steuerprüfung: die Hälfte ausgeben, Turmtausch, Werksschließung) – Strafe Leben (nie das letzte) oder ein Viertel des Budgets. Geprüft beim Start der Welle bzw. am Rundenende; der Zwischenstand merkt sich den Auftrag. Liste auch in der Übersicht [I] auf Pauls Karte.
- **Übersicht [I] → Anführer:** je Anführer eine Karte mit Perks, Nachteilen und Freischaltung. Seit 02.12. (UI Block K7) stehen in der Anführerwahl nur Punkte mit höchstens 34 Zeichen (eine Zeile je Kachel); die Zahlen dazu stehen im Feld `genauer` und erscheinen in [I] unter „Im Einzelnen“.
- **Buchführung:** Partieprotokoll, Zwischenstand, Verteidigungs-Phantome (und damit die Daten in der Rangliste) tragen `anfuehrer`; fehlt das Feld (alte Dateien), gilt Brakk. Ein Phantom verteidigt mit den Regeln seines Anführers. Partien mit **Paul** erzeugen keine Phantome und melden nichts an die Rangliste. `werkzeuge/replay.gd` spielt mit dem Anführer der Partie.
- **Szenarien:** `regeln.anfuehrer` im Regelpaket gibt den Anführer vor (leer = frei wählbar); im Szenario-Editor Reiter Regeln → „Anführer“. Dann entfällt die Wahl, die Kartenwahl zeigt ihn an.
- **Code:** Liste und Texte `scripts/anfuehrer.gd`; Zahlen in `werte.gd` Block „Anführer“: `ANFUEHRER_STANDARD` (= Brakk) und `ANFUEHRER_WERTE` je Anführer (nur Abweichungen eintragen), laufender Anführer `Werte.anfuehrer`. **Haken** (Abfrage-Funktionen in `werte.gd`, für Brakk genau die alten Zahlen): Preis Erdwall `kosten_wall()`, Fabrik `kosten_fabrik()`, Fabrik-/Turm-Stufen `kosten_stufen()`/`kosten_turm_stufen()`, höchste Turmstufe `turm_max_stufe()`, Höchstzahl Fabriken `max_fabriken()`, Truppen je Fabrik `truppen_je_fabrik()` (in `main.truppen_limit`), Stützenverlust legt Turm still `stuetze_legt_still()` (in `karte.turm_aktiv`), Zinsdeckel `zins_stufen()`, Prämien `praemie()`, Abriss `erstattung()`, Startleben `start_leben()`, Gratis-Erdwälle `startpaket_waelle()`, Erdwälle je Runde `nachschub_waelle()` (7.12.), gesperrte Bauwerke `af_gesperrt()` und Figur auf [8] `figur()` – beide über `main.anfuehrer_sperrt()` (hängt an `herausforderung_sperrt`). Der Anführer wird in `main._setze_anfuehrer()` gesetzt (aus `_normales_spiel`).
- **Prüfen, dass Brakk unverändert bleibt:** `replay.gd` und `angrifftest.gd` streuen von Lauf zu Lauf, auch mit festem `seed()` – das Spiel nutzt Uhrzeit und eigene Zufallsgeneratoren. Darum Ausgang über mehrere Läufe vergleichen (alter Stand gegen sich selbst streut genauso) und die Haken-Funktionen direkt prüfen: für Brakk müssen sie die Konstanten liefern.
- Online (nur zur Info, Datenbank nicht geändert): Das Feld steckt in `daten` jedes Phantoms. Eine eigene Spalte für Filter/Anzeige ginge ohne Änderung der Hochlade-Funktion mit
  `alter table phantome add column anfuehrer text generated always as (coalesce(daten->>'anfuehrer', 'brakk')) stored;` – danach `anfuehrer` in `Online.FELDER` aufnehmen.

