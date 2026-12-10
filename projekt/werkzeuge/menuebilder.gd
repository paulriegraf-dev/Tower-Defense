extends SceneTree
## 02.12. (UI Block J11): Fabrik- und Turmmenü – Bilder aller Ansichten und Klickprüfung. Offline, Fenster ohne Fokus auf
## dem rechten Bildschirm, der echte Mauszeiger bleibt unberührt. Je Ansicht werden alle Knöpfe mit Lage notiert, an fünf
## Punkten angeklickt (kommt der Klick beim richtigen Knopf an?) und einmal echt ausgelöst (was ändert sich im Spiel?).
## Das Protokoll (<ordner>/klicks_<teil>.txt) muss vor und nach einem Umbau der Darstellung gleich sein.
##   TD_OFFLINE=1 godot --path . -s werkzeuge/menuebilder.gd -- <ordner> [1080|720] [normal|sonde7|irr|brakk]

var ordner := "user://menuebilder"
var hoehe := 1080
var teil := "normal"
var s: Node
var bot: BotApi
var _ansichten: Array = []     # [Name, Zelle, Vorbereitung (Callable), Tooltip-Schlüssel, Knopf unter der Maus (-1 = keiner)]
var _i := -1
var _schritt := 0
var _warte := 40
var _log: PackedStringArray = []
var _treffer: Array = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	if a.size() > 1:
		hoehe = int(a[1])
	if a.size() > 2:
		teil = a[2]
	DirAccess.make_dir_recursive_absolute(ordner)
	OS.set_environment("TD_GRAFIK", "hd")
	Werte.vollbild = false
	var cfg := ConfigFile.new()
	cfg.load(Werte.EINSTELLUNGEN)
	cfg.set_value("grafik", "vollbild", false)
	cfg.set_value("ton", "musik_prozent", 0)
	cfg.set_value("ton", "effekte_prozent", 0)
	cfg.save(Werte.EINSTELLUNGEN)
	DisplayServer.window_set_size(Vector2i(1920 if hoehe >= 1080 else 1280, hoehe))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	BrakkTutorial.erzwingen = false
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer({"sonde7": "sonde7", "irr": "irrtuermer"}.get(teil, "brakk"))
	Zufall.gewuenscht = 4242
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "brakk" if teil == "brakk" else "normal")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	s.protokoll_an = false
	bot = BotApi.new(s)


## Mausbewegung (druck < 0), Drücken (1) oder Loslassen (0) an einem Punkt im Raster 1280×720.
func _zeiger(punkt: Vector2, druck: int = -1) -> void:
	root.notification(1010)   # NOTIFICATION_VP_MOUSE_ENTER
	var e: InputEventMouse
	if druck < 0:
		e = InputEventMouseMotion.new()
	else:
		var k := InputEventMouseButton.new()
		k.button_index = MOUSE_BUTTON_LEFT
		k.pressed = druck == 1
		e = k
	e.position = punkt * float(root.size.y) / 720.0
	e.global_position = e.position
	root.push_input(e)


func _platz(felder: Array) -> Vector2i:
	var k: Karte = s.karte
	var beste := Karte.KEINE
	var wert := INF
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 2, Werte.SPALTEN - 3):
			var z := Vector2i(x, y)
			if felder.any(func(d: Vector2i) -> bool: return not k.ist_bebaubar(z + d) or k.pfad.has(z + d)):
				continue
			var v := Vector2(z).distance_to(Vector2(Werte.SPALTEN * 0.45, Werte.ZEILEN / 2.0))
			if v < wert:
				wert = v
				beste = z
	return beste


func _fabrik_auf(z: Vector2i, typ: String, stufe: int, wahl2: String, faehigkeit: String, geld: int) -> void:
	var f: Dictionary = s.fabriken[z]
	f["typ"] = typ
	f["stufe"] = stufe
	f["wahl2"] = wahl2
	f["faehigkeit"] = faehigkeit
	s.karte.fabrik_stufe[z] = stufe
	s.budget = geld


func _turm_auf(z: Vector2i, art: String, stufe: int, faehigkeit: String, geld: int) -> void:
	s.karte.turm_art[z] = art
	s.karte.turm_stufe[z] = stufe
	s.karte.turm_faehigkeit[z] = faehigkeit
	s.budget = geld


