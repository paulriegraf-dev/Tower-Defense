# Sprachwerkzeuge – Anleitung

Für alle Englisch-Blöcke und die Annahmeprüfung des Hauptchats. Regeln und Aufbau: `LIESMICH.md` → „Sprache“,
`sprache/FAHRPLAN.md` Abschnitt 6.

## Vorbereiten (PowerShell, im Projektordner bzw. Worktree)

Jede Sitzung nutzt einen eigenen Benutzerordner (`APPDATA` im eigenen Scratchpad), sonst überschreiben sich Tests
und Pauls Spielstände. Die Zeilen unten einmal je Terminal setzen; `<Scratchpad>` durch den eigenen Ordner ersetzen.

```powershell
$env:APPDATA = "<Scratchpad>\appdata"; $godot = "C:\Users\pauli\Documents\asperite\Godot engine\Godot_v4.7.2-stable_win64_console.exe"
```

Sprache in Tests: Läuft Godot mit `-s`/`--script` und ist im (frischen) Benutzerordner keine Sprache gespeichert,
gilt Deutsch, auch auf einem englischen Windows. Englisch für einen Testlauf mit `$env:TD_SPRACHE = "en"`.

Im neuen Worktree einmal importieren (auch nach einer neuen `class_name`):

```powershell
& $godot --headless --path . --import
```

## Sprachprüfung

Ganzes Projekt, Ergebnis in eine Datei (die Listen sind lang):

```powershell
& $godot --headless --path . -s werkzeuge/sprache/sprachpruefung.gd > sprachpruefung.txt; "Fehlercode $LASTEXITCODE"
```

Nur ein Block (B1 … B10, Dateien aus `sprache/ZUTEILUNG.md`):

```powershell
& $godot --headless --path . -s werkzeuge/sprache/sprachpruefung.gd -- B3 > sprachpruefung_B3.txt; "Fehlercode $LASTEXITCODE"
```

- Fehlercode 0 = keine Fehler, 1 = Fehler, 2 = falscher Aufruf. Am Ende stehen `ZUSAMMEN: …` und `ERGEBNIS: OK|FEHLER`.
- **FEHLER:** Schlüssel ohne Übersetzung (in irgendeiner PO-Datei) · Platzhalter ungleich (`%d`, `%s`, `%.1f`, `%%`,
  `{name}`, Zeilenumbrüche in Art, Zahl und Reihenfolge) · gleicher Schlüssel in zwei PO-Dateien mit verschiedener
  Übersetzung · verbotene Zeichen im Englischen (`— & ” “ „ ‘ ’ < > # @ €`; `[` `]` nur so oft wie im Deutschen) ·
  kaputte PO-Datei oder fehlender Kopf.
- **ZU BREIT:** Englisch ist in VT323 oder in der Holo-Schrift breiter als Deutsch (gemessen mit `Stil.breite`, 1080p).
- **NACKT:** Zeichenketten, die wie Anzeigetext aussehen (Leerzeichen, Umlaut, großer Anfangsbuchstabe) und nicht
  angeschlossen sind; „Baustein in tr“ = Teil eines zusammengesetzten tr()-Arguments (`tr("a" + x)`). Vergleiche
  (`==`, `!=`, `in`, `match`-Muster), Dictionary-Schlüssel und Argumente von `print`, `load`, `get_value` usw. zählen
  nicht. Bewusst unübersetzt: Kommentar `# sprache: fest` am Zeilenende.
- **VERWAIST:** PO-Einträge des Blocks, deren deutscher Text nirgends mehr als Zeichenkette im Code oder in
  `karten/*.json` steht.
- Als Schlüssel zählen: erstes Argument von `tr`, `tr_n`, `Sprache.t`, `Sprache.tn`, `TranslationServer.translate`,
  `translate_plural` und von Hilfsfunktionen, die nur weiterreichen (`tr_static`, `_tx`, `tr_`, `tr_s` …; werden
  selbst erkannt); Tabellentexte nach `"name":`, `"text":`, `"kurz":`, `"titel":` … (Liste `TABELLEN_SCHLUESSEL` in
  `sprachdaten.gd`); `name`, `beschreibung`, `ansage`, `einfuehrung` aus `karten/*.json` (Block B4).
- Kontext: `tr("Leben", "spieler")` wird als `spieler|Leben` geführt und braucht `msgctxt "spieler"` in der PO-Datei.

## Sprachtour

Deutsch-Vergleich (alle Stationen bzw. nur die eines Blocks oder eine Station):

```powershell
& $godot --headless --path . -s werkzeuge/sprache/sprachtour.gd -- de B3; "Fehlercode $LASTEXITCODE"
```

Deutsche Referenz aufnehmen – **bevor** im Block eine Zeile geändert ist:

