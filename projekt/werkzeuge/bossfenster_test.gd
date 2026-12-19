extends SceneTree
## H/I/J (27.11., Paul): Fenstertest der Bossarena – Sichtprüfung mit Bildern (kein headless):
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/bossfenster_test.gd -- scharf|gunner|plasma|sonde|krone|dunkel|pirsch|schuetzen <Bildordner> [schulter]
## klon_scharf|klon_gunner|klon_plasma: Maschine, Klon, Salve und Sturm. kegel: Kegelsalve, Lauffeuer, Streuladungen. eliten: Ruf der Sonde.
## krone: Sniper frei (Kronenwechsel, Blatt je Bild), dunkel: dasselbe in Phase 2 (Jagd im Dunkeln).
##
## Rechter Bildschirm, 30 fps, ohne Fokus, Maus bleibt frei. Brakk Stufe 8 mit Standardringen, Klon erzwungen. Der Test
## richtet Brakks Blick auf den Boss, löst die neuen Angriffe nacheinander aus und speichert Bilder; danach läuft das Duell
## frei weiter (Bilder alle 6 s). Brakk hält durch (Leben aufgefüllt).

const ARTEN := {"klon_scharf": "scharfschuetze", "klon_gunner": "technogunner", "klon_plasma": "plasmawerfer", "kegel": "technogunner", "eliten": "sonde", "luft": "sonde", "luft2": "sonde", "feuer": "plasmawerfer", "kiten": "technogunner", "pirsch": "scharfschuetze", "schuetzen": "scharfschuetze", "krone": "scharfschuetze", "dunkel": "scharfschuetze", "scharf": "scharfschuetze", "gunner": "technogunner", "plasma": "plasmawerfer", "sonde": "sonde"}   # 9.12.: Sonde 7 (frei, Bilder alle 2 s)