func _vorbereiten() -> void:
	s.welle = 11
	s.budget = 9000
	if teil == "brakk":
		for nd: Node in root.find_children("*", "", true, false):
			if nd is BrakkTutorial:
				(nd as BrakkTutorial)._ablehnen()
		if s.ego.anzeige._briefing != null:
			s.ego.anzeige._briefing_los()
		var z0 := _platz([Vector2i.ZERO])
		s.baue(z0, Karte.FABRIK, true)
		_ansichten = [["abbauen", z0, func() -> void: s.budget = 900, "", 0]]
		return
	if teil == "sonde7":
		var zm := _platz([Vector2i.ZERO, Vector2i(4, 0)])
		bot.baue(zm, "wall")
		bot.baue(zm, "stellung")
		var zf7 := zm + Vector2i(4, 0)
		bot.baue(zf7, "fabrik")
		_ansichten = [
			["mg_stufe0", zm, func() -> void: s.budget = 900, "", 0],
			["fabrik_direkt2", zf7, func() -> void: _fabrik_auf(zf7, "technogunner", 0, "", "", 900), "", 1],
			["fabrik_elite", zf7, func() -> void: _fabrik_auf(zf7, "technogunner", 3, "lafette", "minigun", 900), "", 0]]
		return
	if teil == "irr":
		var zp := _platz([Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)])
		print("PliPlop ", bot.baue(zp, "pliplop"))
		_ansichten = [
			["pliplop_pfad", zp, func() -> void: _turm_auf(zp, "pliplop", 1, "", 900), "", 1],
			["pliplop_stufe3", zp, func() -> void: _turm_auf(zp, "pliplop", 2, str(Werte.PLIPLOP_TURM.keys()[0]), 900), "", 0]]
		return
	# Fabrik, Geschützturm (T), Batterie, Zitadelle I mit Generator
	var zf := _platz([Vector2i.ZERO])
	bot.baue(zf, "fabrik")
	var t := [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]
	var zt := _platz(t)
	for d: Vector2i in t:
		bot.baue(zt + d, "wall")
	bot.baue(zt, "turm")
	var zb := _platz([Vector2i.ZERO, Vector2i(1, 0)])
	print("Batterie ", bot.baue(zb, "batterie"))
	var ring: Array = []
	var alle: Array = []
	for y in range(-1, 3):
		for x in range(-1, 3):
			alle.append(Vector2i(x, y))
			if (x == -1 or x == 2) != (y == -1 or y == 2):
				ring.append(Vector2i(x, y))
	var zg := _platz(alle)
	for d: Vector2i in ring:
		bot.baue(zg + d, "wall")
	print("Generator ", bot.baue(zg, "turm"))
	var pilot := Karte.KEINE
	for z: Vector2i in s.fabriken:
		if s.fabriken[z]["typ"] == "pilot":
			pilot = z
	var turm3 := str((Werte.TURM_STUFE_3["geschuetz"] as Dictionary).keys()[0])
	_ansichten = [
		["fabrik_stufe0", zf, func() -> void: _fabrik_auf(zf, "technogunner", 0, "", "", 900), "", -1],
		["fabrik_stufe0_teuer", zf, func() -> void: _fabrik_auf(zf, "technogunner", 0, "", "", 10), "", -1],
		["fabrik_stufe2_wahl", zf, func() -> void: _fabrik_auf(zf, "technogunner", 1, "", "", 900), "lafette", -1],
		["fabrik_stufe2_wahl_scharf", zf, func() -> void: _fabrik_auf(zf, "scharfschuetze", 1, "", "", 900), "", 4],
		["fabrik_stufe2_wahl_plasma", zf, func() -> void: _fabrik_auf(zf, "plasmawerfer", 1, "", "", 900), "", -1],
		["fabrik_stufe2_teuer", zf, func() -> void: _fabrik_auf(zf, "technogunner", 1, "", "", 10), "", -1],
		["fabrik_stufe3_wahl", zf, func() -> void: _fabrik_auf(zf, "technogunner", 2, "lafette", "", 900), "minigun", -1],
		["fabrik_stufe3_teuer", zf, func() -> void: _fabrik_auf(zf, "technogunner", 2, "panzerknacker", "", 10), "", -1],
		["fabrik_fertig", zf, func() -> void: _fabrik_auf(zf, "technogunner", 3, "feuerleitung", "besatzung", 900), "plakette3", -1],
		["turm_stufe1", zt, func() -> void: _turm_auf(zt, "geschuetz", 1, "", 900), "", 0],
		["turm_stufe1_teuer", zt, func() -> void: _turm_auf(zt, "geschuetz", 1, "", 10), "", -1],
		["turm_stufe2", zt, func() -> void: _turm_auf(zt, "geschuetz", 2, "", 900), "", 0],
		["turm_fertig", zt, func() -> void: _turm_auf(zt, "geschuetz", 3, turm3, 900), "", -1],
		["batterie_stufe0", pilot, func() -> void: _fabrik_auf(pilot, "pilot", 0, "", "", 900), "", -1],
		["batterie_kaliber1", pilot, func() -> void: _fabrik_auf(pilot, "pilot", 1, "", "kaliber", 900), "", -1],   # 10.12.: Batterie-Pfade
		["batterie_fertig", pilot, func() -> void: _fabrik_auf(pilot, "pilot", Werte.KOSTEN_BATTERIE_STUFE.size(), "feuerfolge:2", "kaliber", 900), "", -1],
		["generator", zg, func() -> void: s.budget = 900, "", -1],
		["fabrik_welle", zf, func() -> void: _in_welle(zf), "", -1]]


