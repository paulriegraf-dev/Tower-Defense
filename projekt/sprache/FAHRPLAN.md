# Englisch – Fahrplan (Stand 10.12.2026)

Das Spiel bekommt Englisch als zweite Sprache. Dieser Fahrplan führt bis zu dem Punkt, an dem Paul das Spiel
selbst auf Englisch durchspielt. Bis dahin prüfen die Sitzungen ihre Arbeit selbst; Paul prüft einmal, am Ende.

Begriffe und Schreibregeln stehen in `sprache/GLOSSAR.md`. Es gelten `CLAUDE.md` und `LIESMICH.md`; wo dieser
Fahrplan etwas anderes sagt, geht er vor (Abschnitt 1).

## 1. Pauls Freigaben für diesen Fahrplan

- **„Erst besprechen“ ist für die Schritte dieses Fahrplans erledigt.** Niemand wartet zwischen den Schritten auf
  Pauls Ja. Zurückgefragt wird nur, wenn etwas über den Fahrplan hinausgeht (Spielverhalten ändern, deutsche
  Texte umformulieren, Grafik erzeugen, fremde offene Arbeit anfassen).
- **Sub-Chats committen** auf ihrem Branch nach jeder fertigen Datei (nur eigene Dateien, `git add` mit
  Dateinamen). Fertig ist ein Block erst, wenn seine Selbstprüfung grün ist.
- **Der Hauptchat führt jeden Block nach bestandener Annahmeprüfung (Abschnitt 9) in `master` zusammen.** Das ist
  Pauls Wort zum Zusammenführen für diese Blöcke.
- **Nicht freigegeben:** `Werte.VERSION` hochzählen, veröffentlichen, pushen, `td-web`, Supabase,
  `project.godot`, `export_presets.cfg`, PixelLab-Generierungen. `Werte.SPRACHWAHL_FREI` bleibt `false`.

## 2. Ziel und Grenzen

- **Deutsch bleibt Wort für Wort, wie es ist.** Kein deutscher Text wird umformuliert, kein Spielverhalten
  geändert. Im deutschen Spiel darf nach diesem Umbau kein Unterschied sichtbar sein.
- **Englisch ist vollständig:** Im englischen Spiel steht nirgends mehr ein deutscher Satz (außer Eigennamen
  und Texten, die Spieler selbst eingegeben haben).
- **Die Sprachwahl bleibt für Spieler der Web-Version unsichtbar**, bis Paul sie freigibt. Lokal (Start aus dem
  Editor, also Debug-Build) ist sie sichtbar, damit Paul prüfen kann.

## 3. Feste Technik (geprüft mit Godot 4.7.2 in einem Testprojekt)

Das Projekt hat die Richtung schon: 665 Stellen in 51 Skripten schreiben `tr("deutscher Text")`, statische
Stellen `TranslationServer.translate("deutscher Text")`. Der deutsche Text ist der Schlüssel. Dabei bleibt es.

1. **Übersetzungen liegen als PO-Dateien in `sprache/en/<block>.po`** (gettext, UTF-8). Godot lädt sie mit
   `load()` ohne Import-Schritt. Der Web-Export nimmt sie mit dem jetzigen Preset von selbst mit
   (`all_resources`), `werkzeuge/…` und `.md`-Dateien bleiben draußen. Geprüft mit `--export-pack` und Laden
   aus dem Paket; auch `DirAccess.get_files_at("res://sprache/en")` listet sie dort.
   Kopf jeder Datei: `"Language: en\n"`, `"Content-Type: text/plain; charset=UTF-8\n"`,
   `"Plural-Forms: nplurals=2; plural=(n != 1);\n"`.
2. **Falle Rückfall-Sprache:** Sind englische Übersetzungen geladen und die Sprache steht auf `de`, zeigt Godot
   trotzdem Englisch (Rückfall auf `en`). Eine leere deutsche Übersetzung hilft nicht, die Einstellung lässt
   sich zur Laufzeit nicht ändern. **Deshalb: Bei Deutsch sind keine Übersetzungen im `TranslationServer`
   (`remove_translation`), bei Englisch werden sie hinzugefügt (`add_translation`) und die Sprache auf genau
   `"en"` gesetzt.** So bleibt auch `paul_tafel.gd` richtig, das an `get_translation_object(…) == null` erkennt,
   ob die deutschen Stempelbilder gelten.
