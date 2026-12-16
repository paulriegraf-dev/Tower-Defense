extends SceneTree
## 2.12. (Block M): Fenster-Werkzeug – jede Ring- und Fähigkeitswirkung Brakks als Standbild, gleich gestellt in allen
## vier Spielarten (Kontaktbogen), dazu Einzelbilder einer Szene fürs GIF.
##
##   TD_OFFLINE=1 godot --path . --position 1920,0 -s werkzeuge/brakk_effektfenster.gd -- <modus> <ordner> [szene,…|alle] [ring] [gif] [haende]
##
## modus: classic, befehl24, bossarena, uebung. Szenen siehe ALLE, dazu „saeule“ (ganzer Ablauf) und „vergeltung“
## (Bossarena). ring: aktiver Ring (Standard durchschuss = Gelb, die schwierigste Farbe).
## <ordner>/<modus>_<szene>.png; mit „gif“ zusätzlich <ordner>/<modus>_<szene>_gif_<ms>.png (640×360, Zeit im Namen).
## ACHTUNG Maus: Die Ego-Sicht fängt sie jedes Bild ein, das Werkzeug kann das nicht verhindern. Sitzt jemand am
## Rechner, in einer Kopie des Projekts laufen lassen, in der `= Input.MOUSE_MODE_CAPTURED` durch VISIBLE ersetzt ist
## (und `window/size/no_focus=true` in project.godot steht).

const ALLE := ["schuss", "ladestrahl", "anker", "treppe", "bruecke", "sprung", "tumble", "absprung", "klinge", "zeitlupe",
	"saeule_vorlauf", "saeule_einschlag", "saeule_ende", "klon", "kuppel", "geschoss"]

var spiel: Node
var ego: EgoModus
var modus := "classic"
var ordner := "user://effekte"
var szenen: Array = []
var ring := "durchschuss"
var gif := false
var t := 0.0
var bereit := false
var _i := -1
var _t := 0.0
var _plan: Array = []          # [Sekunde, Callable]
var _still := 0.5
var _fertig := false
var _dauer := 1.0
var _p0 := Vector2.ZERO
var _v := Vector2.RIGHT
var _fest := true              # Brakk steht still
var _waende: Array = []
var _weg: Array = []
var _bilder: Array = []        # [ms, Image]
var _kuppel: Array = []
var _uhr := 0
var _jeden := Callable()


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	modus = a[0] if a.size() > 0 else modus
	ordner = a[1] if a.size() > 1 else ordner
	szenen = ALLE.duplicate() if a.size() < 3 or a[2] == "alle" else Array(a[2].split(","))
	ring = a[3] if a.size() > 3 else ring
	gif = a.has("gif")
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(1920, 0))
	Engine.max_fps = 60
	seed(7)
	Nemesis.datei = "user://nemesis_test.json"
	BrakkTutorial.erzwingen = false
	Werte.setze_anfuehrer("brakk")
	Werte.brakk_hud = "haende" if a.has("haende") else "konsole"
	var main_skript: GDScript = load("res://scripts/main.gd")
	match modus:
		"befehl24", "bossarena":
			OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
			Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
			BrakkBossarena.laeuft = modus == "bossarena"
			main_skript.set("naechster_start", "normal")
		"uebung":
			BrakkTutorial.direkt = true
			main_skript.set("naechster_start", "brakk")
		_:
			main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(dt: float) -> bool:
	if paused:
		var h: Variant = spiel.get("_hud")
		if h != null:
			h.pause_aus()
		paused = false
	t += dt
	ego = spiel.ego
	if ego == null or t < 1.0:
		return false
	if spiel.tutorial is BrakkTutorial and modus != "uebung":
		(spiel.tutorial as BrakkTutorial)._ablehnen()
	var o: Order24 = spiel.order24
	if o != null and not bereit:
		o.verrat_ueberspringen = true
	if o == null:
		spiel.bauzeit_rest = 999.0
	var k: Kommandant = spiel.kommandant
	k.leben = k.max_leben
	if modus == "bossarena" and o != null and bereit:
		o.herausforderer._bis_angriff = 999.0
		o.herausforderer._vergeltung_in = 999.0
	if not bereit:
		if t < 7.0 or ego.landet() or (modus == "bossarena" and o.herausforderer.zustand != "duell" and t < 40.0):
			return false
		if modus == "bossarena" and not o.herausforderer.kampfplatz.zu() and t < 40.0:
			return false
		_vorbereiten()
		return false
	var jetzt := Time.get_ticks_usec()
	_t += clampf((jetzt - _uhr) / 1000000.0, 0.0, 0.1)   # wie die Ego-Sicht: Echtzeit
	_uhr = jetzt
	if _fest:
		k.position = _p0
	while not _plan.is_empty() and _t >= float(_plan[0][0]):
		(_plan.pop_front()[1] as Callable).call()
	if _jeden.is_valid():
		_jeden.call(dt)
	var img: Image = null
	if (not _fertig and _t >= _still) or gif or _t >= _dauer:
		Ruckelwaechter.ueberspringen()   # Bild aufnehmen/speichern ist kein Hänger des Spiels (TD_RUCKEL)
	if not _fertig and _t >= _still:
		_fertig = true
		img = _aufnahme()
		img.save_png("%s/%s_%s.png" % [ordner, modus, szenen[_i]])
	if gif:
		img = img if img != null else _aufnahme()
		img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
		_bilder.append([int(_t * 1000.0), img])
	if _t >= _dauer:
		for b: Array in _bilder:
			(b[1] as Image).save_png("%s/%s_%s_gif_%05d.png" % [ordner, modus, szenen[_i], int(b[0])])
		_bilder.clear()
		_naechste()
	return false


