extends SceneTree
## Fenstertest Befehl 24 (kein headless): Schildträger vor seiner Welle, Ladestrahl am Schild, Schildbruch, Zündring und
## Explosion eines Lagers mit Kettenreaktion.
##   TD_OFFLINE=1 godot --path . -s werkzeuge/b24fenster.gd -- <Bildordner> [schulter]
## Rechter Bildschirm, 30 fps, ohne Fokus; die Maus bleibt frei.

var spiel: Node
var o: Order24
var k: Kommandant
var ordner := "user://b24fenster"
var schulter := false
var warte := 10
var schritt := 0
var seit := 0.0
var bahn := Karte.KEINE
var traeger: Einheit
var lager := Karte.KEINE
var stand := Vector2.INF
var blick := Vector2.INF
var nick := -0.08
var bild := 0
var reihe := 0
var frist := 0.0
var bilder_ms: Array[float] = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		ordner = a[0]
	schulter = a.has("schulter")
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	seed(4)
	Nemesis.datei = "user://nemesis_fenster.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"geheim_ab": 0, "herausforderer": false, "brakk_schaden": 0, "flucht_sek": 0, "jagd_start": 0, "jagd_anteil": 0, "welle_takt": 9999,
		"elite_ab": 0, "elite_takt": 99999, "vorstoss": false, "truppen_leben": 300}, true)
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s%02d_%s.png" % [ordner, "s_" if schulter else "e_", bild, name])
	bild += 1
	print("BILD ", name)


