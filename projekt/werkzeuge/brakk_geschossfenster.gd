extends SceneTree
## 2.12. (Block BE1): Fenster-Werkzeug – Standbilder und GIF-Einzelbilder der Geschosse und Angriffe auf Brakk
## aus der Ego-Sicht. Die Schützen sind stehende Attrappen (ohne eigene Logik); die Geschosse laufen über dieselben
## Funktionen wie im Spiel (brakk_geschosse.gd, effekte.gd, main.schuss).
##
##   TD_OFFLINE=1 godot --path . -s werkzeuge/brakk_geschossfenster.gd -- <ordner> [szene,szene,…|alle] [1080|720] [vorher]
## „vorher“: Kuppel als 2D wie vor BE3 (HdKuppel.an = false) – für die Vorher-GIFs der Kuppel.
##
## Speichert <ordner>/still/<szene>.png (volle Auflösung, zum Standbild-Zeitpunkt) und <ordner>/gif/<szene>_0000.png …
## (640×360, jedes Bild) für die GIFs. Rechter Bildschirm, ohne Fokus. Schreibt nicht ins Profil.

var spiel: Node
var ego: EgoModus
var bg: BrakkGeschosse
var ordner := "user://geschossfenster"
var hoehe := 1080
var warte := 30
var szenen: Array = []
var _i := -1
var _t := 0.0
var _n := 0
var _ereignisse: Array = []   # [t, Callable, schon]
var _still: Array = []        # Zeitpunkte für Standbilder
var _still_n := 0
var _dauer := 2.0
var _attrappen: Array = []
var _waende: Array = []
var _p0 := Vector2.ZERO
var _gier0 := 0.0
var _jeden_rahmen: Callable = Callable()
var _kuppel_test := false

const ALLE := ["c_sph", "c_stein", "c_laserturm", "c_biss",
	"r_laser", "r_laser_wand", "r_plasma", "r_scharf", "r_geschuetz", "r_lanze", "r_doppelblitz",
	"n_kegel", "n_durchschuss", "n_markierung", "n_sperrbrand", "n_ausraeuchern", "n_falle",
	"k_treffer", "k_innen", "k_bruch"]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1:
		ordner = a[0]
	szenen = ALLE.duplicate()
	if a.size() >= 2 and a[1] != "alle":
		szenen = Array(a[1].split(","))
	if a.size() >= 3:
		hoehe = int(a[2])
	if a.size() >= 4 and a[3] == "vorher":
		HdKuppel.an = false
	DirAccess.make_dir_recursive_absolute(ordner + "/still")
	DirAccess.make_dir_recursive_absolute(ordner + "/gif")
	var breite := 1920 if hoehe >= 1080 else 1280
	DisplayServer.window_set_size(Vector2i(breite, hoehe))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Engine.max_fps = 30
	BrakkTutorial.erzwingen = false
	Werte.setze_anfuehrer("brakk")
	Werte.brakk_hud = "konsole"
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
	spiel.bauzeit_rest = 999.0   # keine Welle
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null:
			return false
		warte = 70   # Einflug abwarten
		return false
	if bg == null:
		_vorbereiten()
		_naechste()
		return false
	var k: Kommandant = spiel.kommandant
	k.leben = k.max_leben
	k.position = _p0
	ego.gier = _gier0
	_t += dt
	for e: Array in _ereignisse:
		if not bool(e[2]) and _t >= float(e[0]):
			e[2] = true
			(e[1] as Callable).call()
	if _jeden_rahmen.is_valid():
		_jeden_rahmen.call(dt)
	bg.weiter(dt)
	var img := root.get_texture().get_image()
	if _still_n < _still.size() and _t >= float(_still[_still_n]):
		img.save_png("%s/still/%s%s.png" % [ordner, szenen[_i], "" if _still_n == 0 else "_%d" % _still_n])
		_still_n += 1
	var klein := img.duplicate() as Image
	klein.resize(640, 360, Image.INTERPOLATE_BILINEAR)
	klein.save_png("%s/gif/%s_%04d.png" % [ordner, szenen[_i], _n])
	_n += 1
	if _t >= _dauer:
		_naechste()
	return false


func _vorbereiten() -> void:
	for nd: Node in root.find_children("*", "", true, false):
		if nd is BrakkTutorial:
			(nd as BrakkTutorial)._ablehnen()
	bg = spiel.brakk_geschosse
	bg.set_physics_process(false)   # läuft hier von Hand (in der Bauphase würde es sonst geleert)
	var f := ego.brakk.fortschritt
	f.stufe = 9
	f.alle_frei = true
	ego.brakk.max_leben = maxf(ego.brakk.max_leben, 300.0)
	_p0 = spiel.kommandant.position
	_gier0 = ego.gier
	ego.nick = -0.04


