class_name BefehlHologramm
extends Node3D
## Befehl 24 – Sonde 7 als Hologramm: ihr Porträt als große Lichtbüste mit Abtastzeilen und hellem Rand über einem
## Projektorring, dazu Lichtkegel, Bildstörungen und ein Aufleuchten, wenn sie spricht.
## Zwei Gestalten: die Büste oder (mit `blatt`) die ganze Figur mit den Posen aus dem Bosskampf (schweben, rufen,
## Heilpuls, Schrotschuss; Blatt mit einer Zeile je Pose).
## Die Büste wird einmal aus dem Porträt gerechnet; die Shader sind die der Landung (im Browser schon vorgewärmt).

const PORTRAET := "res://assets/neu/ui/portraet_sonde7.png"
const FARBE := Color("6ee6ff")
const FEIN := 4                   # Bildpunkte der Büste je Porträtpunkt (die unterste Zeile bleibt frei: Abtastzeilen)
const DUNKEL := Color("0b3a52")
const MITTE := Color("2fb4dc")
const HELL := Color("d4fbff")

const ZELLE := Vector2(192, 192)
enum { SCHWEBEN, RUF, PULS, SCHUSS }
const POSEN: Array[int] = [9, 9, 11, 9]   # Bilder je Zeile
const POSE_TAKT := 9.0
const HALTEN := {RUF: 1.6, PULS: 0.0, SCHUSS: 0.6}   # so lange bleibt das letzte Bild stehen

var _bueste: Sprite3D
var _mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _kegel_mat: ShaderMaterial
var _bilder: Array[ImageTexture] = []   # ruhig, gestört
var _ganz := false
var _pose := SCHWEBEN
var _pose_t := 0.0
var _an := 0.0
var _stoer := 1.5                 # Sekunden bis zur nächsten Störung
var _hell := 0.0


