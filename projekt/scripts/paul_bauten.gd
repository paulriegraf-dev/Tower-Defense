class_name PaulBauten
extends Node
## Pauls Bauten auf dem Feld (gehört zu PaulModus, zeichnet in zwei eigene Ebenen unter dem Spiel):
##  Vorschau   Beim Platzieren steht der Bau halb durchsichtig unter der Maus (rot, wo er nicht hin darf), dazu sein
##             Wirkkreis und die Wegstücke der Gegner darin. Das Bild ist ein Sprite unter den Figuren, damit es in
##             der HD-Ansicht wie der fertige Bau aufrecht steht (auf dem Erdwall in Wallhöhe, sonst am Boden).
##  Wirkkreis  Angeklickter Bau (Inkasso, Maut, Agentur): Kreis im Gold der Paul-Sachen, die
##             Wegstücke der Gegner darin hell.
##  Maut       Rumpf und Schranke getrennt (paul_maut*_rumpf.png, paul_maut_schranke.png: 4 Winkel × 3 Stufen) plus
##             Lampe aus dem Code. Ruhe: Schranke oben, Lampe pulsiert. Zahlt ein Gegner, fliegt eine Münze in den
##             Kasten, die Lampe blinkt grün, über dem Bau steigt „+n“ (Elite größer). Hält die Schranke einen an,
##             fällt sie am Bau und als Schlagbaum vor dem Gegner (Lampe rot, Ton), nach 1 s geht sie hoch. Die
##             Schranke zeigt zum nächsten Wegstück im Kreis (sonst gespiegelt).
##  Inkasso    Pfandsiegel kurz über dem gepfändeten Gegner; fällt einer im Kreis, fliegt die Extra-Prämie zum Büro.
##  Ausbau     Nur der ausgebaute Bau wird kurz etwas heller; die neue Stufe steht in seiner Tafel.
## Kreise liegen in `_unten` (direkt über der Karte, unter den Figuren; HD: Deckschicht am Boden). Münzen, Zahlen und
## Siegel liegen in `_oben` (Bildschirm, über der Welt, unter dem HUD), Ort über welt_zu_bild bzw. die HD-Kamera.

const GOLD := Color("ffd34d")
const ORT := Color("7fe0ff")   # Zielkreis eines Ortsauftrags
const ZONE := Color("e8945a")  # Kartendrittel eines Zonen-Auftrags
const ROT := Color("c8322e")
const GRUEN := Color("7ee08a")
const LAMPE_RUHE := Color("ffb84d")
const SCHRANKE := "res://assets/neu/gebaeude/paul_maut_schranke.png"
const DREH := [Vector2(30, 44), Vector2(29, 44), Vector2(28, 49)]       # Drehpunkt der Schranke je Stufe (Bildpunkte)
const LAMPE := [Vector2(19, 17), Vector2(53, 22), Vector2(32, 23)]      # Lampe am Rumpf je Stufe
const SCHLITZ := Vector2(32, 10)                                       # Münze im Dach
const T_FALL := 0.12
const T_HOCH := 0.3
const UNTEN_HZ := 30.0
const T_GLANZ := 0.6    # so lange ist ein ausgebauter Bau heller