3. **Gleicher Schlüssel in zwei PO-Dateien:** Welche Datei gewinnt, hängt von der Sprache ab (bei `en` die eine,
   bei `en_US` die andere). Doppelte Schlüssel müssen deshalb überall dieselbe Übersetzung haben; die Prüfung
   meldet Abweichungen als Fehler.
4. **Kontext und Mehrzahl gehen:** `tr("Leben", "spieler")` mit `msgctxt "spieler"` in der PO-Datei;
   `tr_n("%d Truppe", "%d Truppen", n)` mit `msgid_plural`; statisch `TranslationServer.translate(text, kontext)`
   und `translate_plural(…)`.
5. **Fehlt-Protokoll ist möglich:** Eine eigene Klasse `extends Translation` mit `_get_message()` als weitere
   `en`-Übersetzung wurde im Test nur gefragt, wenn keine PO-Datei den Text kannte. Damit lassen sich im Lauf
   alle Texte mitschreiben, die ohne Übersetzung durch `tr()` gingen. Im Sprachtest absichern, bevor ihr euch
   darauf verlasst.
6. **Knöpfe und Labels übersetzen ihren `text` von selbst**, wenn es den Schlüssel gibt. Ein schon übersetzter
   Text wird dabei noch einmal nachgeschlagen (harmlos, taucht aber im Fehlt-Protokoll auf). Felder, die
   Spielereingaben zeigen (Namen), bekommen `auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED`.
7. **`Stil.protokoll`** (`scripts/ui/ui_stil.gd`) gibt es schon: Ist es ein Array, merken `schreibe()` und
   `absatz()` jeden gezeichneten Text mit Rechteck und Größe (genutzt von `werkzeuge/terminaltest.gd`). Darauf
   bauen die Prüfwerkzeuge auf. Am `Stil` vorbei zeichnen nur wenige Stellen (`draw_string` in 12 Dateien,
   `.text =` in 15 Dateien).
8. **Holo-Schrift** (`brakk_holo*.ttf`): Es fehlen `—` `&` `”` `‘` `<` `>` `[` `]` `#` `@` `€` (kommen dann aus
   VT323 und sehen fremd aus). VT323 hat alles. Regeln dazu im Glossar.

## 4. Regeln fürs Anschließen der Texte

- **Im Knoten-Skript** (Funktionen mit Instanz): `tr("…")`. **Überall sonst** (statische Funktionen, Klassen ohne
  Knoten, Lambdas): `Sprache.t("…")` (kommt mit Block B1; vorhandene `TranslationServer.translate(…)` bleiben).
- **Erst beim Zeichnen übersetzen.** Der übersetzte Text wird nie gespeichert, nie hochgeladen, nie als
  Schlüssel eines Dictionary und nie für Vergleiche benutzt. In Spielständen, Protokollen, Phantom-Dateien und
  Supabase steht weiter genau das, was heute dort steht.
- **Tabellen bleiben deutsch.** Texte in `const`-Tabellen (`Werte.EINHEITEN`, `RINGE`, Lexikon-Daten,
  `karten/*.json` …) werden nicht angefasst; übersetzt wird dort, wo der Wert gezeichnet oder in einen Satz
  gesetzt wird: `tr(str(e["name"]))`. **Die Übersetzung eines Tabellentexts gehört dem Block, dem die Datei mit
  der Tabelle gehört**; wer den Wert nur anzeigt, schließt an und verlässt sich darauf.
- **Ganze Sätze statt Bausteine.** `"Vollbild: " + ("an" if x else "aus")` wird `tr("Vollbild: %s") % tr("an")`.
  Sätze, die aus Wortteilen zusammengesteckt sind, werden zu ganzen Sätzen mit Platzhaltern, wenn die englische
  Wortstellung sonst nicht geht. Der deutsche Text muss danach zeichengleich herauskommen.
