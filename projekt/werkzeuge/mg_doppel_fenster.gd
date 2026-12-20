extends SceneTree
## Bilder zum MG-Nest mit zweitem Platz (Sandbox, Sonde 7): je Ausbaustand ein besetztes Nest, dazu Ausbaumenü und Übersicht.
## Aufruf mit Fenster (TD_OFFLINE=1): godot --path . -s werkzeuge/mg_doppel_fenster.gd -- <Ordner> [2d]

var spiel: Node
var k: Karte
var ordner := "user://"
var flach := false
var n := 0
var orte: Array[Vector2i] = []
const STAENDE := [["doppel"], ["doppel", "streuung"], ["doppel", "lafette"], ["doppel", "streuung", "sperrfeuer"], ["doppel", "streuung", "splittergurt"],
	["doppel", "lafette", "leuchtspur"], ["doppel", "lafette", "gespann"], []]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	ordner = args[0]
	flach = args.has("2d")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Zufall.gewuenscht = 4242
	Werte.setze_anfuehrer("sonde7")
	load("res://scripts/main.gd").set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png(ordner.path_join(("2d_" if flach else "hd_") + name + ".png"))
	print("BILD ", name)


func _truppe(z: Vector2i, typ: String, zwei: bool) -> void:
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, k, typ, z, 2)
	if k.posten.get(e.posten_zelle) == e:
		k.posten.erase(e.posten_zelle)
	e.position = k.mitte(z) + Vector2(0, -12)
	e.posten_zelle = z
	e.zustand = Einheit.Zustand.AUF_POSTEN
	(k.posten2 if zwei else k.posten)[z] = e
	spiel.einheiten.append(e)


func _aufbau() -> void:
	k = spiel.karte
	spiel._setze_anfuehrer("sonde7")
	Werte.grafik_hd = not flach
	spiel.budget = 5000
	for y in range(6, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN + 8, Werte.SPALTEN - 6):
			var z := Vector2i(x, y)
			if orte.size() < STAENDE.size() and k.ist_frei(z) and not k.pfad.has(z) and not orte.any(func(o: Vector2i) -> bool: return absi(o.x - z.x) < 3 and absi(o.y - z.y) < 2):
				orte.append(z)
	var arten := ["technogunner", "scharfschuetze", "plasmawerfer"]
	spiel.fabriken[Vector2i(-5, 0)] = {"typ": "technogunner", "einheiten": [], "stufe": 0}
	spiel.fabriken[Vector2i(-6, 0)] = {"typ": "plasmawerfer", "einheiten": [], "stufe": 0}
	for i in STAENDE.size():
		k.setze(orte[i], Karte.WALL)
		k.ausbau[orte[i]] = Karte.STELLUNG
		if not STAENDE[i].is_empty():
			k.mg_wahl[orte[i]] = STAENDE[i]
			k.mg_stufe[orte[i]] = STAENDE[i].size()
		_truppe(orte[i], arten[i % 3], false)
		(k.posten[orte[i]] as Einheit).fabrik_zelle = Vector2i(-5, 0)
		if i < 7:
			_truppe(orte[i], arten[(i + 1) % 3], true)
			(k.posten2[orte[i]] as Einheit).fabrik_zelle = Vector2i(-6, 0)


func _process(_dt: float) -> bool:
	n += 1
	if n == 20:
		_aufbau()
	if n > 20 and spiel._hud._pause.visible:
		spiel._hud.pause_aus()
	if n == 110:
		_bild("nester")
		spiel._oeffne_fabrikmenue(orte[3])
	elif n == 130:
		_bild("nestmenue")
		k.mg_wahl.erase(orte[7])
		spiel._schliesse_fabrikmenue()
		spiel._oeffne_fabrikmenue(orte[7])
	elif n == 150:
		_bild("nestmenue_leer")
	return n > 150
