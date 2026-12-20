class_name BefehlSabotage
extends RefCounted
## Überlastung nach einer Sabotage in Befehl 24 (`o24.ueberlast`): Der Zünder läuft sabotage_zuender Sekunden, dann fliegt
## die Fabrik in die Luft und reißt die Stellungen und den Turm ihres Lagers mit. Repariert der Pilot vorher, ist die
## Sabotage aufgehoben; fällt er, kommt für diese Fabrik keiner mehr. Die Restzeiten stehen in `o24.lahm_zuender`
## (je Feld, damit der Kampfplatz eines Duells sie mitmerkt).

const PIEP_AB := 5.0                 # Sekunden: ab hier piept der Zünder …
const PIEP_SCHNELL := 2.0            # … und ab hier doppelt so schnell
const FARBE := Color("ff9a3d")
const HEISS := Color("ff3030")
const RING_STUFEN := 30              # so viele Bilder hat der Zündring
const FUNKEN := 5
const KETTE_TAKT := 0.12              # Sekunden zwischen den Explosionen der Kette
const STOSS_NAH := 4.0               # Felder: bis hier voller Kamera-Ruck …
const STOSS_FERN := 14.0             # … ab hier keiner mehr

var o24: Order24
var letzte_kette := 0                # so viele Stellungen und Türme gingen mit der letzten Fabrik hoch (BefehlFunk)
var _piep := {}                      # Fabrik -> Restzeit beim letzten Piepen
var _bilder := {}                    # Fabrik -> {"knoten", "ring", "zahl", "funken", "stufe"}
static var _ring_bilder := {}        # Stufe (heiß: negativ) -> Textur
static var _ohne: Texture2D = null   # Zeichen „kein Nachschub“


func _init(e: Order24) -> void:
	o24 = e


# ------------------------------------------------------------------ Regeln

func zuenden(z: Vector2i) -> void:
	o24.lahm_zuender[z] = o24.wf("sabotage_zuender")
	_piep.erase(z)


## Je Bild, nicht im Duell. Reparierte und zerschossene Fabriken haben keinen Zünder mehr.
func weiter(dt: float) -> void:
	for z: Vector2i in o24.lahm_zuender.keys():
		if not o24.lahm.has(z) or not o24.fabrik_hp.has(z):
			o24.lahm_zuender.erase(z)
			if o24.fabrik_hp.has(z):
				o24.spiel.melde(Sprache.t("Pilot hat den Zünder gelöscht: %s läuft wieder.") % _name(z), 3.0)
			continue
		var rest := float(o24.lahm_zuender[z]) - dt
		o24.lahm_zuender[z] = rest
		if rest <= 0.0:
			_explodieren(z)
			continue
		if rest <= PIEP_AB and float(_piep.get(z, INF)) - rest >= (0.5 if rest <= PIEP_SCHNELL else 1.0):
			_piep[z] = rest
			Ton.am_ort(o24.spiel, "sprengladung_ticken", o24.karte.mitte(z), "ui-klick")


## Der Pilot ist gefallen: Prämie, und für die Fabrik, zu der er wollte, kommt keiner mehr.
func pilot_gefallen(z: Vector2i) -> void:
	if not o24.lahm_zuender.has(z):
		return
	o24.pilot_auftraege = o24.pilot_auftraege.filter(func(a: Dictionary) -> bool: return a["z"] != z)
	o24.beutewerk._praemie("pilot", int(o24.w("praemie_pilot")), Sprache.t("Pilot abgefangen"), int(o24.w("xp_pilot")))
	o24.spiel._einblendung.banner(Sprache.t("PILOT ABGEFANGEN"), Sprache.t("%s ist nicht mehr zu retten") % _name(z), FARBE)


