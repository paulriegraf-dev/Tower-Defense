class_name PliplopBild
extends RefCounted
## 8.12. (Paul, F2): Beiwerk des PliPlop-Turms aus Code – Gesicht auf dem Display (Cyan auf Dunkel) und die Aufsätze je
## Pfad und Stufe. Beides sind Bilder im 64er-Feld des PliPlop-Blatts (gleicher Fußpunkt Platzhalter.PP_NEU_ANKER), damit
## TurmBild sie als Sprite2D über das Grundbild legen kann (auch in der HD-2D-Ansicht). Eigene Bilder je Richtung folgen
## nach Pauls Spieltest.

const BG := Color("0b0716")
const CYAN := Color("70d0da")
const WEISS := Color("e8fdff")

## Gesichter 12 × 8: c = Cyan, w = Weiß, . = Display dunkel.
const GESICHTER := {
	"freundlich": ["............", "............", "..cc....cc..", "..cc....cc..", "............", "...c....c...", "....cccc....", "............"],
	"entschlossen": ["............", ".ccc....ccc.", "............", "..cc....cc..", "..cc....cc..", "............", "...cccccc...", "............"],
	"wuetend": [".c........c.", "..cc....cc..", "...c....c...", "..cc....cc..", "..cc....cc..", "............", "....cccc....", "...c....c..."],
	"zwinkern": ["............", "............", "..cc........", "..cc...ccc..", "............", "...c....c...", "....cccc....", "............"],
	"gross": ["............", ".cccc..cccc.", ".cwwc..cwwc.", ".cwwc..cwwc.", ".cccc..cccc.", "............", ".....cc.....", "............"],
	"hoch": ["............", "............", "..c......c..", ".c.c....c.c.", "............", "...c....c...", "....cccc....", "............"],
	"stoisch": ["............", "............", "............", ".ccc....ccc.", "............", "............", "...cccccc...", "............"],
	"grimmig": ["............", ".cc......cc.", "...c....c...", "..ccc..ccc..", "............", "............", "...cccccc...", "..c......c.."],
	"freude": ["w..........w", "............", "..c......c..", ".c.c....c.c.", "............", ".c........c.", "..cccccccc..", "...cwwwwc..."],
	"ko": ["............", ".c.c....c.c.", "..c......c..", ".c.c....c.c.", "............", "............", "...cccccc...", "............"],
	"blinzeln": ["............", "............", "............", "..cc....cc..", "............", "...c....c...", "....cccc....", "............"],
}

## Wo das Display im 64er-Feld liegt – je Zeile des neuen Blatts (S = 0, SW = 7); andere Richtungen zeigen es nicht.
const DISPLAY := {0: Vector2i(30, 17), 7: Vector2i(19, 18)}

static var _cache := {}


## Ausdruck nach Pfad und Stufe (Grundform freundlich).
static func ausdruck(pfad: String, stufe: int) -> String:
	match pfad:
		"kampfgestell":
			return "entschlossen" if stufe <= 2 else "wuetend"
		"karussell":
			return ["zwinkern", "gross", "hoch"][clampi(stufe - 2, 0, 2)]
		"breitwalze":
			return "stoisch" if stufe <= 3 else "grimmig"
	return "freundlich"


## Gesicht als 64er-Bild für die Blattzeile `zeile` (null = Richtung ohne Display).
static func gesicht(name: String, zeile: int) -> Texture2D:
	if not DISPLAY.has(zeile):
		return null
	var key := "g|%s|%d" % [name, zeile]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var o: Vector2i = DISPLAY[zeile]
	img.fill_rect(Rect2i(o - Vector2i(1, 1), Vector2i(14, 10)), BG)
	var zeilen: Array = GESICHTER.get(name, GESICHTER["freundlich"])
	for y in zeilen.size():
		var z: String = zeilen[y]
		for x in z.length():
			var c := z[x]
			if c == "c":
				img.set_pixel(o.x + x, o.y + y, CYAN)
			elif c == "w":
				img.set_pixel(o.x + x, o.y + y, WEISS)
	_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