var paul: PaulModus
var spiel: Node
var karte: Karte
var _unten: Node2D
var _geist: Node2D
var _geist_bild: Sprite2D
var _vz := Karte.KEINE          # Feld der Vorschau
var _vart := ""
var _vgrund := ""               # "" = dort baubar, sonst der Grund
var _vtakt := 0                 # Bilder seit der letzten Prüfung (die Karte kann sich ändern)
var _oben: Node2D
var _maut := {}                 # Feld -> {traeger, rumpf, arm, lampe, links, winkel, unten, gruen, rot, takt}
var _baeume: Array = []         # Schlagbaum vor einem Gegner: {traeger, arm, stufe, t}
var _flug: Array = []           # Münze: {von, nach (Feld, Bildpunkt), t, dauer, n, betrag, elite, art}
var _zahlen: Array = []         # {z, text, t, gross, farbe}
var _siegel: Array = []         # {g (weakref), ort, t}
var _schranke_tex: Texture2D
var _lampe_tex: Texture2D
var maus_test := Vector2.INF   # Bildaufnahmen ohne Maus: Weltpunkt der Vorschau
var _glanz: Array = []          # {z, t}
var _unten_ab := 0              # ab dann (ms) wieder zeichnen
var _unten_voll := false        # zuletzt stand etwas auf der Ebene
var _drittel_stand := 0         # Hash der Gegnerwege, für den _drittel_wege gilt
var _drittel_wege: Array = []   # je Kartendrittel die Wegstücke darin (Punktpaare)
var _drittel_spanne := Vector2.ZERO


func richte_ein(p: PaulModus) -> void:
	paul = p
	spiel = p.spiel
	karte = p.karte
	name = "PaulBauten"   # sprache: fest (Knotenname)
	_unten = Node2D.new()
	_unten.draw.connect(_male_unten)
	spiel.add_child(_unten)
	spiel.move_child(_unten, karte.get_index() + 1)
	_geist = Node2D.new()
	_geist.visible = false
	_geist_bild = Sprite2D.new()
	_geist.add_child(_geist_bild)
	spiel.figuren.add_child(_geist)
	var ebene := CanvasLayer.new()
	ebene.layer = 0   # über der Welt, unter HUD und Menüs (wie BeuteZahlen)
	spiel.add_child(ebene)
	_oben = Node2D.new()
	_oben.draw.connect(_male_oben)
	ebene.add_child(_oben)
	if ResourceLoader.exists(SCHRANKE):
		_schranke_tex = load(SCHRANKE)
	var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)   # Lampe: weißer Kern mit dunklem Rand, wird gefärbt
	for y in 4:
		for x in 4:
			var rand := x == 0 or y == 0 or x == 3 or y == 3
			if not ((x == 0 or x == 3) and (y == 0 or y == 3)):
				im.set_pixel(x, y, Color("150520") if rand else Color.WHITE)
	_lampe_tex = ImageTexture.create_from_image(im)


func _exit_tree() -> void:
	for n: Node in [_unten, _geist, _oben.get_parent() if _oben != null else null]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	for b: Dictionary in _baeume:
		if is_instance_valid(b["traeger"]):
			(b["traeger"] as Node).queue_free()


func _process(d: float) -> void:
	_vorschau()
	_unten_takt()
	var dt := d / maxf(Engine.time_scale, 0.01) * Werte.SPIELTEMPO   # wie die Tafel: in echter Zeit
	_maut_takt(dt)
	for f: Dictionary in _flug:
		f["t"] = float(f["t"]) + dt
		if float(f["t"]) >= float(f["dauer"]) and not f.has("da"):
			f["da"] = true
			_angekommen(f)
	_flug = _flug.filter(func(f: Dictionary) -> bool: return not f.has("da"))
	for n: Dictionary in _zahlen:
		n["t"] = float(n["t"]) + dt
	_zahlen = _zahlen.filter(func(n: Dictionary) -> bool: return float(n["t"]) < 0.9)
	for n: Dictionary in _siegel:
		n["t"] = float(n["t"]) + dt
		var g: Object = (n["g"] as WeakRef).get_ref()
		if g != null and is_instance_valid(g):
			n["ort"] = (g as Node2D).position
	_siegel = _siegel.filter(func(n: Dictionary) -> bool: return float(n["t"]) < 0.9)
	for g: Dictionary in _glanz:
		g["t"] = float(g["t"]) + dt
		var tr_: Node2D = paul._bilder.get(g["z"])
		if tr_ != null and is_instance_valid(tr_):
			var k := clampf(float(g["t"]) / T_GLANZ, 0.0, 1.0)
			tr_.modulate = Color(1, 1, 1).lerp(Color(1.4, 1.3, 1.05), sin(k * PI))
	_glanz = _glanz.filter(func(g: Dictionary) -> bool: return float(g["t"]) < T_GLANZ)
	_oben.visible = spiel.ego == null
	_oben.queue_redraw()


