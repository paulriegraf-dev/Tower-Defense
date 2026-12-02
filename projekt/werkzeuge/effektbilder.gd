extends SceneTree
## 1.12. (Einheiten-Grafik E6): Turm- und Schusseffekte einzeln ansehen (Fenster, ohne Spiel):
##
##   godot --path . --windowed --resolution 1280x720 --position 2020,60 -s werkzeuge/effektbilder.gd -- <Bildordner> [teil] [grafik=hd]
##
## Teile: (leer) Lanzenstrahl und Truppenschüsse in den Kennfarben · `flaechen` ein einzelnes Brandfeld, zwei
## überlappende und ein Plasmagel · Block E (1.12.): `frost` Frostpuls in vier Stufen, Schockfrost (Blitz, Rand),
## Eisrest unter Gegnern in drei Stufen und die Eisplatte (ganz, gesprungen, zerfallen); dazu ein doppelt
## vergrößertes Nahbild.
##
## Speichert eine Bildfolge (bild_00 …) für Kontaktbogen und GIF; Teile von Block E speichern Standbilder
## <teil>.png und <teil>_nah.png.

var ordner := "user://effektbilder"
var e: Effekte
var t := 0.0
var _bild := 0
var _naechstes := 0.0
var teil := ""
var flaechen := false
var _spiel: Node2D
var _kamera: Camera2D
const TAKT := 1.0 / 30.0
const STAND := ["frost", "funk", "heil", "kuppel", "fahne", "einschlag"]   # Teile mit Standbildern statt Bildfolge
const NAH := {"frost": Vector2(60, 380), "funk": Vector2(520, 40), "heil": Vector2(40, 380), "kuppel": Vector2(20, 120), "fahne": Vector2(300, 80), "einschlag": Vector2(40, 60)}   # linke obere Ecke des Nahbilds (Zoom 2)
var _laeufer: Array = []   # Fahne: Gegner-Stellvertreter, die nach rechts laufen (Schweif)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if i == 0:
			ordner = str(a[0])
		elif str(a[i]) == "grafik=hd":
			Werte.grafik_hd = true
		else:
			teil = str(a[i])
	flaechen = teil == "flaechen"
	DirAccess.make_dir_recursive_absolute(ordner)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Werte.grafik_neu = true
	var grund := ColorRect.new()
	grund.color = Color("5a7d3a")
	grund.size = Vector2(1280, 720)
	root.add_child(grund)
	# Stellvertreter fürs Spiel: Effekte lesen dort die Gegnerliste (Eisrest)
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar gegner: Array = []\n"
	s.reload()
	_spiel = Node2D.new()
	_spiel.set_script(s)
	root.add_child(_spiel)
	e = Effekte.new()
	_spiel.add_child(e)
	e.set_physics_process(false)   # Zeit läuft hier von Hand (unabhängig von der Spielgeschwindigkeit)
	_kamera = Camera2D.new()
	_kamera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	root.add_child(_kamera)
	_kamera.make_current()


## Gegner-Stellvertreter: Node2D mit `gefroren`/`eingefroren` und dem ersten Bild des Hundes darüber.
func _gegner(p: Vector2, gefroren: float) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar gefroren := 0.0\nvar eingefroren := 0.0\n"
	s.reload()
	var g := Node2D.new()
	g.set_script(s)
	g.position = p
	g.set("gefroren", gefroren)
	var d := Werte.grafik_daten(Werte.GEGNER["hund"])
	var bild := Sprite2D.new()
	bild.texture = load(str(d["blatt"]))
	var zelle := float(d["zelle"])
	bild.region_enabled = true
	bild.region_rect = Rect2(0, zelle, zelle, zelle)
	bild.scale = Vector2.ONE * float(d["massstab"])
	bild.position = Vector2(0, -zelle * float(d["massstab"]) * 0.5 + 16.0)
	g.add_child(bild)
	_spiel.add_child(g)
	(_spiel.get("gegner") as Array).append(g)
	return g


func _feuern() -> void:
	if teil == "frost":
		_frost()
		return
	if teil == "funk":
		_funk()
		return
	if teil == "heil":
		_heil()
		return
	if teil == "kuppel":
		_kuppel()
		return
	if teil == "fahne":
		_fahne()
		return
	if teil == "einschlag":
		_einschlag()
		return
	if flaechen:
		var r := 1.1 * Werte.ZELLE
		e.brand(Vector2(220, 360), r, 99.0)
		e.brand(Vector2(560, 340), r, 99.0)
		e.brand(Vector2(660, 400), r, 99.0)
		e.gel(Vector2(960, 340), r, 99.0)
		e.gel(Vector2(1070, 400), r, 99.0)
		return
	e.lanzenstrahl(Vector2(120, 140), Vector2(1150, 140), 6.0)
	var y := 280.0
	for kenn: String in ["", "panzerknacker", "sperrfeuer", "lafette", "feuerleitung"]:
		e.neu_schuss(Vector2(120, y), Vector2(520, y), Color("7fe0ff"), kenn)
		e.neu_schuss(Vector2(640, y), Vector2(1150, y), Color("9dff8a"), kenn)
		y += 80.0