- **Mehrzahl:** Wo der Code heute schon Einzahl und Mehrzahl unterscheidet, `tr_n` nutzen. Sonst nicht einführen.
- **Kontext nur bei Bedarf:** wenn dieselbe deutsche Schreibweise zwei englische Wörter braucht (Glossar:
  „Leben“, „Stufe“). Die häufigere Bedeutung bleibt ohne Kontext.
- **Dezimalkomma:** Die 29 Stellen mit `.replace(".", ",")` gehen über `Sprache.komma(…)` (B1), damit Englisch
  den Punkt behält.
- **Nicht anschließen:** Kennungen (siehe Abschnitt 5), Pfade, Knoten- und Signalnamen, Fehlermeldungen für
  Entwickler (`print`, `push_error`, `assert`), Texte in `werkzeuge/` und `scripts/labor/`, die nur in Berichten
  und Testausgaben stehen.
- **Geteilte Dateien:** nur Texte anschließen, nichts umsortieren oder umformatieren. `main.gd`,
  `ego_modus.gd` und `order24.gd` wachsen dadurch nicht.

## 5. Kennungen – die gefährlichste Stelle

Manche Zeichenketten sind zugleich Anzeigetext und Kennung. Werden sie übersetzt, brechen Vergleiche,
Spielstände oder der Online-Pool, ohne dass Godot einen Fehler meldet. Beispiele aus dem Code:

- `startmenue.gd`: `str(e[0]) == "Hangar"` und `== "Zurück"` vergleichen den Menütext.
  `ui/hud.gd`: `beschriftung == "Zurück"`. `lexikon.gd`: `w[i][0] == "Schaden" and w[i + 1][0] == "Angriff alle"`.
  `hangar_tafeln.gd`: `name == "Titel"`.
- `nemesis_lernen.gd`: `stil == "Saboteur"`, `"Berserker"`, `"Geist"` – der Stil steht so in den Daten.
- `lexikon.gd`: `_knoten` merkt die Wahl je **Name des Eintrags**.

Vorgehen in jedem Block, bevor ein Text angeschlossen wird: mit Grep prüfen, ob dieselbe Zeichenkette irgendwo
verglichen (`==`, `!=`, `match`, `in`, `.has(`, `.find(`), als Schlüssel benutzt, gespeichert (`ConfigFile`,
`FileAccess`, `Profil.setze_einstellung`, Protokoll) oder an `Online` übergeben wird. Wenn ja: Die Daten bleiben
deutsch, verglichen wird vor dem Übersetzen, übersetzt wird nur die Ausgabe. Jede solche Stelle steht im
Blockbericht unter „Kennungen“.

## 6. Prüfwerkzeuge (baut B1, nutzen alle)

Alle liegen in `werkzeuge/sprache/` (wird nicht exportiert). Aufruf wie die anderen Werkzeuge
(`--headless --path . -s werkzeuge/sprache/…`, eigener `APPDATA`-Ordner, Fenster nur mit `TD_OFFLINE=1`).

1. **`sprachpruefung.gd`** (headless, ohne Spielstart). Sammelt die Schlüssel: Literale in `tr(…)`, `tr_n(…)`,
   `Sprache.t(…)`, `TranslationServer.translate(…)`; Tabellentexte (Werte nach `"name"`, `"text"`, `"kurz"`,
   `"art"`, `"titel"`, `"thema"`, `"unter"`, `"info"`, `"saeule"`, `"saeule_kurz"` und was B1 beim Durchsehen
   noch findet); `name`/`beschreibung` aus `karten/*.json`. Vergleicht mit allen PO-Dateien und meldet:
   - Fehler: Schlüssel ohne Übersetzung · Platzhalter stimmen nicht (Art, Zahl, Reihenfolge von `%…`, `{…}`,
     Zeilenumbrüchen) · doppelte Schlüssel mit verschiedener Übersetzung · verbotene Zeichen (Glossar).
   - Liste „zu breit“: englischer Text ist in der Spielschrift breiter als der deutsche (mit `Stil.breite`
     gemessen, normale und Holo-Schrift).
   - Liste „nackt“: Zeichenketten, die wie Anzeigetext aussehen (Leerzeichen, Umlaut oder großer
     Anfangsbuchstabe) und nicht angeschlossen sind, je Datei.
   - Liste „verwaist“: PO-Einträge, deren Schlüssel im Code nicht mehr vorkommt.
   Mit einem Blocknamen als Argument nur für die Dateien dieses Blocks (`sprache/ZUTEILUNG.md`). Endet mit
   Fehlercode, wenn es Fehler gibt.