## Die Ebene unter den Figuren nur zeichnen, wenn dort etwas steht (und einmal zum Löschen), der Puls höchstens
## UNTEN_HZ-mal je Sekunde: jedes Neuzeichnen lässt die HD-Ansicht ihre ganze Deckschicht neu rendern.
func _unten_takt() -> void:
	var etwas: bool = _geist.visible or paul.bauten.has(paul.gewaehlt) \
		or ((spiel.auftrag as Dictionary).get("liste", []) as Array).any(func(l: Dictionary) -> bool: return (l.has("ort") or l.has("drittel")) and str(l.get("fertig", "")) == "")
	var jetzt := Time.get_ticks_msec()
	if (etwas and jetzt >= _unten_ab) or (_unten_voll and not etwas):
		_unten_ab = jetzt + int(1000.0 / UNTEN_HZ)
		_unten_voll = etwas
		_unten.queue_redraw()


## Bau `z` wurde ausgebaut.
func ausgebaut(z: Vector2i) -> void:
	_glanz.append({"z": z, "t": 0.0})


## Vorschau beim Platzieren: Bild an der Maus, rot wo es nicht geht.
func _vorschau() -> void:
	var art := paul.platzieren
	if art == "" or art == "glitzer" or art == "aktie" or spiel.phase != PaulModus.BAU:
		_geist.visible = false
		_vz = Karte.KEINE
		return
	var z := karte.zelle_bei(spiel.maus_welt() if maus_test == Vector2.INF else maus_test)
	_vtakt += 1
	if z != _vz or art != _vart or _vtakt > 30:
		_vz = z
		_vart = art
		_vtakt = 0
		_vgrund = paul.bau_grund(z, art) if karte.in_karte(z) else "-"
	_geist.visible = karte.in_karte(z)
	_geist.position = paul.bild_ort(z)
	_geist_bild.texture = paul.bau_bild(art)
	_geist_bild.offset = PaulModus.BILD_VERSATZ
	_geist_bild.scale = Vector2.ONE * PaulModus.BILD_GROESSE
	_geist_bild.modulate = Color(1, 1, 1, 0.6) if _vgrund == "" else Color(1.0, 0.35, 0.3, 0.6)


## Steht die Vorschau gerade auf einem Feld, wo gebaut werden darf? (Test)
func vorschau_ok() -> bool:
	return _geist.visible and _vgrund == ""


func _male_unten() -> void:
	if _geist.visible:
		var r := paul.wirk_weite(_vart)
		if r > 0.0:
			_kreis(karte.mitte(_vz), r, GOLD if _vgrund == "" else ROT)
	if paul.bauten.has(paul.gewaehlt):
		var rg := paul.wirk_weite(str(paul.bauten[paul.gewaehlt]))
		if rg > 0.0:
			_kreis(karte.mitte(paul.gewaehlt), rg, GOLD)
	for lauf: Dictionary in ((spiel.auftrag as Dictionary).get("liste", []) as Array):   # Zielkreise laufender Ortsaufträge
		if lauf.has("ort") and str(lauf.get("fertig", "")) == "":
			var o: Array = lauf["ort"]
			_kreis(karte.mitte(Vector2i(int(o[0]), int(o[1]))), float(o[2]) * Werte.ZELLE, ORT)
		elif lauf.has("drittel") and str(lauf.get("fertig", "")) == "":   # Kartendrittel eines Zonen-Auftrags
			_drittel(int(lauf["drittel"]), ZONE)


