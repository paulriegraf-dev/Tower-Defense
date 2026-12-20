class_name BrakkArenaKuppel
extends RefCounted
## Kuppel über dem Kampfplatz des Herausforderers: dieselben Waben wie der Schildgenerator (HdKuppel, im Browser also
## schon vorgewärmt), in Technoclan-Lila und abgerundet rechteckig, damit die Randwälle hineinpassen. Sie baut sich in
## waagerechten Bändern von unten nach oben auf (`stand` 0..1) und zerfällt am Ende. Nur das Bild – was sie aufhält,
## regelt BrakkKampfplatz am Rand des Platzes.
## In der Draufsicht (und ohne HD-Ansicht) liegen stattdessen 2D-Waben über dem Platz, vom Rand zur Mitte.

const BAENDER := 8                # so viele Bänder schließen sich nacheinander
const REIHEN_JE_BAND := 2
const RUNDUM := 48
const ECKIG := 8.0                # 2 = Ellipse, größer = eckiger
const STEIL := 2.6                # dasselbe im Aufriss: steile Seiten, rundes Dach
const HOCH := 6.5                 # Scheitel (Felder) – Sonde 7 fliegt darunter
const WABE_MAL := 1.8             # Waben so viel größer als beim Schildgenerator
const ZERFALL_SEK := 0.7

static var _netze: Array[ArrayMesh] = []
static var _netz_halb := Vector2.ZERO

var kp: BrakkKampfplatz
var stand := 0.0
var _wurzel: Node3D = null
var _stoff: ShaderMaterial = null
var _flach: Node2D = null


func _init(p_kp: BrakkKampfplatz) -> void:
	kp = p_kp


## Steht schon (oder noch) ein Bild?
func da() -> bool:
	return _wurzel != null or _flach != null


func bauen() -> void:
	weg()
	stand = 0.0
	_flach = Node2D.new()
	_flach.z_index = 50
	_flach.draw.connect(_malen)
	kp.karte.add_child(_flach)
	var hd: HdAnsicht = kp.spiel.hd
	if hd == null:
		return
	_stoff = _neuer_stoff()
	_wurzel = _neue_wurzel(_stoff)
	_wurzel.position = kp._zu3d(kp.rechteck.get_center(), 0.0)
	hd.add_child(_wurzel)


## Klein vor der Kamera, hinter dem Ladebild (Trockenlauf): Netze und Material sind danach schon einmal gezeichnet.
static func vorwaermen(hd: Node, ort: Vector3) -> Node3D:
	var w := _neue_wurzel(_neuer_stoff())
	for band: Node3D in w.get_children():
		band.visible = true
	w.scale = Vector3.ONE * 0.05
	hd.add_child(w)
	w.position = ort
	return w


static func _neuer_stoff() -> ShaderMaterial:
	var stoff := ShaderMaterial.new()
	stoff.shader = HdKuppel.shader()
	var f := Order24.TECHNO_FARBE
	stoff.set_shader_parameter("eis0", f.darkened(0.5))
	stoff.set_shader_parameter("eis1", f.darkened(0.15))
	stoff.set_shader_parameter("eis2", f.lightened(0.15))
	stoff.set_shader_parameter("eis3", f.lightened(0.7))
	var radius := (halb().x + halb().y) * 0.5
	stoff.set_shader_parameter("radius", radius)
	stoff.set_shader_parameter("wabe", HdKuppel.WABE_FELDER * WABE_MAL)
	stoff.set_shader_parameter("px", HdKuppel.PX_FELDER)
	stoff.set_shader_parameter("spalten", roundf(HdKuppel.spalten_fuer(radius) / WABE_MAL))
	return stoff


static func _neue_wurzel(stoff: ShaderMaterial) -> Node3D:
	var wurzel := Node3D.new()
	for netz: ArrayMesh in netze():
		var band := MeshInstance3D.new()
		band.mesh = netz
		band.material_override = stoff
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		band.visible = false
		wurzel.add_child(band)
	return wurzel


## `p_stand` 0..1: so weit ist sie geschlossen.
func setze(p_stand: float) -> void:
	stand = clampf(p_stand, 0.0, 1.0)


## Je Bild: Bänder, Puls und welche der beiden Fassungen zu sehen ist.
func pflegen() -> void:
	if not da():
		return
	var flach: bool = _wurzel == null or bool(kp.spiel.hd.ist_draufsicht())
	_flach.visible = flach
	if flach:
		_flach.queue_redraw()
	if _wurzel == null:
		return
	_wurzel.visible = not flach
	for i in _wurzel.get_child_count():
		(_wurzel.get_child(i) as Node3D).visible = stand * BAENDER > float(i)
	# während sie sich schließt, leuchtet sie heller
	_stoff.set_shader_parameter("puls", (1.0 if stand >= 1.0 else 1.6) + 0.1 * sin(Time.get_ticks_msec() * 0.002))