func _in_welle(z: Vector2i) -> void:
	_fabrik_auf(z, "technogunner", 1, "", "", 900)
	s.phase = 1
	s.set_physics_process(false)
	s.set_process(false)   # sonst endet die leere Welle sofort (letzte Ansicht, das Menü läuft weiter)


func _auf(a: Array) -> void:
	s._schliesse_fabrikmenue()
	s.phase = 0
	(a[2] as Callable).call()
	s.melde("", 0.0)
	s._fabrikmenue._vom_finger = false
	s._fabrikmenue.oeffne(a[1])


func _knoepfe() -> Array:
	var aus: Array = []
	for b: Node in s._fabrikmenue.get_children():
		if b is Button and not b.is_queued_for_deletion():
			aus.append(b)
	return aus


func _stand(z: Vector2i) -> String:
	var f: Dictionary = s.fabriken.get(z, {})
	return "Budget %d Stufe %s %s %s %s Ziel %s Turm %s %s MG %s %s Schild %s Abbau %s" % [s.budget, f.get("stufe", "-"), f.get("typ", "-"),
		f.get("wahl2", "-"), f.get("faehigkeit", "-"), f.get("ziel", "-"), s.karte.turm_stufe.get(z, "-"), s.karte.turm_faehigkeit.get(z, "-"),
		s.karte.mg_stufe.get(z, "-"), s.karte.mg_wahl.get(z, "-"), s._schild_fuer, s._fabrikmenue._abbau_ms > 0]


func _klick(b: Button, p: Vector2) -> void:
	var punkt: Vector2 = b.get_global_transform() * p
	_zeiger(punkt)
	_zeiger(punkt, 1)
	_zeiger(punkt, 0)


func _klicks(a: Array) -> void:
	_log.append("== %s  Fenster %s" % [a[0], s._fabrikmenue.size])
	for i in _knoepfe().size():
		# Trefferprüfung: eigene Verbindungen ab, nur mitzählen
		var b: Button = _knoepfe()[i]
		for c: Dictionary in b.pressed.get_connections():
			b.pressed.disconnect(c["callable"])
		_treffer = []
		b.pressed.connect(func() -> void: _treffer.append(i))
		for p: Vector2 in [b.size / 2.0, Vector2.ONE, Vector2(b.size.x - 1.0, 1.0), Vector2(1.0, b.size.y - 1.0), b.size - Vector2.ONE]:
			_klick(b, p)
		_log.append("  %d %s %s Treffer %d%s" % [i, b.position, b.size, _treffer.size(), " (gesperrt)" if b.disabled else ""])
		if _treffer.size() != (0 if b.disabled else 5):
			_log.append("  FEHLER: Knopf %d" % i)
		# echt auslösen
		_auf(a)
		var vorher := _stand(a[1])
		_klick(_knoepfe()[i], (_knoepfe()[i] as Button).size / 2.0)
		var nachher := _stand(a[1])
		_log.append("     " + ("nichts" if vorher == nachher else nachher))
		s._schild_fuer = Karte.KEINE
		s._fabrikmenue._abbau_ms = 0
		if s.fabriken.has(a[1]):
			s.fabriken[a[1]]["ziel"] = "dichteste" if s.fabriken[a[1]]["typ"] == "pilot" else "erste"
		s.karte.mg_stufe.erase(a[1])
		s.karte.mg_wahl.erase(a[1])
		_auf(a)
	_zeiger(Vector2(640, 700))


func _process(_dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		s._hud.pause_aus()
	if teil == "brakk":
		s.bauzeit_rest = 999.0
	if _warte > 0:
		_warte -= 1
		return false
	if _i < 0:
		_vorbereiten()
		_i = 0
		_warte = 110 if teil == "brakk" else 10
		return false
	if _i >= _ansichten.size():
		var f := FileAccess.open(ordner.path_join("klicks_%s_%d.txt" % [teil, hoehe]), FileAccess.WRITE)
		f.store_string("\n".join(_log) + "\n")
		f.close()
		print("KLICKS %d Ansichten, %d Fehler" % [_ansichten.size(), "\n".join(_log).count("FEHLER")])
		quit()
		return true
	var a: Array = _ansichten[_i]
	match _schritt:
		0:
			_zeiger(Vector2(640, 700))
			_auf(a)
			s._fabrikmenue._tipp_fest = a[3]
			_warte = 8
		1:
			if int(a[4]) >= 0:
				var b: Button = _knoepfe()[a[4]]
				_zeiger(b.get_global_transform() * (b.size / 2.0))
			_warte = 8
		2:
			root.get_texture().get_image().save_png(ordner.path_join("menue_%s_%d.png" % [a[0], hoehe]))
			s._fabrikmenue._tipp_fest = ""
			_klicks(a)
			_i += 1
			_schritt = -1
	_schritt += 1
	return false
