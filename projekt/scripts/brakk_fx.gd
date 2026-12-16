class_name BrakkFx
extends RefCounted
## Brakks Geschosse und Fähigkeiten als Pixel-Effekte (Code, keine Bilddateien). Nur Brakk am PC;
## Irrtürmer, Sonde 7 und das Handy behalten die alten Effekte. Die Geschosse der GEGNER (brakk_geschosse.gd) bleiben.
## - Pistolenschuss: Leuchtgeschoss (Pixel-Bolzen) mit Schweif in Waffenfarbe, dazu ein Pixel-Blitz am Einschlag
## - Ladestrahl: weißer Kern + Saum in Ringfarbe + Funken entlang der Linie (Streifen, die zur Kamera stehen)
## - Lichtbauten (Treppe, Brücke, Anker, Plattform, Säule): Pixel-Lichtkanten (heller Rand, Scanlines) als zweiter
##   Durchgang über dem bisherigen Material, beim Erscheinen läuft 0,2 s ein Aufbau-Streifen hoch
## - Trefferblitz am Bildschirmrand (Pixel-Winkel in Richtung des Schützen), Zeitlupen-Tönung (Entsättigung + Lila-Rand)
## Teil der Ego-Sicht (`ego.fx`, angelegt in EgoModus._init).
## Nachschritt G4b: Einschlag, Funken, Mündungsblitz, Klingenspur und Ladestrahl kommen aus Sprite-Sheets
## (`assets/neu/fx/brakk/`, mit pixelfx in Brakks Neutral-Rampe gerendert, auf palette.png reduziert, zur Laufzeit in
## Waffen- bzw. Ringfarbe getönt). Fehlt ein Sheet, zeichnen die Code-Effekte unten wie bisher (Rückfall).

const PIXEL := 0.012          # Weltgröße eines Effekt-Bildpunkts (Felder)
const SHEET_PFAD := "res://assets/neu/fx/brakk/%s.png"
const SHEET_PIXEL := 0.0125   # Weltgröße eines Sheet-Bildpunkts (Felder)
## Je Sheet: Zellgröße, Bilder (nebeneinander), Bilder je Sekunde, Wirkpunkt in der Zelle (Treffer, Mündung, Griff).
const SHEETS := {
	"einschlag": {"zelle": Vector2(97, 57), "bilder": 16, "fps": 30.0, "anker": Vector2(10, 35)},    # pixelfx impacts/hit-spark
	"funken": {"zelle": Vector2(93, 56), "bilder": 14, "fps": 30.0, "anker": Vector2(84, 30)},       # impacts/bullet-impact
	"muendung": {"zelle": Vector2(21, 21), "bilder": 3, "fps": 30.0, "anker": Vector2(10, 10)},      # G7: radialer Stern (per Hand), statt pixelfx
	"klingenspur": {"zelle": Vector2(110, 91), "bilder": 14, "fps": 30.0, "anker": Vector2(30, 88)}, # melee/sword-slash
	"ladestrahl": {"zelle": Vector2(64, 24), "bilder": 36, "fps": 30.0, "anker": Vector2(0, 12)},    # arcane/arcane-beam (Mittelstück, kachelt)
	"ladestrahl_ende": {"zelle": Vector2(64, 64), "bilder": 36, "fps": 30.0, "anker": Vector2(32, 36)},
}
const SCHUSS_TEMPO := 55.0    # Felder je Sekunde (nur fürs Bild; der Schuss trifft sofort)
const SCHWEIF_SEK := 0.12
const BLITZ_SEK := 0.16
const LANZE_SEK := 0.38
const AUFBAU_SEK := 0.2

var ego: EgoModus
var _teile: Array = []        # {"knoten", "art", "t", "dauer", ...}
var _pixel_mats: Array = []   # [WeakRef Grundmaterial, ShaderMaterial] – Alpha folgt dem Grundmaterial
var _lupe: ColorRect = null
var _lupe_ebene: CanvasLayer = null

static var _tex := {}
static var sheets_an := true   # G4b: false = Code-Effekte erzwingen (Vorher/Nachher-Aufnahmen)
static var _kanten_shader: Shader = null
static var _flaechen_shader: Shader = null
static var _lupe_shader: Shader = null


func _init(e: EgoModus) -> void:
	ego = e


## Neue Effekte nur für Brakk am PC.
func an() -> bool:
	return ego.kit == null and ego.touch == null and ego.hd != null


