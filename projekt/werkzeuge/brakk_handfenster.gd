extends SceneTree
## 1.12. (Block G): Fenster-Werkzeug für Bilder und GIF-Einzelbilder aus der Ego-Sicht (Hände, Waffen, Effekte).
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/brakk_handfenster.gd -- <szene> <ordner> [konsole|haende] [720|1080]
##
## Rechter Bildschirm, ohne Fokus, Maus frei. Brakk Stufe 9 mit fünf Ringen. Speichert je Bild eine PNG
## (<ordner>/<szene>_0000.png …), daraus macht ffmpeg das GIF. Szenen: hand, wechsel, laufen, sprint, sprung,
## feuer, ladestrahl, hitze, klinge, saeule, treppe, schuss3d. Schreibt nicht ins Profil (Einstellungen nur im Speicher).

var spiel: Node
var ego: EgoModus
var szene := "hand"
var ordner := "user://handfenster"
var hud := "konsole"
var hoehe := 720
var warte := 30
var t := -1.0
var n := 0
var dauer := 4.0
var _schritt := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		szene = a[0]
	if a.size() >= 2:
		ordner = a[1]
	if a.size() >= 3:
		hud = a[2]
	if a.size() >= 4:
		hoehe = int(a[3])
	if a.size() >= 5:
		BrakkSymbole.wahl = a[4]   # Symbolsatz "eckig" oder "rund"
	if a.size() >= 6:
		BrakkFx.sheets_an = a[5] != "aus"   # G4b: "aus" = Code-Effekte (vorher)
	if a.size() >= 7:
		BrakkRinge.test_ohne_namen = a[6] == "ohne_namen"   # G7: Ringleiste ohne Namen (Blickprüfung)
	DirAccess.make_dir_recursive_absolute(ordner)
	var breite := 1920 if hoehe >= 1080 else 1280
	DisplayServer.window_set_size(Vector2i(breite, hoehe))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	BrakkTutorial.erzwingen = false
	Werte.setze_anfuehrer("brakk")
	Werte.brakk_hud = hud
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null:
			return false
		if ego.anzeige._briefing != null:
			ego.anzeige._briefing_los()
		warte = 70   # Einflug abwarten
		_vorbereiten()
		return false
	if t < 0.0:
		t = 0.0
	t += dt
	var k: Kommandant = spiel.kommandant
	k.leben = k.max_leben
	_szene(dt)
	var img := root.get_texture().get_image()
	img.save_png("%s/%s_%04d.png" % [ordner, szene, n])
	n += 1
	if t >= dauer:
		print("FENSTER %s fertig: %d Bilder" % [szene, n])
		quit(0)
	return false


func _vorbereiten() -> void:
	for nd: Node in root.find_children("*", "", true, false):
		if nd is BrakkTutorial:
			(nd as BrakkTutorial)._ablehnen()   # Angebot „Übungsgelände“ weg (Profil liegt im Test-APPDATA)
	var f := ego.brakk.fortschritt
	f.stufe = 9
	f.alle_frei = true
	f.ringe.clear()
	for r: String in ["durchschuss", "laser", "feuerteam", "plasmagel", "bollwerk"]:
		f.ringe.append(r)
		f.ring_stufen[r] = 2
	f.gewaehlt = 0
	if szene in ["treppe3d", "anker"]:
		# ein Erdwall drei Felder vor Brakk, der Blick leicht darauf
		var v := Vector2(ego._vorne().x, ego._vorne().z).normalized()
		for k in [3, 4]:
			for q in [-1, 0, 1]:
				var z: Vector2i = spiel.karte.zelle_bei(ego._fuss2d() + v * Werte.ZELLE * k + Vector2(-v.y, v.x) * Werte.ZELLE * q)
				spiel.baue(z, Karte.WALL)
		ego.nick = -0.12
	if szene in ["schuss3d", "ladestrahl"]:
		# G4b: Mauer fünf Felder vor Brakk – Funken an der Wand, Strahlende sichtbar
		var v2 := Vector2(ego._vorne().x, ego._vorne().z).normalized()
		for q in [-2, -1, 0, 1, 2]:
			var z2: Vector2i = spiel.karte.zelle_bei(ego._fuss2d() + v2 * Werte.ZELLE * 5 + Vector2(-v2.y, v2.x) * Werte.ZELLE * q)
			spiel.baue(z2, Karte.WALL)
		ego.nick = -0.06
	if szene == "zeitlupe":
		f.gewaehlt = 1   # Glutstrahlring: Zeitlupe ohne Klinge
	ego.brakk.max_leben = maxf(ego.brakk.max_leben, 300.0)
	spiel.budget = 5000
	match szene:
		"hand", "wechsel", "treppe", "saeule":
			dauer = 6.0
		"laufen", "sprint", "tumble":
			dauer = 3.0
		"sprung", "hitze":
			dauer = 3.5
		"leiste", "terminal", "uebersicht":
			dauer = 1.5
		"anker", "zeitlupe", "treffer":
			dauer = 4.0
		"feuer", "ladestrahl", "klinge", "schuss3d", "treppe3d":
			dauer = 4.0


