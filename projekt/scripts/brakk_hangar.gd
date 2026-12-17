class_name BrakkHangar
extends Node3D
const Stil := preload("res://scripts/ui/ui_stil.gd")
## Übungsgelände als Hangar (Ego-/Schultersicht): Das Gelände bleibt die Karte, darüber steht eine Halle – Decke mit
## Leuchtbändern, Hallenwände an den Kartenrändern (verdecken Himmel und Panorama), ein Cyan-Gitter auf dem Boden,
## dazu Schilder an Parkour und Schießstand. Alles aus Code: kleine Pixel-Texturen (16 px je Feld, nearest), unbeleuchtet,
## damit es zum Pixelstil passt und keine neuen Licht-Shader-Varianten braucht. Gebaut von BrakkTutorial.
## Geschlossene Halle: Wände direkt an der Kartenkante und bis unter den Boden (davor stehende Randfelsen und die
## vordere Böschung liegen dahinter). Boden aus Metallplatten mit Markierungen (eine Zeichenebene der Karte zwischen
## Untergrund und Wegen – Wege, Vorschau und Bodeneffekte bleiben darüber sichtbar). Felsen, Wald und Ruinen werden zu
## Kisten- und Containerstapeln, Anhöhen zu Metallpodesten; an den Gegnereingängen stehen Tore, an der Decke Leuchten.
## Bodenkacheln (PixelLab, assets/neu/ego/hangar): Sechseckplatten, Gitterrost auf den Gegnerwegen mit Cyan-Leuchtkanten;
## Wandpaneele mit Lüftung und Leitung, Kabelkanäle an den Wänden, Deckenträger quer zu breiten Leuchtbändern.

const DECKE_HOEHE := 9.0          # Felder über dem Boden – über allem, was Lichttreppe und Sprung erreichen
const RAND := 0.05                # Hallenwand so viele Felder außerhalb der Karte (vor den Randfelsen)
const WAND_TIEF := 3.0            # Wände reichen so weit unter den Boden (vorn fällt das Gelände ab)
const LAMPE_ABSTAND := 6          # Deckenleuchten alle so viele Felder
const BAND_ABSTAND := 4           # Leuchtbänder an der Decke alle so viele Felder
const PIXEL_JE_FELD := 16.0
const GRUND := Color("16121f")    # Plattenfarbe (Palette: dunkles Violettgrau)
const FUGE := Color("0c0a12")
const KANTE := Color("2a2440")
const LICHT := Color("4de0e8")    # Leuchtband / Gitter (Cyan wie die Holo-Elemente)
const GITTER_ALPHA := 0.32
const BILD := "res://assets/neu/ego/hangar/"
const TRAEGER_ABSTAND := 4        # Deckenträger quer zu den Leuchtbändern

var _spiel: Node
var _boden2d: Node2D              # Metallboden als Zeichenebene der Karte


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
	while x <= Werte.SPALTEN:   # breite Leuchtbänder in dunklem Rahmen
		_kasten(Vector3(0.7, 0.08, tiefe), Vector3(float(x), DECKE_HOEHE - 0.05, mitte.z), FUGE)
		_kasten(Vector3(0.5, 0.06, tiefe), Vector3(float(x), DECKE_HOEHE - 0.08, mitte.z), LICHT)
		x += BAND_ABSTAND
	var y := TRAEGER_ABSTAND / 2
	while y < Werte.ZEILEN:   # Deckenträger: Kastenprofil mit heller Unterkante
		_kasten(Vector3(breite, 0.35, 0.25), Vector3(mitte.x, DECKE_HOEHE - 0.3, float(y)), KANTE)
		_kasten(Vector3(breite, 0.03, 0.27), Vector3(mitte.x, DECKE_HOEHE - 0.48, float(y)), KISTE_DUNKEL)
		y += TRAEGER_ABSTAND
	# Wände (nach innen gerichtet)
	var w_tex: Texture2D = load(BILD + "wand_paneel.png") if ResourceLoader.exists(BILD + "wand_paneel.png") else _wand_tex()
	var wh := DECKE_HOEHE + WAND_TIEF
	var wy := (DECKE_HOEHE - WAND_TIEF) / 2.0
	for seite: Array in [
			[Vector2(breite, wh), Vector3(mitte.x, wy, -RAND), 0.0],
			[Vector2(breite, wh), Vector3(mitte.x, wy, float(Werte.ZEILEN) + RAND), PI],
			[Vector2(tiefe, wh), Vector3(-RAND, wy, mitte.z), PI / 2.0],
			[Vector2(tiefe, wh), Vector3(float(Werte.SPALTEN) + RAND, wy, mitte.z), -PI / 2.0]]:
		var g: Vector2 = seite[0]
		_flaeche(g, seite[1], Vector3(0, float(seite[2]), 0), w_tex, Vector2(g.x / 2.0, g.y / 2.0))
	_ausstatten(breite, tiefe, mitte)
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


