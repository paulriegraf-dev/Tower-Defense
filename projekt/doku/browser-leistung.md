## Browser: Shader vorwärmen, Hänger-Test, Messen

**Vorwärmen** (`scripts/shader_halter.gd`): Jede Material-Kombination bleibt nach dem ersten Einsatz gehalten (Godot
würde ihren Shader sonst freigeben und im Browser bei jedem Effekt neu übersetzen). Der Katalog
`assets/vorwaermen/` (`liste.json`: Datei → `2d`/`3d`/`3dm` = Mehrfach-Mesh/Partikel, dazu `s3d|…`/`l3d|…` =
Merkmale von Sprite3D/Label3D ohne eigenes Material) wird je **Umgebung** einmal vorgewärmt (Nebel, Glühen, Tonwert,
Lichter bestimmen die Shader-Varianten): HD-Ansicht (`hd_ansicht.einrichten`, auch Befehl 24/Bossarena), 2D-Ansicht
(`main._process` beim Anlegen der 2D-Kamera). Je Bild kommen `JE_BILD` Einträge dazu; das Ladebild wartet und
zeigt den Fortschritt (höchstens `VORWAERMEN_MAX`). Startmenü-Bühne und Hangar wärmen nicht vor: ihre Materialien
entstehen alle beim Aufbau, dort gibt es keine späten Effekte. `scripts/vorwaermen_helden.gd` baut nach dem
Ego-Einstieg die Heldenbilder vorab (Waffenbilder, Mündungsblitz-Auswertung der Schulter-Streifen, Pauls Zauberbilder),
eine Aufgabe je Bild.

**Vorwärm-Katalog neu sammeln:** Fenster-Werkzeuge (nicht headless – ohne Fenster entstehen keine 3D-Effekte) in
voller Auflösung mit `TD_KATALOG=1` laufen lassen; neue Einträge landen in `assets/vorwaermen/`. Liste der Läufe:
`brakk_effektfenster` (classic, befehl24, bossarena, uebung), `held_fenster` (sonde7, irrtuermer, alle Szenen),
`paul_schulterfenster`, `schulterfenster`, `turm4_fenster`, `bodeneffekt_fenster`, `muendung_fenster`,
`elitewellenbild`, `bossfenster_test`, `leistungslauf` (alle Szenen), `menuebilder`, `hangarbilder`.

**Hänger-Test** (`scripts/ruckelwaechter.gd`): jedes Fenster-Werkzeug mit `TD_RUCKEL=<protokoll.txt>` starten.
Nach dem Vorwärmen ist jedes Bild über 33 ms ein Fehler; das Protokoll nennt je Fehler die neuen Shader-Merkmale
(= fehlen im Katalog) und die neuen Knoten. Am Ende `RUCKEL OK|FEHL …`. Browser-nah (jede Übersetzung teuer): den
Shader-Cache des Grafiktreibers leeren bzw. unter Linux `MESA_SHADER_CACHE_DISABLE=true`.
(`werkzeuge/haengertest.gd` ist etwas anderes: Gegner, die an einer Mauer hängen.)

**Messen im Browser** (`scripts/web_mess.gd`): Seite mit `?mess`; Direktstart ohne Menü mit
`?mess=<brakktut|brakk|befehl24|bossarena|normal|sandbox|tutorial>&held=<anführer>&ansicht=<hd|neu|klassisch>`
(stellt die Karte um wie das Menü). Konsole: `tdMess("stat")`, `tdMess("halter")`, `tdMess("lauf")`.

**Ein Shader-Objekt je Text** (`ShaderHalter.shader(code)`): Godot übersetzt je Shader-*Objekt*, nicht je Text. Ein
`Shader.new()` mit gleichem Text wie im Katalog wird im Browser noch einmal übersetzt (gemessen: 106 ms statt 4 ms),
das Vorwärmen nützt ihm nichts. Spiel und Ego-Sicht holen ihre Shader deshalb nur über `ShaderHalter.shader()`
(nie den Text eines so geholten Shaders ändern), Katalog-Materialien bekommen vor dem Zeichnen dasselbe Objekt.
`ShaderHalter.doppelte()` meldet gleichen Text in einem zweiten Objekt; der PC-Erst-Einsatz-Test zählt das als FEHL.
Menü (`startmenue`, `menue_buehne`) baut eigene Shader – dort gibt es keine späten Effekte.