## Bau `z` steht als Bild (`traeger` mit dem Sprite `s`): die Mautstelle bekommt Rumpf, Schranke und Lampe.
func bau_steht(z: Vector2i, traeger: Node2D, s: Sprite2D) -> void:
	if str(paul.bauten.get(z, "")) != "maut" or _schranke_tex == null:
		return
	var rumpf_pfad := s.texture.resource_path.replace(".png", "_rumpf.png")
	if not ResourceLoader.exists(rumpf_pfad):
		return
	s.texture = load(rumpf_pfad)
	var st := paul.bau_stufe("maut") - 1
	var arm := Sprite2D.new()   # etwas südlich: steht in HD vor dem Rumpf (gleiche Ebene flackert)
	arm.texture = _schranke_tex
	arm.region_enabled = true
	arm.region_rect = Rect2(3 * 64, st * 64, 64, 64)
	arm.scale = s.scale
	arm.position = Vector2(0, 1)
	arm.offset = s.offset - Vector2(0, 1) / s.scale.y
	traeger.add_child(arm)
	var lampe := Sprite2D.new()
	lampe.texture = _lampe_tex
	lampe.scale = s.scale
	lampe.position = Vector2(0, 1.5)
	traeger.add_child(lampe)
	_maut[z] = {"traeger": traeger, "rumpf": s, "arm": arm, "lampe": lampe, "stufe": st, "links": true,
		"winkel": 3.0, "unten": 0.0, "gruen": 0.0, "rot": 0.0, "takt": 0}
	_richtung(z)


## Schranke zum nächsten Wegstück im Kreis drehen (das Bild zeigt nach links; liegt der Weg rechts, gespiegelt).
func _richtung(z: Vector2i) -> void:
	var m: Dictionary = _maut[z]
	var mitte := karte.mitte(z)
	var best := INF
	var dx := -1.0
	for weg: Array in [karte.pfad] + karte.neben_pfade:
		for c: Vector2i in weg:
			var d := karte.mitte(c).distance_to(mitte)
			if d < best and d <= Werte.PAUL_MAUT_WEITE * Werte.ZELLE:
				best = d
				dx = karte.mitte(c).x - mitte.x
	m["links"] = dx <= 1.0
	var flip := not bool(m["links"])
	for n: String in ["rumpf", "arm"]:
		(m[n] as Sprite2D).flip_h = flip
	var l: Vector2 = LAMPE[int(m["stufe"])]
	if flip:
		l.x = 64.0 - l.x
	var r: Sprite2D = m["rumpf"]
	(m["lampe"] as Sprite2D).offset = r.offset + l - Vector2(32, 32) - Vector2(0, 1.5) / r.scale.y


func _maut_takt(dt: float) -> void:
	for z: Vector2i in _maut.keys():
		var m: Dictionary = _maut[z]
		if not is_instance_valid(m["traeger"]) or str(paul.bauten.get(z, "")) != "maut":
			_maut.erase(z)
			continue
		m["takt"] = int(m["takt"]) + 1
		if int(m["takt"]) % 60 == 0:
			_richtung(z)
		# Schranke: fällt schnell, bleibt 1 s unten, geht langsamer hoch
		if float(m["unten"]) > 0.0:
			m["unten"] = float(m["unten"]) - dt
			m["winkel"] = maxf(0.0, float(m["winkel"]) - dt * 3.0 / T_FALL)
		else:
			m["winkel"] = minf(3.0, float(m["winkel"]) + dt * 3.0 / T_HOCH)
		(m["arm"] as Sprite2D).region_rect = Rect2(roundi(float(m["winkel"])) * 64, int(m["stufe"]) * 64, 64, 64)
		m["gruen"] = maxf(0.0, float(m["gruen"]) - dt)
		m["rot"] = maxf(0.0, float(m["rot"]) - dt)
		var farbe := LAMPE_RUHE.darkened(0.35 - 0.35 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 400.0)))
		if float(m["rot"]) > 0.0:
			farbe = ROT.lightened(0.25) if int(float(m["rot"]) * 8.0) % 2 == 0 else ROT.darkened(0.3)
		elif float(m["gruen"]) > 0.0:
			farbe = GRUEN if int(float(m["gruen"]) * 10.0) % 2 == 0 else GRUEN.darkened(0.4)
		(m["lampe"] as Sprite2D).modulate = farbe
	for b: Dictionary in _baeume:
		b["t"] = float(b["t"]) + dt
		var t := float(b["t"])
		var w := 3.0 - clampf(t / T_FALL, 0.0, 1.0) * 3.0
		if t > 1.0:
			w = clampf((t - 1.0) / T_HOCH, 0.0, 1.0) * 3.0
		if is_instance_valid(b["arm"]):
			var a: Sprite2D = b["arm"]
			a.region_rect = Rect2(roundi(w) * 64, int(b["stufe"]) * 64, 64, 64)
			a.modulate.a = clampf((1.0 + T_HOCH + 0.25 - t) / 0.25, 0.0, 1.0)
	for b: Dictionary in _baeume.filter(func(b: Dictionary) -> bool: return float(b["t"]) > 1.0 + T_HOCH + 0.25):
		if is_instance_valid(b["traeger"]):
			(b["traeger"] as Node).queue_free()
	_baeume = _baeume.filter(func(b: Dictionary) -> bool: return float(b["t"]) <= 1.0 + T_HOCH + 0.25)