## Block E1: obere Reihe Frostpuls bei 15/35/60/85 % seiner Zeit (Radius 2 Felder), Schockfrost-Blitz und -Rand;
## untere Reihe Eisrest voll/halb/wenig und Eisplatte ganz/gesprungen/zerfallen unter Hunden.
func _frost() -> void:
	var r := 2.0 * Werte.ZELLE
	var x := 150.0
	for k: float in [0.15, 0.35, 0.6, 0.85]:
		e.welle(Vector2(x, 160), r, Color("bfefff"), "frostpuls", 0.8)
		e._ringe[-1][3] = k * 0.8
		x += 250.0
	e.welle(Vector2(1150, 160), r * 0.55, Color.WHITE, "schockfrost", 0.5)
	e._ringe[-1][3] = 0.03
	x = 110.0
	for gf: float in [2.0, 0.6, 0.25]:
		_gegner(Vector2(x, 470), gf)
		x += 170.0
	for rest: float in [0.4, 0.15, 0.05]:
		var g := _gegner(Vector2(x, 470), 2.0)
		g.set("eingefroren", 0.5)
		e._platten.append([g, rest, 0.5])
		x += 170.0
	e.welle(Vector2(1150, 560), r * 0.55, Color.WHITE, "schockfrost", 0.5)
	e._ringe[-1][3] = 0.3


## Block E2: Funkpuls (Radius 2 Felder) bei 30 % und 55 % seiner Zeit, dann mit Peilsender und mit Verstärker (55 %).
## Je Ring zwei Stellungen (graue Felder): eine genau unter der Kante (hell), eine kurz dahinter (verglimmt).
func _funk() -> void:
	var r := 2.0 * Werte.ZELLE
	var x := 170.0
	for v: Array in [[0.3, false, false], [0.55, false, false], [0.55, true, false], [0.55, false, true]]:
		var m := Vector2(x, 200)
		var k: float = v[0]
		var weite := r * (1.0 - (1.0 - k) * (1.0 - k))
		var st: Array = [m + Vector2(weite, 0), m + Vector2.from_angle(2.3) * (weite - 22.0)]
		for p: Vector2 in st:
			var feld := ColorRect.new()
			feld.color = Color("4e6571")
			feld.size = Vector2(56, 56)
			feld.position = p - feld.size * 0.5
			_spiel.add_child(feld)
			_spiel.move_child(feld, 0)
		e.funkpuls(m, r, Color("ffd34d"), st, v[1], v[2])
		e._ringe[-1][3] = k * 1.5
		x += 300.0


## Block E3: oben Heil-Aura (1,5 Felder) bei 15/40/70 % und der Lazarett-Aufsteh-Blitz bei 10/35/65 %; unten das
## Plus über Truppen bei 10/30/50/75 % und Instandsetzungs-Funken (kleiner Stoß, Abschluss-Stoß) zu zwei Zeiten.
func _heil() -> void:
	var gruen := Color("7dff9a")
	var x := 130.0
	for k: float in [0.15, 0.4, 0.7]:
		e.welle(Vector2(x, 230), 1.5 * Werte.ZELLE, gruen, "heilaura", 0.9)
		e._ringe[-1][3] = k * 0.9
		x += 230.0
	x = 800.0
	for k: float in [0.1, 0.35, 0.65]:
		e.aufstehen(Vector2(x, 250), gruen)
		e._ringe[-1][3] = k * 0.7
		x += 160.0
	x = 100.0
	for k: float in [0.1, 0.3, 0.5, 0.75]:
		var f := ColorRect.new()
		f.color = Color("644170")
		f.size = Vector2(24, 40)
		f.position = Vector2(x - 12, 540 - 30)
		_spiel.add_child(f)
		_spiel.move_child(f, 0)
		e.heilplus(Vector2(x, 540), gruen)
		e._pluse[-1][1] = k * e.PLUS_SEK
		x += 100.0
	x = 560.0
	for v: Array in [[1.0, 0.1], [1.0, 0.25], [3.0, 0.12], [3.0, 0.3]]:
		e.funken(Vector2(x, 600), v[0])
		e._ringe[-1][3] = v[1]
		x += 170.0


