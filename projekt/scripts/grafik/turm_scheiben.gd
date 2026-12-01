class_name TurmScheiben
## 1.12. (Einheiten-Grafik E5, Teil B, Probe): Scheibenblätter der Formtürme für den Scheiben-Stapel (scripts/grafik/stapel.gd),
## per Code aus dem Normalmodus-Design gebaut – gleiche Pixelgröße wie das 2D-Bild (1 Scheibenpixel = 2 Weltpixel =
## 1/32 Feld, Maßstab 2 von turmbild.gd), gleiche Farben wie `tuerme/gef_frames.png`, kein zweites Raster.
## Bisher nur der Geschützturm: Sockel (Trommel mit Lichtern und Ringkranz) steht fest, der Kopf (Hals, Kasten mit
## Visier und Augen, Doppelrohr, Ohren, Kabelarm) ist die drehbare Teilgruppe.
## Nur Anzeige in werkzeuge/stapel_im_spiel.gd; nicht im Spiel angeschlossen.

const ZELLE := 48            # Scheibenpixel je Seite
const PIXEL := 2.0 / 64.0    # Feld je Scheibenpixel
const SOCKEL_N := 12
const KOPF_N := 20

# Farben des 2D-Bilds (tuerme/gef_frames.png)
const OL := Color("1d0525")
const D2 := Color("321d37")
const D1 := Color("3f2845")
const M0 := Color("4a3151")
const M1 := Color("54345d")
const M2 := Color("623d6d")
const M3 := Color("6e427a")
const H1 := Color("7c4987")
const H2 := Color("955f9b")
const C0 := Color("1d9fc7")
const C1 := Color("24c8e8")
const C2 := Color("4fecfa")
const C3 := Color("aaf2fb")
const G0 := Color("283e63")
const G1 := Color("4985b9")
const G2 := Color("5f5c8e")
const O0 := Color("c94522")
const O2 := Color("f9a23d")

static var _blaetter := {}


## Geschützturm als zwei Stapel unter `eltern` am Fußpunkt `ort` (Feld-Koordinaten): [sockel, kopf]. Der Kopf dreht
## sich mit `kopf.richte_auf(ziel)`. `billboard` (z. B. das 2D-Bild) gilt für den Sockel; der Kopf blendet mit aus.
static func geschuetz(eltern: Node3D, ort: Vector3, billboard: Texture2D = null, billboard_fuss: int = 0) -> Array[Stapel]:
	var b := blaetter_geschuetz()
	var sockel := Stapel.new()
	sockel.pixel = PIXEL
	sockel.billboard_fuss = billboard_fuss
	eltern.add_child(sockel)
	sockel.einrichten(b["sockel"], Vector2i(ZELLE, ZELLE), SOCKEL_N, PIXEL, billboard)
	sockel.position = ort
	var kopf := Stapel.new()
	kopf.pixel = PIXEL
	eltern.add_child(kopf)
	kopf.einrichten(b["kopf"], Vector2i(ZELLE, ZELLE), KOPF_N, PIXEL)
	kopf.position = ort + Vector3(0, SOCKEL_N * PIXEL, 0)
	kopf.billboard_ab = 0.0
	return [sockel, kopf]


