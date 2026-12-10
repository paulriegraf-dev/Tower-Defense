extends SceneTree
## Sprachtour (Fahrplan Abschnitt 6.2): öffnet Flächen des Spiels über Stationen und schreibt alle gezeichneten Texte
## (Stil.protokoll, dazu sichtbare Knöpfe und Labels) je Station in eine Textdatei; im Fenster zusätzlich Bilder.
##
##   godot --headless --path . -s werkzeuge/sprache/sprachtour.gd -- de|en [B3|<station>] [--referenz] [--ordner <pfad>]
##
##   de             Deutsch-Vergleich: jede Station muss gleich ihrer Referenz in werkzeuge/sprache/referenz/ sein
##   de --referenz  schreibt die deutsche Referenz neu (vor dem Anschließen!)
##   en             Deutsch-Spürhund: meldet jeden gezeichneten Text, der noch deutsch ist
##   B3 / Name      nur die Stationen dieses Blocks bzw. diese eine Station (Dateiname ohne .gd)
##   --ordner       wohin Textlisten und Bilder gehen (Standard user://sprachtour)
##
## Stationen liegen in werkzeuge/sprache/stationen/<block>_<name>.gd (extends RefCounted, func ablauf(tour) mit await,
## Muster: B1_startmenue.gd, B1_sandbox_hud.gd). Die Tour setzt ein festes Profil (alles frei, Name „Tester“), feste
## Einstellungen und festen Zufall; user://einstellungen.cfg wird am Ende wiederhergestellt. Immer mit eigenem
## APPDATA-Ordner laufen lassen, im Fenster mit TD_OFFLINE=1. Endet mit Fehlercode 1 bei Abweichung oder Fund.

const D := preload("res://werkzeuge/sprache/sprachdaten.gd")
const Stil := preload("res://scripts/ui/ui_stil.gd")
const STATIONEN := "res://werkzeuge/sprache/stationen"
const REFERENZ := "res://werkzeuge/sprache/referenz"

## Deutsche Füllwörter für den Spürhund (ganze Wörter, ohne Rücksicht auf Groß/klein; keine englischen Doppelgänger
## wie „an“, „in“, „so“, „will“).
const FUELLWOERTER := ["der", "die", "das", "und", "nicht", "mit", "für", "auf", "ist", "wird", "werden", "eine", "einen",
	"einem", "einer", "ein", "dem", "den", "des", "zu", "zum", "zur", "im", "von", "bei", "oder", "auch", "noch", "nur",
	"sich", "wie", "wenn", "dann", "als", "nach", "über", "unter", "kein", "keine", "du", "dein", "deine", "dich", "dir",
	"sind", "hat", "kann", "alle", "jetzt", "schon", "mehr", "sie", "er", "aus", "ab", "bis", "gegen", "durch"]

var sprache := "de"
var nur := ""
var referenz_schreiben := false
var ordner := "user://sprachtour"
var spiel: Node = null            # von spiel_starten()
var pause_lassen := false         # true: warte() hebt eine Pause nicht auf (Station zeigt das Pausenmenü)

var _zeilen: PackedStringArray = []
var _station := ""
var _ignorieren: Array[RegEx] = []
var _fehler := 0
var _bilder := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		var x := a[i]
		if x == "de" or x == "en":
			sprache = x
		elif x == "--referenz":
			referenz_schreiben = true
		elif x == "--ordner" and i + 1 < a.size():
			i += 1
			ordner = a[i]
		else:
			nur = x
		i += 1
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1920, 1080)   # headless ist das Fenster 64×64
	else:   # wie die anderen Bildwerkzeuge: rechter Bildschirm, ohne Fokus
		Werte.vollbild = false
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		DisplayServer.window_set_position(Vector2i(1920, 0))
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		Engine.max_fps = 30
	_starte.call_deferred()


func _starte() -> void:
	var code: Variant = await _alles()
	quit(code if code is int else 1)   # Laufzeitfehler zählen als Fehler