## Kettenreaktion: Stellungen und Turm des Lagers, dann die Fabrik selbst. Brakk nimmt keinen Schaden.
func _explodieren(z: Vector2i) -> void:
	var karte := o24.karte
	var p := karte.mitte(z)
	o24.lahm_zuender.erase(z)
	var posten: Array[Vector2i] = []
	var kette: Array[Vector2i] = []
	for s: Vector2i in karte.ausbau:
		if karte.ausbau[s] == Karte.STELLUNG and o24.lager_von(s) == z:
			posten.append(s)
	for s: Vector2i in karte.ausbau:
		if karte.ausbau[s] == Karte.TURM and o24.kern.has(s) and not karte.turm_lahm(s) and maxi(absi(s.x - z.x), absi(s.y - z.y)) <= Order24.LAGER_RADIUS:
			_turm_aus(s)
			kette.append(s)
	_truppen_treffen(p, posten)
	kette.append_array(posten)
	karte.weg_sammeln(true)   # ein Lager sind viele Felder: den Weg einmal am Ende rechnen, nicht nach jedem Feld
	for s: Vector2i in posten:
		karte.fest.erase(s)
		karte.entferne(s)
		karte.zerstoert.emit(s, Karte.WALL)
		o24.sabotage["stellungen"] = int(o24.sabotage["stellungen"]) + 1
	_knall(z)
	_kette(kette)
	letzte_kette = kette.size()
	var name := _name(z)
	o24.sabotage["explosionen"] = int(o24.sabotage["explosionen"]) + 1
	o24.fabrik_faellt(z, Sprache.t("Fabrik gesprengt"), int(o24.w("praemie_fabrik")) + int(o24.w("praemie_sabotage")), int(o24.w("xp_sabotage")))
	karte.weg_sammeln(false)
	o24.verzoegere_welle(o24.wf("sabotage_verzug"))
	o24.spiel._einblendung.banner(Sprache.t("NACHSCHUB GESTÖRT"), Sprache.t("%s gesprengt, die nächste Welle kommt später") % name, FARBE)
	print("ORDER24 Lager %s gesprengt bei %.0f s: %d Stellungen" % [str(z), o24.zeit, posten.size()])


## Der Turm fällt aus, bis ein Pilot ihn nach turm_nachbau Sekunden wieder in Gang bringt.
func _turm_aus(s: Vector2i) -> void:
	o24.kern[s] = 0.0
	o24.karte.turm_schaden[s] = 1.0e9
	o24.kern_aus[s] = 0.0
	o24.pilot_auftraege.append({"z": s, "ab": o24.zeit + o24.wf("turm_nachbau")})


## Wer auf den Stellungen steht, fällt; wer am Boden dicht an der Fabrik steht, nimmt den Schaden einer Sprengladung.
func _truppen_treffen(p: Vector2, posten: Array[Vector2i]) -> void:
	var sp := o24.spiel
	sp.schadensquelle = "fabrik:-1,-1"
	sp.brakk_quelle = "sabotage"
	for t: Order24.TechnoZiel in o24.ego_ziele():
		var e: Einheit = t.einheit
		if not Nemesis.lebt(e) or e == o24.herausforderer.einheit:
			continue
		if e.in_stellung() and posten.has(e.posten_zelle):
			t.nimm_schaden(e.max_leben * 5.0)   # auch durch Deckung und Schutz hindurch
		elif not e.in_stellung() and e.position.distance_to(p) <= o24.wf("sabotage_radius") * Werte.ZELLE:
			t.nimm_schaden(Order24.LADUNG_SCHADEN * o24.nemesis.spreng_faktor(e))
	sp.schadensquelle = ""
	sp.brakk_quelle = ""


func _name(z: Vector2i) -> String:
	return o24.lager_name(z).replace("Fabrik", Sprache.t("Fabrik"))


## Zeilen unter der Uhr: je Zünder eine, der nächste zuerst.
func hud_zeilen() -> Array:
	var liste: Array = o24.lahm_zuender.keys()
	liste.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return float(o24.lahm_zuender[a]) < float(o24.lahm_zuender[b]))
	return liste.slice(0, 2).map(func(z: Vector2i) -> Array:
		var rest := float(o24.lahm_zuender[z])
		return [Sprache.t("%s: Explosion in %d s") % [_name(z), ceili(rest)], HEISS if rest <= PIEP_AB else FARBE])


# ------------------------------------------------------------------ Bild