## Block E4: Waben-Kuppel (Radius 2,5 Felder) mit drei Treffern verschiedenen Alters, zwei Kuppeln im Bruch
## (0,08 s und 0,2 s), unten eine kleine Kuppel (1,6 Felder) für das Muster bei wenig Fläche.
func _kuppel() -> void:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar waben: KuppelWaben\nvar kuppeln: Array = []\nvar zeit := 10.0\nfunc _draw() -> void:\n\twaben.zeichne(self, kuppeln, zeit)\n"
	s.reload()
	var ebene := Node2D.new()
	ebene.set_script(s)
	var w := KuppelWaben.new()
	ebene.set("waben", w)
	var r := 2.5 * Werte.ZELLE
	var k1 := [Vector2(200, 300), r, Vector2i(0, 0)]
	var k4 := [Vector2(200, 600), 1.6 * Werte.ZELLE, Vector2i(9, 9)]
	ebene.set("kuppeln", [k1, k4])
	for t: Array in [[Vector2(260, 200), 0.03], [Vector2(120, 330), 0.12], [Vector2(280, 380), 0.25]]:
		w.treffer([k1], t[0], 10.0 - float(t[1]))
	w.bruch([Vector2(560, 300), r, Vector2i(1, 1)], 10.0 - 0.08)
	w.bruch([Vector2(920, 300), r, Vector2i(2, 2)], 10.0 - 0.2)
	_spiel.add_child(ebene)


## Block E5: oben die Spur eines Fahnenträgers über 3 s (links alt, rechts frisch, Bonus-Umkreis als Kupferstaub),
## unten drei Gegner im Fahnen-Bonus, die nach rechts laufen (Kupfer-Schweif).
func _fahne() -> void:
	for i in 15:
		var p := Vector2(330.0 + i * 16.0, 250.0 + sin(i * 0.4) * 24.0)   # ~80 Pixel je Sekunde wie ein Trupp
		e.spur(p, Werte.FAHNE_SPUR_SEK)
		e._spuren[-1][1] = Werte.FAHNE_SPUR_SEK * float(i + 1) / 15.0
	for x: float in [200.0, 520.0, 840.0]:
		var g := _gegner(Vector2(x, 560), 0.0)
		var s := GDScript.new()
		s.source_code = "extends Node2D\nvar gefroren := 0.0\nvar eingefroren := 0.0\nfunc im_fahnenbonus() -> bool:\n\treturn true\n"
		s.reload()
		var kinder := g.get_children()
		g.set_script(s)
		for k in kinder:
			if k.get_parent() != g:
				g.add_child(k)
		_laeufer.append(g)


## Block E6: oben treffer_c in den Turmfarben (Geschütz, Frost, Funk, Heil, Lanze, Truppen; Bild 4), Mitte der
## Splitterring des Geschützturms bei 15/40/70 % (mit Treffer), unten Batterie-Einschläge bei 0,08 / 0,25 / 0,5 s.
func _einschlag() -> void:
	var x := 110.0
	for art: String in ["geschuetz", "frost", "funk", "heil", "lanze", "truppen"]:
		e.fx("treffer_c", Vector2(x, 150), 0.6, false, "turm:" + art)
		e._fx[-1]["t"] = 4.0 / 30.0
		x += 190.0
	x = 140.0
	for k: float in [0.15, 0.4, 0.7]:
		e.fx("treffer_c", Vector2(x, 340), 0.6, false, "turm:geschuetz")
		e._fx[-1]["t"] = k * 0.28
		e.splitter(Vector2(x, 340), "geschuetz")
		e._ringe[-1][3] = k * 0.28
		x += 190.0
	x = 220.0
	var r := float(Werte.BATTERIE["flaeche"]) * Werte.ZELLE
	for t: float in [0.08, 0.25, 0.5]:
		var vorher: int = e._ringe.size()
		e._bolzen_einschlag([Vector2.ZERO, Vector2(x, 560), 0.0, r])
		for i in range(vorher, e._ringe.size()):
			e._ringe[i][3] = minf(t, float(e._ringe[i][4]) * 0.95)
		e._fx[-1]["t"] = t
		x += 400.0


func _process(delta: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if t == 0.0:
		_feuern()
	e.set_physics_process(false)   # _ready schaltet es sonst wieder ein
	t += TAKT
	if teil in STAND:
		for g in _laeufer:
			if _bild == 0:
				(g as Node2D).position.x += 9.0
		e.queue_redraw()
		if t > 0.3 and _bild == 0:
			root.get_texture().get_image().save_png("%s/%s.png" % [ordner, teil])
			_kamera.zoom = Vector2(2, 2)
			_kamera.position = NAH[teil]
			_bild = 1
		elif t > 0.6 and _bild == 1:
			root.get_texture().get_image().save_png("%s/%s_nah.png" % [ordner, teil])
			quit()
		return false
	# Effekte von Hand weiterlaufen lassen
	if flaechen:
		for b in e._braende:
			b[2] = Werte.BRANDFELD_SEK * 0.5   # mitten im Brennen halten
		for g in e._gele:
			g[2] = Werte.PLASMAGEL_SEK * 0.5
	for s in e._lanzen:
		s[2] -= TAKT
	e._lanzen = e._lanzen.filter(func(s): return s[2] > 0.0)
	e._fx_weiter(TAKT)
	e.queue_redraw()
	if t >= _naechstes and _bild < 12:
		root.get_texture().get_image().save_png("%s/bild_%02d.png" % [ordner, _bild])
		_bild += 1
		_naechstes = t + 0.04
	if _bild >= 12:
		quit()
	return false
