class_name NemesisLaserbild
extends RefCounted
## Boss-Präsenz 4 (7.12., Paul): das Laservisier des Scharfschützen sichtbar – nur Bild und Klang, Takt und Schaden bleiben.
##  - Laden: Ladekugel an der Mündung (Blatt „ladekugel“, 6 Bilder, Rot mit weißem Kern) und ein steigender Ladeton.
##  - Zielen: dicke Linie in drei Stufen (dünn/blass → dick/satt), Zielkreis unter Brakk, der sich bis zum Schuss schließt.
##  - Strahl: breites animiertes Band (pixelfx „ladestrahl“, rot) mit hellem Kern, Einschlagfunken, Mündungsblitz dauerhaft.
##  - Ziel verloren: der Strahl (oder die Ziellinie) zerfällt sichtbar in BOSS_SNIPER_LASER_ZERFALL s.

const KUGEL_BLATT := "res://assets/neu/fx/brakk/ladekugel.png"   # PixelLab, auf Rot/Weiß der Palette gebracht
const KUGEL_BILDER := 6
const ROT := Color("ff3b3b")
const KERN := Color(1.0, 0.88, 0.88)
const STUFEN := [[0.06, 0.45], [0.10, 0.7], [0.15, 1.0]]   # Ziellinie: [Breite (Felder), Sättigung] je Stufe
const KREIS_TEILE := 16
const KREIS_RADIUS := 0.7    # Felder

var spiel: Node
var _kugel: Sprite3D = null
var _linie: MeshInstance3D = null
var _band: MeshInstance3D = null
var _kern: MeshInstance3D = null
var _blitz: MeshInstance3D = null
var _ton: AudioStreamPlayer = null
var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _t := 0.0
var _funken_t := 0.0
var _zerfall := -1.0         # >= 0: zerfällt seit so vielen Sekunden
var _zerfall_breite := 0.0
var stufe := -1              # Prüfung: aktuelle Stufe der Ziellinie (0–2)
var kreis_teile := 0         # Prüfung: so viele Teile des Zielkreises stehen


func _init(p_spiel: Node) -> void:
	spiel = p_spiel


func _hd() -> Node3D:
	return spiel.hd if spiel != null and "hd" in spiel else null


func _quad(tex: Texture2D, farbe: Color) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	m.albedo_color = farbe
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hd().add_child(mi)
	return mi


## Streifen von a nach b, der zur Kamera steht (wie BrakkFx._richte).
func _richte(mi: MeshInstance3D, a: Vector3, b: Vector3, breite: float) -> void:
	var d := b - a
	var lang := maxf(0.001, d.length())
	var x := d / lang
	var kam: Camera3D = _hd().get("kamera")
	var zur := (kam.global_position if kam != null else a + Vector3.UP) - (a + b) * 0.5
	var z := zur - x * zur.dot(x)
	if z.length() < 0.0001:
		z = Vector3.UP.cross(x)
	z = z.normalized()
	mi.global_transform = Transform3D(Basis(x * lang, z.cross(x).normalized() * maxf(0.001, breite), z), (a + b) * 0.5)


## Laden und Zielen: `anteil` 0..1 bis zum Schuss; `a` Mündung, `b` Brakks Oberkörper, `boden` Brakks Fuß (3D).
func zielen(a: Vector3, b: Vector3, boden: Vector3, anteil: float, dt: float) -> void:
	_zerfall = -1.0
	_a = a
	_b = b
	_t += dt
	stufe = mini(2, int(anteil * 3.0))
	var bg: BrakkGeschosse = spiel.brakk_geschosse
	kreis_teile = clampi(int(ceil(anteil * KREIS_TEILE)), 1, KREIS_TEILE)
	_ladeton(anteil)
	if _hd() == null:
		return
	# Ladekugel
	if _kugel == null and ResourceLoader.exists(KUGEL_BLATT):
		var tex: Texture2D = load(KUGEL_BLATT)
		_kugel = Sprite3D.new()
		_kugel.texture = tex
		_kugel.hframes = KUGEL_BILDER
		_kugel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_kugel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_kugel.shaded = false
		_kugel.no_depth_test = true
		_kugel.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_kugel.render_priority = 8
		_kugel.pixel_size = 0.5 / float(tex.get_width() / KUGEL_BILDER)
		_hd().add_child(_kugel)
	if _kugel != null:
		_kugel.global_position = a
		_kugel.frame = mini(KUGEL_BILDER - 1, int(anteil * KUGEL_BILDER)) if anteil < 0.98 else (KUGEL_BILDER - 2 + int(_t * 20.0) % 2)
	# Ziellinie in drei Stufen
	if _linie == null:
		_linie = _quad(BrakkFx._streifen(), ROT)
	var st: Array = STUFEN[stufe]
	(_linie.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.85, 0.85).lerp(ROT, float(st[1]))
	_richte(_linie, a, b, float(st[0]))
	# Zielkreis unter Brakk schließt sich
	for i in kreis_teile:
		var w0 := TAU * float(i) / KREIS_TEILE
		var w1 := TAU * float(i + 1) / KREIS_TEILE
		bg._balken(boden + Vector3(cos(w0), 0.0, sin(w0)) * KREIS_RADIUS, boden + Vector3(cos(w1), 0.0, sin(w1)) * KREIS_RADIUS, ROT, 0.05, NemesisHerausforderer._bg(dt * 1.5))


