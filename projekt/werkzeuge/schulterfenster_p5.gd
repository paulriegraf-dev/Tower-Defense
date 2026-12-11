extends SceneTree
## Fensterbilder der Schulterperspektive fÃ¼r Sonde 7, IrrtÃ¼rmer und Brakk (HeldSchulter).
##   TD_OFFLINE=1 godot --path . -s werkzeuge/schulterfenster_p5.gd -- <ordner>
## Je Bild ein Abschnitt von SLOT Sekunden: Held wÃ¤hlen, von hinten, Aktion auslÃ¶sen bzw. halten, Foto nach â€¦ s.

var spiel: Node
var ordner := "user://schulter_p5"
var warte := 30
var t := -1.0
var n := 0
var slot := -1
var gegner_da := false
const SLOT := 2.2
## [Name, Held, Aktion, Foto nach â€¦ s]
const PLAN := [
	["sonde_stehen", "sonde7", "", 0.8],
	["sonde_mp", "sonde7", "mp", 1.2],
	["sonde_schrot", "sonde7", "schrot", 0.2],
	["sonde_schweben", "sonde7", "schweben", 1.0],
	["sonde_schild", "sonde7", "schild", 0.3],
	["irr_stehen", "irrtuermer", "", 0.8],
	["irr_schuss", "irrtuermer", "schuss", 0.9],
	["irr_hack", "irrtuermer", "hack", 0.6],
	["irr_ueberladen", "irrtuermer", "ueberladen", 0.35],
	["irr_geste", "irrtuermer", "geste", 0.35],
	["brakk_dauerfeuer", "brakk", "dauerfeuer", 1.2],
]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0] if a.size() > 0 else ordner
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Engine.max_fps = 30
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	Werte.setze_anfuehrer("sonde7")
	for h: String in ["sonde7", "irrtuermer", "brakk"]:
		Profil.setze_einstellung("perspektive_" + h, "schulter")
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
	if ego == null or (ego.kit == null and ego.anfuehrer() != "brakk"):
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
	if not gegner_da:
		gegner_da = true
		_gegner(ego)
	var i := int((t - 6.0) / SLOT)
	if i >= PLAN.size():
		for h: String in ["sonde7", "irrtuermer", "brakk"]:
			Profil.setze_einstellung("perspektive_" + h, "ego")
		print("P5 fertig: %d Bilder" % n)
		quit(0)
		return false
	var p: Array = PLAN[i]
	var im_slot := t - 6.0 - i * SLOT
	var was := str(p[2])
	ego.gier = PI / 2.0
	ego.nick = -0.08
	if i != slot:
		slot = i
		_loslassen(ego)
		if ego.anfuehrer() != str(p[1]):
			ego.wechsle_anfuehrer(str(p[1]))
		if not ego.schulter_an():
			ego.schulter.setze(true)
		_start(ego, was)
	_halten(ego, was, im_slot)
	if i == n and im_slot > float(p[3]):
		root.get_texture().get_image().save_png("%s/%02d_%s.png" % [ordner, n, str(p[0])])
		print("P5 Bild ", p[0], " Streifen ", ego.schulter._anim, " Bild ", ego.schulter._bild.frame, " Neustarts ", ego.schulter.neustarts)
		n += 1
	return false


func _start(ego: EgoModus, was: String) -> void:
	var k: Variant = ego.kit
	match was:
		"schrot":
			(k as EgoSonde)._schrot(4)
		"schild":
			(k as EgoSonde)._schild_rest = 0.0
			(k as EgoSonde)._schild()
		"hack":
			ego.schulter.aktion("hack", 0.3, true, 0, 3)   # ohne Turm im Blick: nur der Streifen
		"ueberladen":
			(k as EgoIrrtuermer)._ueberladen_rest = 0.0
			(k as EgoIrrtuermer)._ueberladen()
		"geste":
			ego.schulter.aktion("geste", 0.7)
		"schuss":
			(k as EgoIrrtuermer).aktion("prellbolzen", true)


func _halten(ego: EgoModus, was: String, _im_slot: float) -> void:
	match was:
		"mp":
			(ego.kit as EgoSonde)._links = true
			(ego.kit as EgoSonde).mp_kugeln = 30
		"schweben":
			ego.hoehe = ego._boden() + 1.2
			ego.steig = 0.0
		"dauerfeuer":
			ego._feuer = true
			ego._gesperrt = [0.0, 0.0]
			ego._hitze = [0.0, 0.0]


func _loslassen(ego: EgoModus) -> void:
	ego._feuer = false
	if ego.kit is EgoSonde:
		(ego.kit as EgoSonde)._links = false
	if ego.kit is EgoIrrtuermer:
		(ego.kit as EgoIrrtuermer).aktion("prellbolzen", false)
	ego.schulter.aktion_aus()


## Drei stehende Gegner vor dem Helden (Blick nach Westen).
func _gegner(ego: EgoModus) -> void:
	var karte: Karte = spiel.karte
	var start := karte.zelle_bei(ego._fuss2d())
	for k in 3:
		var g := Gegner.new()
		spiel.figuren.add_child(g)
		g.start(spiel, karte, "hund", 1.0, start, karte.erstes_ziel())
		spiel.gegner.append(g)
		g.position = ego._fuss2d() + Vector2(-(3.5 + k * 0.6) * Werte.ZELLE, (k - 1) * 0.5 * Werte.ZELLE)
		g.set_process(false)
		g.set_physics_process(false)
		g.max_leben = 1e9
		g.leben = 1e9
