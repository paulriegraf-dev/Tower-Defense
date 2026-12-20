class_name BefehlGeschuetzBild
extends RefCounted
## Bilder der Myriaden-Geschütze (`o24.geschuetze.bild`, Regeln in befehl24_geschuetze.gd): die Figur im Raum (8 Richtungen,
## Landung, Neuaufbau, oranger Umriss), das Holo-Schild als halbe Wabenkuppel, die Ego-Ansicht (Läufe, Hände, Hitzeanzeige in
## den Fenstern des Gehäuses, Wabenfeld mit Trefferwellen), Fadenkreuz, Kamera und Minikarte.

const ORDNER := "res://assets/neu/befehl24/"
const ORANGE := Color("e8945a")        # Myriaden-Kupfer
const GLUT := Color("ffb066")
const KERN := Color("fff0d8")
const ROT := Color("d0503a")
const HOCH := 1.3                      # Felder
const EGO_ZELLE := Vector2(176, 128)   # Blatt geschuetz_ego.png: 3 Drehstufen × 4 Glühstufen
const EGO_MUENDUNG := Vector2(88, 20)  # Mündung im Bild
const FENSTER := [Rect2(82, 54, 4, 16), Rect2(91, 54, 4, 16)]   # Hitzeanzeige im Gehäuse
const KAMERA_SEK := 0.4
const KAMERA_HOCH := 0.24              # Felder über Brakks Augenhöhe
const AUFBAU_SEK := 0.5
const BRUCH_SEK := 0.6
const WELLE_SEK := 0.5
const SCHILD_R := 0.95                 # Felder: Abstand des Holo-Schilds von der Geschützmitte
const SCHILD_H := 1.25

var w: BefehlGeschuetze
var _blatt: Texture2D
var _umriss: Texture2D
var _ego_blatt: Texture2D
var _sitz: Texture2D
var _waben: Texture2D
var _wellen: Array = []                # Treffer auf dem Schild: {"von": 2D-Ort, "ms", "stark"}
var _kam_von := Vector3.INF            # Kameraort beim Wechsel …
var _kam_t := 1.0                      # … und wie weit der Übergang ist
var _auf_ms := -100000
var _bruch_ms := -100000
var _dreh := 0.0                       # Laufphase der Läufe (Bilder)
var _huelse_naechste := 0


func _init(p_w: BefehlGeschuetze) -> void:
	w = p_w
	_blatt = load(ORDNER + "geschuetz.png")
	_umriss = load(ORDNER + "geschuetz_umriss.png")
	_ego_blatt = load(ORDNER + "geschuetz_ego.png")
	_sitz = load(ORDNER + "geschuetz_brakk.png")
	_waben = load(ORDNER + "geschuetz_waben.png")


func _hd() -> HdAnsicht:
	return w.o24.spiel.hd


func _ort3d(p: Vector2, h: float) -> Vector3:
	return Vector3(p.x / Werte.ZELLE, h, (p.y - Werte.KARTE_OBEN) / Werte.ZELLE)


static func _richtung3d(winkel: float) -> Vector3:
	return Vector3(cos(winkel), 0.0, sin(winkel))


## Mündung im Raum (Schulteransicht und unbemannt).
func muendung3d(g: Dictionary) -> Vector3:
	return _ort3d(g["ort"], 0.72) + _richtung3d(float(g["blick"])) * 0.62


# ------------------------------------------------------------------ Ereignisse

## Ein- oder Aussteigen: die Kamera gleitet vom jetzigen Ort weiter.
func wechsel(ego: EgoModus) -> void:
	_auf_ms = Time.get_ticks_msec()
	_wellen.clear()
	if ego != null and ego.hd != null and ego.hd.kamera != null:
		_kam_von = ego.hd.kamera.position
		_kam_t = 0.0


