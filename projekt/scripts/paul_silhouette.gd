class_name PaulSilhouette
extends Node3D
## Silhouette, die Pauls Blink (EgoPaul) an der Startstelle zurücklässt: Pauls Stehbild als goldener Umriss (55 %
## sichtbar, pulsiert mit 1 Hz, flackert in den letzten 2 s), dazu ein Band zu Paul. Hält `rest_sek` Sekunden.
## Solange sie steht, gelten drei Regeln (Werte.PAUL_EGO["silhouette"]):
##   Relais – trifft ein Zauber-Zielpunkt oder ein Geschoss sie, wird der Zauber von ihr aus weitergeworfen (PaulZauber).
##   Echo   – jeder Flächenzauber wirkt zusätzlich an ihr, mit „echo“ der Stärke (PaulZauber).
##   Band   – Gegner auf der Linie Paul–Silhouette nehmen Schaden und werden markiert (hier, `band_weiter`).
##            Weiter als „band_max“ Felder auseinander: gestrichelt und ohne Wirkung.
## Spiegel-Silhouetten (VVX, `spiegel` = true) teilen den Bandschaden mit den anderen und zerspringen am Ende.

const FARBE := Color("ffb070")
const ALPHA := 0.55
const BAND_BREITE := 0.05
const STRICHE := 9

var ego: EgoModus
var kit: EgoPaul
var rest_sek := 0.0
var farbe := FARBE
var band_aktiv := false
var spiegel := false
var fuss2d := Vector2.ZERO        # Spielfeldpunkt (Pixel) der Füße – die Logik rechnet in 2D
var _bild: Sprite3D
var _band: Array[MeshInstance3D] = []   # ein Stück (aktiv) oder STRICHE Stücke (gestrichelt)
var _zeit := 0.0
var band_sek := 0.0               # so lange ist das Band am Stück aktiv
var _band_takt := {}              # Gegner -> Sekunden bis zum nächsten Bandtreffer


func _init(p_kit: EgoPaul, wo: Vector3, sek: float, p_spiegel: bool = false) -> void:
	kit = p_kit
	ego = p_kit.ego
	rest_sek = sek
	spiegel = p_spiegel
	position = wo
	fuss2d = ego._zu2d(wo)
	_bild = Sprite3D.new()
	_bild.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_bild.shaded = false
	_bild.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_bild.double_sided = true
	_bild.transparent = true
	_bild.render_priority = 1
	var mass := ego.schulter.mass() if ego.schulter != null else Vector2(PaulSchulter.GROESSE / 48.0, 0.0)
	_bild.pixel_size = mass.x
	_bild.offset = Vector2(0, mass.y)
	_bild.texture = _umriss(ego.schulter.steh_bild() if ego.schulter != null else null)
	add_child(_bild)
	for i in STRICHE:
		_band.append(ego.fx._quad(BrakkFx._streifen(), Color(FARBE, 0.5), Vector2(1, 1), false))


