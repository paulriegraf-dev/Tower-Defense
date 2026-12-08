extends SceneTree
## 8.12. (Paul): Fenster-Werkzeug für Bilder aus der Ego-Sicht von Sonde 7 und Irrtürmer (wie brakk_handfenster.gd).
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/held_fenster.gd -- <held> <szene> <ordner> [sekunden]
##
## held: sonde7 / irrtuermer. Szenen: ruhe, schrot / sondengewehr / luftschlag (Sonde 7: Rufwaffe), feuer (Linksklick halten – bei Sonde 7 bis ins Nachladen), ring (Mausrad:
## Ringwechsel mit Holo-Ring), hack (Irrtürmer: Rechtsklick auf den PliPlop), wechsel (Brakk → Sonde 7 → Irrtürmer im
## Übungsgelände). Stufe 9, vier Ringe. Speichert je Bild eine PNG (<ordner>/<held>_<szene>_0000.png …).

var spiel: Node
var ego: EgoModus
var held := "sonde7"
var szene := "ruhe"
var ordner := "user://heldfenster"
var warte := 30
var t := -1.0
var n := 0
var dauer := 3.0
var _schritt := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		held = a[0]
	if a.size() >= 2:
		szene = a[1]
	if a.size() >= 3:
		ordner = a[2]
	if a.size() >= 4:
		dauer = float(a[3])
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Engine.max_fps = 30
	BrakkTutorial.erzwingen = false
	BrakkTutorial.direkt = szene in ["wechsel", "terminal"]   # Übungsgelände ohne Frage (wie Startmenü → Tutorial)
	Werte.setze_anfuehrer("brakk" if szene in ["wechsel", "terminal"] else held)
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused and szene not in ["wechsel", "terminal"]:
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
		warte = 70   # Einflug abwarten
		_vorbereiten()
		return false
	if t < 0.0:
		t = 0.0
	t += dt
	var k: Kommandant = spiel.kommandant
	k.leben = k.max_leben
	_szene()
	var img := root.get_texture().get_image()
	img.save_png("%s/%s_%s_%04d.png" % [ordner, held, szene, n])
	n += 1
	if t >= dauer:
		print("FENSTER %s %s fertig: %d Bilder" % [held, szene, n])
		quit(0)
	return false


func _vorbereiten() -> void:
	for nd: Node in root.find_children("*", "", true, false):
		if nd is BrakkTutorial and szene != "wechsel":
			(nd as BrakkTutorial)._ablehnen()
	var f := ego.brakk.fortschritt
	f.stufe = 9
	f.alle_frei = true
	f.ringe.clear()
	f.held_st.clear()
	f.held_bez.clear()
	f.held_runde.clear()
	for r: String in ["durchschuss", "laser", "feuerteam", "plasmagel"]:
		f.ringe.append(r)
		f.ring_stufen[r] = 2
		f.held_st.append(2)
		f.held_bez.append(175)
		f.held_runde.append(1)
	f.gewaehlt = 0
	ego.brakk.max_leben = maxf(ego.brakk.max_leben, 300.0)
	spiel.budget = 5000


func _szene() -> void:
	match szene:
		"feuer":
			ego._feuer = true
			if ego.kit is EgoSonde:
				(ego.kit as EgoSonde)._links = true
		"schrot", "sondengewehr", "luftschlag":
			# Sonde 7: Rufwaffe in der Hand, dann feuern
			if _schritt == 0 and ego.kit is EgoSonde:
				_schritt = 1
				(ego.kit as EgoSonde)._rufe(szene)
			if t > 0.8 and ego.kit is EgoSonde:
				(ego.kit as EgoSonde)._links = fmod(t, 1.0) < 0.15
		"ring":
			if (t > 0.4 and _schritt == 0) or (t > 2.2 and _schritt == 1):
				_schritt += 1
				ego.ringwerk._ring_waehlen(1)
		"hack":
			if t > 0.3 and _schritt == 0 and ego.kit is EgoIrrtuermer:
				_schritt = 1
				var kit := ego.kit as EgoIrrtuermer
				kit._hack_ziel = {"art": "pliplop", "zelle": Karte.KEINE}
				kit._hack = true
		"terminal":
			# Übungsgelände: Ringe-Tafel des Lichtterminals mit „Held üben“, dann Sonde 7
			if t > 4.0 and _schritt == 0:
				_schritt = 1
				ego.ringwerk._terminal_auf()
			if t > 4.8 and _schritt == 1:
				_schritt = 2
				ego.wechsle_anfuehrer("sonde7")
				ego._terminal.queue_redraw()
		"wechsel":
			# Übungsgelände: Lichtterminal-Hilfe auf, unten „Held“ nacheinander Sonde 7, Irrtürmer, zu
			if t > 4.0 and _schritt == 0:
				_schritt = 1
				BrakkHilfe.oeffne(spiel, true)
				print("HILFE offen: ", ego.hilfe != null, " Übung: ", spiel.tutorial)
			if t > 4.6 and _schritt == 1 and ego.hilfe != null:
				_schritt = 2
				ego.hilfe._held("sonde7")
				print("HELD jetzt: ", ego.anfuehrer())
			if t > 5.4 and _schritt == 2 and ego.hilfe != null:
				_schritt = 3
				ego.hilfe._held("irrtuermer")
				print("HELD jetzt: ", ego.anfuehrer())
			if t > 6.2 and _schritt == 3 and ego.hilfe != null:
				_schritt = 4
				ego.hilfe.schliessen()