# ------------------------------------------------------------------ Ausstattung (Boden, Kisten, Tore, Leuchten)

const KISTE := Color("6f8491")
const KISTE_DUNKEL := Color("4e6571")
const WARN := Color("f0c040")             # Markierungen (Signal Gelb: Ziel/Interaktion)
const GEFAHR := Color("c8322e")           # Grenze der Gegnerzone (Signal Rot)

func _ausstatten(breite: float, tiefe: float, mitte: Vector3) -> void:
	var k: Karte = _spiel.karte
	# Metallboden in die Karte (zwischen Untergrund und Wegen)
	_boden2d = HallenBoden.new()
	_boden2d.karte = k
	k.add_child(_boden2d)
	k.move_child(_boden2d, 1)
	_boden2d.show_behind_parent = true
	# Felsen, Wald, Ruinen → Kisten und Container; Anhöhen → Podeste (decken die Gelände-Klötze der HD-Ansicht ab)
	var h := float(_spiel.hd.H) if _spiel.hd != null else 0.8
	var kiste := _kisten_tex()
	for z: Vector2i in k.gelaende:
		if str(k.gelaende[z]) == "fels":
			_kiste(z, h * 1.55, kiste, hash(z))
	for z: Vector2i in k.boden:
		match str(k.boden[z]):
			"wald":
				_kiste(z, h * 2.3, kiste, hash(z))
			"ruine":
				_kiste(z, h * 1.0, kiste, hash(z))
			"anhoehe":
				var p := _kasten(Vector3(1.0, 0.12, 1.0), Vector3(float(z.x) + 0.5, 0.06, float(z.y) + 0.5), KISTE_DUNKEL)
				_kasten(Vector3(0.84, 0.02, 0.84), p.position + Vector3(0, 0.065, 0), KISTE)
	# Kistenstapel in den freien Hallenecken (nicht auf Wegen, Basis oder Bauten)
	var auf_weg := {}
	for r: Dictionary in k.routen:
		for z: Vector2i in r.get("weg", []):
			auf_weg[z] = true
	for z: Vector2i in [Vector2i(0, 0), Vector2i(Werte.SPALTEN - 1, 0), Vector2i(0, Werte.ZEILEN - 1),
			Vector2i(Werte.SPALTEN - 1, Werte.ZEILEN - 1)]:
		if not auf_weg.has(z) and k.ist_frei(z) and not k.ist_basis(z) and not k.checkpoints.has(z):
			_kiste(z, h * 1.3, kiste, hash(z))
	# Tore an den Gegnereingängen (Anfang jedes Wegs am Kartenrand)
	var tore := {}
	for r: Dictionary in k.routen:
		var weg: Array = r.get("weg", [])
		if not weg.is_empty():
			tore[weg[0]] = true
	for z: Vector2i in tore:
		_tor(z)
	# Lichtleiste am Wandfuß, Deckenleuchten
	for w: Array in [[Vector3(breite, 0.05, 0.05), Vector3(mitte.x, 0.2, -RAND + 0.04)],
			[Vector3(breite, 0.05, 0.05), Vector3(mitte.x, 0.2, float(Werte.ZEILEN) + RAND - 0.04)],
			[Vector3(0.05, 0.05, tiefe), Vector3(-RAND + 0.04, 0.2, mitte.z)],
			[Vector3(0.05, 0.05, tiefe), Vector3(float(Werte.SPALTEN) + RAND - 0.04, 0.2, mitte.z)]]:
		_kasten(w[0], w[1], LICHT)
		for hk: float in [2.6, 2.85]:   # Kabelkanäle darüber
			var kk: Vector3 = w[0]
			_kasten(Vector3(maxf(kk.x, 0.12), 0.12, maxf(kk.z, 0.12)), (w[1] as Vector3) + Vector3(0, hk - 0.2, 0), KISTE_DUNKEL)
	var x := LAMPE_ABSTAND / 2
	while x < Werte.SPALTEN:
		var y := LAMPE_ABSTAND / 2
		while y < Werte.ZEILEN:
			_kasten(Vector3(0.9, 0.1, 0.9), Vector3(float(x), DECKE_HOEHE - 0.05, float(y)), KANTE)
			_kasten(Vector3(0.7, 0.04, 0.7), Vector3(float(x), DECKE_HOEHE - 0.12, float(y)), Color("e5e8e7"))
			y += LAMPE_ABSTAND
		x += LAMPE_ABSTAND
	schild(tr("HANGAR 7 · ÜBUNGSHALLE"), Vector2(mitte.x, -RAND + 0.1), 4.2).font_size = 64


