## Sprache (Deutsch / Englisch)
Fahrplan, Glossar und Zuteilung der Dateien: `sprache/FAHRPLAN.md`, `sprache/GLOSSAR.md`, `sprache/ZUTEILUNG.md`.

**Aufbau**
- Der deutsche Text ist der Schlüssel. Im Knoten-Skript `tr("…")`, überall sonst (statische Funktionen, Klassen ohne
  Knoten, Lambdas) `Sprache.t("…")`; Mehrzahl `tr_n` / `Sprache.tn`, Kontext als zweites Argument
  (`tr("Leben", "spieler")`). Vorhandene `TranslationServer.translate(…)` bleiben.
- `scripts/sprache.gd` (`class_name Sprache`, nur statisch, kein Autoload): `Sprache.wahl` ("de"/"en"),
  `setze(code)`, `t`, `tn`, `komma(text)` (Dezimalkomma nur auf Deutsch), `sichtbar()`, `beim_laden(…)`,
  `fehlt_mitschreiben()` / `fehlt()` (Texte, die auf Englisch ohne Übersetzung durch tr() gingen).
- Englisch liegt als PO-Dateien in `sprache/en/<bereich>.po` (UTF-8, Kopf mit `Language: en`, `Content-Type …
  charset=UTF-8`, `Plural-Forms: nplurals=2; plural=(n != 1);`). Godot lädt sie ohne Import; der Web-Export nimmt
  sie mit. `gemeinsam.po` hat die Wörter aus Glossar Abschnitt 4 und 5, die überall vorkommen (nicht doppelt anlegen).
- **Rückfall-Falle:** Bei Deutsch ist keine Übersetzung im `TranslationServer` (sonst zeigt Godot trotzdem Englisch),
  bei Englisch alle und die Sprache steht auf genau "en". `paul_tafel.gd` erkennt Deutsch daran.
- Gespeichert in `user://einstellungen.cfg`, `[sprache] wahl`; erster Start: Deutsch, auf itch.io Englisch
  (`Sprache.erster_start()`; die Ladeseite `web/shell.html` erkennt itch am Hostnamen und zeigt dort auch ihre Texte englisch).
  `TD_SPRACHE=de|en` überschreibt für Testläufe (wie `TD_KARTE`).
- **Sichtbar** ist die Wahl im Startmenü (Einstellungen → „Sprache“, schaltet Deutsch ↔ English, Menü baut sich neu
  auf) nur im Debug-Build (Start aus dem Editor) oder wenn `Werte.SPRACHWAHL_FREI` an ist. Solange sie unsichtbar ist,
  gilt immer Deutsch, der Eintrag sieht aus wie vorher („Weitere Sprachen folgen.“), und es wird keine Sprache
  gespeichert. `SPRACHWAHL_FREI` schaltet nur Paul frei (seit Version 107 an). Im Pausenmenü wird nicht umgeschaltet.

**Regeln fürs Anschließen** (ausführlich: Fahrplan Abschnitt 4 und 5)
- Erst beim Zeichnen übersetzen. Übersetzter Text wird nie gespeichert, hochgeladen, als Dictionary-Schlüssel oder für
  Vergleiche benutzt; Spielstände, Protokolle, Phantom-Dateien und Supabase bleiben, wie sie sind.
- Tabellen (`Werte.EINHEITEN`, `RINGE`, `karten/*.json` …) bleiben deutsch; übersetzt wird beim Anzeigen,
  `tr(str(e["name"]))`. Die Übersetzung eines Tabellentexts gehört dem Block der Datei mit der Tabelle.
- Ganze Sätze mit Platzhaltern statt Bausteinen (`tr("Vollbild: %s") % tr("an")`); Deutsch muss zeichengleich bleiben.
- Mehrzahl nur, wo der Code schon Einzahl/Mehrzahl unterscheidet. Kontext nur, wenn ein deutsches Wort zwei englische
  braucht (Glossar: „Leben“, „Stufe“). Dezimalkomma über `Sprache.komma(…)`.
- **Kennungen:** Vor dem Anschließen mit Grep prüfen, ob die Zeichenkette verglichen (`==`, `!=`, `match`, `in`,
  `.has(`, `.find(`), als Schlüssel benutzt, gespeichert oder an `Online` übergeben wird. Dann vor dem Übersetzen
  vergleichen und nur die Ausgabe übersetzen.
- Nicht anschließen: Kennungen, Pfade, Knoten- und Signalnamen, `print`/`push_error`/`assert`, Texte in `werkzeuge/`
  und `scripts/labor/`, die nur in Berichten stehen. Bewusst unübersetzter Anzeigetext (Sprachname, Eigenname) bekommt
  am Zeilenende den Kommentar `# sprache: fest`, dann zählt ihn die Prüfung nicht als „nackt“.
- Felder, die Spielereingaben zeigen (Namen), bekommen `auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED`.

**Werkzeuge** (`werkzeuge/sprache/`, Befehle zum Kopieren: `werkzeuge/sprache/LIESMICH_WERKZEUGE.md`)
- `sprachpruefung.gd [Block]`: Schlüssel im Code gegen die PO-Dateien; Fehler (fehlende Übersetzung, Platzhalter,
  doppelte Schlüssel mit verschiedener Übersetzung, verbotene Zeichen) und die Listen „zu breit“, „nackt“,
  „verwaist“. Fehlercode 1 bei Fehlern.
- `sprachtour.gd de|en [Block]`: Stationen in `werkzeuge/sprache/stationen/` öffnen Flächen und schreiben die
  gezeichneten Texte auf. `de`: Vergleich mit `werkzeuge/sprache/referenz/`; `en`: Spürhund für deutsche Reste.
- `sprachtest.gd`: Umschalten, Kontext, Mehrzahl, Komma, gespeicherte Wahl, `TD_SPRACHE`, Release-Verhalten.