## Ein Gegner zahlt an der Mautstelle `z` (von `p`): Münze fliegt in den Kasten, dort Lampe grün und „+n“.
func maut_zahlt(z: Vector2i, p: Vector2, gold: int, elite: bool) -> void:
	if _flug.size() < 40:
		_flug.append({"von": p, "z": z, "punkt": SCHLITZ, "t": 0.0, "dauer": 0.45, "betrag": gold, "elite": elite, "art": "maut"})


## Die Schranke der Mautstelle `z` hält Gegner `g` an: Schranke am Bau fällt, dazu ein Schlagbaum vor dem Gegner.
func maut_haelt(z: Vector2i, g: Gegner) -> void:
	if _maut.has(z):
		_maut[z]["unten"] = 1.0
		_maut[z]["rot"] = 1.1
	Ton.am_ort(spiel, "paul_schranke", g.position, "hit-thud")
	if _schranke_tex == null:
		return
	var st := paul.bau_stufe("maut") - 1
	var vorn := g.position + _laufrichtung(g.position) * Werte.ZELLE * 0.5
	var traeger := Node2D.new()   # Drehpunkt rechts vom Weg, der Balken liegt quer vor dem Gegner
	traeger.position = vorn + Vector2(18.0, 6.0)
	var arm := Sprite2D.new()
	arm.texture = _schranke_tex
	arm.region_enabled = true
	arm.region_rect = Rect2(3 * 64, st * 64, 64, 64)
	arm.centered = false
	arm.scale = Vector2.ONE * PaulModus.BILD_GROESSE
	arm.offset = -DREH[st]
	traeger.add_child(arm)
	spiel.figuren.add_child(traeger)
	_baeume.append({"traeger": traeger, "arm": arm, "stufe": st, "t": 0.0})


## Richtung, in die ein Gegner bei `p` läuft (nächstes Wegstück).
func _laufrichtung(p: Vector2) -> Vector2:
	var best := INF
	var d := Vector2.RIGHT
	for weg: Array in [karte.pfad] + karte.neben_pfade:
		for i in range(weg.size() - 1):
			var a := karte.mitte(weg[i])
			if a.distance_to(p) < best:
				best = a.distance_to(p)
				d = (karte.mitte(weg[i + 1]) - a).normalized()
	return d


## Gegner `g` ist gepfändet (Inkassobüro): kurz ein Pfandsiegel über ihm.
func pfand(g: Gegner) -> void:
	if _siegel.size() < 20:
		_siegel.append({"g": weakref(g), "ort": g.position, "t": 0.0})