## Sie zerfällt und ist weg.
func zerfallen() -> void:
	if _wurzel != null and stand > 0.0:
		var alt := _wurzel
		var stoff := _stoff
		var tw := alt.create_tween()
		tw.tween_method(func(b: float) -> void: stoff.set_shader_parameter("bruch", b), 0.0, 1.0, ZERFALL_SEK)
		tw.tween_callback(alt.queue_free)
		_wurzel = null
	weg()


func weg() -> void:
	for n: Node in [_wurzel, _flach]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_wurzel = null
	_flach = null
	stand = 0.0


## Halbachsen (Felder): so weit, dass auch die Ecken des Platzes darunter liegen.
static func halb() -> Vector2:
	return Vector2(Werte.KAMPFPLATZ_GROESSE) * 0.5 * pow(2.0, 1.0 / ECKIG)


static func _punkt(h: Vector2, spalte: int, reihe: float) -> Vector3:
	var w := TAU * float(spalte) / RUNDUM
	var rho := pow(pow(absf(cos(w)) / h.x, ECKIG) + pow(absf(sin(w)) / h.y, ECKIG), -1.0 / ECKIG)
	var hoch := clampf(reihe, 0.0, 1.0) * PI * 0.5
	var r := rho * pow(maxf(cos(hoch), 0.0), 2.0 / STEIL)
	return Vector3(cos(w) * r, HOCH * pow(sin(hoch), 2.0 / STEIL), sin(w) * r)


## Die Bänder von unten nach oben (einmal gebaut, dann gemerkt).
static func netze() -> Array[ArrayMesh]:
	var h := halb()
	if not _netze.is_empty() and _netz_halb == h:
		return _netze
	_netze = []
	_netz_halb = h
	var reihen := BAENDER * REIHEN_JE_BAND
	for band in BAENDER:
		var punkte := PackedVector3Array()
		var normalen := PackedVector3Array()
		var ecken := PackedInt32Array()
		for j in REIHEN_JE_BAND + 1:
			var reihe := float(band * REIHEN_JE_BAND + j) / reihen
			for i in RUNDUM + 1:
				var p := _punkt(h, i, reihe)
				punkte.append(p)
				var quer := _punkt(h, i + 1, minf(reihe, 0.97)) - _punkt(h, i - 1, minf(reihe, 0.97))
				var auf := _punkt(h, i, minf(reihe + 0.02, 0.99)) - _punkt(h, i, maxf(reihe - 0.02, 0.0))
				var n := auf.cross(quer).normalized()
				normalen.append(n if n.dot(p) >= 0.0 else -n)
		for j in REIHEN_JE_BAND:
			for i in RUNDUM:
				var a := j * (RUNDUM + 1) + i
				var b := a + RUNDUM + 1
				ecken.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))
		var teile := []
		teile.resize(Mesh.ARRAY_MAX)
		teile[Mesh.ARRAY_VERTEX] = punkte
		teile[Mesh.ARRAY_NORMAL] = normalen
		teile[Mesh.ARRAY_INDEX] = ecken
		var netz := ArrayMesh.new()
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, teile)
		_netze.append(netz)
	return _netze


## 2D-Fassung: Waben vom Rand zur Mitte.
func _malen() -> void:
	var r := kp.rechteck
	r.position -= kp.karte.position
	var f := Order24.TECHNO_FARBE
	var zelle := Werte.ZELLE
	var ringe := float(Werte.KAMPFPLATZ_GROESSE.y) * 0.5
	var zu := stand * ringe
	var y := 0.5
	while y < Werte.KAMPFPLATZ_GROESSE.y:
		var x := 0.5 + 0.5 * float(int(y) % 2)
		while x < Werte.KAMPFPLATZ_GROESSE.x:
			var rand := minf(minf(x, Werte.KAMPFPLATZ_GROESSE.x - x), minf(y, Werte.KAMPFPLATZ_GROESSE.y - y))
			if rand <= zu:
				var ecken := PackedVector2Array()
				for i in 7:
					ecken.append(r.position + Vector2(x, y) * zelle + Vector2.UP.rotated(TAU * i / 6.0) * zelle * 0.56)
				_flach.draw_colored_polygon(ecken.slice(0, 6), Color(f, 0.06))
				_flach.draw_polyline(ecken, Color(f.lightened(0.15), 0.5 if rand < 1.0 else 0.22), 2.0)
			x += 1.0
		y += 1.0
	if stand > 0.0:
		_flach.draw_rect(r, Color(f.lightened(0.5), 0.8 * stand), false, 3.0)