func staub(ort: Vector2, stark: float) -> void:
	var hd := _hd()
	if hd == null:
		return
	w.o24.spiel.effekte.fx("rauch", ort + Vector2(0, 14), 0.5 * stark)
	w.o24.spiel.effekte.welle(ort, Werte.ZELLE * (1.2 + stark), ORANGE, "funk", 0.5)
	if w.sitzt < 0 or w.o24.spiel.ego.schulter_an():   # in der Ego-Sicht flögen die Splitter durch die Kamera
		Befehl24Objekte.funken(hd, _ort3d(ort, 0.05), ORANGE, 1.0 + stark * 2.0)


## Ein Schuss aus dem bemannten Geschütz: Leuchtspur, Blitz, Hülse, Funken an Wand und Boden.
func schuss(ego: EgoModus, g: Dictionary, ende: Vector3, wand: bool) -> void:
	_dreh += 1.0
	var a := muendung3d(g)
	if not ego.schulter_an():   # aus der Mündung im Bild
		var k := ego.hd.kamera
		a = k.global_position + ego._blick() * 0.9 - k.global_transform.basis.y * 0.2
	if not ego.fx.an():
		return
	ego.fx.kugel(a, ende, ORANGE, wand, KERN, 70.0, 0.07, 1.5)
	if ego.schulter_an():
		ego.fx.muendung(a, GLUT, 1.5)
	if w.schuesse % 2 == 0 and w.o24.spiel.brakk_geschosse != null and w.o24.spiel.brakk_geschosse.bild != null:
		var quer := ego._rechts()   # in der Ego-Sicht weit genug vor der Kamera, sonst füllen sie das Bild
		w.o24.spiel.brakk_geschosse.bild.huelse(a + (quer * 0.2 - ego._vorne() * 0.35 if ego.schulter_an() else quer * 0.25 + ego._blick() * 0.5), quer)


## Feuerstoß des unbemannten Geschützes: drei Bolzen bis zum letzten Ziel der Linie.
func salve(g: Dictionary, bis: Vector2) -> void:
	var ego: EgoModus = w.o24.spiel.ego
	if ego == null or not ego.fx.an():
		return
	var a := muendung3d(g)
	ego.fx.muendung(a, GLUT, 1.2)
	for i in 3:
		ego.fx.kugel(a, _ort3d(bis, 0.45) + Vector3(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1), randf_range(-0.1, 0.1)), ORANGE, i == 0, KERN, 38.0 + i * 12.0, 0.08, 1.3)


## Treffer auf dem Holo-Schild: Welle an der Einschlagstelle, Funken, Klang.
func treffer(g: Dictionary, von: Vector2, menge: float) -> void:
	var jetzt := Time.get_ticks_msec()
	_wellen = _wellen.filter(func(x: Dictionary) -> bool: return jetzt - int(x["ms"]) < WELLE_SEK * 1000.0)
	if _wellen.size() < 6:
		_wellen.append({"von": von, "ms": jetzt, "stark": clampf(menge / 40.0, 0.35, 1.0)})
	Ton.spiele(w.o24.spiel, "myr_holo_treffer")
	var ego: EgoModus = w.o24.spiel.ego
	if ego != null and ego.schulter_an() and ego.fx.an():
		ego.fx._einschlag(_schild_punkt(g, von), ORANGE, 1.4, "funken")


func _schild_punkt(g: Dictionary, von: Vector2) -> Vector3:
	return _ort3d(g["ort"], 0.75) + _richtung3d((von - (g["ort"] as Vector2)).angle()) * SCHILD_R


## Das Geschütz fällt: der Schild zerspringt (Ego: Waben fliegen auseinander, im Raum Funken).
func bruch(g: Dictionary) -> void:
	_bruch_ms = Time.get_ticks_msec()
	staub(g["ort"], 1.0)
	var ego: EgoModus = w.o24.spiel.ego
	if ego != null and ego.fx.an():
		for i in 7:
			ego.fx._einschlag(_ort3d(g["ort"], 0.4 + 0.12 * (i % 4)) + _richtung3d(float(g["basis"]) + (i - 3) * 0.38) * SCHILD_R, ORANGE, 1.6, "funken")


# ------------------------------------------------------------------ je Bild (nach der Kamera der Ego-Sicht)