## Die Fabrik fliegt in die Luft: Feuerball, Krater, Druckring über das ganze Lager, Säulen aus Staub und Glut;
## Kamera-Ruck nach Abstand.
func _knall(z: Vector2i) -> void:
	var sp := o24.spiel
	var p := o24.karte.mitte(z)
	NemesisFx.spiele(sp, "krater", p, 0.05, 1.0)
	NemesisFx.spiele(sp, "explosion", p, 0.0, 1.15)
	sp.effekte.flaeche(p, Werte.ZELLE * 2.0, FARBE)
	sp.effekte.welle(p, Werte.ZELLE * float(Order24.LAGER_RADIUS + 1), FARBE, "druckring", 0.7)
	Ton.am_ort(sp, "sprengladung_zuenden", p, "hit-boom")
	Ton.am_ort(sp, "tf-stone", p)
	if sp.hd != null:
		_druckring(sp.hd, Vector3(float(z.x) + 0.5, 0.15, float(z.y) + 0.5))
		for i in 8:
			var r := Vector2.from_angle(TAU * float(i) / 8.0 + 0.3) * 1.3
			var fuss := Vector3(float(z.x) + 0.5 + r.x, 0.05, float(z.y) + 0.5 + r.y)
			sp.brakk_geschosse._balken(fuss, fuss + Vector3(r.x * 0.3, randf_range(1.0, 1.9), r.y * 0.3), NemesisBodenwelle.STAUB if i % 2 == 0 else NemesisBodenwelle.GLUT, 0.12, NemesisHerausforderer._bg(0.35))
	var k: Kommandant = sp.kommandant
	if sp.ego != null and k != null:
		var d := k.position.distance_to(p) / Werte.ZELLE
		sp.ego._trauma = minf(1.0, float(sp.ego._trauma) + 0.8 * clampf((STOSS_FERN - d) / (STOSS_FERN - STOSS_NAH), 0.0, 1.0))


