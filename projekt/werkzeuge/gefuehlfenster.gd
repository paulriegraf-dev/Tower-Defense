extends SceneTree
## Bildfolgen zum Spielgefühl (zweite Runde): Ego-Fadenkreuz im Stand, im Laufen, im Sprung; Schulter ohne und mit
## Zielen (Zoom). Je Abschnitt drei Bilder.
##   TD_OFFLINE=1 godot --path . -s werkzeuge/gefuehlfenster.gd -- <ordner>

var spiel: Node
var ordner := "user://gefuehl"
var warte := 30
var t := -1.0
var slot := -1
var n := 0
const SLOT := 1.4
const FOTOS := [0.5, 0.8, 1.1]
## [Name, Schulter, laufen, springen, zielen]
const PLAN := [
	["ego_stand", false, false, false, false],
	["ego_laufen", false, true, false, false],
	["ego_sprung", false, false, true, false],
	["schulter_stand", true, false, false, false],
	["schulter_zielen", true, false, false, true],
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
	Profil.setze_einstellung("perspektive_brakk", "ego")
	BrakkTutorial.erzwingen = false
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var h: Variant = spiel.get("_hud")
	if h != null and h.pausiert():
		h.pause_aus()
	if warte > 0:
		warte -= 1
		return false
	var ego: EgoModus = spiel.ego
	if ego == null:
		return false
	if spiel.tutorial is BrakkTutorial:
		(spiel.tutorial as BrakkTutorial).queue_free()
		spiel.tutorial = null
	if ego.landet():
		return false
	t = maxf(t, 0.0) + dt
	var i := int(t / SLOT)
	if i >= PLAN.size():
		print("GEFUEHL fertig: %d Bilder" % n)
		quit(0)
		return false
	var p: Array = PLAN[i]
	var im := t - i * SLOT
	ego.gier = PI / 2.0
	ego.nick = -0.15
	if i != slot:
		slot = i
		if bool(p[1]) != ego.schulter_an():
			ego.schulter.umschalten()
		ego._setze_fuss(spiel.karte.mitte(spiel.karte.zelle_bei(ego._fuss2d())))
		if bool(p[3]):
			ego._aktion("leertaste", true)
	ego._feuer = bool(p[4])
	var richtung := 1.0 if int(im / 0.7) % 2 == 0 else -1.0
	if bool(p[2]):
		ego.gefuehl.v = Vector2(3.0, 0.0)
		var weg := ego._vorne() * 3.0 * richtung * dt * Werte.ZELLE
		ego._setze_fuss(ego._fuss2d() + Vector2(weg.x, weg.z))
		ego._geht = true
	for f: float in FOTOS:
		if im >= f and im - dt < f:
			root.get_texture().get_image().save_png("%s/%02d_%s_%02d.png" % [ordner, i, str(p[0]), int(f * 10)])
			print("GEFUEHL Bild %s %.1f zoom %.1f kreuz %.2f" % [p[0], f, ego.gefuehl.zoom, ego.gefuehl.kreuz_luecke()])
			n += 1
	return false