## Extra-Prämie eines im Inkasso-Kreis gefallenen Gegners fliegt von `p` zum Büro `z`.
func praemie_flug(p: Vector2, z: Vector2i, betrag: int) -> void:
	if _flug.size() < 40:
		_flug.append({"von": p, "z": z, "punkt": Vector2(32, 18), "t": 0.0, "dauer": 0.6, "betrag": betrag, "elite": false, "art": "inkasso"})


func _angekommen(f: Dictionary) -> void:
	var z: Vector2i = f["z"]
	if str(f["art"]) == "maut" and _maut.has(z):
		_maut[z]["gruen"] = 0.4
	_zahlen.append({"z": z, "text": "+%d" % int(f["betrag"]), "t": 0.0, "gross": bool(f["elite"]), "farbe": GOLD})


## Bildschirmpunkt eines Bildpunkts `px` (0–64) am Bild des Baus `z` – in 2D und HD-2D (dort steht das Bild aufrecht).
func _bild_punkt(z: Vector2i, px: Vector2) -> Vector2:
	if _maut.has(z) and not bool(_maut[z]["links"]):
		px.x = 64.0 - px.x
	var fuss := paul.bild_ort(z)
	var v := (px - Vector2(32, 32) + PaulModus.BILD_VERSATZ) * PaulModus.BILD_GROESSE
	var hd: HdAnsicht = spiel.hd
	if hd != null and hd.kamera != null and spiel.ego == null:
		var b := hd.kamera.global_transform.basis
		var p3 := hd._welt_3d(fuss, hd.H if hd._hoch(z) else 0.0) + (b.x * v.x - b.y * v.y) / float(Werte.ZELLE)
		return hd.kamera.unproject_position(p3)
	return spiel.welt_zu_bild(fuss + v)


func _male_oben() -> void:
	var f := ThemeDB.fallback_font
	for fl: Dictionary in _flug:   # Münze im Bogen
		var k := clampf(float(fl["t"]) / float(fl["dauer"]), 0.0, 1.0)
		var a: Vector2 = spiel.welt_zu_bild(fl["von"] + Vector2(0, -10))
		var b := _bild_punkt(fl["z"], fl["punkt"])
		var p := a.lerp(b, ease(k, 0.7)) + Vector2(0, -sin(k * PI) * maxf(30.0, a.distance_to(b) * 0.35))
		var r := 6.0 if bool(fl["elite"]) else 4.5
		var schmal := absf(cos(float(fl["t"]) * 14.0))   # dreht sich
		for i in (3 if str(fl["art"]) == "inkasso" else 1):
			var q := p + Vector2(i * 7 - 7 if i > 0 else 0, i * 5) * (1.0 - k)
			_oben.draw_set_transform(q, 0.0, Vector2(maxf(0.25, schmal), 1.0))
			_oben.draw_circle(Vector2.ZERO, r + 1.5, Color("150520"))
			_oben.draw_circle(Vector2.ZERO, r, Color("ffd66b"))
			_oben.draw_circle(Vector2(-1, -1), r * 0.45, Color("fff2b0"))
			_oben.draw_set_transform(Vector2.ZERO)
	for n: Dictionary in _zahlen:   # „+n“ steigt über dem Bau auf
		var k := clampf(float(n["t"]) / 0.9, 0.0, 1.0)
		var groesse := 22 if bool(n["gross"]) else 15
		var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - k * 6.0)
		var w := f.get_string_size(n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(groesse * pop)).x
		var p := (_bild_punkt(n["z"], Vector2(32, 0)) - Vector2(w / 2.0, 6.0 + 22.0 * ease(k, 0.5))).round()
		var a := 1.0 - k * k
		_oben.draw_string_outline(f, p, n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(groesse * pop), 5, Color(0.08, 0.02, 0.12, a))
		_oben.draw_string(f, p, n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(groesse * pop), Color(n["farbe"], a))
	for n: Dictionary in _siegel:   # Pfandsiegel: rotes Siegel mit „§“, springt auf und verblasst
		var k := clampf(float(n["t"]) / 0.9, 0.0, 1.0)
		var m: Vector2 = spiel.welt_zu_bild(n["ort"]) + Vector2(0, -44)
		var s := (1.0 + 0.5 * maxf(0.0, 1.0 - k * 5.0)) * 9.0
		var a := clampf((1.0 - k) * 3.0, 0.0, 1.0)
		_oben.draw_circle(m, s + 2.0, Color(0.08, 0.02, 0.12, a))
		_oben.draw_circle(m, s, Color(ROT, a))
		_oben.draw_arc(m, s - 3.0, 0.0, TAU, 20, Color(1.0, 0.75, 0.7, a * 0.8), 1.5)
		var w := f.get_string_size("§", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_oben.draw_string(f, m + Vector2(-w / 2.0, 5.0), "§", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.95, 0.9, a))