func _naechste() -> void:
	_aufraeumen()
	_i += 1
	if _i >= szenen.size():
		print("GESCHOSSFENSTER fertig: %d Szenen" % szenen.size())
		quit(0)
		return
	_t = 0.0
	_n = 0
	_still_n = 0
	_ereignisse.clear()
	_still.clear()
	_jeden_rahmen = Callable()
	_dauer = 2.0
	ego.nick = -0.04
	_aufbau(str(szenen[_i]))
	print("SZENE ", szenen[_i])


func _aufraeumen() -> void:
	if bg != null:
		bg.leeren()
	for a: Node in _attrappen:
		if is_instance_valid(a):
			a.queue_free()
	_attrappen.clear()
	for z: Vector2i in _waende:
		spiel.karte.entferne(z)
	_waende.clear()
	if spiel != null and not spiel.karte.kuppeln.is_empty() and _kuppel_test:
		spiel.karte.kuppeln.clear()
	_kuppel_test = false


# ------------------------------------------------------------------ Hilfen

## Punkt `felder` vor Brakk, um `grad` aus der Blickrichtung gedreht.
func _vor(felder: float, grad: float = 0.0) -> Vector2:
	var v := Vector2(ego._vorne().x, ego._vorne().z).normalized().rotated(deg_to_rad(grad))
	return _p0 + v * felder * Werte.ZELLE


func _bei(t: float, was: Callable) -> void:
	_ereignisse.append([t, was, false])


func _gegner(typ: String, wo: Vector2) -> Gegner:
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, spiel.karte, typ, 1.0, spiel.karte.zelle_bei(wo), 0)
	g.set_physics_process(false)
	g.position = wo
	g._sprite.flip_h = _p0.x < wo.x
	_attrappen.append(g)
	return g


func _einheit(typ: String, wo: Vector2) -> Einheit:
	var e := Einheit.new()
	spiel.figuren.add_child(e)
	e.start(spiel, spiel.karte, typ, spiel.karte.zelle_bei(wo), 1)
	e.position = wo
	e.set_physics_process(false)
	e._sprite.flip_h = _p0.x < wo.x
	_attrappen.append(e)
	return e


func _wand(wo: Vector2) -> Vector2i:
	var z: Vector2i = spiel.karte.zelle_bei(wo)
	if spiel.karte.inhalt(z) != Karte.WALL:
		spiel.karte.setze(z, Karte.WALL)
		_waende.append(z)
	return z


## Turm-Schuss ohne echten Turm: Aufglühen und Schuss wie brakk_geschosse.turm/_turm_feuer.
func _turm(art: String, wo: Vector2) -> void:
	var z := _wand(wo)
	var von: Vector2 = spiel.karte.mitte(z)
	var r := (_p0 - von).normalized()
	var e := {"z": z, "von": von, "ende": von + r * 9.0 * Werte.ZELLE, "t": 0.0, "art": art, "schaden": 1.0,
		"breite": Werte.BRAKK_TURM_BREITE * Werte.ZELLE, "quelle": "", "ziel_h": 0.5, "bild": null, "zweiter": false}
	_jeden_rahmen = func(dt: float) -> void:
		if e.is_empty():
			return
		e["t"] = float(e["t"]) + dt
		if float(e["t"]) >= Werte.BRAKK_TURM_GLUEHEN:
			bg._bild_weg(e)
			bg._turm_feuer(e, bg._ziel())
			e.clear()
		else:
			bg._glueh_bild(e)


# ------------------------------------------------------------------ Szenen