func weiter(ego: EgoModus, echt: float) -> void:
	if w.liste.is_empty():
		return
	if w.anlauf > 0.0 and w.anlauf < 1.0 or not w.feuert:
		_dreh += w.anlauf * echt * 14.0   # im Feuer dreht jeder Schuss weiter
	var k := ego.hd.kamera
	if w.bemannt():
		k.position.y += KAMERA_HOCH
	if _kam_t < 1.0:
		_kam_t = minf(1.0, _kam_t + echt / KAMERA_SEK)
		var t := _kam_t * _kam_t * (3.0 - 2.0 * _kam_t)
		k.position = _kam_von.lerp(k.position, t)
	if w.bemannt() and ego.schulter_an():
		ego.schulter.verbergen(0.2)   # statt der stehenden Figur sitzt er im Geschütz
	var ziel := w.im_blick(ego)
	for i in w.liste.size():
		_figur(ego, i, i == ziel)


func _figur(ego: EgoModus, i: int, hell: bool) -> void:
	var g := w.liste[i]
	var hd := ego.hd
	if not g.has("knoten") or not is_instance_valid(g["knoten"]):
		g["knoten"] = _bauen(hd, g)
		w.o24._knoten3d.append(g["knoten"])
	var kn: Node3D = g["knoten"]
	var mitte := _ort3d(g["ort"], 0.0)
	var da := not w.versteckt(g)
	kn.visible = da
	if not da:
		return
	var sitzt := w.sitzt == i
	var s: Sprite3D = kn.get_node("bild")
	var u: Sprite3D = kn.get_node("umriss")
	var b: Sprite3D = kn.get_node("brakk")
	var schatten: Node3D = kn.get_node("schatten")
	# Richtung aus Sicht der Kamera: 0 = zeigt von ihr weg, im Uhrzeigersinn
	var zu := mitte - hd.kamera.position
	var rel := float(g["blick"]) - atan2(zu.z, zu.x)
	s.frame = posmod(roundi(rel / (PI / 4.0)), 8)
	u.frame = s.frame
	s.position = Vector3.ZERO
	s.scale = Vector3.ONE
	s.modulate = Color.WHITE
	schatten.scale = Vector3.ONE
	match str(g["zustand"]):
		"kommt":
			var rest := float(g["bis"]) - w.o24.zeit
			var fall := clampf(rest / BefehlGeschuetze.FALL_SEK, 0.0, 1.0)
			s.position.y = 11.0 * fall * (2.0 - fall) if rest < BefehlGeschuetze.FALL_SEK else 60.0
			schatten.scale = Vector3.ONE * clampf(1.15 - rest / (BefehlGeschuetze.SCHATTEN_SEK + BefehlGeschuetze.FALL_SEK), 0.05, 1.0)
			if rest < 0.4 + BefehlGeschuetze.FALL_SEK and not g.has("klang"):
				g["klang"] = true
				Ton.am_ort(w.o24.spiel, "myr_mg_landung", g["ort"])
		"kaputt":
			# Neuaufbau: aus dem Boden wachsend, als flackerndes Holo, bis es wieder fest ist
			var t := 1.0 - clampf((float(g["bis"]) - w.o24.zeit) / w.o24.wf("geschuetz_neu_sek"), 0.0, 1.0)
			s.scale = Vector3(1.0, 0.12 + 0.88 * t, 1.0)
			var puls := 0.5 + 0.5 * sin(w.o24.zeit * 9.0)
			s.modulate = Color("3a2a26").lerp(ORANGE, 0.25 + 0.5 * t * puls)
		"steht":
			if w.schweigt():
				s.modulate = Color(0.45, 0.42, 0.45)
			elif float(g["feuer_bis"]) > w.o24.zeit:
				s.position = -_richtung3d(float(g["blick"])) * 0.05 * (w.schuesse % 2 + 1)   # Rückstoß
				s.modulate = Color(1.25, 1.1, 0.95)
	s.visible = not (sitzt and not ego.schulter_an())   # in der Ego-Sicht steht die Waffe als Bild davor
	u.visible = hell and s.visible and w.steht(g)
	u.position = s.position
	b.visible = sitzt and ego.schulter_an()
	if b.visible:
		b.position = -_richtung3d(float(g["blick"])) * 0.42 + Vector3(0, 0.12, 0)
	_kuppel(ego, kn, g, sitzt)