## Gegnerweg im Kartendrittel `d` leuchten lassen, dazu ein heller Rand an den Drittelgrenzen.
func _drittel(d: int, farbe: Color) -> void:
	var puls := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	var stand := [karte.pfad, karte.neben_pfade].hash()
	if stand != _drittel_stand:   # nur neu rechnen, wenn sich ein Weg ändert
		_drittel_stand = stand
		_drittel_wege = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
		_drittel_spanne = Auftraege.drittel_spanne(spiel)
		for weg: Array in [karte.pfad] + karte.neben_pfade:
			for i in range(1, weg.size()):
				var a := karte.mitte(weg[i - 1])
				var b := karte.mitte(weg[i])
				var da := Auftraege.drittel_in(_drittel_spanne, a)
				if da == Auftraege.drittel_in(_drittel_spanne, b):
					(_drittel_wege[da] as PackedVector2Array).append_array(PackedVector2Array([a, b]))
	var wege: PackedVector2Array = _drittel_wege[clampi(d, 0, 2)]
	if not wege.is_empty():   # gebündelt: ein Zeichenbefehl statt einer je Wegstück
		_unten.draw_multiline(wege, Color(farbe, 0.45 + 0.3 * puls), 12.0)
		_unten.draw_multiline(wege, Color(1, 1, 1, 0.2 + 0.2 * puls), 3.0)
	var sp := _drittel_spanne
	var breite := (sp.y - sp.x) / 3.0
	var r := Rect2(sp.x + d * breite, karte.mitte(Vector2i.ZERO).y - Werte.ZELLE / 2.0, breite, Werte.ZEILEN * Werte.ZELLE)
	_unten.draw_rect(r, Color(farbe, 0.12 + 0.06 * puls))
	_unten.draw_rect(r, Color(farbe, 0.6), false, 3.0)


## Wirkkreis um `m` (Radius `r` Pixel) und die Wegstücke der Gegner darin.
func _kreis(m: Vector2, r: float, farbe: Color) -> void:
	var drin := PackedVector2Array()
	var puls := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	for weg: Array in [karte.pfad] + karte.neben_pfade:
		for i in range(1, weg.size()):
			var a := karte.mitte(weg[i - 1])
			var b := karte.mitte(weg[i])
			if a.distance_to(m) <= r and b.distance_to(m) <= r:
				drin.append_array(PackedVector2Array([a, b]))
	if not drin.is_empty():
		_unten.draw_multiline(drin, Color(farbe, 0.35 + 0.25 * puls), 10.0)
		_unten.draw_multiline(drin, Color(1, 1, 1, 0.25 + 0.2 * puls), 3.0)
	_unten.draw_circle(m, r, Color(farbe, 0.07))
	_unten.draw_arc(m, r, 0.0, TAU, 72, Color(farbe, 0.85), 3.0)
	_unten.draw_arc(m, r - 4.0, 0.0, TAU, 72, Color(farbe, 0.25), 2.0)
