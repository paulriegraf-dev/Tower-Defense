extends SceneTree
## Fenster-Werkzeug A5: Bilder der Brakk-Klinge (Ego und Schulter, Armschwung) und des Sonde-7-Schilds in der Ego-Sicht.
##
##   TD_OFFLINE=1 TD_KEIN_MAUSFANG=1 godot --path . -s werkzeuge/a5_fenster.gd -- <klinge|klinge_schulter|schild> <ordner>
##
## Rechter Bildschirm, ohne Fokus. Eigenen APPDATA setzen (CLAUDE.md „Tests mit Godot“).

const ZEITEN := [0.0, 0.035, 0.066, 0.1, 0.14, 0.18, 0.22, 0.3, 0.38]   # Schlagzeit je Bild (fest gehalten)

var spiel: Node
var was := "klinge"
var ordner := "user://a5"
var t := -1.0
var n := 0
var bereit := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	was = a[0] if a.size() > 0 else was
	ordner = a[1] if a.size() > 1 else ordner
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	var held := "sonde7" if was == "schild" else "brakk"
	Werte.setze_anfuehrer(held)
	HeldSchulter.speichere(held, was == "klinge_schulter")
	BrakkLandung._gesehen = 1
	BrakkTutorial.erzwingen = false
	Profil.nur_lesen = true
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [ordner, was, name])


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	var ego: EgoModus = spiel.get("ego")
	if ego == null or ego.landet():
		return false
	if spiel.tutorial is BrakkTutorial:
		(spiel.tutorial as BrakkTutorial).queue_free()
		spiel.tutorial = null
	bereit += 1
	if bereit < 40:
		return false
	ego.nick = -0.05
	if was == "schild":
		var k := ego.kit as EgoSonde
		if t < 0.0:
			t = 0.0
			k._schild()
		t += dt
		if n == 0 and t > 0.15:
			_bild("aufbau")
			n = 1
		elif n == 1 and t > 1.0:
			_bild("steht")
			k._schild_treffer = Time.get_ticks_msec()
			n = 2
		elif n == 2 and t > 1.12:
			_bild("treffer")
			print("A5 schild fertig")
			quit(0)
		return false
	# Klinge: Zeitlupe mit dem Durchschlagring erzwingen, Klinge aufbauen, Schlag
	var rw := ego.ringwerk
	ego.saeule._zeitlupe = 5.0
	rw._zl_ring = "durchschuss"
	rw._klinge_auf = 1.0
	ego._takt = 0.0
	if t < 0.0:
		t = 0.0
		rw._klinge_schlag()
	t += dt
	if was == "klinge_schulter":   # Schulter: der Streifen läuft in Echtzeit, Bilder in festen Abständen
		if t >= 0.05 * float(n + 1):
			_bild("%02d" % n)
			n += 1
		if n >= 9:
			print("A5 %s fertig" % was)
			quit(0)
		return false
	if n >= ZEITEN.size():
		print("A5 %s fertig" % was)
		quit(0)
		return false
	rw._klinge_schlag_t = float(ZEITEN[n])   # Schlag auf diesem Zeitpunkt festhalten, dann aufnehmen
	if t > 0.25:
		_bild("%02d" % n)
		n += 1
		t = 0.0
	return false
