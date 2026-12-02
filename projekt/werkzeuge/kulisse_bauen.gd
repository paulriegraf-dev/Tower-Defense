extends SceneTree
## 2.12. (Block L1): baut aus PixelLab-Bildern die nahtlosen Panorama-Streifen der Ego-Sicht (assets/neu/kulisse/ego/):
##   godot --headless --path . -s werkzeuge/kulisse_bauen.gd -- <ordner mit den Kandidaten>
##
## ferne.png (Bergkette), huegel.png (bewaldete Hügel), wald.png (nahe Baumlinie): mehrere 512er Bilder im Kreis
## aneinander, in der Überlappung entlang der unauffälligsten Schnittlinie – das letzte Bild schließt ans erste an.
## wolken.png, mond.png: nur auf die Palette gebracht. Alles danach auf assets/neu/palette.png.

const UEBER := 112     # Überlappung zweier Bilder in Bildpunkten

var farben: Array[Color] = []
var merk := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var q := a[0] if a.size() > 0 else "."
	var ziel := ProjectSettings.globalize_path("res://assets/neu/kulisse/ego")
	DirAccess.make_dir_recursive_absolute(ziel)
	var pal := Image.load_from_file(ProjectSettings.globalize_path("res://assets/neu/palette.png"))
	for y in pal.get_height():
		for x in pal.get_width():
			var c := pal.get_pixel(x, y)
			if c.a > 0.5 and not farben.has(Color(c, 1.0)):
				farben.append(Color(c, 1.0))
	_fertig(_kreis([_lade(q, "berge_1"), _lade(q, "berge_2")]), ziel + "/ferne.png")
	_fertig(_kreis([_schieben(_lade(q, "huegel_2"), 3, 3), _schieben(_lade(q, "huegel_1"), -10, -30)]), ziel + "/huegel.png")
	_fertig(_wald(_lade(q, "baumlinie_3")), ziel + "/wald.png")
	_fertig(_lade(q, "wolken_1"), ziel + "/wolken.png")
	_fertig(_lade(q, "mond_1"), ziel + "/mond.png")
	quit()


func _lade(ordner: String, name: String) -> Image:
	var b := Image.load_from_file("%s/%s.png" % [ordner, name])
	b.convert(Image.FORMAT_RGBA8)
	for y in b.get_height():
		for x in b.get_width():
			var c := b.get_pixel(x, y)
			b.set_pixel(x, y, Color(c, 1.0) if c.a > 0.5 else Color(0, 0, 0, 0))
	return b


## Spalten nach unten (+) oder oben (−) rücken, links um `um`, rechts um `um_rechts` Zeilen – damit die Kämme zweier
## Bilder an beiden Nähten etwa gleich hoch liegen.
func _schieben(b: Image, um: int, um_rechts: int) -> Image:
	var aus := Image.create(b.get_width(), b.get_height(), false, Image.FORMAT_RGBA8)
	for x in b.get_width():
		aus.blit_rect(b, Rect2i(x, 0, 1, b.get_height()), Vector2i(x, roundi(lerpf(um, um_rechts, float(x) / b.get_width()))))
	return aus