func _bauen(hd: HdAnsicht, g: Dictionary) -> Node3D:
	var kn := figur(_blatt, _umriss, _sitz)
	hd.add_child(kn)
	kn.position = _ort3d(g["ort"], 0.0)
	var schatten := MeshInstance3D.new()
	var scheibe := CylinderMesh.new()
	scheibe.top_radius = 0.5
	scheibe.bottom_radius = 0.5
	scheibe.height = 0.01
	schatten.name = "schatten"
	schatten.mesh = scheibe
	schatten.material_override = w.o24._leucht(Color(0.05, 0.02, 0.04), 0.45)
	schatten.position.y = 0.02
	kn.add_child(schatten)
	return kn


## Geschütz, Umriss und sitzender Brakk als stehende Bilder.
static func figur(blatt: Texture2D, umriss: Texture2D, sitz: Texture2D) -> Node3D:
	var kn := Node3D.new()
	for e: Array in [["umriss", umriss], ["bild", blatt]]:
		var s := Befehl24Objekte._stehend(e[1], HOCH)
		s.name = e[0]
		s.hframes = 8
		s.frame = 0
		s.render_priority = 0 if e[0] == "umriss" else 1
		kn.add_child(s)
	var b := Befehl24Objekte._stehend(sitz, 0.85)
	b.name = "brakk"
	b.visible = false
	kn.add_child(b)
	return kn


# ------------------------------------------------------------------ Holo-Schild im Raum

## Halbe Wabenkuppel über dem Schwenkbogen (Schulteransicht; in der Ego-Sicht malt `male` das Feld).
func _kuppel(ego: EgoModus, kn: Node3D, g: Dictionary, sitzt: bool) -> void:
	var m := kn.get_node_or_null("schild") as MeshInstance3D
	if not sitzt or not ego.schulter_an():
		if m != null:
			m.visible = false
		return
	if m == null:
		m = kuppel(ego.fx._mat(_waben, ORANGE, false))
		kn.add_child(m)
	m.visible = true
	m.rotation.y = -float(g["basis"])
	var auf := clampf((Time.get_ticks_msec() - _auf_ms) / 1000.0 / AUFBAU_SEK, 0.0, 1.0)
	m.scale = Vector3(1.0, maxf(0.02, auf), 1.0)
	var hell := 0.0
	for x: Dictionary in _wellen:
		hell = maxf(hell, (1.0 - (Time.get_ticks_msec() - int(x["ms"])) / 1000.0 / WELLE_SEK) * float(x["stark"]))
	var anteil := clampf(float(g["leben"]) / float(g["max"]), 0.0, 1.0)
	(m.material_override as StandardMaterial3D).albedo_color = Color(ORANGE.lerp(ROT, 1.0 - anteil).lightened(0.4 * hell), 0.3 + 0.1 * anteil + 0.45 * hell + 0.3 * (1.0 - auf))


