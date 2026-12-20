extends SceneTree
## Bilder aller Formtürme (Sandbox, Irrtürmer): Stufe-2-Aufsätze, Stufe-3-Formen und Verwandlungen mit eigenem Bild,
## danach die fünf dritten Verwandlungen im Gefecht. Aufruf mit Fenster (TD_OFFLINE=1):
## godot --path . -s werkzeuge/turmformen_fenster.gd -- <Ordner> [2d]

const FORMEN := {"geschuetz": "salve", "lanze": "fokus", "frost": "speicher", "heil": "munition", "funk": "netz"}

var s: Node
var k: Karte
var ordner := ""
var flach := false
var n := 0
var mitte := Karte.KEINE
var gegner: Array = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	ordner = args[0]
	flach = args.has("2d")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Zufall.gewuenscht = 4242
	Werte.setze_anfuehrer("irrtuermer")
	load("res://scripts/main.gd").set("naechster_start", "sandbox")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	s.protokoll_an = false


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png(ordner.path_join(("2d_" if flach else "hd_") + name + ".png"))
	print("BILD ", name)


func _turm(z: Vector2i, art: String, stufe: int, w2: String, s3: String, s4: String) -> void:
	if not k.ist_frei(z) and k.inhalt(z) != Karte.WALL:
		return
	k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.TURM
	k.turm_art[z] = art
	k.turm_stufe[z] = stufe
	for paar: Array in [[k.turm_wahl2, w2], [k.turm_faehigkeit, s3], [k.turm_stufe4, s4]]:
		if paar[1] != "":
			paar[0][z] = paar[1]


func _truppe(z: Vector2i, typ: String, fabrik: Vector2i) -> void:
	k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.STELLUNG
	var e := Einheit.new()
	s.figuren.add_child(e)
	e.start(s, k, typ, z, 2)
	e.position = k.mitte(z) + Vector2(0, -12)
	e.posten_zelle = z
	e.fabrik_zelle = fabrik
	e.zustand = Einheit.Zustand.AUF_POSTEN
	e.leben = e.max_leben * 0.3
	k.posten[z] = e
	s.einheiten.append(e)


func _aufbau() -> void:
	k = s.karte
	s._setze_anfuehrer("irrtuermer")
	Werte.grafik_hd = not flach
	s.budget = 5000
	var m := Vector2i((Werte.ZONE_SPALTEN + Werte.SPALTEN) / 2, Werte.ZEILEN / 2)
	mitte = m
	var zeile := 0
	for art: String in FORMEN:
		var y := m.y - 4 + zeile * 2
		var x := m.x - 14
		var liste: Array = []
		for w2: String in Werte.TURM_STUFE_2_WAHL[art]:
			liste.append([2, w2, "", ""])
		for s3: String in Werte.turm_stufe_3(art):
			liste.append([3, (Werte.TURM_STUFE_2_WAHL[art] as Dictionary).keys()[liste.size() % 3], s3, ""])
		for s4: String in Werte.TURM_STUFE_4_WAHL[art]:
			liste.append([4, (Werte.TURM_STUFE_2_WAHL[art] as Dictionary).keys()[liste.size() % 3], (Werte.turm_stufe_3(art) as Dictionary).keys()[2], s4])
		for e: Array in liste:
			while not k.ist_frei(Vector2i(x, y)) and x < m.x + 20:
				x += 1
			_turm(Vector2i(x, y), art, e[0], e[1], e[2], e[3])
			x += 2
		zeile += 1


func _gefecht() -> void:
	for z: Vector2i in k.turm_art.keys():
		k.entferne(z)
	var i := 0
	for art: String in FORMEN:
		_turm(mitte + Vector2i(-4 + i * 2, 0), art, 4, (Werte.TURM_STUFE_2_WAHL[art] as Dictionary).keys()[i % 3], (Werte.turm_stufe_3(art) as Dictionary).keys()[2], FORMEN[art])
		i += 1
	s.fabriken[Vector2i(-5, 0)] = {"typ": "technogunner", "timer": 0.0, "stufe": 0, "faehigkeit": "", "einheiten": []}
	s.fabriken[Vector2i(-6, 0)] = {"typ": "plasmawerfer", "timer": 0.0, "stufe": 0, "faehigkeit": "", "einheiten": []}
	_truppe(mitte + Vector2i(5, 1), "technogunner", Vector2i(-5, 0))
	_truppe(mitte + Vector2i(3, 2), "plasmawerfer", Vector2i(-6, 0))
	_truppe(mitte + Vector2i(-8, 2), "technogunner", Vector2i(-5, 0))
	for j in 7:
		var g := Gegner.new()
		s.figuren.add_child(g)
		g.start(s, k, "hund", 1.0, mitte + Vector2i(-3 + j, 3), 0)
		g.position = k.mitte(mitte + Vector2i(-3 + j, 3))
		g.max_leben = 100000.0
		g.leben = 100000.0
		s.gegner.append(g)
		gegner.append([g, g.position])
	s.phase = s.Phase.KAMPF


func _process(_dt: float) -> bool:
	n += 1
	if n == 20:
		_aufbau()
	if n > 20 and s._hud._pause.visible:
		s._hud.pause_aus()
	if n == 90:
		_bild("formen")
	elif n == 100:
		_gefecht()
	elif n > 100:
		for paar: Array in gegner:
			if is_instance_valid(paar[0]):
				paar[0].position = paar[1]
	if n > 130 and n % 45 == 0:
		_bild("gefecht_%d" % (n / 45))
	return n > 360