func _alles() -> int:
	if referenz_schreiben and sprache != "de":
		printerr("--referenz nur mit de")
		return 2
	DirAccess.make_dir_recursive_absolute(ordner)
	var cfg_alt := FileAccess.get_file_as_string(Werte.EINSTELLUNGEN) if FileAccess.file_exists(Werte.EINSTELLUNGEN) else ""
	_feste_umgebung()
	var stationen := _stationen()
	if stationen.is_empty():
		printerr("Keine Station gefunden (%s)" % nur)
		return 2
	var pruefer := _Spuerhund.new() if sprache == "en" else null
	for pfad in stationen:
		_station = pfad.get_file().get_basename()
		_zeilen = []
		_ignorieren = []
		print("Station %s (%s)" % [_station, sprache])
		var st: Object = (load(pfad) as GDScript).new()
		await st.call("ablauf", self)
		await _aufraeumen()
		var datei := ordner.path_join("%s_%s.txt" % [_station, sprache])
		_schreibe(datei, _zeilen)
		print("  %d Zeilen → %s" % [_zeilen.size(), ProjectSettings.globalize_path(datei)])
		if sprache == "en":
			_spuerhund(pruefer)
		elif referenz_schreiben:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REFERENZ))
			_schreibe(ProjectSettings.globalize_path(REFERENZ.path_join(_station + ".txt")), _zeilen)
			print("  Referenz geschrieben")
		else:
			_vergleiche()
	_schreibe_cfg_zurueck(cfg_alt)
	print("")
	print("ERGEBNIS: %s – %d Stationen, %d %s" % ["GRÜN" if _fehler == 0 else "ROT", stationen.size(), _fehler,
		"Funde des Spürhunds" if sprache == "en" else "Abweichungen"])
	return 0 if _fehler == 0 else 1


# ------------------------------------------------------------------ für die Stationen

## Wartet echte Sekunden (Menüs blenden nach Uhrzeit ein). Pausiert das Spiel ohne Fokus, wird die Pause aufgehoben
## (außer mit `pause_lassen`).
func warte(sekunden: float) -> void:
	var bis := Time.get_ticks_msec() + int(sekunden * 1000.0)
	while Time.get_ticks_msec() < bis:
		await process_frame
		if paused and not pause_lassen and spiel != null and spiel.get("_hud") != null:
			spiel.get("_hud").call("pause_aus")
			paused = false


## Nimmt alle Texte auf, die gerade gezeichnet werden (Teil = Überschrift in der Textliste). Im Fenster auch ein Bild.
func aufnehmen(teil: String) -> void:
	Stil.protokoll = []
	for n: Node in root.find_children("*", "CanvasItem", true, false):
		(n as CanvasItem).queue_redraw()
	for i in 3:
		await process_frame
	var texte := {}
	for p: Array in Stil.protokoll:
		texte[str(p[1])] = true
	Stil.protokoll = null
	for n: Node in root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree():
			continue
		var t := ""
		if c is Button or c is Label:
			t = c.atr(str(c.get("text")))
		elif c is RichTextLabel:
			t = (c as RichTextLabel).get_parsed_text()
		if t.strip_edges() != "":
			texte[t] = true
	var liste := PackedStringArray()
	for t: String in texte:
		var zeile := t.replace("\n", "\\n")
		if _ignorieren.any(func(r: RegEx) -> bool: return r.search(zeile) != null):
			continue
		liste.append(zeile)
	liste.sort()
	_zeilen.append("## " + teil)
	_zeilen.append_array(liste)
	if DisplayServer.get_name() != "headless":
		_bilder += 1
		var bild := ordner.path_join("%s_%s_%s.png" % [_station, teil.validate_filename(), sprache])
		root.get_texture().get_image().save_png(bild)


## Zeilen, auf die `muster` (RegEx) passt, kommen nicht in die Liste (Uhrzeit, Zufall, Bildrate …).
func ignoriere(muster: String) -> void:
	_ignorieren.append(RegEx.create_from_string(muster))


## Startet eine Partie wie main.gd beim Neustart: start = "sandbox", "normal", "brakk" … (main.naechster_start).
func spiel_starten(start: String) -> Node:
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", start)
	Zufall.gewuenscht = 4242   # fester Zufall je Partie (Zufall verbraucht den Wunsch beim Start)
	spiel = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(spiel)
	spiel.set("protokoll_an", false)
	return spiel


# ------------------------------------------------------------------ intern

func _feste_umgebung() -> void:
	OS.set_environment("TD_SPRACHE", sprache)
	OS.set_environment("TD_OFFLINE", "1")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	OS.set_environment("TD_GRAFIK", "hd")
	var c := ConfigFile.new()
	c.load(Werte.EINSTELLUNGEN)
	c.set_value("grafik", "vollbild", false)
	c.set_value("grafik", "modus", "hd")
	c.set_value("ton", "musik_prozent", 40)
	c.set_value("ton", "effekte_prozent", 80)
	c.set_value("brakk", "hud", "konsole")
	c.set_value("karte", "gross", true)
	c.set_value("karte", "name", "paulland")
	c.save(Werte.EINSTELLUNGEN)
	Profil.nur_lesen = true
	Profil._geladen = true
	Profil._d = {"id": "0000000000000000", "name": "Tester", "gefragt": true, "stat": {}, "kills": {},
		"codes": ["allesfrei"], "freischaltung_geprueft": true}
	Zufall.gewuenscht = 4242
	BrakkTutorial.erzwingen = false
	Startmenue._titel_gesehen = true   # ohne Titelbild
	Werte.lade_einstellungen()