## Headless (nur Probelauf ohne Bild): schwarzes Bild.
func _aufnahme() -> Image:
	if DisplayServer.get_name() == "headless":
		return Image.create(64, 36, false, Image.FORMAT_RGB8)
	return root.get_texture().get_image()


func _vorbereiten() -> void:
	var f := ego.brakk.fortschritt
	f.stufe = 9
	f.alle_frei = true
	f.ringe.clear()
	for r: String in [ring] + ["laser", "feuerteam", "plasmagel", "bollwerk"].filter(func(x: String) -> bool: return x != ring):
		f.ringe.append(r)
		f.ring_stufen[r] = 2
	f.gewaehlt = 0
	f.ulti_ladung = 999
	spiel.kommandant.max_leben = maxf(spiel.kommandant.max_leben, 300.0)
	if spiel.order24 != null:
		spiel.order24.ladungen = 1
	var start: Vector2i = spiel.karte.zelle_bei(ego._fuss2d())
	if modus == "bossarena":
		start = spiel.order24.herausforderer.kampfplatz.mitte + Vector2i(-5, 0)
	_platz(start)
	bereit = true
	_naechste()


## Nächster freier Platz: Brakk, dahinter 8 Felder frei, je ein Feld zu beiden Seiten.
func _platz(start: Vector2i) -> void:
	var beste := 9999.0
	for x in range(2, Werte.SPALTEN - 2):
		for y in range(2, Werte.ZEILEN - 2):
			var z := Vector2i(x, y)
			var d := Vector2(z - start).length()
			if d >= beste:
				continue
			for r: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				if _frei(z, r):
					beste = d
					_p0 = spiel.karte.mitte(z)
					_v = Vector2(r)
					break
	print("PLATZ %s: %s Richtung %s, %.1f Felder vom Start" % [modus, spiel.karte.zelle_bei(_p0), _v, beste])


func _frei(z: Vector2i, r: Vector2i) -> bool:
	for i in range(0, 8):
		for q in [-1, 0, 1]:
			var c: Vector2i = z + r * i + Vector2i(-r.y, r.x) * q
			if not spiel.karte.in_karte(c) or not spiel.karte.ist_begehbar(c) or ego.hd.ist_hoch(c):
				return false
	return true


func _vor(felder: float, quer: float = 0.0) -> Vector2:
	return _p0 + (_v * felder + Vector2(-_v.y, _v.x) * quer) * Werte.ZELLE


