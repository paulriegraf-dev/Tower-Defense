class_name Stapel
extends Node3D
## 1.12. (Einheiten-Grafik E5, Teil A): Scheiben-Stapel („Sprite Stacking“) für den Brakk-Modus. Aus einem Blatt mit N
## Scheiben (je Scheibe ein 2D-Bild von oben, links die unterste, rechts die oberste) wird ein frei um die Hochachse
## drehbares Objekt: N waagerechte Quads übereinander, Abstand `abstand` Felder, dazwischen `UNTER` Zwischenlagen
## derselben Scheibe, damit aus der Nähe keine Lücken entstehen.
##
## Zwei Umsetzungen, wählbar über `modus` (Vergleich in werkzeuge/stapeltest.gd):
## - "mesh": EIN geteiltes ArrayMesh je (Scheibenzahl, Zellgröße) mit allen Quads, Scheibenindex in UV2.x; der Shader
##   hebt jedes Quad an und wählt sein Fenster im Blatt. Ein Draw Call je Objekt, kein Instanzpuffer, Drehung = Drehung
##   des Knotens.
## - "multimesh": ein Quad als MultiMesh mit N × UNTER Instanzen (Transform = Höhe, Custom-Data = Scheibenindex). Auch
##   ein Draw Call je Objekt, aber je Objekt ein eigener Instanzpuffer.
## Alpha per Schwelle (ALPHA_SCISSOR), darum keine Sortierprobleme zwischen den Scheiben. Mantel unten etwas dunkler
## (`schatten`). Die Scheiben selbst brauchen am Rand die Körperfarbe und die Outline nur auf der Decke – eine Outline je
## Scheibe ergäbe einen schwarzen Mantel; den Umriss ums ganze Objekt macht in HD-2D das Spiel.
##
## Billboard-Rückfall: ab `billboard_ab` Feldern Abstand zur Kamera wird statt der Scheiben ein Sprite3D (fest um Y)
## mit `billboard_tex` gezeigt, mit kurzer Überblendung und etwas Hysterese. Für den Platzhalter liefert
## `platzhalter_billboard()` die Seitenansicht aus den Scheiben. Noch nirgends im Spiel angeschlossen (Teil B).

const PIXEL := 1.0 / 64.0   # 64 px = 1 Feld (wie hd_ansicht.gd)
const UNTER := 4            # Zwischenlagen je Scheibe
const WECHSEL_SEK := 0.25   # Überblendung Scheiben <-> Billboard