func _abstand(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + 3.0 * absf(a.a - b.a)


## Bilder im Kreis verbinden. Die Schnittlinie läuft von oben nach unten durch die Überlappung, wo sich beide am ähnlichsten sind.
func _kreis(teile: Array) -> Image:
	var h := (teile[0] as Image).get_height()
	for t: Image in teile:   # leere unterste Zeilen mit der Zeile darüber füllen: keine Lücke am Fuß
		for x in t.get_width():
			var y := h - 1
			while y > 0 and t.get_pixel(x, y).a < 0.5:
				y -= 1
			for yy in range(y + 1, h):
				t.set_pixel(x, yy, t.get_pixel(x, y))
	var je := 512 - UEBER
	var aus := Image.create(je * teile.size(), h, false, Image.FORMAT_RGBA8)
	for i in teile.size():
		var links: Image = teile[i]
		var rechts: Image = teile[(i + 1) % teile.size()]
		aus.blit_rect(links, Rect2i(UEBER, 0, 512 - 2 * UEBER, h), Vector2i(i * je, 0))
		# Überlappung: rechter Rand von `links` mit linkem Rand von `rechts`
		var kosten: Array = []
		for y in h:
			var reihe := PackedFloat32Array()
			for x in UEBER:
				var k := _abstand(links.get_pixel(512 - UEBER + x, y), rechts.get_pixel(x, y))
				if y > 0:
					var v: PackedFloat32Array = kosten[y - 1]
					k += minf(v[x], minf(v[maxi(0, x - 1)], v[mini(UEBER - 1, x + 1)]))
				reihe.append(k)
			kosten.append(reihe)
		var s := 0
		for x in UEBER:
			if (kosten[h - 1] as PackedFloat32Array)[x] < (kosten[h - 1] as PackedFloat32Array)[s]:
				s = x
		for y in range(h - 1, -1, -1):
			for x in UEBER:
				aus.set_pixel(i * je + 512 - 2 * UEBER + x, y, links.get_pixel(512 - UEBER + x, y) if x < s else rechts.get_pixel(x, y))
			if y > 0:
				var v: PackedFloat32Array = kosten[y - 1]
				var b := s
				for n: int in [maxi(0, s - 1), mini(UEBER - 1, s + 1)]:
					if v[n] < v[b]:
						b = n
				s = b
	return aus


## Nahe Baumlinie: dieselbe Reihe dreimal versetzt (hinten dunkler), unten dichtes Unterholz – keine Löcher zwischen Stämmen.
func _wald(reihe: Image) -> Image:
	for y in reihe.get_height():   # weiße Fehlerpunkte des Bilds
		for x in reihe.get_width():
			var c := reihe.get_pixel(x, y)
			if c.a > 0.5 and c.v > 0.8 and c.s < 0.3:
				reihe.set_pixel(x, y, Color("1b1f18"))
	reihe = _kreis([reihe])
	var b := reihe.get_width()
	var h := reihe.get_height()
	var aus := Image.create(b, h, false, Image.FORMAT_RGBA8)
	for lage: Array in [[137, -7, 0.62], [301, 4, 0.8], [0, 12, 1.0]]:
		for x in b:
			var q := (x + int(lage[0])) % b
			for y in h:
				var yy := y - int(lage[1])
				if yy < 0 or yy >= h:
					continue
				var c := reihe.get_pixel(q, yy)
				if c.a > 0.5:
					var f := float(lage[2])
					aus.set_pixel(x, y, Color(c.r * f, c.g * f, c.b * f, 1.0))
	for x in b:
		var kante := 92 + int(3.0 * sin(TAU * x * 9.0 / b) + 2.0 * sin(TAU * x * 23.0 / b) + (hash(x / 3) % 4))
		for y in range(kante, h):
			if aus.get_pixel(x, y).a < 0.5 or y > kante + 10:
				aus.set_pixel(x, y, Color("262520") if hash(Vector2i(x / 2, y / 2)) % 5 else Color("403d1c"))
	return aus


func _fertig(b: Image, pfad: String) -> void:
	for y in b.get_height():
		for x in b.get_width():
			var c := b.get_pixel(x, y)
			if c.a8 == 0:
				continue
			var key := c.to_rgba32() | 0xff
			if not merk.has(key):
				var beste := farben[0]
				var abst := INF
				for f: Color in farben:
					var d := (c.r - f.r) * (c.r - f.r) * 0.3 + (c.g - f.g) * (c.g - f.g) * 0.59 + (c.b - f.b) * (c.b - f.b) * 0.11
					if d < abst:
						abst = d
						beste = f
				merk[key] = beste
			b.set_pixel(x, y, Color(merk[key] as Color, 1.0))
	b.save_png(pfad)
	print("%s %s" % [pfad.get_file(), b.get_size()])