## Weiß gefülltes Bild der Figur (Farbe kommt über modulate), ohne Datei ein schlichter Umriss aus Code.
static func _umriss(img: Image) -> Texture2D:
	if img == null:
		img = Image.create(24, 48, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		EgoModus._vieleck(img, [Vector2(8, 2), Vector2(16, 2), Vector2(17, 12), Vector2(7, 12)], Color.WHITE)
		EgoModus._vieleck(img, [Vector2(4, 13), Vector2(20, 13), Vector2(19, 32), Vector2(5, 32)], Color.WHITE)
		EgoModus._vieleck(img, [Vector2(6, 32), Vector2(18, 32), Vector2(18, 47), Vector2(6, 47)], Color.WHITE)
	else:
		img = img.duplicate()
		for y in img.get_height():
			for x in img.get_width():
				var a := img.get_pixel(x, y).a
				if a > 0.0:
					img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


## Sieht man sie noch?
func sichtbar() -> bool:
	return rest_sek > 0.0


## An einen neuen Ort setzen (Zaubertrick); die Zeit beginnt von vorn.
func setze(wo: Vector3, sek: float) -> void:
	position = wo
	fuss2d = ego._zu2d(wo)
	rest_sek = sek
	_band_takt.clear()


func w() -> Dictionary:
	return Werte.PAUL_EGO["silhouette"]


## Jedes Bild: Puls (1 Hz), Flackern zum Schluss, Band zu Paul (`zu` = Brustmitte von Paul, `paul2d` seine Füße).
## `anteil` = Anteil am Bandschaden (1 / Zahl der Silhouetten).
func weiter(dt: float, zu: Vector3, paul2d: Vector2, anteil: float) -> void:
	rest_sek -= dt
	_zeit += dt
	var d := w()
	var aus := clampf(rest_sek / 0.3, 0.0, 1.0)
	var puls := 0.82 + 0.18 * sin(_zeit * TAU)
	var flackern := 1.0
	if rest_sek < float(d["flackern"]):
		flackern = 0.35 if int(_zeit * 12.0) % 2 == 0 else 1.0
	_bild.modulate = Color(farbe, ALPHA * puls * aus * flackern)
	band_aktiv = rest_sek > 0.0 and fuss2d.distance_to(paul2d) <= float(d["band_max"]) * Werte.ZELLE
	band_sek = band_sek + dt if band_aktiv else 0.0
	if band_aktiv and not spiegel:   # Höhepunkt „längstes Band“ (Sekunden am Stück)
		var z := kit.f().zaehler
		z["band_sek_max"] = maxf(float(z.get("band_sek_max", 0.0)), band_sek)
	_band_zeichnen(position + Vector3(0, 0.55, 0), zu, puls * aus * flackern)
	if band_aktiv:
		band_weiter(dt, paul2d, anteil)


func _band_zeichnen(von: Vector3, zu: Vector3, a: float) -> void:
	var lang := von.distance_to(zu)
	var zeigen := a > 0.0 and lang > 0.2
	for i in _band.size():
		var mi := _band[i]
		if not is_instance_valid(mi):
			continue
		if not zeigen or (band_aktiv and i > 0):
			mi.visible = false
			continue
		mi.visible = true
		var m := mi.material_override as StandardMaterial3D
		if band_aktiv:
			ego.fx._richte(mi, von, zu, BAND_BREITE)
			m.albedo_color = Color(farbe.lightened(0.25), 0.8 * a)
		else:
			# gestrichelt: STRICHE kurze Stücke mit Lücken – ohne Wirkung
			var t0 := float(i) / STRICHE
			var t1 := t0 + 0.5 / STRICHE
			ego.fx._richte(mi, von.lerp(zu, t0), von.lerp(zu, t1), BAND_BREITE * 0.7)
			m.albedo_color = Color(farbe, 0.35 * a)


## Band: jeder Gegner, der die Linie kreuzt, nimmt alle „band_takt“ s Schaden und wird kurz markiert.
func band_weiter(dt: float, paul2d: Vector2, anteil: float) -> void:
	var d := w()
	var breite := float(d["band_breite"]) * Werte.ZELLE
	for g: Variant in _band_takt.keys():
		_band_takt[g] = float(_band_takt[g]) - dt
	for g: Gegner in auf_band(paul2d, breite):
		if float(_band_takt.get(g, 0.0)) > 0.0:
			continue
		_band_takt[g] = float(d["band_takt"])
		kit.markiere(g, float(d["band_mark"]))
		kit.trifft(g, float(d["band_schaden"]) * anteil * kit.f().schaden_faktor(), "band", kit.ring())   # der aktive Ring wirkt mit
		ego._funke(ego._zu3d(g.position, 0.5), 0.08, farbe)
	for g: Variant in _band_takt.keys():
		if not is_instance_valid(g) or (g as Gegner)._tot:
			_band_takt.erase(g)


## Gegner, die gerade auf dem Band stehen.
func auf_band(paul2d: Vector2, breite: float) -> Array:
	var aus: Array = []
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
			continue
		if Geometry2D.get_closest_point_to_segment(g.position, fuss2d, paul2d).distance_to(g.position) <= breite:
			aus.append(g)
	return aus


## Spiegel-Silhouette am Ende: Scherben spritzen.
func zerspringen() -> void:
	var mitte := position + Vector3(0, 0.6, 0)
	for i in 8:
		var a := TAU * i / 8.0
		ego.fx.strahl(mitte, mitte + Vector3(cos(a) * 0.45, 0.25 * sin(a * 2.0), sin(a) * 0.45), farbe.lightened(0.4), 0.03, 0.22)
	ego.fx._einschlag(mitte, farbe, 0.8)


func weg() -> void:
	for mi in _band:
		if is_instance_valid(mi):
			mi.queue_free()
	_band.clear()
	queue_free()