## Vorgabe Paul: „Treppen wie bei Brakk“ – Lichtbauten (Treppe, Brücke, Plattform, Holotor) und ihr Strahl aus der Hand
## sehen bei allen Helden aus wie bei Brakk (Pixel-Lichtkante, Strahl mit hellem Kern) – nicht nur ohne Kit.
func licht_an() -> bool:
	return ego.touch == null and ego.hd != null


# ------------------------------------------------------------------ Pixel-Texturen (einmal gebaut)

## Weißer Bolzen 12×5: Kern, heller Saum, weiche Kante (wird in Waffenfarbe getönt).
static func _bolzen() -> Texture2D:
	if _tex.has("bolzen"):
		return _tex["bolzen"]
	var img := Image.create(12, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in 12:
		var k := float(x) / 11.0   # 0 = Schweifende, 1 = Spitze
		img.set_pixel(x, 2, Color(1, 1, 1, 0.35 + 0.65 * k))
		if x >= 3:
			img.set_pixel(x, 1, Color(0.85, 0.85, 0.85, 0.5 * k))
			img.set_pixel(x, 3, Color(0.85, 0.85, 0.85, 0.5 * k))
		if x >= 8:
			img.set_pixel(x, 0, Color(0.6, 0.6, 0.6, 0.35 * k))
			img.set_pixel(x, 4, Color(0.6, 0.6, 0.6, 0.35 * k))
	img.set_pixel(11, 1, Color.WHITE)
	img.set_pixel(11, 3, Color.WHITE)
	_tex["bolzen"] = ImageTexture.create_from_image(img)
	return _tex["bolzen"]


## Einschlag: 4 Bilder zu 12×12 nebeneinander – Kern, Kreuz, Splitter, verlöschende Punkte.
static func _blitz() -> Texture2D:
	if _tex.has("blitz"):
		return _tex["blitz"]
	var img := Image.create(48, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var m := Vector2i(6, 6)
	var stern := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]
	for b in 4:
		var o := Vector2i(b * 12, 0)
		match b:
			0:
				for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					img.set_pixelv(o + m + d - Vector2i(1, 1) + Vector2i(1, 1), Color.WHITE)
				for s in 4:
					img.set_pixelv(o + m + (stern[s] as Vector2i) * 2, Color(1, 1, 1, 0.8))
			1:
				img.set_pixelv(o + m, Color.WHITE)
				for s in 8:
					var r := 4 if s < 4 else 3
					for k in range(1, r + 1):
						img.set_pixelv(o + m + (stern[s] as Vector2i) * k, Color(1, 1, 1, 1.0 - 0.18 * k))
			2:
				for s in 8:
					var r := 5 if s < 4 else 4
					img.set_pixelv(o + m + (stern[s] as Vector2i) * r, Color(1, 1, 1, 0.9))
					img.set_pixelv(o + m + (stern[s] as Vector2i) * (r - 1), Color(0.8, 0.8, 0.8, 0.6))
			3:
				for s in 8:
					img.set_pixelv(o + m + (stern[s] as Vector2i) * 5, Color(1, 1, 1, 0.45))
	_tex["blitz"] = ImageTexture.create_from_image(img)
	return _tex["blitz"]


## Strahl quer 1×16: weißer Kern in der Mitte, zum Rand weicher (für Kern und Saum).
static func _streifen() -> Texture2D:
	if _tex.has("streifen"):
		return _tex["streifen"]
	var img := Image.create(4, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		var d := absf(float(y) - 7.5) / 7.5   # 0 Mitte .. 1 Rand
		var a := 1.0 if d < 0.3 else (0.7 if d < 0.6 else (0.35 if d < 0.85 else 0.0))
		for x in 4:
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_tex["streifen"] = ImageTexture.create_from_image(img)
	return _tex["streifen"]


## Funke 3×3 (Plus).
static func _funke() -> Texture2D:
	if _tex.has("funke"):
		return _tex["funke"]
	var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for p: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		img.set_pixelv(p, Color.WHITE)
	_tex["funke"] = ImageTexture.create_from_image(img)
	return _tex["funke"]


# ------------------------------------------------------------------ Sprite-Sheets (G4b)

## Sheet als Textur (null = fehlt, dann Rückfall auf die Code-Effekte).
## 16.12.: alle Sheets laden (Vorwärmen beim Spielstart – sonst lädt der erste Einsatz jedes Effekts seine Datei).
static func alle_sheets() -> Array:
	var aus: Array = []
	for n: String in SHEETS:
		var t := sheet(n)
		if t != null:
			aus.append(t)
	return aus


static func sheet(name: String) -> Texture2D:
	if not sheets_an:
		return null
	var k := "sheet_" + name
	if not _tex.has(k):
		var p := SHEET_PFAD % name
		_tex[k] = load(p) if ResourceLoader.exists(p) else null
	return _tex[k]


## Bildnummer nach `t` Sekunden (Einmal-Effekt bleibt auf dem letzten Bild stehen, `schleife` läuft im Kreis).
static func sheet_bild(name: String, t: float, schleife: bool = false) -> int:
	var d: Dictionary = SHEETS[name]
	var n := int(d["bilder"])
	var i := int(t * float(d["fps"]))
	return posmod(i, n) if schleife else clampi(i, 0, n - 1)


static func sheet_dauer(name: String) -> float:
	var d: Dictionary = SHEETS[name]
	return float(d["bilder"]) / float(d["fps"])


## Ein Sheet-Bild in 2D zeichnen: Wirkpunkt bei `wo`, gedreht um `winkel`, `k` Bildschirmpunkte je Sheet-Punkt.
static func sheet_zeichnen(ci: CanvasItem, name: String, nr: int, wo: Vector2, winkel: float, k: float, farbe: Color, spiegeln: bool = false) -> bool:
	var tex := sheet(name)
	if tex == null:
		return false
	var d: Dictionary = SHEETS[name]
	var z: Vector2 = d["zelle"]
	var an: Vector2 = d["anker"]
	ci.draw_set_transform(wo, winkel, Vector2(-k if spiegeln else k, k))
	ci.draw_texture_rect_region(tex, Rect2(-an, z), Rect2(Vector2(nr * z.x, 0), z), farbe)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## Einzelbilder eines Sheets als eigene Texturen (für kachelnde Strahlen).
static func _sheet_einzeln(name: String) -> Array:
	var k := "einzeln_" + name
	if _tex.has(k):
		return _tex[k]
	var bilder: Array = []
	var tex := sheet(name)
	if tex != null:
		var img := tex.get_image()
		var d: Dictionary = SHEETS[name]
		var z := Vector2i(d["zelle"])
		for i in int(d["bilder"]):
			bilder.append(ImageTexture.create_from_image(img.get_region(Rect2i(i * z.x, 0, z.x, z.y))))
	_tex[k] = bilder
	return bilder


## Billboard mit Sheet-Animation, Wirkpunkt genau bei `wo`. false = Sheet fehlt.
func _sprite(name: String, wo: Vector3, farbe: Color, gross: float = 1.0, spiegeln: bool = false, dauer: float = -1.0) -> bool:
	var tex := sheet(name)
	if tex == null:
		return false
	var d: Dictionary = SHEETS[name]
	var z: Vector2 = d["zelle"]
	var an: Vector2 = d["anker"]
	var n := int(d["bilder"])
	var mi := _quad(tex, farbe, z * SHEET_PIXEL * gross, true)
	var off := (z * 0.5 - an) * SHEET_PIXEL * gross   # Bildpunkte: x nach rechts, y nach unten
	(mi.mesh as QuadMesh).center_offset = Vector3(-off.x if spiegeln else off.x, -off.y, 0.0)
	var m := mi.material_override as StandardMaterial3D
	m.uv1_scale = Vector3((-1.0 if spiegeln else 1.0) / float(n), 1, 1)
	m.uv1_offset.x = (1.0 if spiegeln else 0.0) / float(n)
	mi.global_position = wo
	var schleife := dauer > 0.0
	_teile.append({"knoten": mi, "art": "sheet", "t": 0.0, "dauer": dauer if schleife else sheet_dauer(name), "name": name,
		"n": n, "spiegeln": spiegeln, "schleife": schleife, "farbe": farbe})
	return true


func _mat(tex: Texture2D, farbe: Color, billboard: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	m.albedo_color = farbe
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m


## Ausgediente Flächen (Schuss, Schweif, Blitz, Funken …) bleiben versteckt liegen und werden beim nächsten Effekt neu
## eingestellt, statt je Schuss Mesh, Material und Knoten neu zu bauen (im Browser spürbar).
const VORRAT_FLAECHEN := 96
var _frei: Array[MeshInstance3D] = []

func _quad(tex: Texture2D, farbe: Color, groesse: Vector2, billboard: bool) -> MeshInstance3D:
	while not _frei.is_empty():
		var alt: MeshInstance3D = _frei.pop_back()
		if not is_instance_valid(alt) or not (alt.material_override is StandardMaterial3D):
			continue
		var aq := alt.mesh as QuadMesh
		aq.size = groesse
		aq.center_offset = Vector3.ZERO
		var am := alt.material_override as StandardMaterial3D
		am.albedo_texture = tex
		am.albedo_color = farbe
		am.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
		am.uv1_scale = Vector3.ONE
		am.uv1_offset = Vector3.ZERO
		am.texture_repeat = true
		alt.transform = Transform3D.IDENTITY
		alt.visible = true
		return alt
	var q := QuadMesh.new()
	q.size = groesse
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _mat(tex, farbe, billboard)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ego.hd.add_child(mi)
	return mi


func _zurueck(mi: MeshInstance3D) -> void:
	if _frei.size() < VORRAT_FLAECHEN and mi.material_override is StandardMaterial3D and mi.mesh is QuadMesh:
		mi.visible = false
		_frei.append(mi)
	else:
		mi.queue_free()


## Streifen von a nach b, der zur Kamera steht (Achsen-Billboard).
func _richte(mi: MeshInstance3D, a: Vector3, b: Vector3, breite: float) -> void:
	var d := b - a
	var lang := maxf(0.001, d.length())
	var x := d / lang
	var zur_kamera := ego.hd.kamera.global_position - (a + b) * 0.5
	var z := (zur_kamera - x * zur_kamera.dot(x))
	if z.length() < 0.0001:
		z = Vector3.UP.cross(x)
	z = z.normalized()
	var y := z.cross(x).normalized()
	mi.global_transform = Transform3D(Basis(x * lang, y * breite, z), (a + b) * 0.5)


# ------------------------------------------------------------------ Pistolenschuss

## Leuchtgeschoss von der Mündung zum Ziel, mit Schweif; Pixel-Blitz am Einschlag (wenn `trifft`).
## `kern` = eigene Farbe des Kopfs (Sonde 7: Kern weiß, Schweif lila); ohne (Alpha 0) wie bisher.
func schuss(a: Vector3, b: Vector3, farbe: Color, trifft: bool = true, kern: Color = Color(0, 0, 0, 0)) -> void:
	var lang := a.distance_to(b)
	var flug := clampf(lang / SCHUSS_TEMPO, 0.05, 0.2)
	var kopf := _quad(_bolzen(), farbe.lightened(0.3) if kern.a <= 0.0 else kern, Vector2(1, 1), false)
	var schweif := _quad(_streifen(), Color(farbe, 0.55), Vector2(1, 1), false)
	_teile.append({"knoten": kopf, "art": "kopf", "t": 0.0, "dauer": flug, "a": a, "b": b, "farbe": farbe})
	_teile.append({"knoten": schweif, "art": "schweif", "t": 0.0, "dauer": flug + SCHWEIF_SEK, "a": a, "b": b, "flug": flug})
	_richte(kopf, a, a.lerp(b, 0.001), 0.0)
	_richte(schweif, a, a, 0.0)
	if trifft:
		_teile.append({"knoten": null, "art": "einschlag_spaeter", "t": 0.0, "dauer": flug, "b": b, "farbe": farbe, "a": a})


## Schrotkugel: wie `schuss`, aber eigenes Tempo, kleiner Kopf und längerer Schweif – im Fächer einzeln lesbar.
func kugel(a: Vector3, b: Vector3, farbe: Color, trifft: bool, kern: Color, tempo: float, schweif_sek: float, gross: float) -> void:
	var flug := clampf(a.distance_to(b) / tempo, 0.06, 0.3)
	var kopf := _quad(_bolzen(), kern, Vector2(1, 1), false)
	var schweif := _quad(_streifen(), Color(farbe, 0.7), Vector2(1, 1), false)
	_teile.append({"knoten": kopf, "art": "kopf", "t": 0.0, "dauer": flug, "a": a, "b": b, "farbe": farbe, "gross": gross})
	_teile.append({"knoten": schweif, "art": "schweif", "t": 0.0, "dauer": flug + schweif_sek, "a": a, "b": b, "flug": flug,
		"schweif_sek": schweif_sek, "gross": gross, "alpha": 0.7})
	_richte(kopf, a, a.lerp(b, 0.001), 0.0)
	_richte(schweif, a, a, 0.0)
	if trifft:
		_teile.append({"knoten": null, "art": "einschlag_spaeter", "t": 0.0, "dauer": flug, "b": b, "farbe": farbe, "a": a})


## Mündungsblitz (Stern-Sheet) an `wo`, `gross` = Größe gegenüber dem Pistolenblitz.
func muendung(wo: Vector3, farbe: Color, gross: float) -> void:
	_sprite("muendung", wo, farbe, gross)


## `art`: "einschlag" (Gegner getroffen) oder "funken" (Wand, Boden); Sheet in zufälliger Richtung, sonst Code-Blitz.
func _einschlag(wo: Vector3, farbe: Color, gross: float = 1.0, art: String = "einschlag") -> void:
	if an():
		var vor := wo + (ego.hd.kamera.global_position - wo).normalized() * 0.18   # nicht halb in der Wand stecken
		if _sprite(art, vor, farbe.lightened(0.2), clampf(1.0 + (gross - 1.0) * 0.35, 1.0, 1.6), randf() < 0.5):
			return
	var mi := _quad(_blitz(), farbe.lightened(0.2), Vector2(12, 12) * PIXEL * 1.4 * gross, true)
	var m := mi.material_override as StandardMaterial3D
	m.uv1_scale = Vector3(0.25, 1, 1)
	mi.global_position = wo
	_teile.append({"knoten": mi, "art": "blitz", "t": 0.0, "dauer": BLITZ_SEK})


# ------------------------------------------------------------------ Ladestrahl

## Kern (weiß), Saum (Ringfarbe), Funken entlang der Linie; verblasst in LANZE_SEK.
func lanze(a: Vector3, b: Vector3, farbe: Color, ring: Color) -> void:
	var bilder := _sheet_einzeln("ladestrahl")
	if not bilder.is_empty():
		# G4b: Strahl aus dem pixelfx-Sheet (Mittelstück kachelt entlang der Linie), in Ringfarbe
		var band := _quad(bilder[0], Color(ring.lightened(0.15), 0.95), Vector2(1, 1), false)
		var bm := band.material_override as StandardMaterial3D
		bm.texture_repeat = true
		bm.uv1_scale = Vector3(a.distance_to(b) / (64.0 * SHEET_PIXEL), 1, 1)
		_richte(band, a, b, 0.26)
		_teile.append({"knoten": band, "art": "kachel", "t": 0.0, "dauer": LANZE_SEK, "a": a, "b": b, "breite": 0.26, "alpha": 0.95, "bilder": bilder})
	else:
		var saum := _quad(_streifen(), Color(ring, 0.8), Vector2(1, 1), false)
		_richte(saum, a, b, 0.30)
		_teile.append({"knoten": saum, "art": "strahl", "t": 0.0, "dauer": LANZE_SEK, "a": a, "b": b, "breite": 0.30, "alpha": 0.8})
	var kern := _quad(_streifen(), Color(farbe.lightened(0.6), 1.0), Vector2(1, 1), false)
	_richte(kern, a, b, 0.11)
	_teile.append({"knoten": kern, "art": "strahl", "t": 0.0, "dauer": LANZE_SEK * 0.8, "a": a, "b": b, "breite": 0.11, "alpha": 1.0})
	var lang := a.distance_to(b)
	var n := clampi(int(lang * 2.5), 6, 40)
	for i in n:
		var f := _quad(_funke(), Color(ring.lightened(0.4), 1.0), Vector2(3, 3) * PIXEL * 1.6, true)
		var p := a.lerp(b, randf())
		f.global_position = p
		var v := Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * randf_range(0.6, 1.6)
		_teile.append({"knoten": f, "art": "funke", "t": 0.0, "dauer": randf_range(0.2, 0.45), "v": v})
	if not _sprite("ladestrahl_ende", b, Color(ring.lightened(0.25), 1.0), 1.6, false, LANZE_SEK + 0.1):
		_einschlag(b, ring, 2.2)


## dünner Strahl (Treppenwurf, Blitzsprung, Tumble-Schuss) – Kern und Saum statt Kasten mit Kugel.
func strahl(a: Vector3, b: Vector3, farbe: Color, breite: float = 0.045, dauer: float = 0.12) -> void:
	for teil: Array in [[Color(farbe, 0.8), breite], [Color(farbe.lightened(0.7), 1.0), breite * 0.4]]:
		var q := _quad(_streifen(), teil[0], Vector2(1, 1), false)
		_richte(q, a, b, teil[1])
		_teile.append({"knoten": q, "art": "strahl", "t": 0.0, "dauer": dauer, "a": a, "b": b, "breite": teil[1], "alpha": (teil[0] as Color).a})


# ------------------------------------------------------------------ Lichtanker: Seil

## Lichtseil aus zwei umeinander laufenden Strängen, Lichtpunkte ziehen zum Haken. Vorher ein Kasten,
## der dicht vor der Kamera begann und als flacher Keil in Ringfarbe im Bild stand.
func seil() -> MeshInstance3D:
	var q := _quad(null, Color.WHITE, Vector2(1, 1), false)
	if _seil_shader == null:
		_seil_shader = Shader.new()   # einmal je Sitzung – ein neuer Shader je Anker wurde im Browser jedes Mal neu übersetzt
		_seil_shader.code = SEIL_CODE
	var s := ShaderMaterial.new()
	s.shader = _seil_shader
	q.material_override = s
	return q


static var _seil_shader: Shader


func seil_setze(q: MeshInstance3D, a: Vector3, b: Vector3, farbe: Color, t: float) -> void:
	_richte(q, a, b, 0.085)
	var s := q.material_override as ShaderMaterial
	s.set_shader_parameter("farbe", farbe)
	s.set_shader_parameter("lang", a.distance_to(b))
	s.set_shader_parameter("lauf", t)


const SEIL_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float lang = 1.0;
uniform float lauf = 0.0;
void fragment() {
	float u = floor(UV.x * lang / 0.02) * 0.02;
	float v = (floor(UV.y * 9.0) + 0.5) / 9.0 - 0.5;
	float welle = sin(u * 16.0 - lauf * 7.0) * 0.32;
	float s1 = step(abs(v - welle), 0.13);
	float s2 = step(abs(v + welle), 0.13);
	float kern = step(abs(v), 0.06);
	float punkt = step(fract(u * 0.45 - lauf * 1.3), 0.07) * step(abs(v), 0.4);
	vec3 c = farbe.rgb * 0.75;
	c = mix(c, farbe.rgb, s2);
	c = mix(c, mix(farbe.rgb, vec3(1.0), 0.35), s1);
	c = mix(c, vec3(1.0), max(kern * 0.8, punkt));
	ALBEDO = c;
	ALPHA = max(max(s1, s2) * 0.95, max(kern * 0.9, max(punkt, 0.18 * step(abs(v), 0.4))));
}
"""


# ------------------------------------------------------------------ Lichtbauten

## Leuchtmaterial wie EgoModus._leucht, für Brakk am PC mit Pixel-Lichtkante (zweiter Durchgang). `kasten` = BoxMesh
## (Kanten je Fläche), sonst Kanten oben/unten im UV-Raum. `flaeche` false = Stab oder Ring: leuchtet wie in G4.
func licht(farbe: Color, alpha: float, energie: float, kasten: bool = true, flaeche: bool = true) -> StandardMaterial3D:
	var m := ego._leucht(farbe, alpha, energie)
	if not licht_an():
		return m
	if _kanten_shader == null:
		_kanten_shader = Shader.new()
		_kanten_shader.code = KANTEN_CODE
		_flaechen_shader = Shader.new()
		_flaechen_shader.code = FLAECHEN_CODE
	var s := ShaderMaterial.new()
	s.shader = _flaechen_shader if flaeche else _kanten_shader
	s.render_priority = 1 if flaeche else 0   # immer über dem Grundmaterial, egal aus welcher Richtung
	s.set_shader_parameter("farbe", farbe.lightened(0.55))
	s.set_shader_parameter("alpha", alpha)
	s.set_shader_parameter("atlas", Vector2(3, 2) if kasten else Vector2(1, 1))
	s.set_shader_parameter("t0", Time.get_ticks_msec() / 1000.0)
	m.next_pass = s
	_pixel_mats.append([weakref(m), s])
	return m


const KANTEN_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float alpha = 1.0;
uniform vec2 atlas = vec2(3.0, 2.0);
uniform float t0 = 0.0;
uniform float jetzt = 0.0;
varying vec3 welt;
void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 f = fract(UV * atlas);
	float px = 0.07;
	float rand = max(max(step(f.x, px), step(1.0 - px, f.x)), max(step(f.y, px), step(1.0 - px, f.y)));
	float scan = step(0.5, fract(welt.y * 24.0)) * 0.22;
	float alter = jetzt - t0;
	float streifen = 0.0;
	if (alter < 0.2) {
		float h = 1.0 - alter / 0.2;
		streifen = step(abs(f.y - h), 0.08);
	}
	float a = clamp(rand * 0.85 + scan + streifen, 0.0, 1.0) * alpha;
	ALBEDO = farbe.rgb * (1.0 + 0.6 * rand + streifen);
	ALPHA = a;
}
"""


## Flächen der Lichtbauten (Stufen, Planken, Plattform).
const FLAECHEN_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float alpha = 1.0;
uniform vec2 atlas = vec2(3.0, 2.0);
uniform float t0 = 0.0;
uniform float jetzt = 0.0;
varying vec3 welt;
varying vec3 achse;
void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	achse = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec2 f = fract(UV * atlas);
	float px = 0.07;
	float rand = max(max(step(f.x, px), step(1.0 - px, f.x)), max(step(f.y, px), step(1.0 - px, f.y)));
	// 2.12. (Block M1): auf liegenden Flächen (Stufen, Brücke, Plattform) ist die Höhe überall gleich – dort laufen die
	// Abtastzeilen über den Boden. Dunkle Zeilen dazwischen statt Addieren: lesbar auf hellem Grund und vor hellem Himmel.
	float lage = abs(achse.y) > 0.7 ? welt.x + welt.z : welt.y;
	float zeile = step(0.5, fract(lage * 12.0 - jetzt * 0.35));
	float alter = jetzt - t0;
	float streifen = 0.0;
	if (alter < 0.2) {
		float h = 1.0 - alter / 0.2;
		streifen = step(abs(f.y - h), 0.08);
	}
	float kante = clamp(rand + streifen, 0.0, 1.0);
	ALBEDO = mix(mix(farbe.rgb * farbe.rgb * 0.35, farbe.rgb, zeile), mix(farbe.rgb, vec3(1.0), 0.7), kante);
	ALPHA = clamp(max(kante * 0.95, mix(0.4, 0.3, zeile)), 0.0, 1.0) * alpha;
}
"""


# ------------------------------------------------------------------ Jedes Bild

func weiter(dt: float) -> void:
	var jetzt := Time.get_ticks_msec() / 1000.0
	# Lichtkanten: Alpha folgt dem Grundmaterial (das verblasst an vielen Stellen)
	var noch_m: Array = []
	for e: Array in _pixel_mats:
		var basis: StandardMaterial3D = (e[0] as WeakRef).get_ref()
		if basis == null:
			continue
		var s: ShaderMaterial = e[1]
		s.set_shader_parameter("alpha", basis.albedo_color.a)
		s.set_shader_parameter("farbe", Color(basis.albedo_color, 1.0).lightened(0.55))   # Farbe wechselt mit dem Ring
		s.set_shader_parameter("jetzt", jetzt)
		noch_m.append(e)
	_pixel_mats = noch_m
	var noch: Array = []
	for t: Dictionary in _teile:
		t["t"] = float(t["t"]) + dt
		var k: float = float(t["t"]) / maxf(0.001, float(t["dauer"]))
		var mi: MeshInstance3D = t["knoten"]
		if k >= 1.0:
			if t["art"] == "einschlag_spaeter":
				_einschlag(t["b"], t["farbe"], 1.0, "funken")
			elif mi != null and is_instance_valid(mi):
				_zurueck(mi)
			continue
		if mi != null and not is_instance_valid(mi):
			continue
		match str(t["art"]):
			"kopf":
				var a: Vector3 = t["a"]
				var b: Vector3 = t["b"]
				var p := a.lerp(b, k)
				var r := (b - a).normalized()
				var g := float(t.get("gross", 1.0))
				_richte(mi, p - r * 12.0 * PIXEL * 4.0 * g, p, 5.0 * PIXEL * 4.0 * g)
			"schweif":
				var a: Vector3 = t["a"]
				var b: Vector3 = t["b"]
				var flug := float(t["flug"])
				var kopf := clampf(float(t["t"]) / flug, 0.0, 1.0)
				var ende := clampf((float(t["t"]) - float(t.get("schweif_sek", SCHWEIF_SEK)) * 0.3) / flug, 0.0, 1.0)
				_richte(mi, a.lerp(b, ende), a.lerp(b, kopf), 0.11 * float(t.get("gross", 1.0)) * (1.0 - k * 0.5))
				(mi.material_override as StandardMaterial3D).albedo_color.a = float(t.get("alpha", 0.55)) * (1.0 - k)
			"blitz":
				(mi.material_override as StandardMaterial3D).uv1_offset.x = 0.25 * float(mini(3, int(k * 4.0)))
			"sheet":
				var sm := mi.material_override as StandardMaterial3D
				var nr := sheet_bild(str(t["name"]), float(t["t"]), bool(t["schleife"]))
				sm.uv1_offset.x = (float(nr) + (1.0 if bool(t["spiegeln"]) else 0.0)) / float(t["n"])
				if bool(t["schleife"]):
					sm.albedo_color.a = (t["farbe"] as Color).a * clampf((1.0 - k) * 3.0, 0.0, 1.0)
			"kachel":
				var bilder: Array = t["bilder"]
				var km := mi.material_override as StandardMaterial3D
				km.albedo_texture = bilder[posmod(int(float(t["t"]) * 30.0), bilder.size())]
				var kb := float(t["breite"]) * (1.0 + 0.15 * sin(float(t["t"]) * 50.0)) * (1.0 - k * 0.5)
				_richte(mi, t["a"], t["b"], kb)
				km.albedo_color.a = float(t["alpha"]) * clampf((1.0 - k) * 2.0, 0.0, 1.0)
			"strahl":
				var br := float(t["breite"]) * (1.0 + 0.3 * sin(float(t["t"]) * 60.0)) * (1.0 - k * 0.6)
				_richte(mi, t["a"], t["b"], br)
				(mi.material_override as StandardMaterial3D).albedo_color.a = float(t["alpha"]) * (1.0 - k)
			"funke":
				mi.global_position += (t["v"] as Vector3) * dt
				t["v"] = (t["v"] as Vector3) * (1.0 - 2.5 * dt) + Vector3(0, -2.0 * dt, 0)
				(mi.material_override as StandardMaterial3D).albedo_color.a = 1.0 - k
		noch.append(t)
	_teile = noch
	_lupe_weiter()


func leeren() -> void:
	for t: Dictionary in _teile:
		var mi: MeshInstance3D = t["knoten"]
		if mi != null and is_instance_valid(mi):
			_zurueck(mi)
	_teile.clear()


# ------------------------------------------------------------------ Bildschirm: Trefferblitz, Zeitlupe

## Pixel-Winkel am Bildschirmrand in Richtung des Treffers (`rel` = Winkel wie im roten Bogen von EgoModus._gefahr_bild,
## also draw_arc-Winkel um die Bildmitte), `a` 0..1.
func randblitz(g: Vector2, rel: float, a: float) -> void:
	var ci := ego._bild
	var r := Vector2(cos(rel), sin(rel))
	var m := g / 2.0
	# Schnitt mit dem Bildrand (etwas eingerückt)
	var halb := m - Vector2(26, 26)
	var s := minf(halb.x / maxf(0.001, absf(r.x)), halb.y / maxf(0.001, absf(r.y)))
	var p := (m + r * s).round()
	var px := maxf(3.0, floorf(g.y / 180.0))
	var quer := Vector2(-r.y, r.x)
	var rot := Color(0.784, 0.196, 0.18)   # Signal Rot
	# Leuchtstreifen am Rand
	ci.draw_line(p - quer * 60.0, p + quer * 60.0, Color(rot, 0.35 * a), px * 3.0)
	# drei Winkel, die nach außen zeigen (dorthin, woher der Treffer kam)
	for k in 3:
		var spitze := p - r * (float(k) * 4.0 * px)
		var al := a * (1.0 - float(k) * 0.28)
		for i in range(-3, 4):
			var q := spitze - r * float(absi(i)) * px + quer * float(i) * px
			ci.draw_rect(Rect2((q - Vector2(px, px) * 0.5).round(), Vector2(px, px)), Color(1.0, 0.35 + 0.2 * float(k), 0.3, al))


## Zeitlupen-Tönung: Shader über der 3D-Sicht (unter dem HUD): leichte Entsättigung und Lila-Rand.
func lupe(stark: float) -> void:
	if not an():
		return
	if _lupe == null:
		if _lupe_shader == null:
			_lupe_shader = Shader.new()
			_lupe_shader.code = LUPE_CODE
		_lupe_ebene = CanvasLayer.new()
		_lupe_ebene.layer = 1   # unter ego._ebene (2): das HUD bleibt farbig
		ego.add_child(_lupe_ebene)
		_lupe = ColorRect.new()
		_lupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lupe.set_anchors_preset(Control.PRESET_FULL_RECT)
		var sm := ShaderMaterial.new()
		sm.shader = _lupe_shader
		_lupe.material = sm
		_lupe_ebene.add_child(_lupe)
	_lupe.visible = stark > 0.01
	(_lupe.material as ShaderMaterial).set_shader_parameter("stark", stark)


func _lupe_weiter() -> void:
	if _lupe != null and ego.saeule._zeitlupe <= 0.0:
		_lupe.visible = false


const LUPE_CODE := """
shader_type canvas_item;
uniform sampler2D bild : hint_screen_texture, filter_nearest;
uniform float stark = 1.0;
uniform vec4 lila : source_color = vec4(0.52, 0.32, 0.85, 1.0);
void fragment() {
	vec3 c = texture(bild, SCREEN_UV).rgb;
	float grau = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(grau) * vec3(0.95, 0.95, 1.05), 0.45 * stark);
	vec2 d = abs(SCREEN_UV - 0.5) * 2.0;
	float rand = smoothstep(0.62, 1.0, max(d.x, d.y));
	rand = floor(rand * 4.0) / 4.0;   // in Stufen, nicht glatt
	c = mix(c, lila.rgb, rand * 0.4 * stark);
	COLOR = vec4(c, 1.0);
}
"""