## Strahl: breites Band mit hellem Kern, Einschlagfunken bei `b`, Mündungsblitz bei `a`.
func strahlen(a: Vector3, b: Vector3, dt: float) -> void:
	_zerfall = -1.0
	_a = a
	_b = b
	_t += dt
	_ladeton_aus()
	_weg_ziel()
	if _hd() == null:
		return
	var bilder := BrakkFx._sheet_einzeln("ladestrahl")
	if _band == null:
		_band = _quad(bilder[0] if not bilder.is_empty() else BrakkFx._streifen(), Color(ROT, 0.95))
		(_band.material_override as StandardMaterial3D).texture_repeat = true
	if _kern == null:
		_kern = _quad(BrakkFx._streifen(), KERN)
	var bm := _band.material_override as StandardMaterial3D
	if not bilder.is_empty():
		bm.albedo_texture = bilder[posmod(int(_t * 30.0), bilder.size())]
		bm.uv1_scale = Vector3(a.distance_to(b) / (64.0 * BrakkFx.SHEET_PIXEL), 1, 1)
	_richte(_band, a, b, 0.34 * (1.0 + 0.12 * sin(_t * 40.0)))
	_richte(_kern, a, b, 0.09 * (1.0 + 0.25 * sin(_t * 55.0)))
	var mb := BrakkFx.sheet("muendung")
	if _blitz == null and mb != null:
		_blitz = _quad(mb, Color(1.0, 0.6, 0.6))
		var m := _blitz.material_override as StandardMaterial3D
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.uv1_scale = Vector3(1.0 / 3.0, 1, 1)
	if _blitz != null:
		_blitz.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.55 * (1.0 + 0.2 * sin(_t * 70.0))), a)
		(_blitz.material_override as StandardMaterial3D).uv1_offset.x = float(int(_t * 30.0) % 3) / 3.0
	_funken_t -= dt
	if _funken_t <= 0.0:
		_funken_t = 0.07
		var bg: BrakkGeschosse = spiel.brakk_geschosse
		if bg.bild != null:
			bg.bild.einschlag(b, ROT, true)


## Ziel verloren: Strahl (oder Linie) zerfällt sichtbar in BOSS_SNIPER_LASER_ZERFALL s – wird dünner, blasser, Funken entlang.
func zerfallen() -> void:
	_ladeton_aus()
	if _zerfall >= 0.0:
		return
	_zerfall = 0.0
	_zerfall_breite = 0.34 if _band != null else (float(STUFEN[maxi(0, stufe)][0]) if _linie != null else 0.0)
	var bg: BrakkGeschosse = spiel.brakk_geschosse
	if _hd() != null and (_band != null or _linie != null):
		for i in 5:
			var p := _a.lerp(_b, (float(i) + 0.5) / 5.0)
			bg.bild.blitz(p, ROT, 0.5)


func weiter(dt: float) -> void:
	if _zerfall < 0.0:
		return
	_zerfall += dt
	var k := clampf(_zerfall / Werte.BOSS_SNIPER_LASER_ZERFALL, 0.0, 1.0)
	if k >= 1.0:
		aus()
		return
	var b := _a.lerp(_b, 1.0 - k * 0.6)   # er reißt von hinten nach vorn ab
	for mi: MeshInstance3D in [_band, _kern, _linie]:
		if mi != null and is_instance_valid(mi):
			var m := mi.material_override as StandardMaterial3D
			m.albedo_color.a = 1.0 - k
			_richte(mi, _a.lerp(_b, k * 0.4), b, _zerfall_breite * (1.0 - k) * (0.4 if mi == _kern else 1.0))
	if _kugel != null and is_instance_valid(_kugel):
		_kugel.modulate.a = 1.0 - k
	if _blitz != null and is_instance_valid(_blitz):
		(_blitz.material_override as StandardMaterial3D).albedo_color.a = 1.0 - k


func zerfaellt() -> bool:
	return _zerfall >= 0.0


func _ladeton(anteil: float) -> void:
	if Werte.toene <= 0 or spiel == null or not spiel.is_inside_tree():
		return
	if _ton == null:
		var strom: AudioStream = load("res://assets/ton/ladestrahl_laden.ogg") if ResourceLoader.exists("res://assets/ton/ladestrahl_laden.ogg") else null
		if strom == null:
			return
		_ton = AudioStreamPlayer.new()
		_ton.stream = strom
		_ton.volume_db = -10.0 + Musik.prozent_db(Werte.toene)
		spiel.get_tree().root.add_child(_ton)
		_ton.play()
	_ton.pitch_scale = lerpf(0.7, 1.6, anteil)   # steigt bis zum Schuss


func _ladeton_aus() -> void:
	if _ton != null and is_instance_valid(_ton):
		_ton.queue_free()
	_ton = null


func _weg_ziel() -> void:
	for n: Node in [_kugel, _linie]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_kugel = null
	_linie = null
	stufe = -1
	kreis_teile = 0


## Alles weg (Ende, Fenster, Duell vorbei).
func aus() -> void:
	_ladeton_aus()
	_weg_ziel()
	for n: Node in [_band, _kern, _blitz]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_band = null
	_kern = null
	_blitz = null
	_zerfall = -1.0