## Stapel aus Kisten auf einem Feld (Höhe in Feldern), leicht versetzt, damit es nicht wie ein Block aussieht.
func _kiste(z: Vector2i, hoehe: float, tex: Texture2D, h: int) -> void:
	var unten := 0.0
	var i := 0
	while unten < hoehe - 0.05:
		var g := minf(0.98 - 0.12 * float(i % 2), hoehe - unten)
		var v := Vector3(float((h >> (i * 2)) % 3 - 1) * 0.02, 0, float((h >> (i * 2 + 1)) % 3 - 1) * 0.02)
		var mi := _kasten(Vector3(0.98 - 0.08 * float(i % 2), g, 0.98 - 0.08 * float(i % 2)),
			Vector3(float(z.x) + 0.5, unten + g / 2.0, float(z.y) + 0.5) + v, Color.WHITE)
		var m := mi.material_override as StandardMaterial3D
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE / maxf(0.3, g)
		unten += g
		i += 1


## Tor in der Wand vor einem Eingangsfeld am Kartenrand: Pfosten, Sturz mit Warnstreifen, dunkle Öffnung.
func _tor(z: Vector2i) -> void:
	var p := Vector3(float(z.x) + 0.5, 0.0, float(z.y) + 0.5)
	var aussen := Vector3.ZERO
	if z.x <= 0:
		aussen = Vector3(-1, 0, 0)
	elif z.x >= Werte.SPALTEN - 1:
		aussen = Vector3(1, 0, 0)
	elif z.y <= 0:
		aussen = Vector3(0, 0, -1)
	elif z.y >= Werte.ZEILEN - 1:
		aussen = Vector3(0, 0, 1)
	else:
		return   # Eingang mitten im Feld: kein Tor
	var wand := p + aussen * (0.5 + RAND - 0.03)
	var quer := Vector3(absf(aussen.z), 0, absf(aussen.x))
	var dick := Vector3(absf(aussen.x), 0, absf(aussen.z)) * 0.18
	_kasten(quer * 1.3 + dick + Vector3(0, 2.0, 0), wand + Vector3(0, 1.0, 0), FUGE)   # Öffnung
	for s: float in [-0.75, 0.75]:
		_kasten(quer * 0.2 + dick * 1.5 + Vector3(0, 2.3, 0), wand + quer * s + Vector3(0, 1.15, 0), KISTE_DUNKEL)
	_kasten(quer * 1.7 + dick * 1.5 + Vector3(0, 0.3, 0), wand + Vector3(0, 2.3, 0), KISTE_DUNKEL)
	for i in 4:
		_kasten(quer * 0.18 + dick * 1.6 + Vector3(0, 0.16, 0), wand + quer * (-0.55 + 0.37 * float(i)) + Vector3(0, 2.3, 0), WARN)
	_kasten(quer * 1.3 + dick * 1.6 + Vector3(0, 0.04, 0), wand + Vector3(0, 2.05, 0), GEFAHR)


## Kistenwand 16×16: Rahmen, Querstrebe, kleines Warnschild.
static func _kisten_tex() -> Texture2D:
	var n := 16
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(KISTE_DUNKEL)
	for i in n:
		for r in [0, n - 1]:
			img.set_pixel(i, r, FUGE)
			img.set_pixel(r, i, FUGE)
		for r in [1, n - 2]:
			img.set_pixel(i, r, KISTE)
			img.set_pixel(r, i, KISTE)
		if i > 1 and i < n - 2:
			img.set_pixel(i, i, KISTE)
			img.set_pixel(i, mini(n - 3, i + 1), Color("333e48"))
	for y in range(3, 6):
		for x in range(9, 13):
			img.set_pixel(x, y, WARN if (x + y) % 3 != 0 else FUGE)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _exit_tree() -> void:
	if is_instance_valid(_boden2d):
		_boden2d.queue_free()


## Sichtbar nur in der Ego-/Schultersicht – der Metallboden folgt der Halle.
func sichtbar(an: bool) -> void:
	visible = an
	if is_instance_valid(_boden2d) and _boden2d.visible != an:
		_boden2d.visible = an