**Variante muss passen:** Übersetzt wird je Kombination aus Umgebung und Zeichenart (Nebel, Glühen/Tonwert, Punkt- und
Spotlichter am Objekt, Einzel- oder Mehrfach-Mesh). Die Sparstufe im Browser (`hd_ansicht._sparen_pruefen`) misst
deshalb erst nach Ladebild und Vorwärmen – sonst schaltete sie wegen der langsamen Vorwärm-Bilder das Glühen ab und
keine vorgewärmte Variante passte mehr. Ändert die Ego-Sicht die Umgebung nach dem Vorwärmen (Pauls Spielautomat
bringt ein Punktlicht), wärmt `VorwaermenHelden` noch einmal vor (nur bei neuer Umgebung, noch hinter dem Ladebild).
Die Sparstufe misst erst, wenn der Einstieg ganz fertig ist (`EinstiegBereit`). Schaltet sie später im Spiel das
Glühen ab (Fenster nachträglich groß, langsamer Rechner), wärmt `_sparen_an` den Katalog einmal gebündelt neu vor
(ein kurzes Ruckeln statt eines Hängers bei jeder ersten Fähigkeit). Gibt es Punktlichter, kommt jeder 3D-Eintrag ein
zweites Mal im Schein eines eigenen kleinen Punktlichts dazu (eigene Variante für alles nahe einer Lampe).

**Trockenlauf** (`scripts/trockenlauf.gd`): nach dem Vorwärmen, noch hinter dem Ladebild, zeichnet er die Bilder der
Fähigkeiten einmal wirklich (Schuss, Kugel, Mündung, Treffer-/Wandfunken, Ladestrahl, Strahl, Seil, Lichtbauten als
Kasten/Fläche/Stab mit Kanten, Staub der Schulter-Figur), je zweimal nebeneinander, und spielt jeden Klang einmal stumm
an. Dazu ein Rundumblick der Kamera aus etwas Höhe (je Bild eine Richtung, auch nach oben): so ist alles der Szene
einmal im Bild, auch Himmel und Ferne, die man sonst erst vom Wall aus sieht. Rein bildlich, ohne Wirkung aufs Spiel. Beim Heldenwechsel im Übungsgelände läuft er hinter einer kurzen Blende
(höchstens 2,5 s) erneut. Ladebild und Landung warten über `EinstiegBereit`.

**Browser-Erst-Einsatz-Test** (`werkzeuge/web_ersteinsatz.mjs`, im Spiel `scripts/web_ablauf.gd`): Pflicht vor jeder
Änderung an Effekten, Shadern, Materialien oder Vorwärmen – die PC-Reihe allein reicht nicht (der Grafiktreiber fängt
dort doppelte Übersetzungen ab). Ablauf: Web-Export lokal, dann je Held × Ego/Schulter × Übungsgelände/Classic/Befehl 24
eine frische Seite (frisches Browserprofil, installiertes Chrome, echte Grafikkarte). Das Spiel löst nach dem Ladebild
jede Aktion einmal aus (`?mess=<szene>&held=<held>&ablauf[=schulter]`): Sprung, Doppelsprung vom Boden und vom Wall,
Q und E vor einer Wand, Brücke, X/V/C/R, Schuss auf Boden, Wand und Gegner, Rechtsklick halten, Shift, bei Paul jeder
Zauber. Je Schritt: längstes Bild (Abstand der requestAnimationFrame-Aufrufe), linkProgram-Aufrufe, Textur-Uploads,
Nachweis (neue 3D-Knoten, Höhe). **Bestanden:** nach dem Ladebild 0 linkProgram und kein Bild über 33 ms (bei 60 Hz
ist 33,3 ms ein ausgelassenes Bild und zählt noch).
```
godot --headless --path . --export-release "Web" <ordner>/index.html
npm i playwright-core          # in einem Ordner AUSSERHALB des Projekts
$env:PLAYWRIGHT = "<ordner>\node_modules\playwright-core"
node werkzeuge/web_ersteinsatz.mjs --dir <ordner> [--faelle "brakk ego brakktut,paul schulter brakk"] [--aus erg.json] [--quellen <ordner>]
```
`--quellen` legt je Fall die Quelltexte jeder Übersetzung nach dem Ladebild ab (Defines zeigen die Variante,
`MaterialUniforms` den Shader) und bei Zeitüberschreitung ein Bildschirmfoto. Das Chrome-Fenster öffnet auf dem
rechten Bildschirm (`--x`). Dauer: rund 1 min je Fall.