var spiel: Node
var o: Order24
var h: NemesisHerausforderer
var art := "scharf"
var nah_boss := ""            # Größe aus der Nähe: welcher Boss („“ = Scharfschütze)
var ordner := "user://fenster"
var warte := 10
var duell_t := -1.0
var plan: Array = []          # je [Sekunde nach Duellbeginn, Callable]
var _i := 0
var _frei_bild := 0.0
var _bilder := 0
var _auf_klon := false
var schulter := false         # drittes Argument „schulter“: Schultersicht statt Ego
var _lauer: Array = []        # je [Name, Bedingung (Callable → bool), Verzug in s, Zähler]: Bild, sobald sie gilt


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		art = str(args[0])
	if art.begins_with("nah"):   # nah | nah_gunner | nah_plasma | nah_sonde, Held über TD_HELD
		nah_boss = art.trim_prefix("nah").trim_prefix("_")
		Werte.setze_anfuehrer(OS.get_environment("TD_HELD") if OS.get_environment("TD_HELD") != "" else "brakk")
	if OS.get_environment("TD_MAX_PX") != "":
		Werte.BOSS_FIGUR_MAX_PX = float(OS.get_environment("TD_MAX_PX"))
	if args.size() >= 2:
		ordner = str(args[1])
	DirAccess.make_dir_recursive_absolute(ordner)
	schulter = args.has("schulter")
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
	Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
	BrakkBossarena.laeuft = true
	BrakkBossarena.wahl = {"boss": str(ARTEN[art if not art.begins_with("nah") else {"gunner": "kiten", "plasma": "feuer", "sonde": "luft"}.get(nah_boss, "pirsch")]), "stufe": 8, "ringe": "standard", "frei": [["laser", 1], ["markierung", 1], ["feuerteam", 1]],
		"ladungen": 1, "phase2": art in ["luft2", "dunkel", "pirsch", "schuetzen"], "klon": not art.begins_with("nah") and not art in ["luft", "luft2", "feuer", "kiten", "krone", "dunkel", "pirsch", "schuetzen", "kegel", "eliten"]}
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func _bild(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s%s_%02d_%s.png" % [ordner, art, "_s" if schulter else "", _bilder, name])
	_bilder += 1
	print("BILD %s %s" % [art, name])


func _process(_delta: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # Paul arbeitet nebenbei – die Maus bleibt frei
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
	h = o.herausforderer
	var k: Kommandant = spiel.kommandant
	if k != null:
		k.leben = k.max_leben
	if duell_t < 0.0:
		if h.zustand == "duell" and h.einzug.is_empty() and h.kampfplatz.zu():
			duell_t = o.zeit
			h._vergeltung_in = 25.0
			if spiel.ego.schulter.an != schulter:
				spiel.ego.schulter.setze(schulter)
			plan = _plan()
			print("FENSTER Duell mit %s" % art)
		elif o.zeit > 60.0:
			print("FENSTER kein Duell")
			quit(1)
		return false
	_blick()
	var t := o.zeit - duell_t
	while _i < plan.size() and t >= float(plan[_i][0]):
		(plan[_i][1] as Callable).call()
		_i += 1
	if _reihe_rest > 0.0:
		_reihe_rest -= _delta
		_reihe_in -= _delta
		if _reihe_in <= 0.0:
			_reihe_in += _reihe_takt
			_bild(_reihe_name)
	var lauert: Array = []
	for l: Array in _lauer:
		if float(l[3]) > 0.0 or (l[1] as Callable).call():
			l[3] = float(l[3]) + _delta
			if float(l[3]) > float(l[2]):
				_bild(str(l[0]))
				continue
		lauert.append(l)
	_lauer = lauert
	if _i >= plan.size():
		_frei_bild += _delta
		if art.begins_with("nah"):
			print("FENSTER fertig %s: %d Bilder" % [art, _bilder])
			quit(0)
			return false
		if art in ["pirsch", "schuetzen"]:
			if _lauer.is_empty() or t > 60.0:
				print("FENSTER fertig %s: %d Bilder, offen %s" % [art, _bilder, str(_lauer.map(func(x: Array) -> String: return str(x[0])))])
				quit(0)
			return false
		if art in ["luft", "luft2", "feuer", "kiten", "kegel", "eliten"] or art.begins_with("klon_"):
			print("FENSTER fertig %s: %d Bilder" % [art, _bilder])
			quit(0)
			return false
		var frei := art in ["sonde", "krone", "dunkel"]
		if _frei_bild >= (2.0 if frei else 6.0):
			_frei_bild = 0.0
			_bild("frei_%d" % int(t))
			if art == "dunkel" or art == "krone":
				var bs: Variant = h.typ.get("dunkel")
				print("FENSTER t=%.0f sichtbar=%s dunkel=%s blatt=%s" % [t, h.einheit._sprite.visible, bs.dunkel if bs != null else "-", h.einheit._sprite.texture.resource_path.get_file() if h.einheit._sprite.texture != null else "leer"])
		if t >= (36.0 if art == "sonde" else (45.0 if frei else 75.0)) or h.zustand != "duell":
			print("FENSTER fertig %s: %d Bilder, Zählung %s" % [art, _bilder, str(h.zaehlung)])
			quit(0)
	return false


## Brakk schaut zum Boss.
func _blick() -> void:
	var ego: EgoModus = spiel.ego
	if ego == null or h.einheit == null or not is_instance_valid(h.einheit):
		return
	var ziel := h.einheit.position
	if _auf_klon and h.klon != null and h.klon.laeuft():
		ziel = h.klon.e.position   # Blick auf den Klon
	if _blick_auf != null and is_instance_valid(_blick_auf):
		ziel = _blick_auf.position
	if _auf_ort != Vector2.INF:
		ziel = _auf_ort if _auf_ort != Vector2.ZERO else h.klon.ort
	var d := ziel - ego._fuss2d()
	if d.length() > 1.0:
		ego.gier = atan2(-d.x, -d.y)
		ego.nick = _nick_jetzt


func _stelle(boss: Vector2i, brakk: Vector2i) -> void:
	var kp := h.kampfplatz
	h.angriff = {}
	h._aktion = {}
	h._weg.clear()
	h.einheit.position = o.karte.mitte(kp.mitte + boss)
	h.einheit.zustand = Einheit.Zustand.BODEN
	var k: Kommandant = spiel.kommandant
	k.oben = false
	spiel.ego._setze_fuss(o.karte.mitte(kp.mitte + brakk))
	spiel.ego.hoehe = 0.0


func _angriff(a: String) -> void:
	h.angriff = {}
	h._bis_angriff = 999.0
	h.beginne_angriff(a)


func _frei() -> void:
	h._bis_angriff = 0.5   # ab hier frei


## Größe aus der Nähe: der Boss steht in festen Abständen vor Brakk, danach stürmt er wirklich.
func _nah_plan() -> Array:
	var p := []
	var t := 0.5
	for d: float in [6.0, 3.0, 2.0, 1.3, 0.8]:
		p.append([t, func() -> void:
			_stelle(Vector2i(0, 0), Vector2i(-4, 0))
			h._bis_angriff = 999.0
			h.einheit.position = spiel.kommandant.position + Vector2(d * Werte.ZELLE, 0.0)])
		p.append([t + 0.12, func() -> void: _nah_bild("d%.1f" % d)])
		t += 0.3
	var sturm: String = {"gunner": "sturmring", "sonde": "schub"}.get(nah_boss, "sturm")
	p.append([t, _stelle.bind(Vector2i(4, 0), Vector2i(-3, 0))])
	p.append([t + 0.05, _angriff.bind(sturm)])
	for d: float in [4.0, 2.5, 1.5]:
		_lauer.append(["sturm_%.1f" % d, func() -> bool: return _angriff_laeuft_seit(t) and h.einheit.position.distance_to(spiel.kommandant.position) < d * Werte.ZELLE, 0.0, 0.0])
	p.append([t + 5.0, func() -> void: pass])
	return p


func _angriff_laeuft_seit(t: float) -> bool:
	return o.zeit - duell_t > t + 0.1


func _nah_bild(name: String) -> void:
	print("NAH %s" % name)
	_bild(name)


func _plan() -> Array:
	if art.begins_with("nah"):
		return _nah_plan()
	if art.begins_with("klon_"):
		return _klon_plan()
	match art:
		"kegel":
			_lauer = [["lauffeuer", func() -> bool: return not h.typ.muster._lauf_linie.is_empty(), 0.2, 0.0]]
			return [[0.5, _stelle.bind(Vector2i(-5, 0), Vector2i(2, 0))], [1.0, _angriff.bind("kegel")], [1.45, _bild.bind("kegel_linien")], [1.75, _bild.bind("kegel_flug")], [2.2, _bild.bind("kegel_welle2")],
				[4.5, _stelle.bind(Vector2i(-5, 0), Vector2i(2, 0))], [4.6, _angriff.bind("sturmring")], [5.2, _nick.bind(-0.35)], [5.3, _bild.bind("ladung_flug")], [5.8, _bild.bind("ladung_liegt")], [6.6, _bild.bind("ladung_knall")], [6.9, _bild.bind("ladung_knall2")], [7.2, _nick.bind(-0.12)],
				[10.0, _stelle.bind(Vector2i(-3, 0), Vector2i(4, 1))], [10.1, _angriff.bind("bunker")], [15.0, _frei], [26.0, func() -> void: pass]]
		"eliten":
			var p := [[0.5, _stelle.bind(Vector2i(-6, 0), Vector2i(2, 0))], [1.0, _angriff.bind("ruf")], [1.2, _frei]]
			for i in 14:
				p.append([2.5 + 1.1 * i, _auf_elite.bind(i)])
				p.append([2.7 + 1.1 * i, _bild.bind("eliten")])
			return p
		"scharf":
			return [
				[1.0, _stelle.bind(Vector2i(-6, 0), Vector2i(2, 0))], [1.1, _angriff.bind("reihe")], [1.7, _bild.bind("reihe_ansage")],
				[2.6, _bild.bind("reihe_rot")], [3.6, _bild.bind("reihe_explosion")],
				[8.0, _stelle.bind(Vector2i(-6, -2), Vector2i(2, 1))], [8.1, _angriff.bind("salve")], [8.3, _bild.bind("salve_linien")], [8.9, _bild.bind("salve_flug")],
				[12.0, _stelle.bind(Vector2i(-5, 0), Vector2i(2, 0))], [12.1, _angriff.bind("laser")], [12.6, _bild.bind("laser_ring_zielen")],
				[13.4, _bild.bind("laser_anvisiert")], [14.3, _bild.bind("laser_strahl")],
				[18.0, _frei],
				[25.0, _klon_an], [25.6, _bild.bind("klon")], [28.0, _bild.bind("klon_2")], [29.0, _klon_aus],
			]
		"gunner":
			return [
				[1.0, _stelle.bind(Vector2i(-6, 0), Vector2i(6, 0))], [1.1, _angriff.bind("anker")], [1.5, _bild.bind("anker_ansage")],
				[1.85, _bild.bind("anker_flug")], [2.3, _bild.bind("anker_zug")],
				[7.0, _stelle.bind(Vector2i(-6, 0), Vector2i(0, 0))], [7.1, _angriff.bind("sturmring")], [7.9, _bild.bind("sturm_kreis")],
				[9.0, _bild.bind("sturm_schlag")], [9.6, _bild.bind("ring_1")], [10.6, _bild.bind("ring_2")],
				[14.0, _stelle.bind(Vector2i(-6, 0), Vector2i(-1, 0))], [14.1, _angriff.bind("minigun")], [14.75, _bild.bind("minigun_anlauf")],
				[15.4, _bild.bind("minigun_schwenk")], [16.2, _bild.bind("minigun_gegenschwenk_ansage")], [17.5, _bild.bind("minigun_feuer")], [18.4, _bild.bind("minigun_rueckzug")],
				[19.0, _stelle.bind(Vector2i(-5, -2), Vector2i(2, 1))], [19.1, _angriff.bind("salve4")], [19.35, _bild.bind("salve4_linie")],
				[23.0, _frei],
				[25.0, _klon_an], [25.6, _bild.bind("klon")], [28.0, _bild.bind("klon_2")], [29.0, _klon_aus],
			]
		"plasma":
			return [
				[1.0, _stelle.bind(Vector2i(-6, 0), Vector2i(2, 0))], [1.1, _angriff.bind("moerser")], [1.35, _bild.bind("moerser_kreise")],
				[2.5, _bild.bind("moerser_einschlag_glut")],
				[6.0, _krone], [6.2, _angriff.bind("wallsprenger")], [6.8, _bild.bind("wallsprenger_ansage")], [8.0, _bild.bind("wallsprenger_stoss")], [8.5, _bild.bind("wallsprenger_gelandet")],
				[11.0, _stelle.bind(Vector2i(-6, 0), Vector2i(-2, 0))], [11.1, _angriff.bind("sturm")], [13.5, _bild.bind("gel")],
				[16.0, _stelle.bind(Vector2i(-6, -1), Vector2i(3, 1))], [16.1, _angriff.bind("abpraller")], [16.3, _bild.bind("abpraller_bahn")],
				[20.0, _frei],
				[25.0, _klon_an], [25.6, _bild.bind("klon")], [28.0, _bild.bind("klon_2")], [29.0, _klon_aus],
			]
		"feuer":   # Plasmawerfer: Wabenschild, Brandspur, Gel brennt, Kronenglut
			var b := Vector2i(-6, 0)
			_lauer = [["schild_auf", func() -> bool: return h.typ._schild != null and h.einheit.position.distance_to(spiel.kommandant.position) < 8.5 * Werte.ZELLE, 0.1, 0.0],
				["schild_treffer", func() -> bool: return h.typ._schild != null and h.einheit.position.distance_to(spiel.kommandant.position) < 4.0 * Werte.ZELLE and h.typ.vor_treffer(10.0) > 0.0, 0.08, 0.0],
				["schild_bricht", func() -> bool: return not h.typ._splitter.is_empty(), 0.1, 0.0], ["schild_bricht2", func() -> bool: return not h.typ._splitter.is_empty(), 0.25, 0.0]]
			return [
				[1.0, _stelle.bind(b, Vector2i(3, 0))], [1.1, _angriff.bind("sturm")], [1.1 + Werte.BOSS_ANSAGE_VORLAUF + 0.3, _bild.bind("spur_ansage")],
				[5.0, _stelle.bind(Vector2i(-2, 0), Vector2i(3, 0))], [5.2, _bild.bind("spur_brennt")],
				[6.0, func() -> void: h.typ._gel_legen(o.karte.mitte(h.kampfplatz.mitte + Vector2i(-1, 2))); h.typ.brandwerk.lege(o.karte.mitte(h.kampfplatz.mitte + Vector2i(-2, 2)))], [6.4, _bild.bind("gel_glimmt")], [7.2, _bild.bind("gel_brennt")],
				[9.0, _krone], [9.1, _angriff.bind("moerser")], [10.2, _bild.bind("krone_moerser")], [10.9, _nick.bind(-0.7)], [11.1, _bild.bind("krone_glueht")], [12.0, _bild.bind("krone_brennt")], [12.1, _nick.bind(-0.12)],
				[14.0, _stelle.bind(b, Vector2i(3, 0))], [14.3, _angriff.bind("sturm")], [18.0, func() -> void: pass],
			]
		"kiten":   # Technogunner: Deckung, Schusslinie von der Kante, Doppelsturm
			var ph := func(p: String) -> Callable: return func() -> bool: return str(h.angriff.get("phase", "")) == p
			_lauer = [["absetzen", ph.call("bunker_hin"), 0.2, 0.0], ["kante_linie", ph.call("bunker_tritt"), 0.25, 0.0], ["salve", ph.call("bunker_salve"), 0.2, 0.0], ["zurueck", ph.call("bunker_zurueck"), 0.3, 0.0],
				["sturm_lauf", ph.call("sturm_lauf"), 0.4, 0.0], ["sturm_kreis", ph.call("sturm_ansage"), 0.5, 0.0], ["zweiter_sturm", func() -> bool: return h.typ.doppelstuerme > 0 and str(h.angriff.get("phase", "")) == "sturm_ansage", 0.4, 0.0]]
			return [[0.5, _stelle.bind(Vector2i(-4, 0), Vector2i(4, 1))], [2.5, _angriff.bind("bunker")],
				[12.0, _stelle.bind(Vector2i(-5, -2), Vector2i(4, 1))], [12.1, _angriff.bind("sturmring")], [12.1 + Werte.BOSS_ANSAGE_VORLAUF + 0.1, func() -> void: h.angriff["doppel"] = true], [19.0, func() -> void: pass]]
		"pirsch":
			var d: NemesisSniperDunkel = h.typ.dunkel
			_lauer = [["abtauchen", func() -> bool: return d.phase == "abtauchen", 0.12, 0.0], ["abtauchen_spaet", func() -> bool: return d.phase == "abtauchen", 0.25, 0.0],
				["umsetzen", func() -> bool: return d.phase == "umsetzen", 0.5, 0.0], ["auftauchen_blitz", func() -> bool: return d._blitz >= 0.0, 0.2, 0.0],
				["schuss", func() -> bool: return d._gefeuert, 0.1, 0.0], ["sturm", func() -> bool: return d.phase == "angriff" and str(h.angriff.get("art", "")) == "sturm", 0.4, 0.0]]
			return [[0.5, _frei]]
		"schuetzen":
			var el: NemesisEliteSchuetzen = h.typ.elite
			var ruhig := func() -> void:
				h.typ.dunkel.aus()
				h.typ.dunkel.an = true   # hell: es geht um die Schützen
			_lauer = [["beamen", func() -> bool: return el.liste.size() >= 3, 0.25, 0.0], ["alle_geschuetzt", func() -> bool: return el.liste.size() == 6 and el.geschuetzt(el.liste[5]), 0.4, 0.0],
				["zielen", func() -> bool: return el._wechsel < 4.0 and el.liste.any(func(x: Dictionary) -> bool: return bool(x["leuchtet"])) and el.liste.any(func(x: Dictionary) -> bool: return str(x["schild"]) == ""), 0.3, 0.0],
				["wechsel", func() -> bool: return el.liste.any(func(x: Dictionary) -> bool: return str(x["schild"]) == "aufbau") and el.liste.any(func(x: Dictionary) -> bool: return str(x["schild"]) == ""), 0.3, 0.0],
				["danach", func() -> bool: return el.liste.any(func(x: Dictionary) -> bool: return str(x["schild"]) == "ab") and el.liste.any(func(x: Dictionary) -> bool: return str(x["schild"]) == ""), 1.2, 0.0]]
			return [[0.1, ruhig], [0.2, func() -> void: h.beginne_angriff("zielmarkierung")]]
		"luft", "luft2":   # Sonde 7: jeder Angriff der Luft einmal, der Sturz und das Schweben als Bildreihe
			var b := Vector2i(-4, -1)
			var k := Vector2i(3, 1)
			return [
				[0.5, _stelle.bind(b, k)], [0.6, _reihe.bind("schweben", 1.6, 0.1)],
				[3.0, _stelle.bind(b, k)], [3.1, _angriff.bind("schub")], [3.2, _reihe.bind("sturz", 2.6 if art == "luft2" else 1.9, 0.0667)],
				[8.0, _stelle.bind(b, k)], [8.1, _angriff.bind("mg")], [8.6, _bild.bind("mg_ansage")], [9.05, _bild.bind("mg_feuer")], [9.2, _bild.bind("mg_feuer2")], [9.9, _bild.bind("mg_quer")],
				[12.0, _stelle.bind(b, k)], [12.1, _angriff.bind("sturz")], [13.0, _bild.bind("granaten")], [13.6, _bild.bind("granaten2")],
				[17.0, _stelle.bind(b, k)], [17.1, _angriff.bind("ueberflug")], [17.7, _bild.bind("flug_ansage")], [18.35, _bild.bind("flug")], [18.6, _bild.bind("flug_teppich")],
				[21.5, func() -> void: pass],
			]
		"sonde", "krone", "dunkel":
			return [[0.5, _frei]]
	return []


## Plasmawerfer: Brakk auf eine Rand-Krone (links oben).
func _krone() -> void:
	var kp := h.kampfplatz
	var z := kp.mitte + Vector2i(-BrakkKampfplatz._halb().x, -3)
	h.angriff = {}
	h.einheit.position = o.karte.mitte(kp.mitte + Vector2i(-1, -1))
	var k: Kommandant = spiel.kommandant
	k.oben = true
	k.posten_zelle = z
	spiel.ego._setze_fuss(o.karte.mitte(z))
	spiel.ego.hoehe = spiel.hd.H


var _blick_auf: Node2D = null   # statt des Bosses


func _auf_elite(i: int) -> void:
	var da: Array = h.typ.eliten.liste.filter(func(x: Dictionary) -> bool: return Nemesis.lebt(x["e"]))
	_blick_auf = da[i % da.size()]["e"] if not da.is_empty() else null


## Die Maschine kommt sofort; der Boss bleibt still, damit der Klon allein im Bild steht.
func _klon_plan() -> Array:
	var greif := func(a: String) -> void:
		if h.klon.laeuft():
			h.klon.e.position = o.karte.mitte(h.kampfplatz.mitte + Vector2i(-1, 0))
			h.klon._letzter = "sturm" if a == "salve" else "salve"
			h.klon.angriff = {}
			h.klon._bis = 0.0
	return [[0.1, func() -> void: h.uhr = maxf(h.uhr, Werte.BOSS_KLON_AB)], [0.2, _stelle.bind(Vector2i(6, 4), Vector2i(4, 0))], [0.3, func() -> void: h._bis_angriff = 999.0],
		[0.4, func() -> void: _blick_auf = null; _auf_ort = h.klon.ort], [Werte.BOSS_KLON_ANSAGE + 0.9, _bild.bind("maschine")], [Werte.BOSS_KLON_ANSAGE + Werte.BOSS_KLON_MASCHINE + 0.2, _bild.bind("tritt_heraus")],
		[4.5, func() -> void: _auf_ort = Vector2.INF; _klon_an()], [4.6, greif.bind("salve")], [4.9, _bild.bind("salve_linien")], [5.3, _bild.bind("salve_schuss")],
		[8.0, func() -> void: h.klon.e.position = o.karte.mitte(h.kampfplatz.mitte + Vector2i(1, 0))], [8.1, _bild.bind("nah")],
		[9.0, greif.bind("sturm")], [9.5, _bild.bind("sturm_ansage")], [10.3, _bild.bind("sturm_lauf")],
		[13.0, func() -> void: _auf_ort = h.klon.e.position; h.klon._weg("gefallen")], [13.15, _bild.bind("aufloesen")], [13.6, func() -> void: pass]]


var _auf_ort := Vector2.INF


func _klon_an() -> void:
	_auf_klon = true


func _klon_aus() -> void:
	_auf_klon = false


var _nick_jetzt := -0.12


func _nick(n: float) -> void:
	_nick_jetzt = n


var _reihe_name := ""
var _reihe_rest := 0.0
var _reihe_takt := 0.1
var _reihe_in := 0.0


## Ab jetzt `sek` Sekunden lang alle `takt` Sekunden ein Bild (mit --fixed-fps starten, sonst ruckelt das Speichern).
func _reihe(name: String, sek: float, takt: float) -> void:
	_reihe_name = name
	_reihe_rest = sek
	_reihe_takt = takt
	_reihe_in = 0.0