func _taste(k: Key, an: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = an
	Input.parse_input_event(e)


## Ablauf je Szene (t = Sekunden seit Beginn).
func _szene(dt: float) -> void:
	match szene:
		"hand":
			# Zustände des Handschuhs nacheinander: Ruhe, Bauvorschau, Treppe, Faust, Wechsel
			ego._hand_zeigen = 1.0
			var z := int(t / 1.2)
			ego.hand.zwang = mini(z, 4)
		"wechsel":
			ego._hand_zeigen = 1.0
			if t > 0.5 and _schritt == 0:
				_schritt = 1
				ego.ringwerk._ring_waehlen(1)
			if t > 2.5 and _schritt == 1:
				_schritt = 2
				ego.ringwerk._ring_waehlen(1)
			if t > 4.5 and _schritt == 2:
				_schritt = 3
				ego.ringwerk._ring_waehlen(1)
		"laufen", "sprint":
			_taste(KEY_W, t < dauer - 0.2)
			_taste(KEY_D, szene == "sprint" and fmod(t, 1.2) < 0.6)
			if szene == "sprint":
				ego._schwung = 1.0   # Nachschwung (Brakk sprintet nur nach der Rolle)
		"sprung":
			_taste(KEY_W, true)
			if (t > 0.3 and _schritt == 0) or (t > 1.9 and _schritt == 1):
				_schritt += 1
				ego._aktion("leertaste", true)
				ego._aktion("leertaste", false)
		"tumble":
			if (t > 0.4 and _schritt == 0) or (t > 1.8 and _schritt == 1):
				_schritt += 1
				ego._tumble_rest = 0.0
				ego._aktion("shift", true)
				ego._aktion("shift", false)
		"feuer":
			ego._feuer = true
		"ladestrahl":
			if t > 0.3 and _schritt == 0:
				_schritt = 1
				ego._lanze_taste(true)
			if t > 2.6 and _schritt == 1:
				_schritt = 2
				ego._lanze_taste(false)
		"hitze":
			if t < 0.1:
				ego._hitze = [0.85, 0.85]
			ego._feuer = true
		"saeule":
			if t > 0.3 and _schritt == 0:
				_schritt = 1
				ego.saeule._saeule_x()
			if t > 2.0 and _schritt == 1:
				_schritt = 2
				ego.saeule._saeule_bestaetigen()
		"klinge":
			if t > 0.3 and _schritt == 0:
				_schritt = 1
				ego.saeule._zeitlupe_rest = 0.0
				ego.saeule._zeitlupe_start()
			ego._feuer = t > 1.4
		"treppe":
			ego.hand.zwang = BrakkHandbild.TREPPE
			ego._hand_zeigen = 1.0
		"treppe3d":
			if t > 0.4 and _schritt == 0:
				_schritt = 1
				ego._aktion("E", true)
				ego._aktion("E", false)
		"anker":
			if t > 0.4 and _schritt == 0:
				_schritt = 1
				ego._aktion("Q", true)
				ego._aktion("Q", false)
		"zeitlupe":
			if t > 0.3 and _schritt == 0:
				_schritt = 1
				ego.saeule._zeitlupe_rest = 0.0
				ego.saeule._zeitlupe_start()
			ego._feuer = t > 1.0
		"treffer":
			if fmod(t, 0.9) < dt:
				ego._treffer_von.append([randf() * TAU, 1.2])
				ego._treffer_rot = 0.6
		"terminal":
			if _schritt == 0:
				_schritt = 1
				ego.ringwerk._terminal_auf()   # G7: Lichtterminal (Finger und Kaufliste)
		"uebersicht":
			var lex: Control = spiel.get("_lexikon")
			if _schritt == 0:
				_schritt = 1
				lex.umschalten()
			elif _schritt == 1 and t > 0.3:
				_schritt = 2
				lex.set("_reiter", 8)   # G7: Reiter „Ringe“ – Karten mit den Ringbildern
				lex.queue_redraw()
		"schuss3d":
			ego._feuer = true
			if fmod(t, 0.45) < dt:
				# G4b: Gegner-Einschlag (wie _treffer_gefuehl) neben der Schusslinie
				var p := ego.hd.kamera.global_position + ego._blick() * 3.5 + ego._rechts() * randf_range(-0.8, 0.8) + Vector3(0, randf_range(-0.3, 0.2), 0)
				ego._funke(p, 0.16 if randf() < 0.3 else 0.1)