2. **`sprachtour.gd`** mit Stationen in `werkzeuge/sprache/stationen/<block>_<name>.gd`. Eine Station öffnet
   eine Fläche des Spiels (Menüseite, Tafel, HUD-Zustand, Schlussbild …), lässt sie zeichnen und schreibt alle
   gezeichneten Texte (`Stil.protokoll`, dazu Knopf- und Label-Texte) in eine Textdatei; im Fenster zusätzlich
   ein Bild. Aufruf mit `de` oder `en`. Zufall und Zeit festsetzen oder solche Zeilen vor dem Vergleich
   aussortieren.
   - **Deutsch-Vergleich:** Die Station läuft auf Deutsch **vor** dem Anschließen (Ergebnis nach
     `werkzeuge/sprache/referenz/`) und danach. Beide Textlisten müssen gleich sein.
   - **Deutsch-Spürhund:** Auf Englisch meldet die Tour jeden gezeichneten Text, der noch deutsch ist: Umlaut
     oder ß, Text ist selbst ein Schlüssel, oder er enthält deutsche Füllwörter (der, die, das, und, nicht, mit,
     für, auf, ist, wird, eine …). Eigennamen aus dem Glossar sind ausgenommen.
3. **`sprachtest.gd`** (headless): Umschalten de → en → de, Kontext, Mehrzahl, `Sprache.komma`, gespeicherte
   Wahl, `TD_SPRACHE`, Verhalten bei `SPRACHWAHL_FREI = false` ohne Debug.

## 7. Zuteilung der Dateien

Jede Datei unter `scripts/` gehört genau einem Block. So können die Blöcke B2 bis B9 nebeneinander laufen,
ohne dass zwei Sitzungen dieselbe Datei ändern. Der Hauptchat schreibt daraus zu Beginn `sprache/ZUTEILUNG.md`
(jede Datei einmal, mit Block).

| Block | Dateien | PO-Datei |
|---|---|---|
| B2 Übersicht | `lexikon.gd`, `nachschlag.gd` | `uebersicht.po` |
| B3 Menü und HUD | `startmenue.gd`, `scripts/ui/*` (außer `elo_anzeige.gd`), `fabrikmenue.gd`, `schadensliste.gd`, `touch.gd`, `sicherer_rand.gd`, `ladebild.gd`, `funkfenster.gd`, `hd_ansicht.gd`, `marke.gd`, `tipps.gd`, `erfolge.gd`, `sandboxleiste.gd` | `menue.po` |
| B4 Werte | `werte.gd`, dazu `name`/`beschreibung` in `karten/*.json` | `werte.po` |
| B5 Normalmodus | `main.gd`, `einheit.gd`, `gegner.gd`, `karte.gd`, `zonenbau.gd`, `turmbild.gd`, `kommandant.gd`, `klonmaschine.gd`, `tutorial.gd`, `partie_start.gd`, `turmfeuer.gd`, `schlussbild.gd`, `mg_stellung.gd`, `energieschild.gd`, `wurf_schleuder.gd`, `elitewellen.gd`, `wirtschaft.gd`, `stufen_v2.gd`, `stufen_zeichen.gd`, `effekte.gd`, `beute_zahlen.gd`, `scripts/labor/*` | `normal.po` |
| B6 Anführer | `anfuehrer.gd`, `paul.gd`, `paul_tafel.gd`, `figur_*.gd`, `auftraege.gd`, `namhaft.gd`, `truppenturm.gd`, `turm_stufe4.gd` | `anfuehrer.po` |
| B7 Brakk-Modus | `ego_*.gd`, `brakk_*.gd`, `pliplop*.gd`, `ring_*.gd`, `holotor.gd` | `brakk.po` |
| B8 Order 24 und Nemesis | `order24.gd`, `befehl24_*.gd`, `verrat24.gd`, `nemesis*.gd`, `hangar*.gd` | `order24.po` |
| B9 Phantom, Ranked, Editor | `phantom.gd`, `phantom_partie.gd`, `online.gd`, `laufband.gd`, `profil.gd`, `ui/elo_anzeige.gd`, `szenario_editor.gd` | `phantom.po` |
| B10 Abschluss | alles, was oben nicht steht, und was liegen blieb | `rest.po` |

