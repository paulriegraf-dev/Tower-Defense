class_name KuppelWaben
extends RefCounted
## 1.12. (Block E4): Schildkuppel des Generators in der neuen Grafik – Kuppel mit Sechseck-Waben (Pixelraster, Palette
## aus STIL.md), Treffer lassen nur die getroffene Wabe flackern und schicken eine kleine Welle vom Trefferpunkt aus,
## beim Bruch zerfallen die Waben nach außen (0,4 s). 2D-Fassung; Block F baut daraus den Shader für HD-2D/Ego.
## Gehört zu karte.gd (`karte.waben`), die Kuppeln selbst (`karte.kuppeln`) und ihre Regeln bleiben dort.
## Kuppel- und Wabenbilder werden einmal je Radius gemalt (ein Bild je Kuppel und Bild statt vieler Rechtecke).

const PX := 2.0                      # Weltpixel je Bildpunkt (wie Figuren)
const WABE := 8.0                    # Sechseck: Mitte bis Ecke in Bildpunkten
const KONTUR := Color("150520")
const EIS := [Color("3f7c86"), Color("74b3bb"), Color("70d0da"), Color("e5e8e7")]
const TREFFER_SEK := 0.35
const TREFFER_MAX := 24
const BRUCH_SEK := 0.4
const BRUCH_MAX := 3

static var _bilder := {}             # Radius in Bildpunkten -> ImageTexture der Kuppel
static var _waben_bild: ImageTexture # eine helle Wabe (Treffer)
static var _scherben_bild: ImageTexture   # eine Wabe der Kuppel (Bruch)

var _treffer: Array = []             # [Wabenmitte, Trefferpunkt, Startzeit]
var _brueche: Array = []             # [Kuppelmitte, Radius, Startzeit, Wabenmitten]


# ------------------------------------------------------------ Sechseck-Raster (Spitze oben)

## Wabe, in der der Punkt `p` (Bildpunkte relativ zur Kuppelmitte) liegt, als Mitte in Bildpunkten.
static func wabe_bei(p: Vector2) -> Vector2:
	var q := (sqrt(3.0) / 3.0 * p.x - p.y / 3.0) / WABE
	var r := (2.0 / 3.0 * p.y) / WABE
	var x := q
	var z := r
	var y := -x - z
	var rx := roundf(x)
	var ry := roundf(y)
	var rz := roundf(z)
	var dx := absf(rx - x)
	var dy := absf(ry - y)
	var dz := absf(rz - z)
	if dx > dy and dx > dz:
		rx = -ry - rz
	elif dy > dz:
		ry = -rx - rz
	else:
		rz = -rx - ry
	return Vector2(WABE * sqrt(3.0) * (rx + rz * 0.5), WABE * 1.5 * rz)


## Abstand zum Wabenrand im Sechseck-Maß (Spitze oben: senkrechte Seitenkanten): 0 in der Mitte, Innenradius an der Kante.
static func _sechseck_abstand(v: Vector2) -> float:
	var d := absf(v.x)
	for w: float in [PI / 3.0, -PI / 3.0]:
		d = maxf(d, absf(v.dot(Vector2(cos(w), sin(w)))))
	return d


# ------------------------------------------------------------ Bilder

static func kuppel_bild(radius_welt: float) -> ImageTexture:
	var rs := roundi(radius_welt / PX)
	if _bilder.has(rs):
		return _bilder[rs]
	var n := rs * 2 + 4
	var bild := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	var innen := WABE * sqrt(3.0) * 0.5
	for iy in n:
		for ix in n:
			var v := Vector2(ix + 0.5, iy + 0.5) - c
			var r := v.length()
			if r > rs + 1.0:
				continue
			if r > rs:
				bild.set_pixel(ix, iy, Color(KONTUR, 0.7))
				continue
			var f := r / float(rs)
			var licht := v.normalized().dot(Vector2(-0.7071, -0.7071)) if r > 0.0 else 0.0
			if r > rs - 2.0:
				bild.set_pixel(ix, iy, Color(EIS[3] if licht > 0.3 else EIS[2], 0.9))
				continue
			var w := v - wabe_bei(v)
			var kante := _sechseck_abstand(w) > innen - 1.0
			var farbe: Color
			if kante:
				farbe = Color(EIS[3] if licht > 0.75 and f > 0.7 else EIS[2], 0.14 + 0.6 * f * f * f * f)
			else:
				farbe = Color(EIS[1], 0.05 + 0.1 * f * f)
			bild.set_pixel(ix, iy, farbe)
	var tex := ImageTexture.create_from_image(bild)
	_bilder[rs] = tex
	return tex


static func _wabe(fuellung: Color, rand: Color) -> ImageTexture:
	var n := int(WABE * 2.0) + 2
	var bild := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	var innen := WABE * sqrt(3.0) * 0.5
	for iy in n:
		for ix in n:
			var d := _sechseck_abstand(Vector2(ix + 0.5, iy + 0.5) - c)
			if d <= innen - 1.0:
				bild.set_pixel(ix, iy, fuellung)
			elif d <= innen:
				bild.set_pixel(ix, iy, rand)
	return ImageTexture.create_from_image(bild)


static func waben_bild() -> ImageTexture:
	if _waben_bild == null:
		_waben_bild = _wabe(Color(EIS[2], 0.9), EIS[3])
	return _waben_bild