static func kuppel(stoff: StandardMaterial3D) -> MeshInstance3D:
	const N := 14
	const M := 5
	var ecken := PackedVector3Array()
	var uv := PackedVector2Array()
	var ind := PackedInt32Array()
	for j in M + 1:
		var h := float(j) / M
		for i in N + 1:
			var a := lerpf(-BefehlGeschuetze.BOGEN, BefehlGeschuetze.BOGEN, float(i) / N)
			var r := SCHILD_R * (1.0 - 0.45 * h * h)   # wölbt sich oben nach hinten
			ecken.append(Vector3(cos(a) * r, 0.05 + h * SCHILD_H, sin(a) * r))
			uv.append(Vector2(float(i) / N, 1.0 - h))
	for j in M:
		for i in N:
			var p := j * (N + 1) + i
			ind.append_array([p, p + 1, p + N + 1, p + 1, p + N + 2, p + N + 1])
	var teile := []
	teile.resize(Mesh.ARRAY_MAX)
	teile[Mesh.ARRAY_VERTEX] = ecken
	teile[Mesh.ARRAY_TEX_UV] = uv
	teile[Mesh.ARRAY_INDEX] = ind
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, teile)
	var m := MeshInstance3D.new()
	m.name = "schild"
	m.mesh = mesh
	m.material_override = stoff
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## Einmal vor dem Start zeichnen (Trockenlauf): Figuren, Schild, Bilder der Ego-Ansicht.
static func vorwaermen(ego: EgoModus, ort: Vector3) -> Array:
	var b: BefehlGeschuetzBild = ego.spiel.order24.geschuetze.bild
	var kn := figur(b._blatt, b._umriss, b._sitz)
	(kn.get_node("brakk") as Node3D).visible = true
	var m := kuppel(ego.fx._mat(b._waben, ORANGE, false))
	kn.add_child(m)
	kn.scale = Vector3.ONE * 0.05
	ego.hd.add_child(kn)
	kn.position = ort
	var ci := Control.new()   # Ego-Blatt einmal auf die Grafikkarte
	ci.draw.connect(func() -> void: ci.draw_texture_rect_region(b._ego_blatt, Rect2(0, 0, 2, 2), Rect2(80, 60, 2, 2)))
	ego._bild.add_child(ci)
	return [kn, ci]


# ------------------------------------------------------------------ Ego-Ansicht

## Waffe und Schild vor der Kamera. true = bemannt (keine eigenen Waffen zeichnen).
func male(ego: EgoModus, g: Vector2, wpx: float) -> bool:
	var jetzt := Time.get_ticks_msec()
	if not w.bemannt():
		if jetzt - _bruch_ms < BRUCH_SEK * 1000.0 and not ego.schulter_an():
			_feld(ego, g, {}, (jetzt - _bruch_ms) / 1000.0 / BRUCH_SEK)
		return false
	if ego.schulter_an():
		return true
	var ge := w.liste[w.sitzt]
	_feld(ego, g, ge, -1.0)
	var ci := ego._bild
	var px := maxf(2.0, roundf(g.y / 240.0))   # ein Bildpunkt der Waffe; sie reicht bis knapp unters Fadenkreuz
	var gross := EGO_ZELLE * px
	var auf := clampf((jetzt - _auf_ms) / 1000.0 / KAMERA_SEK, 0.0, 1.0)
	var pos := Vector2((g.x - gross.x) / 2.0, g.y - gross.y + 4.0 * px + (1.0 - auf * (2.0 - auf)) * gross.y)
	pos += ego._sway * px * 0.5
	if w.feuert and w.anlauf >= 1.0:   # Rückstoß im Takt der Schüsse
		pos += Vector2([0.0, 1.0, 0.0, -1.0][w.schuesse % 4], [3.0, 1.0][w.schuesse % 2]) * px
	elif w.anlauf > 0.0:
		pos.y += sin(jetzt * 0.09) * w.anlauf * px * 0.5
	pos = (pos / px).round() * px
	var stufe := 0 if w.hitze < 0.25 else (1 if w.hitze < 0.55 else (2 if w.hitze < 0.85 else 3))
	ci.draw_texture_rect_region(_ego_blatt, Rect2(pos, gross), Rect2(Vector2(posmod(int(_dreh), 3), stufe) * EGO_ZELLE, EGO_ZELLE))
	_hitze(ci, pos, px, jetzt)
	if w.feuert and w.anlauf >= 1.0 and w.schuesse % 2 == 0:
		_blitz(ci, pos + EGO_MUENDUNG * px, px)
	if w.ueberhitzt or w.hitze > 0.6:
		_flimmern(ci, pos + EGO_MUENDUNG * px, px, jetzt)
	return true