## Metallboden als Zeichenebene der Karte (Feldraster, ZELLE Pixel je Feld): Platten mit Fugen und Nieten,
## gelb-schwarze Warnstreifen am Kartenrand, rote an der Grenze der Gegnerzone, ein gelber Rahmen um die Basis.
class HallenBoden extends Node2D:
	var karte: Karte
	var _bilder: Array[Texture2D] = []   # Kacheln festhalten: die Zeichenbefehle brauchen sie über _draw hinaus

	func _draw() -> void:
		var z := float(Werte.ZELLE)
		var hex: Texture2D = load(BILD + "boden_hex.png") if ResourceLoader.exists(BILD + "boden_hex.png") else null
		var rost: Texture2D = load(BILD + "boden_rost.png") if ResourceLoader.exists(BILD + "boden_rost.png") else null
		if hex != null and rost != null:
			_bilder = [hex, rost]
			_kacheln(hex, rost)
			return
		var platte := Color("333e48")
		var platte2 := Color("2f3943")
		var fuge := Color("1b1a28")
		var licht := Color("4e6571")
		var niete := Color("6f8491")
		var zone := Color("28153e")
		for y in Werte.ZEILEN:
			for x in Werte.SPALTEN:
				var o := Vector2(x, y) * z
				var f := zone if x < Werte.ZONE_SPALTEN else (platte if (x + y) % 2 == 0 else platte2)
				draw_rect(Rect2(o, Vector2(z, z)), f)
				draw_rect(Rect2(o, Vector2(z, 2)), fuge)
				draw_rect(Rect2(o, Vector2(2, z)), fuge)
				draw_rect(Rect2(o + Vector2(2, 2), Vector2(z - 4, 2)), licht)
				for n: Vector2 in [Vector2(6, 6), Vector2(z - 10, 6), Vector2(6, z - 10), Vector2(z - 10, z - 10)]:
					draw_rect(Rect2(o + n, Vector2(4, 4)), niete)
				if karte.ist_basis(Vector2i(x, y)):
					draw_rect(Rect2(o + Vector2(4, 4), Vector2(z - 8, z - 8)), WARN, false, 3.0)
		var b := float(Werte.SPALTEN) * z
		var h := float(Werte.ZEILEN) * z
		_streifen(Rect2(0, 0, b, 10), WARN)
		_streifen(Rect2(0, h - 10, b, 10), WARN)
		_streifen(Rect2(b - 10, 0, 10, h), WARN)
		_streifen(Rect2(float(Werte.ZONE_SPALTEN) * z - 6, 0, 12, h), GEFAHR)

	## Kachelboden: Sechseckplatten, auf den Gegnerwegen Gitterrost mit Cyan-Leuchtkante zum Rand des Wegs,
	## die Myr-Zone violett getönt; Basis gelb gerahmt, Warnstreifen an Rand und Zonengrenze.
	func _kacheln(hex: Texture2D, rost: Texture2D) -> void:
		var z := float(Werte.ZELLE)
		var weg := {}
		for r: Dictionary in karte.routen:
			for f: Vector2i in r.get("weg", []):
				weg[f] = true
		var zone := Color(0.75, 0.55, 1.0)
		for y in Werte.ZEILEN:
			for x in Werte.SPALTEN:
				var f := Vector2i(x, y)
				var o := Vector2(f) * z
				var ton := zone if x < Werte.ZONE_SPALTEN else Color.WHITE
				draw_texture_rect(rost if weg.has(f) else hex, Rect2(o, Vector2(z, z)), false, ton)
				if weg.has(f):
					for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
						if not weg.has(f + d):
							var a := o + Vector2(z / 2.0, z / 2.0) + Vector2(d) * (z / 2.0 - 2.0)
							var lang := Vector2(absf(float(d.y)), absf(float(d.x))) * z
							draw_rect(Rect2(a - lang / 2.0 - Vector2(absf(float(d.x)), absf(float(d.y))) * 2.0,
								lang + Vector2(absf(float(d.x)), absf(float(d.y))) * 3.0), LICHT)
				if karte.ist_basis(f):
					draw_rect(Rect2(o + Vector2(4, 4), Vector2(z - 8, z - 8)), WARN, false, 3.0)
		var b := float(Werte.SPALTEN) * z
		var h := float(Werte.ZEILEN) * z
		_streifen(Rect2(0, 0, b, 10), WARN)
		_streifen(Rect2(0, h - 10, b, 10), WARN)
		_streifen(Rect2(b - 10, 0, 10, h), WARN)
		_streifen(Rect2(float(Werte.ZONE_SPALTEN) * z - 6, 0, 12, h), GEFAHR)

	## Warnstreifen: schräge Balken im Wechsel mit Schwarz.
	func _streifen(r: Rect2, farbe: Color) -> void:
		draw_rect(r, Color("0b0a10"))
		var lang := maxf(r.size.x, r.size.y)
		var quer_x := r.size.x < r.size.y
		var d := 0.0
		while d < lang:
			var a := r.position + (Vector2(0, d) if quer_x else Vector2(d, 0))
			var w := minf(r.size.x, r.size.y)
			var pts := PackedVector2Array([a, a + Vector2(w, w), a + Vector2(w, w + 8), a + Vector2(0, 8)]) if quer_x \
				else PackedVector2Array([a, a + Vector2(8, 0), a + Vector2(8 + w, w), a + Vector2(w, w)])
			draw_colored_polygon(pts, farbe)
			d += 16.0