static func scherben_bild() -> ImageTexture:
	if _scherben_bild == null:
		_scherben_bild = _wabe(Color(EIS[1], 0.35), Color(EIS[2], 0.95))
	return _scherben_bild


# ------------------------------------------------------------ Ereignisse

## Treffer an der Kuppel (abgeprallter Stein, abgefangener Schaden) bei `punkt` (Welt).
func treffer(kuppeln: Array, punkt: Vector2, zeit: float) -> void:
	for k: Array in kuppeln:
		var m: Vector2 = k[0]
		if punkt.distance_to(m) > float(k[1]):
			continue
		var wabe := m + wabe_bei((punkt - m) / PX) * PX
		for t: Array in _treffer:
			if (t[0] as Vector2).distance_to(wabe) < 1.0 and zeit - float(t[2]) < TREFFER_SEK * 0.5:
				return   # dieselbe Wabe flackert schon
		if _treffer.size() >= TREFFER_MAX:
			_treffer.pop_front()
		_treffer.append([wabe, punkt, zeit])
		return


## Kuppel erloschen (Ring offen): ihre Waben zerfallen nach außen.
func bruch(kuppel: Array, zeit: float) -> void:
	var m: Vector2 = kuppel[0]
	var r := float(kuppel[1])
	var mitten: Array = []
	var schritt_x := WABE * sqrt(3.0) * PX
	var schritt_y := WABE * 1.5 * PX
	var reihen := int(r / schritt_y) + 1
	for j in range(-reihen, reihen + 1):
		var versatz := schritt_x * 0.5 if posmod(j, 2) == 1 else 0.0
		var spalten := int(r / schritt_x) + 1
		for i in range(-spalten, spalten + 1):
			var p := Vector2(i * schritt_x + versatz, j * schritt_y)
			if p.length() <= r - WABE * PX * 0.5:
				mitten.append(p)
	if _brueche.size() >= BRUCH_MAX:
		_brueche.pop_front()
	_brueche.append([m, r, zeit, mitten])


# ------------------------------------------------------------ Zeichnen

func zeichne(ci: CanvasItem, kuppeln: Array, zeit: float) -> void:
	var puls := 0.9 + 0.1 * sin(zeit * 2.0)
	for k: Array in kuppeln:
		var tex := kuppel_bild(float(k[1]))
		var groesse := tex.get_size() * PX
		ci.draw_texture_rect(tex, Rect2(((k[0] as Vector2) - groesse * 0.5).round(), groesse), false, Color(1, 1, 1, puls))
	_treffer = _treffer.filter(func(t): return zeit - float(t[2]) < TREFFER_SEK)
	var wabe := waben_bild()
	var wg := wabe.get_size() * PX
	for t: Array in _treffer:
		var alter := zeit - float(t[2])
		var a := 1.0 - alter / TREFFER_SEK
		if fmod(alter * 24.0, 1.0) < 0.65:   # flackern
			ci.draw_texture_rect(wabe, Rect2(((t[0] as Vector2) - wg * 0.5).round(), wg), false, Color(1, 1, 1, a))
		var wr := 6.0 + 34.0 * (1.0 - (1.0 - alter / TREFFER_SEK) * (1.0 - alter / TREFFER_SEK))
		_ring(ci, (t[1] as Vector2).snapped(Vector2(PX, PX)), wr, Color(EIS[3], 0.8 * a))
	_brueche = _brueche.filter(func(b): return zeit - float(b[2]) < BRUCH_SEK)
	var scherbe := scherben_bild()
	for b: Array in _brueche:
		var k := (zeit - float(b[2])) / BRUCH_SEK
		var m: Vector2 = b[0]
		var r := float(b[1])
		for p: Vector2 in b[3]:
			var f := p.length() / r
			var eigen := clampf((k - (1.0 - f) * 0.35) / 0.65, 0.0, 1.0)   # außen zuerst
			if eigen >= 1.0:
				continue
			var weg := p.normalized() * (12.0 + 40.0 * f) * eigen if p.length() > 0.0 else Vector2.ZERO
			var s := wg * (1.0 - 0.6 * eigen)
			ci.draw_texture_rect(scherbe, Rect2((m + p + weg - s * 0.5).snapped(Vector2(PX, PX)), s), false, Color(1, 1, 1, 1.0 - eigen))


## Dünner Pixelring (Breite PX) als Zeilenstreifen.
static func _ring(ci: CanvasItem, m: Vector2, r: float, farbe: Color) -> void:
	var y := -r
	while y <= r:
		var aussen := sqrt(maxf(0.0, r * r - y * y))
		var innen := sqrt(maxf(0.0, (r - PX) * (r - PX) - y * y)) if absf(y) < r - PX else 0.0
		var l0 := snappedf(aussen, PX)
		var l1 := snappedf(innen, PX)
		if l1 <= 0.0:
			ci.draw_rect(Rect2(m.x - l0, m.y + y, l0 * 2.0, PX), farbe)
		elif l0 > l1:
			ci.draw_rect(Rect2(m.x - l0, m.y + y, l0 - l1, PX), farbe)
			ci.draw_rect(Rect2(m.x + l1, m.y + y, l0 - l1, PX), farbe)
		y += PX
