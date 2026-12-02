extends SceneTree
## 1.12. (Block G2): Kontaktbogen der Brakk-Hand (headless, ohne Spiel):
##
##   godot --headless --path . -s werkzeuge/brakk_handbogen.gd -- <aus.png> <skala>
##
## Oben alle Bilder des Handschuh-Sheets mit fünf Ringen auf den Fingern (aktiver = leuchtend, übrige glimmend),
## darunter dieselbe Ruhe-Hand mit den anderen vier Ringen, unten die neun Ringsymbole (24×24) und ihre
## Finger-Fassungen in den drei Zuständen (leuchtend, glimmend, aus). Leuchtkreise und Funken macht das Spiel per Code.

const HG := Color("1b1a28")
var _g := 2   # Lage-Maßstab des Bogens (= Skala)


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var aus := a[0] if a.size() > 0 else "user://handbogen.png"
	var s := int(a[1]) if a.size() > 1 else 2
	_g = s
	var sheet := (load(BrakkHandbild.SHEET) as Texture2D).get_image()
	sheet.convert(Image.FORMAT_RGBA8)
	var z := Vector2i(BrakkHandbild.ZELLE)
	var ringe_a := ["durchschuss", "laser", "feuerteam", "plasmagel", "bollwerk"]
	var ringe_b := ["minigun", "abpraller", "brandfeld", "markierung"]
	var spalten := 6
	var rand := 6
	var bw := (z.x * spalten + rand * (spalten + 1)) * s
	var hoehe := (z.y * 6 + rand * 9 + 70 * 3 + 20) * s
	var out := Image.create(bw, hoehe, false, Image.FORMAT_RGBA8)
	out.fill(HG)
	var y := rand
	for zeile in 5:
		for b in int(BrakkHandbild.BILDER[zeile]):
			var zelle := sheet.get_region(Rect2i(b * z.x, zeile * z.y, z.x, z.y))
			_ringe(zelle, zeile, b, ringe_a, 0)
			_setze(out, zelle, Vector2i(rand + b * (z.x + rand), y), s, Color("262838"))
		y += z.y + rand
	# Ruhe mit den anderen Ringen (aktiv nacheinander)
	for k in 4:
		var zelle := sheet.get_region(Rect2i(0, 0, z.x, z.y))
		_ringe(zelle, 0, 0, ringe_b, k)
		_setze(out, zelle, Vector2i(rand + k * (z.x + rand), y), s, Color("262838"))
	y += z.y + rand
	# Ringsymbole 1× und 2× (bzw. s×) und Finger-Fassungen in drei Zuständen
	var x := rand
	for r: String in BrakkFortschritt.RINGE.keys():
		var farbe: Color = Einheit.ABZEICHEN.get(r, Color.WHITE)
		var sym := RingBilder.symbol(r, farbe).get_image()
		sym.convert(Image.FORMAT_RGBA8)
		_setze(out, sym, Vector2i(x, y), s * 2, Color("262838"))
		_setze(out, sym, Vector2i(x, y + 50), s, Color("262838"))
		for zu in 3:
			var fi := RingBilder.finger(r, farbe, zu).get_image()
			fi.convert(Image.FORMAT_RGBA8)
			_setze(out, fi, Vector2i(x + 26 + zu * 16, y + 50), s * 2, Color("262838"))
		x += 80
		if x + 60 > z.x * spalten:
			x = rand
			y += 70
	out.save_png(aus)
	print("BOGEN ", aus, " ", out.get_size())
	quit()


func _ringe(zelle: Image, zeile: int, b: int, ringe: Array, aktiv: int) -> void:
	var anker: Array = BrakkHandbild.RING_ANKER[zeile][mini(b, (BrakkHandbild.RING_ANKER[zeile] as Array).size() - 1)]
	for i in mini(ringe.size(), anker.size()):
		var r: String = ringe[i]
		var fi := RingBilder.finger(r, Einheit.ABZEICHEN.get(r, Color.WHITE), 0 if i == aktiv else 1).get_image()
		fi.convert(Image.FORMAT_RGBA8)
		var o := Vector2i(((anker[i] as Vector2) - RingBilder.FINGER_MITTE).round())
		zelle.blend_rect(fi, Rect2i(Vector2i.ZERO, fi.get_size()), o)


func _setze(out: Image, bild: Image, o: Vector2i, s: int, grund: Color) -> void:
	var b := bild.duplicate() as Image
	b.resize(b.get_width() * s, b.get_height() * s, Image.INTERPOLATE_NEAREST)
	var feld := Image.create(b.get_width(), b.get_height(), false, Image.FORMAT_RGBA8)
	feld.fill(grund)
	var p := o * _g
	out.blit_rect(feld, Rect2i(Vector2i.ZERO, feld.get_size()), p)
	out.blend_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), p)