const SHADER_GEMEINSAM := """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, shadows_disabled, unshaded;
uniform sampler2D blatt : source_color, filter_nearest, repeat_disable;
uniform int scheiben = 16;
uniform float abstand = 0.03;
uniform float schatten = 0.25;
varying float anteil;
void fragment() {
	vec4 c = texture(blatt, UV);
	ALBEDO = c.rgb * (1.0 - schatten * (1.0 - anteil));
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""
const SHADER_MESH := SHADER_GEMEINSAM + """
void vertex() {
	float i = floor(UV2.x + 0.001);
	anteil = UV2.x / float(max(scheiben - 1, 1));
	VERTEX.y += UV2.x * abstand;
	UV = vec2((UV.x + i) / float(scheiben), UV.y);
}
"""
const SHADER_MULTI := SHADER_GEMEINSAM + """
void vertex() {
	float i = floor(INSTANCE_CUSTOM.x + 0.001);
	anteil = INSTANCE_CUSTOM.x / float(max(scheiben - 1, 1));
	UV = vec2((UV.x + i) / float(scheiben), UV.y);
}
"""

static var _shaders := {}   # modus -> Shader
static var _meshes := {}    # "scheiben|w|h" bzw. "quad|w|h" -> Mesh

var modus := "mesh"            # "mesh" oder "multimesh" (vor einrichten() setzen)
var pixel := PIXEL             # Feldanteil je Scheibenpixel (Türme: 2/64 wie ihr 2D-Bild mit Maßstab 2)
var billboard_fuss := 0        # Pixelzeilen unter dem Fußpunkt im Billboard-Bild (Sprites mit Leerraum unten)
var blatt: Texture2D
var zelle := Vector2i(32, 32)
var scheiben := 16
var abstand := 0.03            # Felder zwischen zwei Scheiben
var schatten := 0.25           # Mantel unten so viel dunkler als oben (0 = aus)
var billboard_ab := 14.0       # ab dieser Entfernung (Felder) zur Kamera nur noch das Billboard; <= 0 = nie
var billboard_tex: Texture2D = null

var _koerper: GeometryInstance3D = null
var _mat: ShaderMaterial
var _billboard: Sprite3D = null
var _weit := false
var _blende := 0.0   # 0 = Scheiben, 1 = Billboard


func einrichten(p_blatt: Texture2D, p_zelle: Vector2i, p_scheiben: int, p_abstand: float, p_billboard: Texture2D = null) -> void:
	blatt = p_blatt
	zelle = p_zelle
	scheiben = p_scheiben
	abstand = p_abstand
	billboard_tex = p_billboard
	if _koerper != null:
		_koerper.queue_free()
	_mat = ShaderMaterial.new()
	if not _shaders.has(modus):
		var sh := Shader.new()
		sh.code = SHADER_MULTI if modus == "multimesh" else SHADER_MESH
		_shaders[modus] = sh
	_mat.shader = _shaders[modus]
	_mat.set_shader_parameter("blatt", blatt)
	_mat.set_shader_parameter("scheiben", scheiben)
	_mat.set_shader_parameter("abstand", abstand)
	_mat.set_shader_parameter("schatten", schatten)
	if modus == "multimesh":
		var mi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _quad_fuer(zelle, pixel)
		var lagen := _lagen(scheiben)
		mm.instance_count = lagen.size()
		for k in lagen.size():
			var idx: float = lagen[k]
			mm.set_instance_transform(k, Transform3D(Basis(), Vector3(0, idx * abstand, 0)))
			mm.set_instance_custom_data(k, Color(idx, 0, 0, 0))
		mi.multimesh = mm
		_koerper = mi
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh_fuer(scheiben, zelle, pixel)
		_koerper = mi
	_koerper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_koerper.material_override = _mat
	add_child(_koerper)
	if billboard_tex != null:
		if _billboard == null:
			_billboard = Sprite3D.new()
			_billboard.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			_billboard.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_billboard.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED   # für die Überblendung
			_billboard.transparent = true
			_billboard.shaded = false
			_billboard.centered = false
			_billboard.visible = false
			add_child(_billboard)
		_billboard.pixel_size = pixel
		_billboard.texture = billboard_tex
		_billboard.offset = Vector2(-billboard_tex.get_width() / 2.0, -billboard_fuss)   # Fußpunkt unten Mitte
	elif _billboard != null:
		_billboard.visible = false


## Höhe des Stapels in Feldern (für Marker, Treffer, Kamera).
func hoehe() -> float:
	return abstand * maxi(scheiben - 1, 0)


## Um die Hochachse zu einem Punkt drehen (die Vorderseite des Blatts – Bild „oben“ = −z – zeigt dorthin).
func richte_auf(ziel: Vector3) -> void:
	var d := ziel - global_position
	if absf(d.x) + absf(d.z) < 0.001:
		return
	rotation.y = atan2(-d.x, -d.z)


func _process(delta: float) -> void:
	if _billboard == null or billboard_ab <= 0.0:
		return
	var kam := get_viewport().get_camera_3d()
	if kam == null:
		return
	var e := kam.global_position.distance_to(global_position)
	if _weit and e < billboard_ab - 0.5:
		_weit = false
	elif not _weit and e > billboard_ab + 0.5:
		_weit = true
	var ziel := 1.0 if _weit else 0.0
	if is_equal_approx(_blende, ziel):
		return
	_blende = move_toward(_blende, ziel, delta / WECHSEL_SEK)
	_billboard.visible = _blende > 0.0
	_billboard.modulate = Color(1, 1, 1, _blende)
	_koerper.visible = _blende < 1.0


## Scheibenindizes aller Lagen: 0, 1/UNTER, 2/UNTER … bis zur obersten Scheibe (die nur einmal, als Decke).
static func _lagen(n: int) -> Array[float]:
	var l: Array[float] = []
	for i in n:
		for u in UNTER:
			if i == n - 1 and u > 0:
				break
			l.append(i + float(u) / UNTER)
	return l


static func _quad_fuer(z: Vector2i, px: float) -> ArrayMesh:
	var k := "quad|%d|%d|%.4f" % [z.x, z.y, px]
	if _meshes.has(k):
		return _meshes[k]
	var m := _baue_mesh(z, [0.0], px)
	_meshes[k] = m
	return m


static func _mesh_fuer(n: int, z: Vector2i, px: float) -> ArrayMesh:
	var k := "%d|%d|%d|%.4f" % [n, z.x, z.y, px]
	if _meshes.has(k):
		return _meshes[k]
	var m := _baue_mesh(z, _lagen(n), px)
	_meshes[k] = m
	return m


## Quads in der Ebene y = 0, Bildmitte im Ursprung, Bild-oben (v = 0) bei −z; UV2.x = Scheibenindex (mit Anteil).
static func _baue_mesh(z: Vector2i, lagen: Array, px: float) -> ArrayMesh:
	var w := z.x * px
	var t := z.y * px
	var punkte := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var normalen := PackedVector3Array()
	var indizes := PackedInt32Array()
	for idx: float in lagen:
		var b := punkte.size()
		punkte.append_array([Vector3(-w / 2, 0, -t / 2), Vector3(w / 2, 0, -t / 2), Vector3(w / 2, 0, t / 2), Vector3(-w / 2, 0, t / 2)])
		uv.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		for _j in 4:
			uv2.append(Vector2(idx, 0))
			normalen.append(Vector3.UP)
		indizes.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var felder := []
	felder.resize(Mesh.ARRAY_MAX)
	felder[Mesh.ARRAY_VERTEX] = punkte
	felder[Mesh.ARRAY_NORMAL] = normalen
	felder[Mesh.ARRAY_TEX_UV] = uv
	felder[Mesh.ARRAY_TEX_UV2] = uv2
	felder[Mesh.ARRAY_INDEX] = indizes
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder)
	return m


# ------------------------------------------------------------------ Platzhalter (Code, keine Grafik)

## Zylinder mit Leuchtstreifen: N Scheiben à d×d Pixel nebeneinander. Rand = Mantel (Körperfarbe, Licht vorn/oben,
## Schatten hinten), Outline nur auf der Decke. Der Streifen (Scheiben 6–8) liegt nur auf der vorderen Hälfte und hat
## vorn eine Kerbe – so sieht man die Drehung.
static func platzhalter_blatt(n: int = 16, d: int = 24) -> ImageTexture:
	var b := Image.create_empty(n * d, d, false, Image.FORMAT_RGBA8)
	var m := (d - 1) / 2.0
	var r := d / 2.0 - 1.0
	var koerper := Color("644170")
	var hell := Color("856391")
	var dunkel := Color("4a3150")
	var kontur := Color("150520")
	var licht := Color("70d0da")
	var licht_hell := Color("e5e8e7")
	for i in n:
		var streifen := i >= 6 and i <= 8
		var deckel := i == n - 1
		for y in d:
			for x in d:
				var dx := x - m
				var dy := y - m
				var a := sqrt(dx * dx + dy * dy)
				if a > r + 0.5:
					continue
				var c := koerper
				if a > r - 0.6:
					c = kontur if deckel else (hell if dy < -r * 0.5 else (dunkel if dy > r * 0.3 else koerper))
					if streifen and dy < 0.0:
						c = licht_hell if (i == 7 and absf(dx) < 1.5) else licht
						if absf(dx) < 1.0 and i == 7:
							c = kontur   # Kerbe vorn
				elif deckel:
					c = hell if a < r * 0.55 else dunkel
					if absf(dx) < 1.0 and dy < -r * 0.3:
						c = licht   # Markierung vorn auf dem Deckel
				elif streifen and dy < 0.0 and a > r - 3.0:
					c = licht
				elif dy > r * 0.2:
					c = dunkel
				b.set_pixel(i * d + x, y, c)
	return ImageTexture.create_from_image(b)


## Seitenansicht für das Billboard, von vorn: je Scheibe die vordere Kante (erster deckender Pixel jeder Spalte von
## oben = −z) als `abstand_px` Zeilen Mantel, darüber die Decke der obersten Scheibe auf halbe Höhe gestaucht, außen
## 1 px Outline.
static func platzhalter_billboard(blatt: Texture2D, n: int, d: int, abstand_px: int = 2) -> ImageTexture:
	var q := blatt.get_image()
	var deckel := d / 2
	var h := deckel + n * abstand_px + 2
	var b := Image.create_empty(d + 2, h, false, Image.FORMAT_RGBA8)
	for i in n:
		var y0 := h - 1 - (i + 1) * abstand_px
		for x in d:
			var c := Color(0, 0, 0, 0)
			for y in d:
				var p := q.get_pixel(i * d + x, y)
				if p.a8 >= 128:
					c = p
					break
			if c.a8 < 128:
				continue
			for k in abstand_px:
				b.set_pixel(x + 1, y0 + k, c)
	for y in d:
		for x in d:
			var c := q.get_pixel((n - 1) * d + x, y)
			if c.a8 >= 128:
				b.set_pixel(x + 1, h - 1 - n * abstand_px - deckel + y / 2, c)
	var kontur := Color("150520")
	var o := b.duplicate() as Image
	for y in h:
		for x in d + 2:
			if o.get_pixel(x, y).a8 >= 128:
				continue
			for v: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var p := Vector2i(x, y) + v
				if p.x >= 0 and p.y >= 0 and p.x < d + 2 and p.y < h and o.get_pixelv(p).a8 >= 128:
					b.set_pixel(x, y, kontur)
					break
	return ImageTexture.create_from_image(b)