func _process(dt: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if paused:
		var hud: Variant = spiel.get("_hud") if spiel != null else null
		if hud != null:
			hud.pause_aus()
			if hud.wiedereinstieg_offen():
				hud._wieder.visible = false
		paused = false
	if warte > 0:
		warte -= 1
		return false
	o = spiel.order24
	if o == null:
		return false
	if not o.laeuft:
		o.verrat_ueberspringen = true
		return false
	k = spiel.kommandant
	k.leben = k.max_leben
	var ego: EgoModus = spiel.ego
	if stand != Vector2.INF:
		k.oben = false
		ego.hoehe = 0.0
		ego._setze_fuss(stand)
		if is_instance_valid(traeger) and schritt < 5:
			blick = traeger.position
		var d := blick - ego._fuss2d()
		ego.gier = atan2(-d.x, -d.y)
		ego.nick = nick
	frist += dt
	match schritt:
		0:
			if o.zeit > 5.0:
				ego.schulter.setze(schulter)
				_welle()
				_weiter()
		1:
			if not is_instance_valid(traeger) or o.zeit - seit > 20.0:
				print("FENSTER kein Schild")
				_weiter(5)
			elif not o.speerspitze.schilde.is_empty() and float((o.speerspitze.schilde.values()[0] as Dictionary)["rest"]) < Werte.ELITE_SCHILD_SEK - 0.6:
				_bild("schild_steht")
				_weiter()
		2:
			if o.zeit - seit > 0.5:
				_bild("schild_vor_welle")
				ego._lanze_rest = 0.0
				ego._lanze_feuer()
				_weiter()
		3:
			if _reihe("strahl", 3, 0.06):
				for id: int in o.speerspitze.schilde.keys():
					o.speerspitze.schild_treffer(id, 9999.0)
				_weiter()
		4:
			if _reihe("bruch", 3, 0.08):
				_weiter()
		5:
			_lager_waehlen()
			_weiter()
		6:
			if o.zeit - seit > 1.5:
				o.sabotieren(lager)
				_weiter()
		7:
			if o.zeit - seit > 5.0:
				_bild("zuendring")
				o.lahm_zuender[lager] = 4.2
				_weiter()
		8:
			if o.zeit - seit > 1.6:
				_bild("zuendring_heiss")
				_weiter()
		9:
			if not o.lahm_zuender.has(lager):
				_weiter()
		10:
			bilder_ms.append(dt * 1000.0)
			if _reihe("explosion", 6, 0.1):
				print("FENSTER Bildzeiten um die Explosion (ms): ", bilder_ms.map(func(x: float) -> int: return roundi(x)))
				_weiter()
		11:
			if o.zeit - seit > 2.5:
				_bild("danach")
				print("FENSTER fertig: %d Bilder" % bild)
				Nemesis.zuruecksetzen()
				quit(0)
	return false


func _weiter(n: int = -1) -> void:
	schritt = schritt + 1 if n < 0 else n
	seit = o.zeit
	frist = 0.0
	reihe = 0


func _reihe(name: String, zahl: int, takt: float) -> bool:
	if frist >= takt * float(reihe + 1):
		reihe += 1
		_bild("%s%d" % [name, reihe])
	return reihe >= zahl


## Offene Bahn (elf Felder lang, fünf breit freigeräumt): Brakk am Westende, die Welle kommt von Osten.
func _welle() -> void:
	for y in range(4, 9):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.ZONE_SPALTEN + 13):
			var c := Vector2i(x, y)
			if o.karte.inhalt(c) == Karte.WALL:
				o.karte.fest.erase(c)
				o.karte.entferne(c)
	o.karte.aktualisiere_pfad()
	var laenge := 0
	for y in [6, 5, 7]:
		var n := 0
		for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN - 6):
			n = n + 1 if o.karte.ist_frei(Vector2i(x, y)) and o.karte.ist_begehbar(Vector2i(x, y)) else 0
			if n > laenge:
				laenge = n
				bahn = Vector2i(x - n + 1, y)
	print("FENSTER Bahn %s, %d Felder" % [str(bahn), laenge])
	stand = o.karte.mitte(bahn)
	k.position = stand
	o.taktik.erzwingen = "sturm"
	var vorher: Array = spiel.einheiten.duplicate()
	o._jagdwelle()
	var i := 0
	for t: Dictionary in o.trupps:
		for x: Variant in t["mitglieder"]:
			var e := x as Einheit
			if vorher.has(e):
				continue
			e.position = o.karte.mitte(bahn + Vector2i(mini(9, laenge - 1), 0)) + Vector2(randf_range(0, 1.5), randf_range(-0.6, 0.6)) * Werte.ZELLE
			if Nemesis.art_von(e) == "technogunner" and (t["eliten"] as Array).has(e.get_instance_id()):
				traeger = e
			i += 1
		t.erase("etappen")


func _lager_waehlen() -> void:
	for x: Variant in spiel.einheiten.duplicate():
		if is_instance_valid(x) and x != k and not (x as Einheit).in_stellung():
			(x as Einheit).nimm_schaden(1.0e6)
	var beste := -1
	for z: Vector2i in o.fabrik_hp:
		var posten := o.karte.ausbau.keys().filter(func(s: Vector2i) -> bool: return o.karte.ausbau[s] == Karte.STELLUNG and o.lager_von(s) == z).size()
		for dy in range(-6, 7):
			for dx in range(-6, 7):
				var c := z + Vector2i(dx, dy)
				var l := Vector2(dx, dy).length()
				if l < 4.5 or l > 6.5 or not o.karte.in_karte(c) or not o.karte.ist_frei(c) or not o.karte.sicht_frei(o.karte.mitte(c), o.karte.mitte(z)):
					continue
				if posten * 10 + int(l) > beste:
					beste = posten * 10 + int(l)
					lager = z
					stand = o.karte.mitte(c)
	if lager == Karte.KEINE:
		lager = o.fabrik_hp.keys()[0]
		stand = o.karte.mitte(o._freies_feld_bei(o.karte.mitte(lager) + Vector2(0, 5 * Werte.ZELLE), lager))
	blick = o.karte.mitte(lager)
	nick = 0.06
	print("FENSTER Lager %s von %s" % [str(lager), str(o.karte.zelle_bei(stand))])