## 9.12. (Paul): Gesicht auf einem Pfadblatt – Display je Bild eingemessen (`werkzeuge/pliplop_display.py`:
## Maske `pliplop_display.png` + Rechtecke `pliplop_display.json`). Das Display wird dunkel übermalt (das Gesicht im
## Bild verschwindet), das Muster sitzt mittig im Rechteck und nur auf Display-Pixeln (Kanone davor bleibt davor).
## null = Bild ohne Display (andere Richtung, verdeckt).
static var _display: Dictionary = {}
static var _display_bild: Image = null


static func gesicht_blatt(blatt: String, zeile: int, spalte: int, name: String) -> Texture2D:
	if zeile != 0 and zeile != 7:
		return null
	var key := "b|%s|%d|%d|%s" % [blatt, zeile, spalte, name]
	if _cache.has(key):
		return _cache[key]
	if _display.is_empty():
		var f := FileAccess.open(Werte.NEU + "tuerme/pliplop/pliplop_display.json", FileAccess.READ)
		_display = {"blaetter": [], "rechteck": {}} if f == null else JSON.parse_string(f.get_as_text())
		var t: Texture2D = load(Werte.NEU + "tuerme/pliplop/pliplop_display.png") if ResourceLoader.exists(Werte.NEU + "tuerme/pliplop/pliplop_display.png") else null
		if t != null:
			_display_bild = t.get_image()
			if _display_bild.is_compressed():
				_display_bild.decompress()
			_display_bild.convert(Image.FORMAT_RGBA8)
	var nr: int = (_display["blaetter"] as Array).find(blatt)
	var tex: Texture2D = null
	var liste: Array = (_display["rechteck"] as Dictionary).get(blatt, {}).get(str(zeile), [])
	if nr >= 0 and _display_bild != null and spalte < liste.size() and liste[spalte] != null:
		var r: Array = liste[spalte]
		var img := _display_bild.get_region(Rect2i(spalte * 64, (nr * 2 + (0 if zeile == 0 else 1)) * 64, 64, 64))
		var zeilen: Array = GESICHTER.get(name, GESICHTER["freundlich"])
		var ox := int(r[0]) + int((int(r[2]) - 12) / 2.0)
		var oy := int(r[1]) + int((int(r[3]) - 8) / 2.0)
		if int(r[3]) < 8:
			oy = int(r[1]) - 1   # niedriges Display: erste (meist leere) Musterzeile oben abschneiden
		for y in zeilen.size():
			var z: String = zeilen[y]
			for x in z.length():
				var c := z[x]
				var p := Vector2i(ox + x, oy + y)
				if c == "." or p.x < 0 or p.y < 0 or p.x >= 64 or p.y >= 64 or img.get_pixelv(p).a < 0.5:
					continue
				img.set_pixelv(p, CYAN if c == "c" else WEISS)
		tex = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Aufsätze des Pfads bis zur Stufe `stufe` (Turmstufe 2..4 = Pfadstufe 1..3) als 64er-Bild (null = keine).