Größe nach grober Zählung der Textzeilen: B2 630, B3 630, B4 560, B5 710, B6 360, B7 720, B8 730, B9 520.

## 8. Die Blöcke

### B1 – Grundgerüst (allein, zuerst)

1. **`scripts/sprache.gd`** (`class_name Sprache`, nur statisch, kein Autoload, `project.godot` bleibt wie es ist):
   - `wahl` (`"de"` oder `"en"`), `setze(code)`: lädt bei `en` alle `sprache/en/*.po`, fügt sie hinzu und setzt
     die Sprache auf `"en"`; bei `de` entfernt es sie wieder und setzt `"de"` (Abschnitt 3.2). Mehrfacher Aufruf
     mit derselben Sprache tut nichts (`startmenue._baue()` ruft `Werte.lade_einstellungen()` bei jedem Aufbau).
   - `t(text, kontext = "")`, `tn(einzahl, mehrzahl, n, kontext = "")`, `komma(text)`.
   - `sichtbar()`: `Werte.SPRACHWAHL_FREI or OS.is_debug_build()`. Der Web-Export ist ein Release-Build, dort
     bleibt die Wahl also unsichtbar, bis die Konstante auf `true` steht.
   - Erste Wahl ohne gespeicherten Wert: Systemsprache Deutsch → `de`, sonst `en` – aber nur, wenn `sichtbar()`;
     sonst immer `de`.
2. **`werte.gd`** (nur Anschluss): `const SPRACHWAHL_FREI := false`; `lade_einstellungen()` liest
   `[sprache] wahl` und ruft `Sprache.setze(…)`, `TD_SPRACHE` überschreibt für Testläufe (wie `TD_KARTE`);
   `speichere_einstellungen()` schreibt den Wert.
3. **`startmenue.gd`**, Seite „einstellungen“: Der Platzhalter-Eintrag „Sprache“ schaltet zwischen „Deutsch“
   und „English“ um, wenn `Sprache.sichtbar()`; sonst bleibt er genau wie heute („Weitere Sprachen folgen.“).
   Die Sprachnamen stehen immer in ihrer eigenen Sprache. Nach dem Umschalten baut sich das Menü neu auf.
   Umgeschaltet wird nur im Startmenü, nicht im Pausenmenü einer laufenden Partie.
4. **`sprache/en/gemeinsam.po`** mit den Wörtern aus Glossar-Abschnitt 4 und 5, die überall vorkommen. Die
   anderen Blöcke legen diese Schlüssel nicht noch einmal an.
5. **Die drei Prüfwerkzeuge** aus Abschnitt 6, dazu zwei Stationen als Muster (Startmenü mit Einstellungen, eine
   Sandbox-Partie mit HUD) samt deutscher Referenz.
6. **`CLAUDE.md`**, unter „Immer“, neue Regel: Neue und geänderte Spieltexte sind immer angeschlossen
   (`tr` / `Sprache.t`) und bekommen im selben Schritt ihren Eintrag in `sprache/en/<bereich>.po` nach
   `sprache/GLOSSAR.md`; danach läuft `sprachpruefung.gd`. **`LIESMICH.md`:** eigener Abschnitt „Sprache“
   (Aufbau, Regeln aus Abschnitt 4 und 5, Werkzeuge) und unter „Web-Version veröffentlichen“ die Zeile, dass
   vorher `sprachpruefung.gd` ohne Fehler laufen muss.

**Fertig, wenn:** `sprachtest.gd` grün; `sprachpruefung.gd` läuft über das ganze Projekt durch und liefert die
vier Listen (viele „nackt“ sind jetzt richtig); die zwei Stationen laufen auf Deutsch gleich wie die Referenz;
das Spiel startet im Fenster auf Deutsch und auf Englisch ohne Fehler; mit `SPRACHWAHL_FREI = false` und ohne
Debug sieht der Eintrag aus wie vorher.

