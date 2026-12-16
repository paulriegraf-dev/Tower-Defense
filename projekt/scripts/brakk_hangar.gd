class_name BrakkHangar
extends Node3D
const Stil := preload("res://scripts/ui/ui_stil.gd")
## Übungsgelände als Hangar (Ego-/Schultersicht): Das Gelände bleibt die Karte, darüber steht eine Halle – Decke mit
## Leuchtbändern, Hallenwände an den Kartenrändern (verdecken Himmel und Panorama), ein Cyan-Gitter auf dem Boden,
## dazu Schilder an Parkour und Schießstand. Alles aus Code: kleine Pixel-Texturen (16 px je Feld, nearest), unbeleuchtet,
## damit es zum Pixelstil passt und keine neuen Licht-Shader-Varianten braucht. Gebaut von BrakkTutorial.

const DECKE_HOEHE := 9.0          # Felder über dem Boden – über allem, was Lichttreppe und Sprung erreichen
const RAND := 1.0                 # Hallenwand so viele Felder außerhalb der Karte
const BAND_ABSTAND := 4           # Leuchtbänder an der Decke alle so viele Felder
const PIXEL_JE_FELD := 16.0
const GRUND := Color("16121f")    # Plattenfarbe (Palette: dunkles Violettgrau)
const FUGE := Color("0c0a12")
const KANTE := Color("2a2440")
const LICHT := Color("4de0e8")    # Leuchtband / Gitter (Cyan wie die Holo-Elemente)
const GITTER_ALPHA := 0.32

var _spiel: Node


func einrichten(spiel: Node) -> void:
	_spiel = spiel
	name = "Hangar"   # sprache: fest (Knotenname)
	var breite := float(Werte.SPALTEN) + 2.0 * RAND
	var tiefe := float(Werte.ZEILEN) + 2.0 * RAND
	var mitte := Vector3(float(Werte.SPALTEN) / 2.0, 0.0, float(Werte.ZEILEN) / 2.0)
	var platte := _platten_tex()
	# Decke
	_flaeche(Vector2(breite, tiefe), mitte + Vector3(0, DECKE_HOEHE, 0), Vector3(PI / 2.0, 0, 0), platte, Vector2(breite, tiefe))
	var x := 0
	while x <= Werte.SPALTEN:
		_kasten(Vector3(0.18, 0.06, tiefe), Vector3(float(x), DECKE_HOEHE - 0.04, mitte.z), LICHT)
		x += BAND_ABSTAND
	# Wände (nach innen gerichtet)
	var w_tex := _wand_tex()
	for seite: Array in [
			[Vector2(breite, DECKE_HOEHE), Vector3(mitte.x, DECKE_HOEHE / 2.0, -RAND), 0.0],
			[Vector2(breite, DECKE_HOEHE), Vector3(mitte.x, DECKE_HOEHE / 2.0, float(Werte.ZEILEN) + RAND), PI],
			[Vector2(tiefe, DECKE_HOEHE), Vector3(-RAND, DECKE_HOEHE / 2.0, mitte.z), PI / 2.0],
			[Vector2(tiefe, DECKE_HOEHE), Vector3(float(Werte.SPALTEN) + RAND, DECKE_HOEHE / 2.0, mitte.z), -PI / 2.0]]:
		var g: Vector2 = seite[0]
		_flaeche(g, seite[1], Vector3(0, float(seite[2]), 0), w_tex, Vector2(g.x / 2.0, g.y / 2.0))
	# Bodengitter: Linien auf den Feldgrenzen, zur Ferne hin schwächer
	var boden := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(float(Werte.SPALTEN), float(Werte.ZEILEN))
	boden.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = _gitter_shader()
	sm.set_shader_parameter("farbe", Color(LICHT, GITTER_ALPHA))
	boden.material_override = sm
	boden.position = mitte + Vector3(0, 0.004, 0)
	boden.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(boden)


## Schild über einem Bereich des Geländes (Parkour, Schießstand), aufrecht, zur Kamera gedreht.
func schild(text: String, feld_mitte: Vector2, hoehe: float = 2.2) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.modulate = LICHT
	l.outline_modulate = Color.BLACK
	l.outline_size = 6
	l.font_size = 48
	l.pixel_size = 0.006
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.font = Stil.schrift()
	l.position = Vector3(feld_mitte.x, hoehe, feld_mitte.y)
	add_child(l)
	return l


## Leuchtendes Bodenfeld (Startfeld der Schießstand-Challenge).
func feld_marke(feld_mitte: Vector2, farbe: Color) -> MeshInstance3D:
	var m := _kasten(Vector3(0.9, 0.02, 0.9), Vector3(feld_mitte.x, 0.012, feld_mitte.y), farbe)
	(m.material_override as StandardMaterial3D).albedo_color = Color(farbe, 0.55)
	(m.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _flaeche(groesse: Vector2, pos: Vector3, dreh: Vector3, tex: Texture2D, wiederholung: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = groesse
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.uv1_scale = Vector3(wiederholung.x, wiederholung.y, 1.0)
	mi.material_override = m
	mi.position = pos
	mi.rotation = dreh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _kasten(groesse: Vector3, pos: Vector3, farbe: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = groesse
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = farbe
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Deckenplatte 16×16: Grundfläche, dunkle Fuge rundum, helle Kante oben links, zwei Nieten.
static func _platten_tex() -> Texture2D:
	var n := int(PIXEL_JE_FELD)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(GRUND)
	for i in n:
		img.set_pixel(i, n - 1, FUGE)
		img.set_pixel(n - 1, i, FUGE)
		img.set_pixel(i, 0, KANTE)
		img.set_pixel(0, i, KANTE)
	for p: Vector2i in [Vector2i(3, 3), Vector2i(n - 4, n - 4)]:
		img.set_pixelv(p, KANTE.lightened(0.15))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Wandfeld 32×32 (= 2×2 Felder): Platten mit Rippe und einem Leuchtband auf halber Höhe.
static func _wand_tex() -> Texture2D:
	var n := int(PIXEL_JE_FELD) * 2
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(GRUND)
	for i in n:
		img.set_pixel(i, 0, FUGE)
		img.set_pixel(0, i, FUGE)
		img.set_pixel(1, i, KANTE)
		img.set_pixel(i, n / 2, LICHT.darkened(0.25))
		img.set_pixel(i, n / 2 + 1, LICHT)
		img.set_pixel(i, n / 2 + 2, FUGE)
	for y in range(4, n - 4, 6):
		img.set_pixel(n - 3, y, KANTE.lightened(0.15))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _gitter_shader() -> Shader:
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform vec4 farbe : source_color;
varying vec3 welt;
void vertex() { welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 f = abs(fract(welt.xz) - 0.5);
	float linie = step(0.47, max(f.x, f.y));
	float nah = clamp(1.0 - length(welt - CAMERA_POSITION_WORLD) / 18.0, 0.0, 1.0);
	ALBEDO = farbe.rgb;
	ALPHA = farbe.a * linie * (0.35 + 0.65 * nah);
}
"""
	return s