## Hitze in den zwei Fenstern des Gehäuses: füllt sich von unten, überhitzt blinkt sie.
func _hitze(ci: Control, pos: Vector2, px: float, jetzt: int) -> void:
	for f: Rect2 in FENSTER:
		var r := Rect2(pos + f.position * px, f.size * px)
		ci.draw_rect(r, Color("1c1014"))
		var voll := roundf(f.size.y * w.hitze)
		var farbe := ORANGE.lerp(ROT, clampf((w.hitze - 0.5) * 2.0, 0.0, 1.0))
		if w.ueberhitzt and jetzt % 240 < 120:
			farbe = KERN
		ci.draw_rect(Rect2(r.position + Vector2(0, (f.size.y - voll) * px), Vector2(r.size.x, voll * px)), farbe)
		if voll > 0.0:
			ci.draw_rect(Rect2(r.position + Vector2(0, (f.size.y - voll) * px), Vector2(r.size.x, px)), farbe.lightened(0.5))


## Mündungsfeuer: gezackter Stern aus Pixelblöcken, jedes Mal etwas anders – nur jedes zweite Bild.
func _blitz(ci: Control, m: Vector2, px: float) -> void:
	var lang := 14.0 + float(w.schuesse * 7 % 6)
	for i in 8:
		var a := TAU * i / 8.0 + (0.4 if w.schuesse % 4 == 0 else 0.0)
		var l := lang if i % 2 == 0 else lang * 0.55
		for s in int(l / 2.0):
			var p := m + Vector2.from_angle(a) * s * 2.0 * px
			var d := maxf(1.0, 5.0 - s * 0.7) * px
			ci.draw_rect(Rect2(((p - Vector2(d, d) / 2.0) / px).round() * px, Vector2(d, d)), Color(GLUT if s > 1 else KERN, 0.9 - s * 0.1))


## Heißer Dunst über den Läufen.
func _flimmern(ci: Control, m: Vector2, px: float, jetzt: int) -> void:
	var stark := 1.0 if w.ueberhitzt else (w.hitze - 0.6) * 2.0
	for i in 9:
		var t := fmod(jetzt / 1000.0 * (0.7 + 0.1 * (i % 3)) + i * 0.37, 1.0)
		var p := m + Vector2(sin(i * 2.4 + t * 5.0) * 6.0, 8.0 - t * 26.0) * px
		var d := (2.0 + 2.0 * t) * px
		ci.draw_rect(Rect2((p / px).round() * px, Vector2(d, d)), Color(Color("d8d2cc"), 0.28 * stark * (1.0 - t)))