### B2 bis B9 – je Bereich anschließen und übersetzen

Für die eigenen Dateien aus Abschnitt 7, Datei für Datei, nach jeder Datei ein Commit (so lässt sich die Arbeit
nach einer Unterbrechung fortsetzen; Stand in `sprache/berichte/<block>.md` mitführen):

1. **Stationen zuerst:** Für jede Fläche des Bereichs, die Text zeigt, eine Station schreiben und die deutsche
   Referenz aufnehmen, bevor eine Zeile geändert ist.
2. **Kennungen prüfen** (Abschnitt 5), dann **anschließen** (Abschnitt 4).
3. **Übersetzen** nach `GLOSSAR.md` in die eigene PO-Datei, auch alle Tabellentexte der eigenen Dateien.
4. **Selbstprüfung**, alles muss stimmen:
   - `sprachpruefung.gd <block>`: keine Fehler; „nackt“ ist leer oder jede Zeile steht im Bericht mit Grund;
     „zu breit“ ist leer, oder der Text wurde gekürzt, oder die Stelle ist im englischen Bild geprüft.
   - Tour auf Deutsch: gleich wie die Referenz.
   - Tour auf Englisch: der Spürhund meldet nichts; die Bilder selbst ansehen (abgeschnitten, überlagert,
     aus dem Feld ragend, falsche Schrift).
   - Projekt lädt ohne Fehler und Warnungen aus den eigenen Dateien; die vorhandenen Tests des Bereichs in
     `werkzeuge/` laufen wie vorher.
5. **Bericht** nach Abschnitt 10.

Besonderheiten:
- **B2:** Die Daten der Übersicht (`_daten`) werden beim Öffnen gebaut; prüfen, dass nach einem Sprachwechsel im
  Startmenü die frisch geöffnete Übersicht in der neuen Sprache steht. Viele Namen kommen aus `werte.gd` (B4).
- **B3:** `startmenue.gd` enthält Inhalte aller Modi; B3 schließt die ganze Datei an. Ladebild und Marke: Texte
  anschließen, Bilder mit Schrift nur auflisten.
- **B4:** Kaum Code-Änderung, viel Übersetzung. Jede Texttabelle in `werte.gd` vollständig in `werte.po`, auch
  Wellenansagen, Neuheiten, Ausbauten und Perks. Diese Namen prägen alle anderen Blöcke: zuerst die Namen
  festlegen (Glossar), dann die Beschreibungen.
- **B5:** `tutorial.gd` ist der erste Eindruck neuer Spieler; diese Texte besonders sorgfältig und natürlich.
- **B6:** Die Tabellen der Anführer (`anfuehrer.gd`) und von Pauls Aufträgen (`auftraege.gd`) gehören hierher,
  die der Erfolge (`erfolge.gd`) zu B3. Bei Paul gilt „Witz vor Wort“ (Glossar, Abschnitt 8).
- **B7:** Das Lichtterminal hat mit `terminaltest.gd` schon eine strenge Prüfung auf Überlagerung; sie muss
  auch auf Englisch bestehen (`TD_SPRACHE=en`).
- **B9:** Nichts, was an Supabase geht oder von dort kommt, wird übersetzt gespeichert. Spieler- und
  Phantomnamen bleiben, wie sie sind.

### B10 – Abschluss (allein, zuletzt, wenn B2 bis B9 in `master` sind)

1. Restliche Dateien und alles, was Blöcke als „offen“ gemeldet haben.
2. **Zusammenführen der PO-Dateien:** doppelte Schlüssel nach `gemeinsam.po`; gleiche deutsche Begriffe überall
   gleich übersetzt (Glossar gegen alle PO-Dateien prüfen und angleichen); „verwaist“ aufräumen.
3. **Ganze Tour** auf Deutsch und Englisch, am PC und einmal in der Handy-Ansicht (`TD_TOUCH`; mindestens
   Startmenü, HUD, Fabrikmenü). Spürhund ohne Meldung, alle englischen Bilder angesehen.