static func aufsatz(pfad: String, stufe: int, neben: bool = false) -> Texture2D:
	if pfad == "" or stufe < 2:
		return null
	if neben:
		return _neben_aufsatz(pfad, stufe - 1)
	var key := "a|%s|%d" % [pfad, stufe]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var p := stufe - 1   # Pfadstufe 1..3
	var dunkel := Color("1a1424")
	var grau := Color("8a949f")
	var hell := Color("c8d0d8")
	var lila := Color("856391")
	var lila_hell := Color("b48fc4")
	match pfad:
		"kampfgestell":
			for x0: int in [24, 36]:   # Doppellauf oben auf dem Kopf
				_kasten(img, Rect2i(x0, 0, 5, 7), grau, dunkel)
				img.fill_rect(Rect2i(x0 + 1, 1, 3, 1), WEISS)
				img.fill_rect(Rect2i(x0 + 1, 2, 3, 1), CYAN)
			if p >= 2:   # Rammsporn vorne unten
				for i in 6:
					img.fill_rect(Rect2i(26 + i, 46 + i, 12 - 2 * i, 1), hell if i < 2 else grau)
				img.set_pixel(31, 52, WEISS)
				img.set_pixel(32, 52, WEISS)
			if p >= 3:   # Raketenkapsel links am Kopf
				_kasten(img, Rect2i(10, 10, 8, 10), lila, dunkel)
				for q: Vector2i in [Vector2i(12, 12), Vector2i(15, 12), Vector2i(12, 16), Vector2i(15, 16)]:
					img.fill_rect(Rect2i(q, Vector2i(2, 2)), CYAN)
					img.set_pixel(q.x, q.y, WEISS)
		"karussell":
			_kasten(img, Rect2i(22, 2, 20, 4), lila, dunkel)   # Sattel
			img.fill_rect(Rect2i(23, 3, 18, 1), lila_hell)
			if p >= 3:   # Doppelsattel: zweiter, etwas höher dahinter
				_kasten(img, Rect2i(30, 0, 14, 3), lila, dunkel)
			if p >= 2:   # Projektor-Ring um den Kopf
				for i in 48:
					var a := TAU * i / 48.0
					var q := Vector2i(roundi(32.0 + cos(a) * 16.0), roundi(9.0 + sin(a) * 3.0))
					if q.y >= 0 and q.y < 64:
						img.set_pixel(q.x, q.y, CYAN if i % 6 != 0 else WEISS)
		"breitwalze":
			for x0: int in [2, 50]:   # breite Achse mit Naben
				_kasten(img, Rect2i(x0, 46, 12, 6), grau, dunkel)
				img.fill_rect(Rect2i(x0 + 1, 47, 10, 1), hell)
				if p >= 2:   # Profil-Zahnräder
					for i in range(0, 12, 2):
						img.set_pixel(x0 + i, 45, dunkel)
						img.set_pixel(x0 + i, 52, dunkel)
					img.fill_rect(Rect2i(x0 + 5, 48, 2, 2), Color("ffd34d"))
			if p >= 3:   # schwere Kanone oben
				_kasten(img, Rect2i(24, 1, 26, 6), Color("4a4e5c"), dunkel)
				img.fill_rect(Rect2i(25, 2, 24, 1), grau)
				img.fill_rect(Rect2i(48, 1, 3, 6), Color("ffd34d"))
	_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


## 8.12. (Paul: „Aufsätze anpassen“): Nebenpfad an eigener Stelle, damit er nicht über dem Hauptpfad liegt – Doppellauf
## als Seitenläufe rechts am Kopf, Holo-Reiter-Sockel als Ring um die Hüfte, Breitwalze als Achse unten. `p` = 1..2.
static func _neben_aufsatz(pfad: String, p: int) -> Texture2D:
	var key := "n|%s|%d" % [pfad, p]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var dunkel := Color("1a1424")
	var grau := Color("8a949f")
	var hell := Color("c8d0d8")
	match pfad:
		"kampfgestell":
			for y0: int in [20, 26]:   # zwei Seitenläufe rechts, nach vorn
				_kasten(img, Rect2i(46, y0, 12, 4), grau, dunkel)
				img.fill_rect(Rect2i(55, y0 + 1, 2, 2), CYAN)
			_kasten(img, Rect2i(44, 19, 4, 12), Color("4a4e5c"), dunkel)   # Halter
			if p >= 2:   # Rammsporn vorne unten
				for i in 5:
					img.fill_rect(Rect2i(27 + i, 47 + i, 10 - 2 * i, 1), hell if i < 2 else grau)
		"karussell":
			for i in 40:   # Reiter-Sockel als Ring um die Hüfte
				var a := TAU * i / 40.0
				var q := Vector2i(roundi(32.0 + cos(a) * 15.0), roundi(38.0 + sin(a) * 3.0))
				img.set_pixel(q.x, q.y, CYAN if i % 5 != 0 else WEISS)
			if p >= 2:
				_kasten(img, Rect2i(8, 30, 6, 6), Color("856391"), dunkel)   # Projektor seitlich
				img.fill_rect(Rect2i(10, 32, 2, 2), CYAN)
		"breitwalze":
			for x0: int in [4, 50]:
				_kasten(img, Rect2i(x0, 48, 10, 5), grau, dunkel)
				if p >= 2:
					img.fill_rect(Rect2i(x0 + 4, 49, 2, 2), Color("ffd34d"))
	_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


static func _kasten(img: Image, r: Rect2i, fuell: Color, rand: Color) -> void:
	img.fill_rect(r, rand)
	if r.size.x > 2 and r.size.y > 2:
		img.fill_rect(r.grow(-1), fuell)