## Wabenfeld vor der Kamera, nach außen gewölbt: in der Mitte fast klar, am Rand deutlich. Aufbau von unten (den Projektoren)
## nach oben; Treffer laufen als Welle von der Einschlagstelle aus; `bruch` 0..1: die Waben fliegen auseinander.
func _feld(ego: EgoModus, g: Vector2, ge: Dictionary, bruch_t: float) -> void:
	var ci := ego._bild
	var jetzt := Time.get_ticks_msec()
	var px := maxf(2.0, floorf(g.y / 150.0))
	var r := 13.0 * px
	var sx := sqrt(3.0) * r
	var m := g / 2.0
	var auf := clampf((jetzt - _auf_ms) / 1000.0 / AUFBAU_SEK, 0.0, 1.0)
	var anteil := clampf(float(ge["leben"]) / float(ge["max"]), 0.0, 1.0) if not ge.is_empty() else 0.0
	var farbe := ORANGE.lerp(ROT, 0.7 * (1.0 - anteil))
	var puls := 0.5 + 0.5 * sin(jetzt / 260.0)
	var wellen: Array = []
	for x: Dictionary in _wellen:
		var t := (jetzt - int(x["ms"])) / 1000.0 / WELLE_SEK
		if t < 1.0 and not ge.is_empty():
			wellen.append([_bildpunkt(ego, ge, x["von"], g), t, float(x["stark"])])
	var zeilen := int(g.y / (r * 1.5)) + 2
	var spalten := int(g.x / sx) + 2
	for j in zeilen:
		for i in spalten:
			var o := Vector2((i + 0.5 * (j % 2)) * sx, j * r * 1.5)
			var d := (o - m) / m
			var l := d.length()
			o = m + (o - m) * (0.9 + 0.16 * l * l)   # gewölbt
			var rand := clampf((maxf(absf(d.x), absf(d.y) * 0.95) - 0.35) / 0.65, 0.0, 1.0)
			var a := 0.035 + 0.3 * rand * rand * (0.75 + 0.25 * puls)
			var gr := 1.0
			if bruch_t >= 0.0:
				a = (0.15 + 0.6 * rand) * (1.0 - bruch_t)
				gr = 1.0 - 0.7 * bruch_t
				o += d * bruch_t * g.y * (0.35 + 0.25 * fmod(i * 0.37 + j * 0.71, 1.0)) + Vector2(0, bruch_t * bruch_t * g.y * 0.25)
			else:
				var hoch := 1.0 - o.y / g.y   # unten zuerst
				if hoch > auf * 1.15:
					continue
				if auf < 1.0:
					a += 0.6 * maxf(0.0, 1.0 - absf(hoch - auf) * 7.0)
				for x: Array in wellen:
					var wd := o.distance_to(x[0]) / g.y
					a += float(x[2]) * (1.0 - float(x[1])) * (maxf(0.0, 1.0 - absf(wd - float(x[1]) * 0.75) * 9.0) + (0.8 if wd < 0.09 else 0.0))
			if a < 0.03:
				continue
			var pts := PackedVector2Array()
			for e in 7:
				pts.append((o + Vector2.from_angle(PI / 6.0 + e * PI / 3.0) * (r - px) * gr).round())
			ci.draw_polyline(pts, Color(farbe.lightened(clampf(a - 0.4, 0.0, 0.5)), minf(a, 0.85)), px * 0.5)


## Wo ein Treffer aus Richtung `von` das Feld im Bild trifft.
func _bildpunkt(ego: EgoModus, ge: Dictionary, von: Vector2, g: Vector2) -> Vector2:
	var p := _ort3d(ge["ort"], 0.8) + _richtung3d((von - (ge["ort"] as Vector2)).angle()) * 2.0
	var k := ego.hd.kamera
	if k.is_position_behind(p):
		return Vector2(0.0 if (p - k.global_position).dot(ego._rechts()) < 0.0 else g.x, g.y * 0.5)
	var s := k.unproject_position(p) * g / k.get_viewport().get_visible_rect().size
	return s.clamp(Vector2.ZERO, g)


# ------------------------------------------------------------------ Fadenkreuz, Hinweise, Minikarte