func _wand(felder: float, quer: float = 0.0) -> void:
	var z: Vector2i = spiel.karte.zelle_bei(_vor(felder, quer))
	if spiel.karte.inhalt(z) != Karte.WALL:
		spiel.karte.setze(z, Karte.WALL)
		_waende.append(z)


func _bei(s: float, was: Callable) -> void:
	_plan.append([s, was])


func _naechste() -> void:
	for z: Vector2i in _waende:
		spiel.karte.entferne(z)
	_waende.clear()
	for n: Variant in _weg:
		if is_instance_valid(n):
			spiel.gegner.erase(n)
			(n as Node).queue_free()
	_weg.clear()
	if not _kuppel.is_empty():
		spiel.karte.kuppeln.erase(_kuppel)
		_kuppel = []
	if spiel.klonmaschine != null:
		spiel.klonmaschine.queue_free()
		spiel.klonmaschine = null
	ego._treppe_rest = 0.0
	ego.lichtwerk._bruecke_rest = 0.0
	ego.lichtwerk._haken_los()
	ego._flug = Vector2.ZERO
	ego.steig = 0.0
	ego.hoehe = 0.0
	var k: Kommandant = spiel.kommandant
	k.oben = false
	k.klon_genutzt = false
	k.zustand = Einheit.Zustand.BODEN
	k.posten_zelle = Karte.KEINE
	if ego.saeule._zeitlupe > 0.0:
		ego.saeule._zeitlupe_aus()
	ego.saeule._saeule_rest = 0.0
	ego.saeule._zeitlupe_rest = 0.0
	ego.lichtwerk._anker_rest = 0.0
	ego.lichtwerk._bruecke_cd = 0.0
	ego._tumble_rest = 0.0
	ego.brakk.e_rest = 0.0
	ego.brakk.fortschritt.gewaehlt = 0
	ego._setze_fuss(_p0)
	_i += 1
	if _i >= szenen.size():
		print("EFFEKTE %s fertig: %d Szenen" % [modus, szenen.size()])
		quit(0)
		return
	_plan.clear()
	_jeden = Callable()
	_fest = true
	_fertig = false
	_t = 0.0
	_uhr = Time.get_ticks_usec()
	ego.gier = atan2(-_v.x, -_v.y)
	ego.nick = -0.08
	_aufbau(str(szenen[_i]))