4. **Je Modus eine echte Partie auf Englisch mit dem Fehlt-Protokoll** (Bot oder kurzer Lauf): Normalmodus mit
   Tutorial, Brakk Classic, Order 24, ein Phantom-Angriff, eine Partie mit Paul als Anführer. Was das Protokoll
   meldet, nachziehen.
5. **Listen für Paul, ohne etwas daran zu ändern:** Bilder mit deutscher Schrift (Pfad, was draufsteht, wo es
   erscheint), Tonaufnahmen mit deutscher Sprache, Texte außerhalb des Spiels (Webseite `td-web`, README).
6. **`sprache/berichte/ABSCHLUSS.md`:** Zahlen (Schlüssel gesamt, übersetzt, offen), bekannte Lücken, die
   Grenzfälle aus dem Glossar, neue Begriffe aller Blöcke, und Pauls Prüfliste: wie er auf Englisch umschaltet
   und was er sich ansehen sollte.

## 9. Aufgaben des Hauptchats

1. **Start:** `git status`, `git log -5`, `git worktree list`. `sprache/FAHRPLAN.md` und `sprache/GLOSSAR.md`
   committen (nur diese zwei Dateien). `sprache/ZUTEILUNG.md` schreiben und committen. Dateien, an denen eine
   fremde Sitzung gerade offen arbeitet, in der Zuteilung als „später“ markieren; sie gehen an B10.
   Die offene fremde Änderung an `project.godot` nicht anfassen.
2. **Je Block ein eigener Sub-Chat** (eigene Unter-Sitzung im eigenen Worktree, wie unter „Rollen“ in
   `CLAUDE.md`), benannt „Englisch B1 Grundgerüst“ usw. Kannst du selbst keine Unter-Sitzung starten, gib Paul
   den Start-Text des Blocks zum Einfügen und warte auf den Bericht.
   Start-Text: „Lies `CLAUDE.md`, dann `sprache/FAHRPLAN.md` Abschnitt 1 bis 6 und 10 und deinen Block in
   Abschnitt 8, dazu `sprache/GLOSSAR.md` und `sprache/ZUTEILUNG.md`. Arbeite Block B… vollständig ab, prüfe
   dich selbst nach dem Fahrplan und schreibe am Ende den Bericht. Pauls Freigaben stehen in Abschnitt 1.“
3. **Reihenfolge:** B1 allein. Nach der Annahme B2 bis B9, höchstens drei gleichzeitig; B4 in der ersten
   Gruppe. Zum Schluss B10 allein.
4. **Annahmeprüfung je Block, vor dem Zusammenführen:** Bericht lesen; im Worktree des Blocks
   `sprachpruefung.gd <block>` und `sprachtest.gd` selbst laufen lassen; prüfen, dass nur zugeteilte Dateien
   geändert sind (`git diff --stat` gegen `master`); Stichprobe von 20 Einträgen der PO-Datei gegen das Glossar
   lesen. Fehlt etwas, geht der Block mit genauer Angabe zurück an seinen Sub-Chat. Danach zusammenführen
   (`refs/heads/…`), Projekt laden, `sprachpruefung.gd` über alles.
5. **Ende:** Wenn B10 angenommen ist, Paul in wenigen Sätzen melden: fertig zur Prüfung, wo `ABSCHLUSS.md`
   liegt, was offen ist. Nicht veröffentlichen, `Werte.VERSION` und `SPRACHWAHL_FREI` nicht ändern.

## 10. Bericht eines Blocks (`sprache/berichte/<block>.md`)

Zuerst wie in `CLAUDE.md`: Branch, letzter Commit, geänderte geteilte Dateien. Dann:

- **Zahlen:** angeschlossene Texte, PO-Einträge, Stationen.
- **Selbstprüfung:** Ergebnis jeder Prüfung aus Abschnitt 8 mit dem Befehl, der gelaufen ist.
- **Kennungen:** jede Stelle, an der ein Anzeigetext zugleich Kennung ist, und wie sie gelöst wurde.
- **Umgebaute Sätze:** Stellen, an denen Bausteine zu ganzen Sätzen wurden.
- **Neue Begriffe:** deutsch → englisch, die nicht im Glossar standen.
- **Offen:** was nicht ging und warum (fremde Arbeit, Bild mit Schrift, unklare Bedeutung).