## 0 = nichts mit Geschütz, 1 = Hinweis am Geschütz gemalt (kein anderer [E]-Hinweis), 2 = bemannt, alles gemalt.
func fadenkreuz(ego: EgoModus, g: Vector2, m: Vector2, px: float) -> int:
	var Stil := preload("res://scripts/ui/ui_stil.gd")
	var ci := ego._bild
	if not w.bemannt():
		var i := w.im_blick(ego)
		if i < 0:
			return 0
		Stil.schreibe_mittig(ci, m + Vector2(0, 12.0 * px), ego._t(w.hinweis(i)), 18, KERN if w.steht(w.liste[i]) and not w.schweigt() else Stil.TEXT_BLASS)
		return 1
	var ge := w.liste[w.sitzt]
	var farbe := (ROT if w.ueberhitzt else GLUT)
	var weit := (3.0 + 3.0 * w.anlauf * (0.6 + 0.4 * float(w.schuesse % 2))) * px   # spreizt sich im Feuer leicht
	var l := 3.0 * px
	for s: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(0, -1)]:
		ci.draw_line(m + s * weit, m + s * (weit + l), Color(0, 0, 0, 0.5), px * 1.4)
		ci.draw_line(m + s * weit, m + s * (weit + l), farbe, px * 0.7)
	ci.draw_arc(m, weit + l + 2.0 * px, PI * 0.75, PI * 1.25, 10, Color(farbe, 0.6), px * 0.6)
	ci.draw_arc(m, weit + l + 2.0 * px, -PI * 0.25, PI * 0.25, 10, Color(farbe, 0.6), px * 0.6)
	if ego._kreuz > 0.0:
		var kf := Color("ff4a5a") if ego._kreuz_kill else Color.WHITE
		var a := (4.0 if ego._kreuz_kill else 3.0) * px
		for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			ci.draw_line(m + s * a, m + s * (a + 3.0 * px), Color(kf, clampf(ego._kreuz / 0.12, 0.0, 1.0)), px * 0.7)
	# Rand des Schwenkbogens: eine Klammer am Bildrand, je näher desto deutlicher
	var sw := w.schwenk()
	var nah := clampf((absf(sw) - 0.75) / 0.25, 0.0, 1.0)
	if nah > 0.0:
		var x := g.x * 0.5 + signf(sw) * g.x * 0.3
		var h := g.y * 0.12
		for teil: Array in [[Vector2(x, g.y * 0.5 - h), Vector2(x, g.y * 0.5 + h)], [Vector2(x, g.y * 0.5 - h), Vector2(x - signf(sw) * 5.0 * px, g.y * 0.5 - h)],
				[Vector2(x, g.y * 0.5 + h), Vector2(x - signf(sw) * 5.0 * px, g.y * 0.5 + h)]]:
			ci.draw_line(teil[0], teil[1], Color(ORANGE, 0.85 * nah), px)
	# Zustand des Geschützes und Aussteigen, klein rechts neben der Waffe
	var r := Rect2(g.x * 0.5 + 250.0, g.y * 0.72, 150.0, 8.0)
	Stil.schreibe(ci, r.position - Vector2(0, 14), Sprache.t("Geschütz"), 14, GLUT)
	ci.draw_rect(r.grow(2.0), Color(0.04, 0.03, 0.05, 0.8))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(float(ge["leben"]) / float(ge["max"]), 0.0, 1.0), r.size.y)), ORANGE)
	Stil.schreibe(ci, r.position + Vector2(0, 24), ego._t(Sprache.t("[E] Aussteigen")), 14, KERN)
	if w.ueberhitzt:
		Stil.schreibe_mittig(ci, m + Vector2(0, 20.0 * px), Sprache.t("ÜBERHITZT"), 18, ROT.lightened(0.3))
	elif w.schweigt():
		Stil.schreibe_mittig(ci, m + Vector2(0, 20.0 * px), Sprache.t("Geschütz schweigt"), 18, Stil.TEXT_BLASS)
	return 2


## Minikarte: beide Geschütze; bemannt der Schwenkbogen als Fläche mit dem Schild als Rand.
func minikarte(ci: CanvasItem, o: Vector2, zelle: float) -> void:
	for i in w.liste.size():
		var g := w.liste[i]
		if str(g["zustand"]) == "kommt" or w.versteckt(g):
			continue
		var p := o + (Vector2(g["zelle"] as Vector2i) + Vector2(0.5, 0.5)) * zelle
		var b := float(g["basis"])
		if w.sitzt == i:
			var pts := PackedVector2Array([p])
			for e in 9:
				pts.append(p + Vector2.from_angle(lerpf(b - BefehlGeschuetze.BOGEN, b + BefehlGeschuetze.BOGEN, e / 8.0)) * zelle * 5.0)
			ci.draw_colored_polygon(pts, Color(ORANGE, 0.22))
			ci.draw_arc(p, zelle * 1.6, b - BefehlGeschuetze.BOGEN, b + BefehlGeschuetze.BOGEN, 12, GLUT, 2.0)
		var f := ORANGE if w.steht(g) and not w.schweigt() else Color("6b5248")
		ci.draw_rect(Rect2(p - Vector2(zelle, zelle) * 0.5, Vector2(zelle, zelle)), f)
		ci.draw_line(p, p + Vector2.from_angle(float(g["blick"])) * zelle * 1.3, f, 2.0)