## `groesse` = Höhe der Büste in Feldern, `unten` = ihre Unterkante über dem Boden.
func _init(groesse: float, unten: float, blatt := "") -> void:
	_ganz = blatt != ""
	_bueste = Sprite3D.new()
	if _ganz:
		_bueste.texture = load(blatt)
		_bueste.region_enabled = true
		_bueste.region_rect = Rect2(Vector2.ZERO, ZELLE)
		_bueste.pixel_size = groesse / ZELLE.y
	else:
		var roh := _rechnen()
		_bilder = [ImageTexture.create_from_image(roh), ImageTexture.create_from_image(_gestoert(roh))]
		_bueste.texture = _bilder[0]
		_bueste.pixel_size = groesse / roh.get_height()
	_bueste.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bueste.position.y = unten + groesse / 2.0
	_mat = _stoff(BrakkLandung.FIGUR_SHADER)
	_mat.set_shader_parameter("bild", _bueste.texture)
	_mat.set_shader_parameter("da", 0.0)
	_bueste.material_override = _mat
	add_child(_bueste)
	_ring_mat = _stoff(BrakkLandung.RING_SHADER)
	_ring_mat.set_shader_parameter("breite", 0.22)
	var ring := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * groesse * (0.45 if _ganz else 0.75)
	q.orientation = PlaneMesh.FACE_Y
	ring.mesh = q
	ring.material_override = _ring_mat
	ring.position.y = 0.04
	add_child(ring)
	var zyl := CylinderMesh.new()
	zyl.top_radius = groesse * (0.26 if _ganz else 0.42)
	zyl.bottom_radius = groesse * 0.14
	zyl.height = maxf(unten, 0.0) + groesse * 0.25
	zyl.radial_segments = 24
	zyl.rings = 0
	zyl.cap_top = false
	zyl.cap_bottom = false
	var kegel := MeshInstance3D.new()
	kegel.mesh = zyl
	_kegel_mat = _stoff(BrakkLandung.SAEULE_SHADER)
	_kegel_mat.set_shader_parameter("farbe2", FARBE.darkened(0.3))
	_kegel_mat.set_shader_parameter("unten", 0.0)
	kegel.material_override = _kegel_mat
	kegel.position.y = zyl.height / 2.0
	add_child(kegel)
	for m: MeshInstance3D in [ring, kegel]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _stoff(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BrakkLandung._shader(code)
	m.set_shader_parameter("farbe", FARBE)
	return m


## Jedes Bild: `soll` 0/1 = aus/an, `spricht` = heller, `links` = schaut im Bild nach links.
func weiter(echt: float, soll: float, spricht: bool, links: bool) -> void:
	_an = move_toward(_an, soll, echt * 0.9)
	visible = _an > 0.01
	if not visible:
		return
	var lauf := float(Time.get_ticks_msec()) * 0.001
	_hell = move_toward(_hell, 1.0 if spricht else 0.0, echt * 4.0)
	_stoer -= echt
	if _stoer <= 0.0:
		_stoer = randf_range(1.6, 4.0)
	var stoerung := _stoer < 0.09
	var bild: Texture2D = _bueste.texture if _ganz else _bilder[1 if stoerung else 0]
	if _ganz:
		_posieren(echt)
	if _bueste.texture != bild:
		_bueste.texture = bild
		_mat.set_shader_parameter("bild", bild)
	if _bueste.flip_h != links:
		_bueste.flip_h = links
	_bueste.position.x = 0.04 if stoerung else 0.0
	_bueste.offset.y = roundf(2.0 * sin(lauf * 1.6))
	var h := lerpf(0.78, 1.0 + 0.12 * absf(sin(lauf * 13.0)), _hell)
	var ton := Color(h, h, h)
	if not _bueste.modulate.is_equal_approx(ton):
		_bueste.modulate = ton
	_mat.set_shader_parameter("da", _an * 0.97)
	_mat.set_shader_parameter("lauf", lauf * 0.4)
	_ring_mat.set_shader_parameter("lauf", lauf * 0.5)
	_ring_mat.set_shader_parameter("staerke", _an * lerpf(0.6, 1.0, _hell))
	_kegel_mat.set_shader_parameter("lauf", lauf)
	_kegel_mat.set_shader_parameter("staerke", _an * lerpf(0.14, 0.26, _hell))


## Sie beginnt zu sprechen: passende Pose zum Ereignis der Zeile, danach schwebt sie weiter.
func geste(ereignis: String) -> void:
	_pose = {"schuss": SCHUSS, "schock": PULS, "einsturz": PULS}.get(ereignis, RUF)
	_pose_t = 0.0


func _posieren(echt: float) -> void:
	_pose_t += echt
	var n := int(_pose_t * POSE_TAKT)
	if _pose == SCHWEBEN:
		n %= POSEN[SCHWEBEN]
	elif _pose_t > POSEN[_pose] / POSE_TAKT + float(HALTEN[_pose]):
		_pose = SCHWEBEN
		n = 0
	var ecke := Vector2(mini(n, POSEN[_pose] - 1), _pose) * ZELLE
	if _bueste.region_rect.position != ecke:
		_bueste.region_rect = Rect2(ecke, ZELLE)


## Porträt → Lichtbild: Hintergrund weg, Helligkeit auf eine Cyan-Rampe, heller Rand, unten zerfallend, Zeilen frei.
static func _rechnen() -> Image:
	var p := (load(PORTRAET) as Texture2D).get_image()
	if p.is_compressed():
		p.decompress()
	var w := p.get_width()
	var h := p.get_height()
	var grund := p.get_pixel(0, 0)
	var weg := {}
	var offen: Array[Vector2i] = []
	for x in w:
		offen.append(Vector2i(x, 0))
	for y in h:
		offen.append(Vector2i(0, y))
		offen.append(Vector2i(w - 1, y))
	while not offen.is_empty():
		var z: Vector2i = offen.pop_back()
		if weg.has(z) or z.x < 0 or z.y < 0 or z.x >= w or z.y >= h or absf(p.get_pixelv(z).r - grund.r) + absf(p.get_pixelv(z).g - grund.g) + absf(p.get_pixelv(z).b - grund.b) > 0.04:
			continue
		weg[z] = true
		offen.append_array([z + Vector2i.LEFT, z + Vector2i.RIGHT, z + Vector2i.UP, z + Vector2i.DOWN])
	var aus := Image.create(w * FEIN, h * FEIN, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var z := Vector2i(x, y)
			if weg.has(z) or float(hash(z) % 100) / 100.0 < (float(y) / h - 0.78) * 4.0:
				continue
			var l := clampf(p.get_pixelv(z).get_luminance() * 1.5, 0.0, 1.0)
			var c := DUNKEL.lerp(MITTE, l * 2.0) if l < 0.5 else MITTE.lerp(HELL, l * 2.0 - 1.0)
			for n: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
				if weg.has(z + n):
					c = HELL
			aus.fill_rect(Rect2i(x * FEIN, y * FEIN, FEIN, FEIN - 1), c)
	return aus


## Dasselbe Bild mit seitlich versetzten Streifen.
static func _gestoert(b: Image) -> Image:
	var aus := Image.create(b.get_width(), b.get_height(), false, b.get_format())
	var y := 0
	var i := 0
	while y < b.get_height():
		var hoch := mini([12, 28, 8, 20, 36][i % 5], b.get_height() - y)
		aus.blit_rect(b, Rect2i(0, y, b.get_width(), hoch), Vector2i([0, 10, -6, 0, -14, 4][i % 6], y))
		y += hoch
		i += 1
	return aus