func _aufbau(s: String) -> void:
	match s:
		"c_sph":
			# Battlesphäre (classic): Schuss „sph“, 11 Felder/s
			var q := _vor(6.0, 12.0)
			var g := _gegner("sphaere", q)
			for t: float in [0.2, 0.8, 1.4]:
				_bei(t, func() -> void:
					g._sprite.angriff(1.2)
					bg.schiesse_vorblitz(null, "sph", q + Vector2(0, -6), 0.5, 1.0, "sphaere", ""))
			_still = [0.25, 0.7]   # Vorblitz, dann Geschoss im Flug
			_dauer = 2.0
		"c_stein":
			# Schleuderstein auf Brakk: Bogenwurf auf einen Punkt neben ihm, Landekreis + Warnzeichen (ego_modus)
			var q := _vor(7.0, -10.0)
			_bei(0.1, func() -> void:
				spiel.effekte.wurf(q + Vector2(0, -30), _p0 + Vector2(10, 6), Werte.SCHLEUDER["flugzeit"], func() -> void: pass, "stein", "", Werte.SCHLEUDER_ABWURF))
			_still = [0.1 + Werte.SCHLEUDER_ABWURF + (float(Werte.SCHLEUDER["flugzeit"]) - Werte.SCHLEUDER_ABWURF) * 0.45]
			_dauer = 0.4 + float(Werte.SCHLEUDER["flugzeit"])
		"c_laserturm":
			# Myr-Laser (Zonenbau „laser“): ohne Flugzeit, main.schuss → 2D-Deckschicht
			var q := _vor(5.0, 8.0)
			for t: float in [0.2, 1.0]:
				_bei(t, func() -> void:
					spiel.schuss(q + Vector2(20, -24), _p0, Color("ff3ad0"))
					bg.strahl_myr(q + Vector2(20, -24), _p0))   # wie zonenbau.gd im Brakk-Modus
			_still = [0.25, 0.3]
			_dauer = 1.6
		"c_biss":
			# Nahkampf (Hund; Drohne, Schildträger, Schwarmgeist, Belagerungsturm-Vorstoß gleich): main.schuss am Boden
			var q := _vor(0.9, 6.0)
			var g := _gegner("hund", q)
			for t: float in [0.2, 1.0]:
				_bei(t, func() -> void:
					g._sprite.angriff(0.8)
					spiel.schuss(q, _p0, Color("ff7ad9")))
			_still = [0.25, 0.32]
			_dauer = 1.6
		"r_laser":
			# Technogunner (Befehl 24): Laser, 14 Felder/s, rot
			var q := _vor(7.0, 10.0)
			var e := _einheit("technogunner", q)
			for t: float in [0.2, 0.7, 1.2]:
				_bei(t, func() -> void: bg.schiesse_vorblitz(null, "laser", q + Vector2(0, -10), 0.45, 1.0, "technogunner", ""))
			_still = [0.25, 0.7]
			_dauer = 1.8
		"r_laser_wand":
			# verfehlter Laser schlägt in einen Erdwall neben Brakk ein
			var q := _vor(7.0, 25.0)
			_einheit("technogunner", q)
			var w: Vector2 = spiel.karte.mitte(_wand(_vor(3.0, -25.0)))
			w = w.move_toward(q, Werte.ZELLE * 1.0)   # Zielpunkt im freien Feld vor der Mauer
			for t: float in [0.2, 0.8]:
				_bei(t, func() -> void: bg.schiesse("laser", q + Vector2(0, -10), 0.45, 1.0, "technogunner", "", 1.0, w))
			_still = [0.2 + q.distance_to(w) / (14.0 * Werte.ZELLE) * 0.6, 0.2 + q.distance_to(w) / (14.0 * Werte.ZELLE) + 0.04]
			_dauer = 1.6
		"r_plasma":
			# Plasmawerfer: langsamer Ball, Vorwarnkreis am Landepunkt
			var q := _vor(6.0, -8.0)
			_einheit("plasmawerfer", q)
			_bei(0.2, func() -> void: bg.schiesse("plasma", q + Vector2(0, -10), 0.45, 1.0, "plasmawerfer", ""))
			_still = [0.8, 1.2]
			_dauer = 2.2
		"r_scharf":
			# Scharfschütze: 0,6 s Zielstrahl, dann Hitscan
			var q := _vor(8.0, 6.0)
			var e := _einheit("scharfschuetze", q)
			_bei(0.2, func() -> void: bg.scharf(e, q + Vector2(0, -10), 0.45, 10.0 * Werte.ZELLE, 1.0, ""))
			_still = [0.55, 0.83]
			_dauer = 1.4
		"r_geschuetz":
			_turm("geschuetz", _vor(6.0, 10.0))
			_still = [0.2, 0.33]
			_dauer = 1.0
		"r_lanze":
			_turm("lanze", _vor(6.0, -10.0))
			_still = [0.2, 0.33]
			_dauer = 1.0
		"r_doppelblitz":
			# Nemesis Teil 4: zweimal Aufblitzen, der Laser fällt nach dem Tumble-Fenster
			var q := _vor(7.0, 8.0)
			_einheit("technogunner", q)
			var m := q + Vector2(0, -10)
			_bei(0.2, func() -> void: bg.aufblitzen(m, Color("ff5a4a")))
			_bei(0.45, func() -> void: bg.aufblitzen(m, Color("ff5a4a")))
			_bei(0.7, func() -> void: bg.schiesse("laser", m, 0.45, 1.0, "technogunner", ""))
			_still = [0.25, 0.95]
			_dauer = 1.6
		"n_kegel":
			# Nemesis-Fähigkeit Unterdrückungsfeuer: Kegel am Boden, dann Laser-Dauerfeuer (alle 0,15 s)
			var q := _vor(7.0, 8.0)
			_einheit("technogunner", q)
			var r := (_p0 - q).normalized()
			_bei(0.1, func() -> void: bg.kegel_bild(q, r, 14.0, 9.0 * Werte.ZELLE, Color(Color("ff9a3d"), 0.6), 0.6))
			for i in 8:
				_bei(0.7 + i * 0.15, func() -> void:
					bg.schiesse("laser", q, 0.45, 1.0, "technogunner", "", 1.0, q + r.rotated(deg_to_rad(randf_range(-3.0, 3.0))) * 9.0 * Werte.ZELLE))
			_still = [0.4, 1.2]
			_dauer = 2.2
		"n_durchschuss":
			var q := _vor(8.0, -6.0)
			var e := _einheit("scharfschuetze", q)
			_bei(0.1, func() -> void: bg.scharf(e, q, 0.45, 10.0 * Werte.ZELLE, 1.0, "", 1.2, 1.6, Color("fff4c2")))
			_still = [0.9, 1.33]
			_dauer = 1.8
		"n_markierung":
			var q := _vor(8.0, 6.0)
			var e := _einheit("scharfschuetze", q)
			_bei(0.1, func() -> void: bg.scharf(e, q, 0.45, 10.0 * Werte.ZELLE, 1.0, "", Werte.BRAKK_SCHARF_ZIEL_SEK, 1.0, Color("ffa21c")))
			_still = [0.5, 0.73]
			_dauer = 1.3
		"n_sperrbrand":
			var q := _vor(6.0, -8.0)
			_einheit("plasmawerfer", q)
			_bei(0.1, func() -> void: bg.wurf(q, _p0 + Vector2(12, -8), 1.0, 1.0 * Werte.ZELLE, 4.0, 0.0, 1.0, "", false))
			_still = [0.6, 1.25]
			_dauer = 2.0
		"n_ausraeuchern":
			var q := _vor(6.0, 8.0)
			_einheit("plasmawerfer", q)
			_bei(0.1, func() -> void: bg.wurf(q, _p0 + Vector2(-10, 8), 1.6, 1.2 * Werte.ZELLE, 4.0, 0.0, 1.0, "", true))
			_still = [0.9, 1.85]
			_dauer = 2.4
		"n_falle":
			_bei(0.1, func() -> void: bg.falle(_vor(1.6, 0.0), 3.0, 1.5 * Werte.ZELLE, 1.0, ""))
			_still = [1.0, 3.15]
			_dauer = 3.5
		"k_treffer", "k_innen", "k_bruch":
			# BE3: Schildkuppel (Testkuppel ohne Generator) – Steine prallen ab (main._prallt_ab), Bruch über KuppelWaben.bruch
			var m := _vor(4.5, 0.0) if s != "k_innen" else _p0 + Vector2(0, -8)
			var r := 2.4 * Werte.ZELLE
			var kuppel := [m, r, Vector2i(-99, -99)]
			spiel.karte.kuppeln.append(kuppel)
			_kuppel_test = true
			var q := _vor(9.0, 25.0)
			var ziele: Array = [m + Vector2(-40, 30), m + Vector2(35, 60), m + Vector2(-10, 90), m + Vector2(60, -20), m + Vector2(-70, 10)]
			for i in ziele.size():
				var z: Vector2 = ziele[i] if s != "k_innen" else m + ((ziele[i] as Vector2) - m) * 0.9 + Vector2(0, -60)
				_bei(0.1 + i * 0.35, func() -> void:
					spiel.effekte.wurf(q, z, 0.7, func() -> void: spiel._prallt_ab(z), "stein"))
			if s == "k_bruch":
				_bei(1.4, func() -> void:
					spiel.karte.kuppeln.erase(kuppel)
					spiel.karte.waben.bruch(kuppel, spiel.karte._zeit))
				_still = [1.0, 1.55, 1.65]
				_dauer = 2.2
			else:
				_still = [0.95, 1.3, 1.65]
				_dauer = 2.6
			if s == "k_innen":
				ego.nick = 0.12
		_:
			push_warning("unbekannte Szene " + s)
			_dauer = 0.1