static func blaetter_geschuetz() -> Dictionary:
	if _blaetter.has("geschuetz"):
		return _blaetter["geschuetz"]
	var s := Image.create_empty(SOCKEL_N * ZELLE, ZELLE, false, Image.FORMAT_RGBA8)
	var k := Image.create_empty(KOPF_N * ZELLE, ZELLE, false, Image.FORMAT_RGBA8)
	var m := ZELLE / 2.0
	# --- Sockel: Bodenplatte, Trommel mit vier Lichtern und Frontstreifen, Deckel, Ringkranz
	_scheibe(s, 0, m, m, 19.5, D2, OL, OL, OL)
	for i in range(1, 9):
		_scheibe(s, i, m, m, 19.0, M2, H1, M0, D1)
		_punkt(s, i, 23, 5, C1, 2, 1)                      # Frontstreifen (vorn = kleines z)
		if i >= 3 and i <= 5:
			for p: Vector2 in [Vector2(12, -14), Vector2(-12, -14), Vector2(18, 3), Vector2(-18, 3)]:
				_punkt(s, i, int(m + p.x) - 1, int(m + p.y) - 1, C0, 3, 3)
				_punkt(s, i, int(m + p.x), int(m + p.y), C2, 1, 1)
	_scheibe(s, 9, m, m, 19.0, M3, H1, M0, D1)
	for p: Vector2 in [Vector2(13, -12), Vector2(-13, -12)]:
		_punkt(s, 9, int(m + p.x), int(m + p.y), C2, 2, 2)
	_punkt(s, 9, 23, 5, C1, 2, 14)
	for i in range(10, 12):
		_scheibe(s, i, m, m, 15.0, H1 if i == 11 else M3, H2, M0, D1)
	# --- Kopf (lokal k 0..19, steht auf dem Sockel): Hals, Kabelarm-Kasten, Kasten mit Visier/Augen, Rohre, Ohren
	for i in range(0, 4):
		_scheibe(k, i, m, m, 8.5, M1, M2, M0, D1)
		_punkt(k, i, 23, int(m) - 9, C1, 2, 1)
	for i in range(0, 7):                                   # Kabelarm: kleiner Kasten rechts
		_kasten(k, i, 39, 45, 20, 28, M3, H1, M0, D1)
		if i >= 2 and i <= 5:
			_punkt(k, i, 45, 21, C1, 1, 6)
	for i in range(4, 16):
		_kasten(k, i, 13, 35, 14, 32, M3, H1, M0, D1)
		if i >= 6 and i <= 12:
			_punkt(k, i, 16, 14, M1, 17, 1)                   # Visierplatte vorn
		if i >= 8 and i <= 11:
			for ax: int in [19, 27]:
				_punkt(k, i, ax, 14, C2, 3, 1)                 # Augen
				if i >= 9 and i <= 10:
					_punkt(k, i, ax + 1, 14, C3, 1, 1)
			_punkt(k, i, 13, 22, C1, 1, 2)                   # Seitenlichter
			_punkt(k, i, 35, 22, C1, 1, 2)
	_punkt(k, 15, 23, 16, C1, 2, 14)                       # Lichtstreifen auf dem Deckel
	for i in range(7, 11):                                   # Doppelrohr nach vorn (kleines z), rund
		var breite := 3 if (i == 8 or i == 9) else 1
		for rx: int in [20, 28]:
			var x0 := rx - breite / 2
			for z in range(0, 14):
				var c := G1 if i == 9 else G0
				if z <= 1:
					c = G2                                      # Mündung
				_punkt(k, i, x0, z, c, breite, 1)
	for i in range(16, 19):                                  # Ohren hinten oben
		_scheibe(k, i, m - 7, m + 5, 2.6, G1, G1, G0, G0)
		_scheibe(k, i, m + 7, m + 5, 2.6, G1, G1, G0, G0)
	for t in 8:                                              # Kabel: Bogen vom Kopf zum Kasten
		var f := t / 7.0
		var x := int(round(35.0 + 7.0 * f))
		var h := int(round(9.0 - 6.0 * f + 3.5 * sin(PI * f)))
		_punkt(k, h, x, 23, O2, 2, 2)
		_punkt(k, h, x, 25, O0, 2, 1)
	var d := {"sockel": ImageTexture.create_from_image(s), "kopf": ImageTexture.create_from_image(k)}
	_blaetter["geschuetz"] = d
	return d


# ------------------------------------------------------------------ Zeichenhilfen (Scheibe k, Bildkoordinaten x, z)

## Runde Scheibe: Rand 1 px in der Farbe je Seite (vorn = kleines z), innen `fuell`.
static func _scheibe(b: Image, k: int, cx: float, cz: float, r: float, fuell: Color, vorn: Color, seite: Color, hinten: Color) -> void:
	var ox := k * ZELLE
	for z in ZELLE:
		for x in ZELLE:
			var dx := x + 0.5 - cx
			var dz := z + 0.5 - cz
			var a := sqrt(dx * dx + dz * dz)
			if a > r:
				continue
			var c := fuell
			if a > r - 1.0:
				c = vorn if dz < -0.4 * r else (hinten if dz > 0.4 * r else seite)
			b.set_pixel(ox + x, z, c)


static func _kasten(b: Image, k: int, x0: int, x1: int, z0: int, z1: int, fuell: Color, vorn: Color, seite: Color, hinten: Color) -> void:
	var ox := k * ZELLE
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var c := fuell
			if z == z0:
				c = vorn
			elif z == z1:
				c = hinten
			elif x == x0 or x == x1:
				c = seite
			b.set_pixel(ox + x, z, c)


static func _punkt(b: Image, k: int, x: int, z: int, c: Color, w: int = 1, h: int = 1) -> void:
	var ox := k * ZELLE
	for dz in h:
		for dx in w:
			var px := ox + x + dx
			var pz := z + dz
			if px >= ox and px < ox + ZELLE and pz >= 0 and pz < ZELLE:
				b.set_pixel(px, pz, c)