func _stationen() -> Array[String]:
	var aus: Array[String] = []
	var dateien := DirAccess.get_files_at(STATIONEN)
	dateien.sort()
	for d in dateien:
		if d.get_extension() != "gd":
			continue
		var name := d.get_basename()
		if nur == "" or name == nur or name.begins_with(nur.to_upper() + "_"):
			aus.append(STATIONEN.path_join(d))
	return aus


func _aufraeumen() -> void:
	for n in root.get_children():
		n.queue_free()
	spiel = null
	pause_lassen = false
	paused = false
	Engine.time_scale = 1.0
	await process_frame
	await process_frame


func _schreibe(pfad: String, zeilen: PackedStringArray) -> void:
	var f := FileAccess.open(pfad, FileAccess.WRITE)
	if f == null:
		printerr("nicht schreibbar: " + pfad)
		_fehler += 1
		return
	f.store_string("\n".join(zeilen) + "\n")
	f.close()


func _schreibe_cfg_zurueck(alt: String) -> void:
	if alt == "":
		DirAccess.remove_absolute(Werte.EINSTELLUNGEN)
		return
	var f := FileAccess.open(Werte.EINSTELLUNGEN, FileAccess.WRITE)
	f.store_string(alt)
	f.close()


func _vergleiche() -> void:
	var pfad := REFERENZ.path_join(_station + ".txt")
	if not FileAccess.file_exists(pfad):
		print("  FEHLER: keine Referenz %s (erst mit --referenz aufnehmen)" % pfad)
		_fehler += 1
		return
	var soll := FileAccess.get_file_as_string(pfad).strip_edges(false, true).split("\n")
	var ist := _zeilen
	if soll == ist:
		print("  gleich wie die Referenz")
		return
	_fehler += 1
	print("  FEHLER: anders als die Referenz")
	var gezeigt := 0
	for z in soll:
		if not ist.has(z):
			print("    - " + z)
			gezeigt += 1
	for z in ist:
		if not soll.has(z):
			print("    + " + z)
			gezeigt += 1
	if gezeigt == 0:
		print("    (gleiche Zeilen, andere Reihenfolge oder Teile)")


func _spuerhund(p: _Spuerhund) -> void:
	var funde := 0
	var teil := ""
	for z in _zeilen:
		if z.begins_with("## "):
			teil = z.substr(3)
			continue
		var grund := p.grund(z.replace("\\n", "\n"))
		if grund != "":
			print("  DEUTSCH  [%s] %s   (%s)" % [teil, z, grund])
			funde += 1
	_fehler += funde
	if funde == 0:
		print("  Spürhund: nichts gefunden")


## Erkennt deutsche Texte: Umlaut oder ß, Text ist ein unübersetzter Schlüssel, oder deutsche Füllwörter.
class _Spuerhund:
	## englische Wörter, die zugleich ein deutscher Schlüssel sind („Tempo“: Kurzname des Tempo Ring)
	const ENGLISCH_GLEICH := ["Tempo"]
	var eigennamen: PackedStringArray
	var uebersetzt := {}      # deutscher Schlüssel -> englischer Text (aus den PO-Dateien)
	var schluessel := {}      # alle Schlüssel im Code
	var woerter := RegEx.create_from_string("[A-Za-zÄÖÜäöüß]+")

	func _init() -> void:
		eigennamen = D.eigennamen()
		var po := D.alle_po()
		for datei: String in po:
			for e: Dictionary in po[datei]["eintraege"]:
				var s: Array = e["str"]
				if not s.is_empty() and str(s[0]) != "":
					uebersetzt[str(e["id"])] = str(s[0])
		var dateien := D.alle_skripte()
		var helfer := D.uebersetzer_namen(dateien)
		for d in dateien:
			for f: Dictionary in D.scanne(d, helfer):
				if str(f["art"]) in ["schluessel", "tabelle"]:
					schluessel[str(f["text"])] = true
		for k: Dictionary in D.karten_texte():
			schluessel[str(k["text"])] = true

	func grund(text: String) -> String:
		if text in ENGLISCH_GLEICH:
			return ""
		var rest := text
		for n in eigennamen:
			rest = rest.replace(n, " ").replace(n.to_upper(), " ")
		if woerter.search(rest) == null:
			return ""   # nur Eigennamen, Zahlen und Zeichen
		if schluessel.has(text) and str(uebersetzt.get(text, "")) != text:
			return "unübersetzter Schlüssel"
		for c in D.UMLAUTE:
			if rest.contains(c):
				return "Umlaut/ß"
		var gefunden := PackedStringArray()
		for m in woerter.search_all(rest):
			var w := m.get_string().to_lower()
			if w in FUELLWOERTER:
				gefunden.append(w)
		if not gefunden.is_empty():
			return "Füllwort: " + ", ".join(gefunden)
		return ""