```powershell
& $godot --headless --path . -s werkzeuge/sprache/sprachtour.gd -- de B3 --referenz
```

Deutsch-Spürhund auf Englisch:

```powershell
& $godot --headless --path . -s werkzeuge/sprache/sprachtour.gd -- en B3; "Fehlercode $LASTEXITCODE"
```

Bilder im Fenster (rechter Bildschirm, ohne Fokus; immer mit `TD_OFFLINE=1`, nie `TD_ONLINE`):

```powershell
$env:TD_OFFLINE = "1"; & $godot --path . -s werkzeuge/sprache/sprachtour.gd -- en B3 --ordner "<Scratchpad>\tourbilder"
```

- Textlisten (und im Fenster Bilder) gehen nach `--ordner`, sonst nach `user://sprachtour/` (also unter `APPDATA`).
- Der Deutsch-Vergleich gilt **headless**. Im Fenster zeigt das Spiel zusätzlich den Hinweis „[F11] Vollbild – im
  Fenster wird es eng“; der Fensterlauf ist für die Bilder da.
- Die Tour setzt selbst: `TD_SPRACHE`, `TD_OFFLINE=1`, Karte PaulLand, Grafik HD-2D, festen Zufall (4242), ein
  festes Profil im Speicher (Name „Tester“, alles frei, wird nicht geschrieben), feste Einstellungen (Musik 40 %,
  Geräusche 80 %, kein Vollbild). `user://einstellungen.cfg` wird am Ende wiederhergestellt.
- Spürhund meldet: Umlaut/ß · Text ist ein Schlüssel aus dem Code ohne englische Übersetzung · deutsche Füllwörter
  (der, die, das, und, nicht, mit, für, auf, ist, wird, eine …). Eigennamen aus Glossar Abschnitt 2 zählen nicht.
  Kurze deutsche Wörter ohne Umlaut, die nicht selbst Schlüssel sind (z. B. „Musik“ aus `"Musik: " + …`), findet er
  nicht – dafür die Bilder ansehen.

### Eine Station schreiben

Datei `werkzeuge/sprache/stationen/<Block>_<name>.gd`, Muster: `B1_startmenue.gd`, `B1_sandbox_hud.gd`.

```gdscript
extends RefCounted
## Station B3: Pausenmenü.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	var spiel := tour.spiel_starten("normal")   # oder "sandbox", "brakk" … (main.naechster_start)
	await tour.warte(3.0)                      # echte Sekunden; hebt die Pause ohne Fokus auf
	tour.ignoriere("^\\d+:\\d\\d$")            # Zeilen mit Uhrzeit, Zufall … aussortieren (RegEx)
	spiel.get("_hud").call("pause_an")
	await tour.warte(1.0)
	await tour.aufnehmen("pause")              # Überschrift in der Textliste, im Fenster Bildname
```

- Aufgenommen wird, was `Stil.schreibe/absatz` zeichnet, dazu sichtbare `Button`/`Label` (übersetzt wie angezeigt)
  und `RichTextLabel`. Was mit eigenem `draw_string` gezeichnet wird, fehlt in der Liste – im Bild prüfen.
- Nach jeder Station räumt die Tour alle Knoten unter `root` ab.

## Sprachtest

```powershell
& $godot --headless --path . -s werkzeuge/sprache/sprachtest.gd; "Fehlercode $LASTEXITCODE"
```

Prüft Umschalten de → en → de (auch, dass bei Deutsch keine Übersetzung im `TranslationServer` ist), Knöpfe,
Kontext, Mehrzahl (mit `werkzeuge/sprache/testdaten/mehrzahl.po`), `Sprache.komma`, gespeicherte Wahl und erste Wahl
nach Systemsprache, `TD_SPRACHE`, `SPRACHWAHL_FREI = false` ohne Debug (Eintrag im Startmenü wie vorher, nichts
gespeichert) und das Fehlt-Protokoll. Letzte Zeile: `ERGEBNIS: … GRÜN|ROT`.

Bekannt: headless meldet Godot beim Anlegen des Startmenüs viermal `custom_samplers … shader_compiler.cpp` (Bühne,
Dummy-Grafik). Das ist kein Fehler des Tests.

## Fehlt-Protokoll (für echte Partien auf Englisch, Block B10)

Im eigenen Prüfskript nach dem Start `Sprache.fehlt_mitschreiben()` aufrufen und am Ende `Sprache.fehlt()` ausgeben:
alle Texte, die auf Englisch ohne Übersetzung durch `tr()`/`Sprache.t()` gingen (mit Kontext als `kontext|text`).
Knöpfe und Labels schlagen ihren schon übersetzten Text noch einmal nach; solche englischen Zeilen tauchen dort auch auf.
