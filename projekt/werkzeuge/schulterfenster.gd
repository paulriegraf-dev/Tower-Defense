extends SceneTree
## Bilder von Brakk in der Schulterperspektive (HeldSchulter, Bildsatz brakk_tp).
##   TD_OFFLINE=1 godot --path . -s werkzeuge/schulterfenster.gd -- <ordner>
## Nacheinander: Stehen, Schuss (Dauerfeuer auf einen Gegner), Ladestrahl (halten, dann feuern), Treppe, Rolle, Laufen.

var spiel: Node
var ordner := "user://schulter"
var warte := 30
var t := -1.0
var n := 0
var slot := -1
var g: Gegner = null
const SLOT := 2.0
## [Name, Taste (gehalten), Foto nach … s, Taste loslassen nach … s, laufen]
const PLAN := [
	["stehen", "", 0.8, 0.0, false],
	["schuss", "links", 0.5, 1.5, false],
	["lade_halten", "rechts", 1.2, 1.5, false],
	["lade_feuer", "rechts", 0.05, 0.0, false],
	["treppe", "E", 0.3, 0.0, false],
	["rolle", "shift", 0.12, 0.0, false],
	["laufen", "", 0.6, 0.0, true],
]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0] if a.size() > 0 else ordner
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Engine.max_fps = 30
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	Werte.setze_anfuehrer("brakk")
	Profil.setze_einstellung("perspektive_brakk", "schulter")
	BrakkTutorial.erzwingen = false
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
	var ego: EgoModus = spiel.ego
	if ego == null:
		return false
	if spiel.tutorial is BrakkTutorial:
		(spiel.tutorial as BrakkTutorial).queue_free()
		spiel.tutorial = null
	if t < 0.0:
		t = 0.0
	t += dt
	if t < 6.0:
		return false
	ego.brakk.fortschritt.stufe = 10
	ego.brakk.leben = ego.brakk.max_leben
	if g == null:
		ego.gier = PI / 2.0
		ego.nick = -0.12
		g = Gegner.new()
		spiel.figuren.add_child(g)
		g.start(spiel, spiel.karte, "hund", 1.0, spiel.karte.zelle_bei(ego._fuss2d()), spiel.karte.erstes_ziel())
		spiel.gegner.append(g)
		g.position = ego._fuss2d() + Vector2(-4.0 * Werte.ZELLE, 0.0)
		g.set_process(false)
		g.set_physics_process(false)
		g.max_leben = 1e9
		g.leben = 1e9
	var i := int((t - 6.0) / SLOT)
	if i >= PLAN.size():
		print("SCHULTER fertig: %d Bilder" % n)
		quit(0)
		return false
	var p: Array = PLAN[i]
	var im := t - 6.0 - i * SLOT
	ego.gier = PI / 2.0
	ego.nick = -0.12
	ego._lanze_rest = 0.0
	ego._tumble_rest = 0.0
	ego._treppe_rest = 0.0
	ego._gesperrt = [0.0, 0.0]
	if i != slot:
		slot = i
		if str(p[1]) != "":
			ego._aktion(str(p[1]), true)
			if str(p[0]) == "lade_feuer":
				ego._lanze = EgoModus.LANZE_LADEN
				ego._aktion("rechts", false)
			elif float(p[3]) <= 0.0:
				ego._aktion(str(p[1]), false)
	if float(p[3]) > 0.0 and im >= float(p[3]) and str(p[1]) != "" and str(p[0]) != "lade_halten":
		ego._aktion(str(p[1]), false)
	ego._geht = bool(p[4])
	ego._seit = 1.0 if bool(p[4]) else 0.0
	if i == n and im > float(p[2]):
		root.get_texture().get_image().save_png("%s/%02d_%s.png" % [ordner, n, str(p[0])])
		print("SCHULTER Bild ", p[0], " Animation ", ego.schulter._anim, " Bild ", ego.schulter._bild.frame if ego.schulter._bild != null else -1)
		n += 1
	return false
