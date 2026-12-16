extends SceneTree
## Bilder von Pauls Gacha-Automat und den Tränken im Brakk-Modus (PaulGacha, PaulTraenke).
##   TD_OFFLINE=1 godot --path . -s werkzeuge/paul_gachafenster.gd -- <ordner>
## Nacheinander: Automat an der Basis (von hinten), Tafel mit Einsatz, Kapsel, Ergebnis-Karte, Buff-Leiste mit drei
## Tränken, Glückstrunk (Wiederholungen am fernen Gegner), Granatwerfer von hinten und aus der Ego-Sicht.

var spiel: Node
var ordner := "user://paul_gacha"
var warte := 30
var t := -1.0
var n := 0
var slot := -1
var wurf_slot := -1
var gegner: Array[Gegner] = []
const SLOT := 2.5
## [Name, Third-Person, Aktion, Foto nach … s]
const PLAN := [
	["automat", true, "automat", 1.2],
	["tafel_einsatz", true, "tafel", 0.6],
	["einwurf", true, "ziehen", 0.2],
	["kapsel", true, "ziehen", 1.65],
	["ergebnis_karte", true, "ziehen", 2.4],
	["buff_leiste", true, "buffs", 0.6],
	["glueckstrunk", true, "glueck", 2.35],
	["granate_schulter", true, "granate", 0.68],
	["granate_ego", false, "granate", 0.62],
]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0] if a.size() > 0 else ordner
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	Engine.max_fps = 30
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	Werte.setze_anfuehrer("paul")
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
	if ego == null or not (ego.kit is EgoPaul) or ego.landet():
		return false
	if spiel.tutorial is BrakkTutorial:
		(spiel.tutorial as BrakkTutorial).queue_free()
		spiel.tutorial = null
	ego._countdown = 99.0   # die Welle startet nicht von selbst
	if t < 0.0:
		t = 0.0
	t += dt
	if t < 4.0:
		return false
	var kit: EgoPaul = ego.kit
	ego.brakk.fortschritt.stufe = 10
	ego.brakk.leben = ego.brakk.max_leben
	var i := int((t - 4.0) / SLOT)
	if i >= PLAN.size():
		print("GACHA fertig: %d Bilder" % n)
		quit(0)
		return false
	var p: Array = PLAN[i]
	var im_slot := t - 4.0 - i * SLOT
	if bool(p[1]) != ego.schulter_an():
		ego.schulter.umschalten()
	if i != slot:
		slot = i
		_aktion(ego, kit, str(p[2]))
	if str(p[2]) in ["glueck", "granate"] and not gegner.is_empty():
		_blick_auf(ego, gegner[0].position if str(p[2]) == "granate" else ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0))
	if str(p[2]) == "granate" and im_slot >= 0.5 and wurf_slot != i:
		wurf_slot = i
		kit.traenke._takt = 0.0
		kit.traenke._granate_werfen()
		kit.traenke._takt = 10.0   # nur die eine Granate
	if i == n and im_slot > float(p[3]):
		root.get_texture().get_image().save_png("%s/%02d_%s.png" % [ordner, n, str(p[0])])
		print("GACHA Bild ", p[0], " Jetons ", kit.jetons, " Tränke ", kit.traenke.aktiv.keys(), " Magazin ", kit.traenke.magazin)
		n += 1
	return false


func _blick_auf(ego: EgoModus, p: Vector2) -> void:
	var von := ego.hd.kamera.global_position
	var d := ego._zu3d(p, 0.3) - von
	ego.gier = atan2(-d.x, -d.z)
	ego.nick = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.6, 0.3)


## Freie Stelle rechts vom Automaten (für Glückstrunk und Granatwerfer).
func _feld(ego: EgoModus) -> void:
	var karte: Karte = spiel.karte
	for y in range(3, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN + 2, Werte.SPALTEN - 8):
			var ok := true
			for dx in 7:
				for dy in [-1, 0, 1]:
					if not karte.ist_frei(Vector2i(x + dx, y + dy)):
						ok = false
			if ok:
				ego._setze_fuss(karte.mitte(Vector2i(x, y)))
				ego.gier = -PI / 2.0
				return


func _gegner(ego: EgoModus, orte: Array) -> void:
	for g in gegner:
		if is_instance_valid(g):
			spiel.gegner.erase(g)
			g.queue_free()
	gegner.clear()
	var karte: Karte = spiel.karte
	for o: Vector2 in orte:
		var g := Gegner.new()
		spiel.figuren.add_child(g)
		g.start(spiel, karte, "hund", 1.0, karte.zelle_bei(ego._fuss2d()), karte.erstes_ziel())
		spiel.gegner.append(g)
		g.position = ego._fuss2d() + o * Werte.ZELLE
		g.set_process(false)
		g.set_physics_process(false)
		g.max_leben = 1e9
		g.leben = 1e9
		gegner.append(g)


func _aktion(ego: EgoModus, kit: EgoPaul, was: String) -> void:
	var ga := kit.gacha
	var tr_ := kit.traenke
	match was:
		"automat":
			var b: Vector2 = spiel.karte.mitte(spiel.karte.basis)
			var r := (ga.ort - b).normalized()
			ego._setze_fuss(ga.ort + r.orthogonal() * 1.6 * Werte.ZELLE + r * 1.6 * Werte.ZELLE)
			var d := ego._zu3d(ga.ort, 0.6) - ego._fuss3d()
			ego.gier = atan2(-d.x, -d.z) + 0.25
			ego.nick = -0.12
			kit.jetons = 47
		"tafel":
			var b2: Vector2 = spiel.karte.mitte(spiel.karte.basis)
			ego._setze_fuss(ga.ort + (ga.ort - b2).normalized() * Werte.ZELLE)
			kit.jetons = 47
			ga.einsatz = 30
			ego.ringwerk.am_terminal_f()
		"ziehen":
			if not ga.offen:
				ego.ringwerk.am_terminal_f()
			kit.jetons = 47
			ga.einsatz = 30
			tr_.rng.seed = 11
			ga._zug = -1.0
			ga.ziehen()
		"buffs":
			if ga.offen:
				ego.ringwerk._terminal_zu()
			tr_.aktiv.clear()
			tr_.gib("tempo", 2)
			tr_.gib("kasino", 3)
			tr_.gib("granate", 4)
			kit.jetons = 23
			kit._verlust_n = 2
			kit._verlust_ms = Time.get_ticks_msec() - 200
		"glueck":
			tr_.aktiv.clear()
			tr_.gib("glueck", 4)
			_feld(ego)
			_gegner(ego, [Vector2(5.0, -2.5), Vector2(6.0, 2.0), Vector2(5.5, -2.0)])
			kit.zauber.slots = ["Q", "Q", "Q"] as Array[String]
			kit.zauber.abkling = 0.0
			kit.zauber.rng.seed = 2
			tr_.rng.seed = 5
			kit.zauber.zaubern()
		"granate":
			kit.zauber.beenden()
			tr_.beenden()
			tr_.aktiv.clear()
			tr_.gib("granate", 3)
			if gegner.is_empty():
				_feld(ego)
			_gegner(ego, [Vector2(4.0, 0.0), Vector2(4.5, 0.6)])
			tr_._takt = 10.0   # geworfen wird, wenn die Kamera steht