func _aufbau(s: String) -> void:
	_still = 1.0
	_dauer = 1.6
	match s:
		"schuss":
			for q in [-1, 0, 1]:
				_wand(5, q)
			_still = 1.06
			for i in 3:
				_bei(0.4 + i * 0.3, func() -> void: ego._schiess())
		"ladestrahl":
			for q in [-1, 0, 1]:
				_wand(6, q)
			_bei(0.8, func() -> void: ego._lanze_feuer())
			_still = 0.9
		"anker":
			for q in [-1, 0, 1]:
				_wand(5, q)
			ego.nick = -0.02
			_bei(0.6, func() -> void:
				ego.nick = _nick_zu(5.0, ego.hd.H - 0.06)
				ego.lichtwerk._anker_start())
			_still = 1.1
		"treppe":
			for q in [-1, 0, 1]:
				_wand(5, q)
			ego.nick = _nick_zu(5.0, 0.5)
			_bei(0.5, func() -> void: ego.lichtwerk._versuche_klettern(true))
			_still = 1.4
			_dauer = 1.9
		"bruecke":
			_wand(0)
			_wand(5)
			_bei(0.4, func() -> void:
				var k: Kommandant = spiel.kommandant
				k.oben = true
				k.zustand = Einheit.Zustand.AUF_POSTEN
				k.posten_zelle = spiel.karte.zelle_bei(_p0)
				ego.hoehe = ego.hd.H)
			_bei(0.6, func() -> void:
				ego.nick = -0.35
				ego.lichtwerk._versuche_bruecke())
			_still = 1.5
			_dauer = 2.0
		"sprung":
			_bei(0.4, func() -> void:
				ego.nick = -1.0
				ego.hoehe = 0.5
				ego.lichtwerk._doppelsprung())
			_still = 0.62
		"tumble":
			for q in [-1, 0, 1]:
				_wand(6, q)
			_bei(0.5, func() -> void:
				ego._tumble_schuss_bis = Time.get_ticks_msec() + 5000
				ego._schiess())
			_still = 0.55
		"absprung":
			ego.nick = -0.25
			_bei(0.5, func() -> void: ego.lichtwerk._druckwelle(_vor(2.6)))
			_still = 0.64
		"klinge":
			ego.brakk.fortschritt.gewaehlt = ego.brakk.fortschritt.ringe.find("durchschuss") if ego.brakk.fortschritt.ringe.has("durchschuss") else 0
			_bei(0.2, func() -> void: ego.saeule._zeitlupe_start())
			_bei(1.0, func() -> void:
				ego._takt = 0.0
				ego.ringwerk._klinge_schlag())
			_still = 1.1
		"zeitlupe":
			ego.brakk.fortschritt.gewaehlt = ego.brakk.fortschritt.ringe.find("laser")
			_bei(0.2, func() -> void: ego.saeule._zeitlupe_start())
			_still = 1.0
		"saeule_vorlauf", "saeule_einschlag", "saeule_ende", "saeule":
			for q in [-0.5, 0.6]:
				_gegner("hund", _vor(5.0, q))
			_bei(0.2, func() -> void:
				ego.saeule._saeule_x()
				ego.saeule._saeule_bestaetigen(_vor(5.0), _v))
			_still = {"saeule_vorlauf": 1.35, "saeule_einschlag": 1.95, "saeule_ende": 2.42}.get(s, 1.95)
			_dauer = 3.2 if not ring == "minigun" else 5.8
		"vergeltung", "vergeltung_ansage", "vergeltung_aussen":   # nur Bossarena: Lichtsäule der Bosse
			var h: NemesisHerausforderer = spiel.order24.herausforderer
			_bei(0.1, func() -> void:
				h.angriff = {}
				h.einheit.position = _vor(6.5, 1.5)
				h.lichtsaeule_an())
			if s == "vergeltung_aussen":
				_bei(0.8, func() -> void:   # das Ziel steht fest: hinaus und zurückschauen
					_fest = false
					ego._setze_fuss(_vor(6.0))
					ego.gier += PI)
			_still = 1.4 if s == "vergeltung_ansage" else 3.0
			_dauer = 6.5
		"klon":
			_bei(0.3, func() -> void: print("KLON ", spiel.stelle_klonmaschine(spiel.karte.zelle_bei(_vor(3.5)))))
			_still = 1.0
		"kuppel":
			_kuppel = [_vor(5.0), 2.2 * Werte.ZELLE, Vector2i(-99, -99)]
			spiel.karte.kuppeln.append(_kuppel)
			_bei(0.3, func() -> void:
				spiel.effekte.wurf(_vor(7.0, 3.0), _vor(4.5, 0.4), 0.7, func() -> void: spiel._prallt_ab(_vor(4.5, 0.4)), "stein"))
			_still = 1.15
		"geschoss":
			var bg: BrakkGeschosse = spiel.brakk_geschosse
			_bei(0.3, func() -> void: bg.schiesse_vorblitz(null, "laser", _vor(7.0, 1.2), 0.5, 1.0, "technogunner", ""))
			_jeden = func(dt: float) -> void:
				if spiel.phase == 0 and spiel.order24 == null:
					bg.weiter(dt)
			if spiel.phase == 0 and spiel.order24 == null:
				bg.set_physics_process(false)
			_still = 0.8 if spiel.order24 == null else 0.62   # in Befehl 24 läuft die Spielzeit schneller


func _nick_zu(felder: float, h: float) -> float:
	return atan2(h - ego.hd.kamera.global_position.y, felder - 0.5)


func _gegner(typ: String, wo: Vector2) -> void:
	if spiel.order24 != null:
		return   # dort trifft Brakk den Technoclan, keine Myriaden
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, spiel.karte, typ, 30.0, spiel.karte.zelle_bei(wo), 0)
	g.set_physics_process(false)
	g.position = wo
	spiel.gegner.append(g)
	_weg.append(g)
