extends SceneTree
## Bildfolgen der Schulterfigur (Helden lebendig): je Zustand mehrere Bilder hintereinander.
##   TD_OFFLINE=1 godot --path . -s werkzeuge/heldlebendigfenster.gd -- <ordner> [held]
## Nacheinander: Stehen, Laufen, Geste im Laufen, Schuss im Laufen, Sprung mit Landung, seitwärts, rückwärts.
## Die Figur wird von Hand bewegt (wie heldlebendigtest), damit die gemessene Laufphase stimmt.

var spiel: Node
var ordner := "user://heldlebendig"
var held := "brakk"
var warte := 30
var t := -1.0
var slot := -1
var n := 0
const SLOT := 1.6
const FOTOS := [0.35, 0.5, 0.65, 0.8, 0.95]
## [Name, vorwärts, seitwärts (Felder/s), Aktion beim Start]
const PLAN := [
	["stehen", 0.0, 0.0, ""],
	["laufen", 3.0, 0.0, ""],
	["geste_laufen", 3.0, 0.0, "geste"],
	["schuss_laufen", 3.0, 0.0, "feuer"],
	["sprung", 2.0, 0.0, "sprung"],
	["seitwaerts", 0.0, 2.6, ""],
	["rueckwaerts", -2.0, 0.0, ""],
	["treffer", 0.0, 0.0, "treffer"],
	["rolle", 2.0, 0.0, "rolle"],
	["pose_wurf", 0.0, 0.0, "pose:wuerfelwurf"],          # nur Paul (PaulPosen), sonst steht die Figur
	["pose_aufstellen", 0.0, 0.0, "pose:bannkreis"],
	["pose_himmel", 0.0, 0.0, "pose:goldregen"],
	["pose_stoss_laufen", 3.0, 0.0, "pose:schnellfeuer"],
	["pose_selbst", 0.0, 0.0, "pose:zahltag"],
	["pose_automat", 0.0, 0.0, "pose:jackpot"],
]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0] if a.size() > 0 else ordner
	held = a[1] if a.size() > 1 else held
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Engine.max_fps = 30
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	Werte.setze_anfuehrer(held)
	Profil.setze_einstellung("perspektive_" + held, "schulter")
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
	if ego.landet() and t < 20.0:
		t = maxf(t, 0.0) + dt
		return false
	if t < 0.0:
		t = 0.0
	t += dt
	if t < 3.0:
		return false
	ego.brakk.leben = ego.brakk.max_leben
	if not has_meta("t0"):
		set_meta("t0", t)
	var i := int((t - float(get_meta("t0"))) / SLOT)
	if i >= PLAN.size():
		print("HELD LEBENDIG fertig: %d Bilder" % n)
		quit(0)
		return false
	var p: Array = PLAN[i]
	var im := t - float(get_meta("t0")) - i * SLOT
	ego.gier = PI / 2.0
	ego.nick = -0.3
	for c: Node in spiel.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false   # nur die Figur zählt
	var s: HeldSchulter = ego.schulter
	if i != slot:
		slot = i
		ego._setze_fuss(spiel.karte.mitte(spiel.karte.zelle_bei(ego._fuss2d())))
		s.aktion_aus()
		s._feuer = ""   # die Zielpose des Schuss-Abschnitts nicht mitnehmen
		match str(p[3]):
			"geste":
				s.aktion("geste" if s._streifen.has("geste_n") else ("wurf" if s._streifen.has("wurf_n") else "schuss"), 1.2)
			"treffer":
				s.treffer()
			"rolle":
				s.aktion("rolle", 0.6)
			var x when str(x).begins_with("pose:"):
				var spell := str(x).substr(5)
				PaulPosen.zeige(ego, spell, PaulZauber.element_von(spell), 1.2)
			"sprung":
				ego.steig = 6.0
				ego.hoehe = ego._boden() + 0.01
	if str(p[3]) == "feuer" and int(im / 0.2) != int((im - dt) / 0.2):
		if s._streifen.has("schuss_n"):
			s.schuss()
		elif s._streifen.has("wurf_n"):
			s.aktion_sanft("wurf", 0.35)
	# hin und zurück über eine Strecke, damit die Figur auf freiem Feld bleibt
	var richtung := 1.0 if int(im / 0.8) % 2 == 0 else -1.0
	var weg := (ego._vorne() * float(p[1]) + ego._rechts() * float(p[2])) * richtung * dt * Werte.ZELLE
	ego._setze_fuss(ego._fuss2d() + Vector2(weg.x, weg.z))
	ego._geht = absf(float(p[1])) + absf(float(p[2])) > 0.0
	ego._seit = signf(float(p[2])) * richtung
	for f: float in FOTOS:
		if im >= f and im - dt < f:
			root.get_texture().get_image().save_png("%s/%02d_%s_%02d.png" % [ordner, i, str(p[0]), int(f * 100)])
			print("HL Bild %s %.2f %s/%d art %s geteilt %s" % [p[0], f, s._anim, s._bild.frame, s.get("art"), s.get("geteilt")])
			n += 1
	return false
