## Web-Version veröffentlichen (nur Hauptchat, auf Pauls Wort)
- Vorher muss `werkzeuge/sprache/sprachpruefung.gd` über das ganze Projekt ohne Fehler laufen (Abschnitt „Sprache“).
- `Werte.VERSION` um 1 hochzählen (intern, u. a. Name des Umland-Caches) und `Werte.VERSION_NAME` setzen – der Name steht unten im Startmenü (seit 10.12.: „Patch 1.1“).
- Export: `godot --headless --path . --export-release "Web" ../td-web/spiel/index.html` (seit 10.12. liegt das Spiel im Ordner `spiel/`; die `index.html` oben im Repo `td-web` leitet nur weiter, `entwicklung/` ist die alte Adresse).
- `td-web/projekt/` leeren und mit `git archive HEAD` neu füllen, README (Stand, „Neu in …“) und bei Bedarf die Bilder in `td-web/.github/bilder/` auffrischen, dann `td-web` committen und pushen.
- itch.io aktualisiert sich nicht mit: Den Inhalt von `td-web/spiel/` (`index.html` im Wurzelordner) als `pauls-td-battler-web-<VERSION>.zip` nach `Claude outputs/itch/paket_itch/1_spiel/` packen, die alte ZIP dort entfernen und Paul Bescheid geben. Er lädt sie selbst bei itch hoch.