func _druckring(hd: Node3D, ort: Vector3) -> void:
	var ring := MeshInstance3D.new()
	var form := TorusMesh.new()
	form.inner_radius = 0.88
	form.outer_radius = 1.0
	form.rings = 32
	form.ring_segments = 4
	ring.mesh = form
	var stoff := o24._leucht(Color("ffd9a0"), 0.9)
	ring.material_override = stoff
	hd.add_child(ring)
	ring.position = ort
	ring.scale = Vector3(0.3, 1.0, 0.3)
	var weit := float(Order24.LAGER_RADIUS + 1)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(weit, 1.0, weit), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(stoff, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(ring.queue_free)


## Die Kette: Stellungen und Turm gehen kurz nacheinander hoch (nur Bild und Klang, die Wirkung kam sofort).
func _kette(felder: Array[Vector2i]) -> void:
	for i in felder.size():
		var p := o24.karte.mitte(felder[i])
		var hoch: float = o24.spiel.hd.H * 0.5 if o24.spiel.hd != null else 0.0
		o24.get_tree().create_timer(KETTE_TAKT * float(i + 1)).timeout.connect(func() -> void:
			if is_instance_valid(o24) and o24.is_inside_tree():
				NemesisFx.spiele(o24.spiel, "explosion", p, hoch, 0.6)
				Ton.am_ort(o24.spiel, "hit-boom", p))


## Zündring über der Fabrik, Funken aus dem Dach, über jeder Stellung des Lagers „kein Nachschub“.
func bild_3d(hd: HdAnsicht) -> void:
	for z: Vector2i in _bilder.keys():
		if not o24.lahm_zuender.has(z):
			((_bilder[z] as Dictionary)["knoten"] as Node).queue_free()
			_bilder.erase(z)
	var t := float(Time.get_ticks_msec()) / 1000.0
	for z: Vector2i in o24.lahm_zuender:
		if not _bilder.has(z):
			_bilder[z] = _bild_neu(hd, z)
		var b: Dictionary = _bilder[z]
		var rest := float(o24.lahm_zuender[z])
		var heiss := rest <= PIEP_AB
		var stufe := clampi(ceili((1.0 - rest / maxf(0.1, o24.wf("sabotage_zuender"))) * RING_STUFEN), 1, RING_STUFEN) * (-1 if heiss else 1)
		var ring := b["ring"] as Sprite3D
		if stufe != int(b["stufe"]):
			b["stufe"] = stufe
			ring.texture = _ring_bild(stufe)
		var sek := str(ceili(rest))
		if (b["zahl"] as Label3D).text != sek:
			(b["zahl"] as Label3D).text = sek   # die Restzeit mitten im Ring
		ring.scale = Vector3.ONE * (1.0 + (0.14 * absf(sin(t * 8.0)) if heiss else 0.0))
		for i in FUNKEN:
			var f := (b["funken"] as Array)[i] as Node3D
			var a := fmod(t * (1.6 if heiss else 0.9) + float(i) / float(FUNKEN), 1.0)
			var w := float(i) * 2.4 + floorf(t * 0.9 + float(i) / float(FUNKEN)) * 1.7
			f.position = Vector3(cos(w) * 0.7 * a, 1.1 + 1.4 * a - 1.9 * a * a, sin(w) * 0.7 * a)
			f.rotation = Vector3(t * 7.0, t * 5.0, 0.0)


func _bild_neu(hd: HdAnsicht, z: Vector2i) -> Dictionary:
	var kn := Node3D.new()
	hd.add_child(kn)
	kn.position = Vector3(float(z.x) + 0.5, 0.0, float(z.y) + 0.5)
	var ring := _schild3d(kn, _ring_bild(1), 1.0, Vector3(0, 2.2, 0))
	ring.no_depth_test = true   # auch hinter Wällen zu sehen
	var zahl := _zahl3d(kn, Vector3(0, 2.2, 0))
	var funken: Array = []
	for i in FUNKEN:
		funken.append(o24._kasten3d(kn, Vector3(0.07, 0.07, 0.07), Color("ffd24a"), Vector3(0, 1.1, 0)))
	for s: Vector2i in o24.karte.ausbau:
		if o24.karte.ausbau[s] == Karte.STELLUNG and o24.lager_von(s) == z:
			_schild3d(kn, _ohne_bild(), 0.5, Vector3(float(s.x - z.x), hd.H + 1.35, float(s.y - z.y)))
	return {"knoten": kn, "ring": ring, "zahl": zahl, "funken": funken, "stufe": 0}


static func _zahl3d(eltern: Node3D, ort: Vector3) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 48
	l.outline_size = 12
	l.pixel_size = 0.007
	l.render_priority = 2
	l.outline_render_priority = 1
	l.modulate = Color("ffe9c9")
	l.outline_modulate = Color("14161b")
	l.position = ort
	eltern.add_child(l)
	return l


func _schild3d(eltern: Node3D, bild: Texture2D, groesse: float, ort: Vector3) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = bild
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.pixel_size = groesse / float(bild.get_width())
	s.position = ort
	eltern.add_child(s)
	return s


static func _ring_bild(stufe: int) -> Texture2D:
	if not _ring_bilder.has(stufe):
		_ring_bilder[stufe] = ImageTexture.create_from_image(Order24.ring_bild(float(absi(stufe)) / RING_STUFEN, HEISS if stufe < 0 else FARBE))
	return _ring_bilder[stufe]


## Eine Kiste mit rotem Strich: hier rückt niemand nach.
static func _ohne_bild() -> Texture2D:
	if _ohne != null:
		return _ohne
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(2, 4, 12, 10), Color("14161b"))
	img.fill_rect(Rect2i(3, 5, 10, 8), Color("c9a86a"))
	img.fill_rect(Rect2i(3, 8, 10, 1), Color("7a5a34"))
	img.fill_rect(Rect2i(7, 5, 2, 8), Color("7a5a34"))
	for i in 15:
		for b in 3:
			var x := i + b - 1
			if x >= 0 and x < 16:
				img.set_pixel(x, 15 - i, Color("ff3030") if b == 1 else Color("14161b"))
	_ohne = ImageTexture.create_from_image(img)
	return _ohne


## Für den Trockenlauf: Zündring und Zeichen einmal zeichnen (Ringbilder liegen danach bereit).
static func vorwaermen(hd: Node3D, ort: Vector3) -> Array:
	var aus: Array = []
	for stufe in range(1, RING_STUFEN + 1):
		_ring_bild(stufe)
		if stufe > int(RING_STUFEN * 0.8):
			_ring_bild(-stufe)
	for bild: Texture2D in [_ring_bild(1), _ohne_bild()]:
		var s := Sprite3D.new()
		s.texture = bild
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.shaded = false
		s.no_depth_test = aus.is_empty()
		s.pixel_size = 0.002
		hd.add_child(s)
		s.global_position = ort
		aus.append(s)
	var zahl := _zahl3d(hd, Vector3.ZERO)
	zahl.text = "0123456789"
	zahl.pixel_size = 0.0005
	zahl.global_position = ort
	aus.append(zahl)
	return aus
