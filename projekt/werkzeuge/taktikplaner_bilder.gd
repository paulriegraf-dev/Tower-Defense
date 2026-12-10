extends SceneTree
## 10.12. (Paul: Taktikplaner): Bilder des Taktikplaners (1280×720) – im Szenario-Bauer (Schritt Wellen) und, mit
## einer Verteidigungs-Datei, im Phantom-Angriff.
##   HOME=<leer> xvfb-run godot --path . -s werkzeuge/taktikplaner_bilder.gd -- <Ausgabeordner> [<verteidigung.json>]
var s: Node
var aus := "user://"
var phantom := ""
var t := 0
const PLAN := [
	{"weg": "l", "typen": ["schild", "schild", "hund", "hund", "hund", "hund"], "pause": 0.0, "start": 4.0},
	{"weg": "l", "typen": ["belagerung", "sani"], "pause": 1.0},
	{"weg": "w", "typen": ["hund", "hund", "hund"], "pause": 0.0, "zeit": 14.0},
	{"weg": "l", "typen": ["fahne", "sphaere", "sphaere", "sphaere", "sphaere", "sphaere", "sphaere", "sphaere", "sphaere"], "pause": 0.0, "dicht": true},
	{"weg": "l", "typen": ["hund", "hund", "hund", "hund"], "pause": -1.0, "ausgang": "oben"},
]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		aus = a[0]
	if a.size() > 1:
		phantom = a[1]
		OS.set_environment("TD_PHANTOM", phantom)
		OS.set_environment("TD_OHNE_MENUE", "1")
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Online.gesperrt = true
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "" if phantom != "" else "editor")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)


func _bild(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(aus.path_join(name))
	print("BILD ", name)


func _process(_d: float) -> bool:
	t += 1
	var lb: Laufband = s._laufband
	if phantom != "":
		if t == 90:
			lb.zeige(PLAN.duplicate(true))
			s.phantom_partie.plaene[s.welle] = lb.plan
		if t == 100:
			_bild("tp_phantom_leer.png")
			lb.gewaehlt = 3
			lb._neu()
			root.warp_mouse(Vector2(700, 300))
		if t == 115:
			_bild("tp_phantom_gewaehlt.png")
			quit(0)
		return false
	if t == 60:
		var ed: SzenarioEditor = s.szenario_editor
		ed._reiter = "wellen"
		ed._plaene[ed._runde] = PLAN.duplicate(true)
		ed._zeige_plan()
	if t == 75:
		_bild("tp_editor.png")
		lb.gewaehlt = 0
		lb._neu()
	if t == 90:
		_bild("tp_editor_trupp1.png")
		lb.gewaehlt = 3
		lb._setze_tempo(3.0)
	if t == 105:
		_bild("tp_editor_trupp4_x3.png")
		lb._setze_tempo(2.0)
		quit(0)
	return false
