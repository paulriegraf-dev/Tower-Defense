class_name Effekte
extends Node2D
## Kurzlebige Schusslinien und geworfene Geschosse.

var _linien: Array = []   # [von, nach, farbe, restzeit]
var _wuerfe: Array = []   # [von, nach, vergangen, dauer, bei_einschlag, art, bild, verzoegerung, drehung]
var _wolken: Array = []   # [mitte, radius, restzeit, dauer]
var _spuren: Array = []   # [punkt, restzeit, dauer] – Spur eines Fahnenträgers
var _strahlen: Array = []  # [von, nach, farbe, restzeit, breite]
var _lanzen: Array = []    # 1.12. (E6 C): Lanzenstrahl [von, nach, restzeit, breite]
const LANZE_SEK := 0.3
var _braende: Array = []   # [mitte, radius, restzeit] – Brandfeld eines Plasmawerfers
var _gele: Array = []      # [mitte, radius, restzeit] – Plasmagel
var _warnungen: Array = []  # [mitte, restzeit] – hier landet gleich ein Wurf
var _bolzen: Array = []     # [von, nach, vergangen, radius] – Railgun-Schuss der Batterie (16.11.)
## Leuchtgeschoss mit Höhe (16.11.): [von, von_hoehe, nach, nach_hoehe, farbe, vergangen, dauer, dicke] – Höhen in
## Weltpixeln über dem Boden. In HD-2D zeichnet hd_ansicht.gd sie als leuchtende Sprites in 3D, sonst _draw hier.
var leucht: Array = []
const BOLZEN_FLUG := 0.16   # Sekunden vom Abschuss bis zum Einschlag
const BOLZEN_ZIEL := 0.5    # so lange steht das Zielkreuz am Einschlagort (vor und nach dem Einschlag)
const BATTERIE_FARBE := Color("7fe0ff")
const KALIBER_FARBE := Color("ffb46a")   # 10.12. (Paul): Batterie-Pfad Kaliber – schwere Ladung glüht orange
const NACHSCHLAG_FLUG := 0.14            # 10.12.: Feuerwalze – so lange fällt ein Nachschlag von oben
var bat_drohnen: Array = []   # 10.12.: [Bodenpunkt, Phase] – Spähdrohnen der Batterien (vom Spiel jedes Bild gesetzt)
var bat_furchen: Array = []   # 10.12.: [Punkt, Rest 0..1, Radius] – Furchen der Feuerwalze (vom Spiel jedes Bild gesetzt)
var _drohne_tex: Texture2D


func linie(von: Vector2, nach: Vector2, farbe: Color) -> void:
	_linien.append([von, nach, farbe, 0.08])


## Geschoss im Bogen; `bei_einschlag` wird aufgerufen, wenn es landet (immer nach `dauer` Sekunden).
## art: "stein" (Brocken, zerplatzt in Splitter), "einheit" (die geworfene Figur `typ` überschlägt sich, landet im Staub),
## "granate" (kleine Kugel des Rauchwerfers). `verzoegerung`: so lange bleibt das Geschoss noch im Schleuderarm
## (es fliegt dann schneller, die Landezeit bleibt gleich).
func wurf(von: Vector2, nach: Vector2, dauer: float, bei_einschlag: Callable, art: String = "stein", typ: String = "", verzoegerung: float = 0.0) -> void:
	var bild := {}
	if art == "einheit" and Werte.GEGNER.has(typ):
		var d := Werte.grafik_daten(Werte.GEGNER[typ])
		var zelle := float(d["zelle"])
		bild = {"tex": load(str(d["blatt"])), "quelle": Rect2(0, zelle, zelle, zelle), "massstab": float(d["massstab"]) * (0.85 if Werte.grafik_hd else 1.0)}
	elif art == "stein":
		bild = {"tex": stein_bild(), "quelle": Rect2(0, 0, 12, 12), "massstab": 2.0}
	elif art == "granate":
		bild = {"tex": granate_bild(), "quelle": Rect2(0, 0, 8, 8), "massstab": 2.0}
	var drehung := (1.0 if randf() < 0.5 else -1.0) * (7.0 if art == "einheit" else 9.0)
	_wuerfe.append([von, nach, 0.0, dauer, bei_einschlag, art, bild, minf(verzoegerung, dauer * 0.5), drehung])


## Lage eines Wurfs: [Boden unter dem Geschoss, Höhe in Bildpunkten, Drehwinkel, sichtbar]
func wurf_lage(w: Array) -> Array:
	var verz: float = w[7]
	var t: float = clampf((float(w[2]) - verz) / maxf(0.01, float(w[3]) - verz), 0.0, 1.0)
	var boden: Vector2 = (w[0] as Vector2).lerp(w[1], t)
	var weite: float = (w[0] as Vector2).distance_to(w[1])
	var hoehe := sin(t * PI) * clampf(weite * 0.35, 60.0, 150.0)
	return [boden, hoehe, float(w[2]) * float(w[8]), float(w[2]) >= verz]


func wuerfe() -> Array:
	return _wuerfe


static var _stein: ImageTexture
static var _granate: ImageTexture

## Gesteinsbrocken 12×12 (Pixel ×2), im Code gemalt – kein eigenes Bild nötig.
static func stein_bild() -> ImageTexture:
	if _stein == null:
		var muster := [
			"....aaaa....",
			"..aabbbbaa..",
			".abbccbbbba.",
			".abccccbbba.",
			"abbcccbbbbba",
			"abbbbbbbbdba",
			"abbbbbbbddba",
			"abbbdbbbddba",
			".abbddbbdda.",
			".aabbbbbdaa.",
			"..aaabbaaa..",
			"....aaaa....",
		]
		_stein = ImageTexture.create_from_image(_male(muster, {"a": Color("2a1d14"), "b": Color("7a5a3a"), "c": Color("b08a5a"), "d": Color("4e3a26")}))
	return _stein


static func granate_bild() -> ImageTexture:
	if _granate == null:
		var muster := ["..aaaa..", ".abbbba.", "abccbbba", "abcbbbba", "abbbbbba", "abbbbbda", ".abbdda.", "..aaaa.."]
		_granate = ImageTexture.create_from_image(_male(muster, {"a": Color("16191e"), "b": Color("4a525e"), "c": Color("9aa4b2"), "d": Color("2c323a")}))
	return _granate


static func _male(muster: Array, farben: Dictionary) -> Image:
	var bild := Image.create(muster[0].length(), muster.size(), false, Image.FORMAT_RGBA8)
	for y in muster.size():
		for x in (muster[y] as String).length():
			var c: String = muster[y][x]
			bild.set_pixel(x, y, farben.get(c, Color(0, 0, 0, 0)))
	return bild


## Einschlag: Staubring und Splitter (Stein) bzw. Staubwolke (Einheit); dazu ein kurzes Wackeln der Kamera.
var _splitter: Array = []   # [punkt, geschwindigkeit, vergangen, groesse]
var wackeln := 0.0          # Stärke der Erschütterung (Bildpunkte), klingt schnell ab – die Kameras lesen das
const SPLITTER_SEK := 0.5

func _einschlag(w: Array) -> void:
	var punkt: Vector2 = w[1]
	match str(w[5]):
		"stein":
			welle(punkt, Werte.ZELLE * 0.7, Color("c9a26b"), "staub", 0.45)
			for i in 9:
				var r := Vector2.RIGHT.rotated(TAU * i / 9.0 + randf() * 0.5) * randf_range(90.0, 170.0)
				_splitter.append([punkt, r + Vector2(0, -80), 0.0, randf_range(4.0, 8.0)])
			wackeln = maxf(wackeln, 3.0)
		"einheit":
			welle(punkt, Werte.ZELLE * 0.85, Color("d8bf94"), "staub", 0.55)
			if Werte.grafik_neu:
				fx("rauch", punkt + Vector2(0, 14), 0.16)
			wackeln = maxf(wackeln, 4.0)
		_:
			pass


## Kurzer Kreis für einen Flächentreffer.


## Rauchwolke: Truppen darin können nicht schießen.
func rauch(mitte: Vector2, radius: float, dauer: float) -> void:
	_wolken.append([mitte, radius, dauer, dauer])
	if Werte.grafik_neu:
		fx("rauch", mitte + Vector2(0, radius * 0.45), radius / 170.0)


## Löst die nächste Rauchwolke im Umkreis auf. Gibt ihre Mitte zurück (oder null).
func blase_rauch_weg(von: Vector2, weite: float) -> Variant:
	var beste := -1
	for i in _wolken.size():
		var d: float = (_wolken[i][0] as Vector2).distance_to(von)
		if d <= weite and (beste < 0 or d < (_wolken[beste][0] as Vector2).distance_to(von)):
			beste = i
	if beste < 0:
		return null
	var mitte: Vector2 = _wolken[beste][0]
	_wolken.remove_at(beste)
	_fx = _fx.filter(func(e): return not (e["n"] == "rauch" and (e["pos"] as Vector2).distance_to(mitte) < 160.0))
	return mitte


var schilde: Array = []    # [von, nach, anteil 0..1, aktiv, max. Leben] – Strahl zwischen zwei Erdwällen, vom Spiel jedes Bild gesetzt
var schild_vorschau: Array = []   # [von, nach, geht, Leben] beim Ziehen eines Schilds


## Energieschild als Strahl von Erdwall zu Erdwall (16.11.). In HD-2D steht er als 3D-Wand (hd_ansicht.gd);
## hier zeichnet die Karte ihn flach, dazu die Vorschau beim Ziehen.
func _zeichne_schilde() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if true:   # in HD-2D liegt das als Leuchtspur am Boden unter der 3D-Wand
		for s in schilde:
			# von Innenseite zu Innenseite der Erdwälle (sonst läge die Leuchtspur in HD-2D über den Blöcken)
			var richtung: Vector2 = ((s[1] as Vector2) - (s[0] as Vector2)).normalized() * Werte.ZELLE * 0.5
			var von: Vector2 = s[0] + richtung
			var nach: Vector2 = s[1] - richtung
			if not s[3]:
				draw_line(von, nach, Color(0.5, 0.9, 1.0, 0.25), 2.0)
				continue
			var puls := 0.75 + 0.25 * sin(t * 4.0)
			draw_line(von, nach, Color(0.35, 0.85, 1.0, 0.25 * puls), 18.0)
			draw_line(von, nach, Color(0.6, 0.95, 1.0, 0.9), 4.0)
			draw_line(von, von.lerp(nach, float(s[2])), Color(1, 1, 1, 0.85), 2.0)
	if schild_vorschau.is_empty():
		return
	var a: Vector2 = schild_vorschau[0]
	var b: Vector2 = schild_vorschau[1]
	var farbe := Color(0.45, 0.9, 1.0) if schild_vorschau[2] else Color(1.0, 0.4, 0.45)
	var h := Werte.ZELLE * 0.5
	draw_rect(Rect2(a - Vector2(h, h), Vector2(h, h) * 2.0), farbe, false, 3.0)
	if a != b:
		draw_line(a, b, Color(farbe, 0.35 + 0.15 * sin(t * 6.0)), 14.0)
		draw_line(a, b, farbe, 3.0)
		draw_rect(Rect2(b - Vector2(h, h), Vector2(h, h) * 2.0), farbe, false, 3.0)


func im_rauch(punkt: Vector2) -> bool:
	for w in _wolken:
		if (w[0] as Vector2).distance_to(punkt) <= w[1]:
			return true
	return false


## Supporttürme (16.11.): sich ausbreitende Wellen am Boden. art: "heil" (grüner Ring mit Schein), "funk" (dünne
## Funkwelle, läuft ständig), "frost" (Eisring mit Nebelflocken). Dazu kleine Plus-Zeichen über geheilten Truppen.
var _ringe: Array = []   # [mitte, radius, farbe, vergangen, dauer, art]
var _pluse: Array = []   # [punkt, vergangen, farbe]
const PLUS_SEK := 0.9

func welle(mitte: Vector2, radius: float, farbe: Color, art: String, dauer: float = 0.8) -> void:
	if NEU_ART.has(art):
		if not Werte.grafik_neu:
			art = NEU_ART[art]   # klassische Grafik: die alte Welle
		else:
			_obergrenze(art)
	_ringe.append([mitte, radius, farbe, 0.0, dauer, art])


func plus(punkt: Vector2, farbe: Color) -> void:
	_pluse.append([punkt, 0.0, farbe])


func _zeichne_ringe() -> void:
	for r in _ringe:
		var k: float = r[3] / r[4]
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		var m: Vector2 = r[0]
		var weite: float = r[1] * e
		var f: Color = r[2]
		match str(r[5]):
			"heil":
				draw_circle(m, weite, Color(f, 0.16 * (1.0 - k)))
				draw_arc(m, weite, 0.0, TAU, 48, Color(f, 0.95 * (1.0 - k)), 8.0)
				draw_arc(m, weite * 0.8, 0.0, TAU, 40, Color(f, 0.45 * (1.0 - k)), 4.0)
			"funk", "funkturm":
				var a := 0.85 * (1.0 - k) * minf(1.0, k * 6.0)
				if str(r[5]) == "funkturm":
					a *= FUNK_DECKKRAFT   # 02.12. (Paul): Funkturm-Welle gedämpft (die Ego-/Brakk-Funkwellen bleiben)
				draw_arc(m, weite, 0.0, TAU, 48, Color(f, a), 4.0)
				for i in 16:   # gestrichelt wie ein Funksignal
					var w := TAU * i / 16.0 + k * 0.6
					draw_arc(m, weite + 9.0, w, w + 0.18, 3, Color(f, a * 0.8), 4.0)
			"frost":
				# 17.11.: klarer Frostpuls – eine scharfe Eiskante läuft bis an die Reichweite, darauf acht Eiskristalle,
				# innen nur ein Hauch (statt vieler Nebelflocken)
				var a := 1.0 - k
				draw_circle(m, weite, Color(0.7, 0.9, 1.0, 0.16 * a))
				draw_arc(m, weite, 0.0, TAU, 64, Color(0.05, 0.12, 0.2, 0.55 * a), 10.0)
				draw_arc(m, weite, 0.0, TAU, 64, Color(f.lerp(Color("bfefff"), 0.5), 0.95 * a), 5.0)
				for i in 8:
					var w := TAU * float(i) / 8.0 + k * 0.5
					var p := (m + Vector2.RIGHT.rotated(w) * weite).round()
					var g := 8.0 + 4.0 * (1.0 - k)
					var c := Color(0.92, 0.99, 1.0, a)
					draw_rect(Rect2(p - Vector2(2, g), Vector2(4, g * 2.0)), c)
					draw_rect(Rect2(p - Vector2(g, 2), Vector2(g * 2.0, 4)), c)
					draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(0.6, 0.9, 1.0, a))
			"frostpuls":
				_zeichne_frostpuls(m, weite, k, float(r[3]))
			"schockfrost":
				_zeichne_schockfrost(m, float(r[1]), k)
			"funkpuls":
				_zeichne_funkpuls(m, weite, k, r)
			"heilaura":
				_zeichne_heilaura(m, float(r[1]), k)
			"heilfuss":
				_zeichne_heilfuss(m, float(r[1]), k)
			"lazarett":
				_zeichne_lazarett(m, float(r[1]), k)
			"funken":
				_zeichne_funken(m, float(r[1]), float(r[3]), float(r[6]))
			"splitter":
				_zeichne_splitter(m, float(r[1]), k, r)
			"druckring":
				_zeichne_druckring(m, weite, k)
			"staub":
				draw_arc(m, weite, 0.0, TAU, 32, Color(f, 0.7 * (1.0 - k)), 6.0)
				for i in 12:
					var w := TAU * i / 12.0
					var p := m + Vector2(cos(w), sin(w) * 0.6) * weite * 1.1
					var g := 10.0 * (1.0 - k) + 4.0
					draw_rect(Rect2(p - Vector2(g, g) / 2.0, Vector2(g, g)), Color(f, 0.5 * (1.0 - k)))
			"batterie":
				# Lichtscheibe und Druckring genau in Trefferweite, dazu nach außen fliegende Funken
				draw_circle(m, weite, Color(f, 0.28 * (1.0 - k)))
				draw_arc(m, weite, 0.0, TAU, 48, Color(f, 1.0 - k), 7.0)
				draw_arc(m, weite * 0.7, 0.0, TAU, 40, Color(Color.WHITE, 0.6 * (1.0 - k)), 3.0)
				for i in 14:
					var zufall := fposmod(sin(float(i) * 12.9898 + m.x * 0.013) * 43758.5, 1.0)
					var w := TAU * (float(i) + zufall * 0.6) / 14.0
					var p: Vector2 = m + Vector2.RIGHT.rotated(w) * float(r[1]) * (0.3 + 0.9 * e) * (0.8 + 0.3 * zufall)
					var g := 7.0 * (1.0 - k) + 2.0
					draw_rect(Rect2(p - Vector2(g, g) / 2.0, Vector2(g, g)), Color(Color.WHITE if i % 3 == 0 else f, 0.9 * (1.0 - k)))
			_:
				draw_arc(m, weite, 0.0, TAU, 48, Color(f, 1.0 - k), 3.0)
	for p in _pluse:
		if (p as Array).size() > 3:
			_zeichne_heilplus(p)   # Block E3
			continue
		var k: float = p[1] / PLUS_SEK
		var o: Vector2 = (p[0] as Vector2) + Vector2(0, -30 - 26.0 * k)
		var c := Color(p[2], 1.0 - k * k)
		draw_rect(Rect2(o + Vector2(-3, -10), Vector2(6, 20)), c)
		draw_rect(Rect2(o + Vector2(-10, -3), Vector2(20, 6)), c)


# ------------------------------------------------------------ Block E (1.12.): Turm-Effekte ohne PixelLab
## Neue Grafik: Wellen der Supporttürme als Pixelringe in der Palette (STIL.md: Rampen, 1 px Kontur #150520), alles auf
## dem Effektraster RASTER (4 Weltpixel = 2 Sprite-Pixel wie Flammenteppich und Figuren). Die neuen Arten gibt es nur in
## der neuen Grafik, klassisch fallen sie auf die alte Welle zurück (NEU_ART). Jede neue Art hat eine Obergrenze
## gleichzeitiger Wellen (WELLE_MAX); kommt eine dazu, fällt die älteste weg.
const NEU_ART := {"frostpuls": "frost", "schockfrost": "frost", "funkpuls": "funkturm", "heilaura": "heil", "heilfuss": "heil"}
const WELLE_MAX := {"frostpuls": 6, "schockfrost": 3, "funkpuls": 12, "heilaura": 6, "heilfuss": 24, "lazarett": 4, "funken": 16, "splitter": 24, "druckring": 6}
const RASTER := 4.0
const KONTUR := Color("150520")
const EIS := [Color("3f7c86"), Color("74b3bb"), Color("70d0da"), Color("e5e8e7")]   # Eisblau: dunkel → hell
const EISREST_MAX := 40      # Eisreste unter gebremsten Gegnern, höchstens so viele je Bild
const PLATTEN_MAX := 30      # Eisplatten des Schockfrosts gleichzeitig
const FUSS := Vector2(0, 10) # Bodenpunkt unter einem Gegner (wie seine Bodenringe)

var _platten: Array = []     # Schockfrost: [Gegner, Restzeit, Dauer]


func _obergrenze(art: String) -> void:
	var gleich: Array = _ringe.filter(func(r): return str(r[5]) == art)
	if gleich.size() < int(WELLE_MAX.get(art, 999)):
		return
	var aeltester: Array = gleich[0]
	for r: Array in gleich:
		if float(r[3]) > float(aeltester[3]):
			aeltester = r
	_ringe.erase(aeltester)


## Schockfrost (Frost Stufe 3): kurzer weißer Blitz über dem Umkreis, unter jedem eingefrorenen Gegner eine Eisplatte,
## die nach `sek` Sekunden zerspringt. Klassisch wie bisher der weiße Frostring.
func schockfrost(mitte: Vector2, weite: float, getroffen: Array, sek: float) -> void:
	welle(mitte, weite, Color.WHITE, "schockfrost", 0.5)
	if not Werte.grafik_neu:
		return
	for g in getroffen:
		_platten = _platten.filter(func(p): return p[0] != g)
		if _platten.size() >= PLATTEN_MAX:
			_platten.pop_front()
		_platten.append([g, sek, sek])


## Fläche zwischen zwei Kreisen auf dem Raster `px`, zeilenweise als Streifen (wenige Rechtecke, pixelgenauer Rand).
## r_innen 0 = volle Scheibe. jede > 1: nur jede so-vielte Zeile (Scanlines).
func _ring_streifen(ci: CanvasItem, m: Vector2, r_innen: float, r_aussen: float, px: float, farbe: Color, jede: int = 1) -> void:
	if r_aussen <= 0.0 or farbe.a <= 0.0:
		return
	var y := floorf((m.y - r_aussen) / px) * px
	while y <= m.y + r_aussen:
		var dy := absf(y + px * 0.5 - m.y)
		if dy <= r_aussen and posmod(int(roundf(y / px)), jede) == 0:
			var xa := sqrt(r_aussen * r_aussen - dy * dy)
			var l0 := roundf((m.x - xa) / px) * px
			var r1 := roundf((m.x + xa) / px) * px
			if dy >= r_innen:
				if r1 > l0:
					ci.draw_rect(Rect2(l0, y, r1 - l0, px), farbe)
			else:
				var xi := sqrt(r_innen * r_innen - dy * dy)
				var l1 := roundf((m.x - xi) / px) * px
				var r0 := roundf((m.x + xi) / px) * px
				if l1 > l0:
					ci.draw_rect(Rect2(l0, y, l1 - l0, px), farbe)
				if r1 > r0:
					ci.draw_rect(Rect2(r0, y, r1 - r0, px), farbe)
		y += px


## Kleine Pixel-Glyphe (Zeichenreihen, Buchstabe -> Farbe) mit 1 Sprite-Pixel Kontur rundum, mittig auf `mitte`.
func _glyphe_px(ci: CanvasItem, mitte: Vector2, reihen: Array, farben: Dictionary, px: float, a: float) -> void:
	var h := reihen.size()
	var w := str(reihen[0]).length()
	var o := (mitte - Vector2(w, h) * px * 0.5).snapped(Vector2(2, 2))
	var k := Color(KONTUR, a * a * 0.85)   # Kontur blendet schneller aus, sonst bleibt beim Verblassen ein dunkler Fleck
	for y in h:
		var r := str(reihen[y])
		for x in w:
			if r[x] != ".":
				ci.draw_rect(Rect2(o + Vector2(x, y) * px - Vector2(2, 2), Vector2(px + 4.0, px + 4.0)), k)
	for y in h:
		var r := str(reihen[y])
		for x in w:
			if r[x] != ".":
				ci.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), Color(farben[r[x]], a))


const KRISTALL := ["..b..", ".bba.", "bbaac", ".aac.", "..c.."]   # Eisraute, Licht oben links (kein Plus: das gehört dem Heilen)

## Frostpuls (neue Grafik): ein Ring aus Eispixeln läuft bis an die Reichweite – dunkle Kontur außen, helle Eiskante,
## dahinter ein Eisband, das zur Mitte in einzelne Reifpixel zerfällt; auf der Kante acht Kristalle. Gegen Ende wird
## er dünner und verblasst.
func _zeichne_frostpuls(m: Vector2, weite: float, k: float, alter: float) -> void:
	var px := RASTER
	m = m.snapped(Vector2(px, px))
	var a := 1.0 if k < 0.55 else clampf(1.0 - (k - 0.55) / 0.45, 0.0, 1.0)
	a *= 0.8   # 02.12. (Paul): Frostpuls ein wenig zurückgenommen
	var band := roundf(lerpf(3.0, 1.0, k)) * px
	_ring_streifen(self, m, weite, weite + px, px, Color(KONTUR, 0.6 * a))
	_ring_streifen(self, m, weite - px, weite, px, Color(EIS[3], a))
	_ring_streifen(self, m, weite - px - band, weite - px, px, Color(EIS[2], 0.9 * a))
	_ring_streifen(self, m, weite - 2.0 * px - band, weite - px - band, px, Color(EIS[1], 0.55 * a))
	# Reif hinter der Kante: einzelne Pixel, die zur Mitte seltener werden (12 Bilder je Sekunde, kein Gleiten)
	var takt := floorf(alter * 12.0)
	var n := int(TAU * weite / (px * 3.0))
	for i in n:
		var z := _rausch(float(i), takt * 0.37 + m.x * 0.01)
		if z > 0.55:
			continue
		var tief := weite - px * (3.0 + floorf(z * 10.0))
		if tief <= 0.0:
			continue
		var p := (m + Vector2.RIGHT.rotated(TAU * float(i) / float(n)) * tief).snapped(Vector2(px, px))
		draw_rect(Rect2(p, Vector2(px, px)), Color(EIS[0] if z > 0.3 else EIS[1], 0.85 * a))
	var farben := {"a": EIS[2], "b": EIS[3], "c": EIS[0]}
	for i in 8:
		var w := TAU * float(i) / 8.0 + k * 0.4
		_glyphe_px(self, m + Vector2.RIGHT.rotated(w) * (weite - px * 0.5), KRISTALL, farben, 2.0, a)


## Schockfrost (neue Grafik): weißer Blitz über den ganzen Umkreis (pixelige Scheibe, 0,12 s), dann ein heller Rand,
## der schnell verglimmt. Die Eisplatten unter den Gegnern zeichnet _male_boden.
func _zeichne_schockfrost(m: Vector2, weite: float, k: float) -> void:
	var px := RASTER * 2.0
	m = m.snapped(Vector2(px, px))
	var t := k * 0.5
	if t < 0.12:
		var a := 1.0 - t / 0.12
		_ring_streifen(self, m, 0.0, weite, px, Color(Color.WHITE, 0.55 * a))
		_ring_streifen(self, m, weite - px * 0.5, weite + px * 0.5, px * 0.5, Color(EIS[3], a))
	else:
		var a := 1.0 - (t - 0.12) / 0.38
		_ring_streifen(self, m, weite - RASTER, weite, RASTER, Color(EIS[3], 0.8 * a))
		_ring_streifen(self, m, weite, weite + RASTER, RASTER, Color(KONTUR, 0.5 * a))


const VIOLETT := [Color("28153e"), Color("4a3150"), Color("644170"), Color("856391"), Color("b08fb0")]   # Technoclan, dunkel → hell
const LICHT := Color("e5e8e7")
const LINSE := Color("70d0da")       # Cyan = Energie/Linsen (Peilsender-Visier)
const FUNK_STELLUNGEN_MAX := 16      # Stellungen, die ein Funkpuls aufleuchten lässt

## Funkturm (neue Grafik): der Puls als violetter Pixelring mit Scanlines dahinter und einer Abtastzeile, die einmal
## über die Scheibe läuft. Erreicht die Kante eine Stellung im Umkreis (`stellungen`: ihre Mitten), leuchtet deren
## Rahmen kurz auf; mit Peilsender (`peil`) in Cyan mit einem Visier-Aufblitzen. `hell` (Verstärker): alles eine
## Rampenstufe heller. Klassisch wie bisher die dünne Funkwelle in der Turmfarbe.
const FUNK_DECKKRAFT := 0.55   # 02.12.: Funkwelle der neuen Grafik gedämpft

func funkpuls(mitte: Vector2, radius: float, farbe: Color, stellungen: Array, peil: bool, hell: bool) -> void:
	welle(mitte, radius, farbe, "funkpuls", 1.5)
	if Werte.grafik_neu:
		(_ringe[-1] as Array).append_array([stellungen.slice(0, FUNK_STELLUNGEN_MAX), peil, hell])


func _zeichne_funkpuls(m: Vector2, weite: float, k: float, r: Array) -> void:
	var px := RASTER
	m = m.snapped(Vector2(px, px))
	var stellungen: Array = r[6] if r.size() > 8 else []
	var peil: bool = r.size() > 8 and bool(r[7])
	var hell: bool = r.size() > 8 and bool(r[8])
	var a := minf(1.0, k * 8.0) * (1.0 if k < 0.6 else clampf(1.0 - (k - 0.6) / 0.4, 0.0, 1.0))
	a *= FUNK_DECKKRAFT   # 02.12. (Paul): die Welle war zu dominant
	var kante: Color = LICHT if hell else VIOLETT[4]
	var band: Color = VIOLETT[4] if hell else VIOLETT[3]
	var scan: Color = VIOLETT[4] if hell else VIOLETT[3]
	var stark := 1.0 if hell else 0.9
	_ring_streifen(self, m, weite, weite + px, px, Color(KONTUR, 0.6 * a))
	_ring_streifen(self, m, weite - px, weite, px, Color(kante, stark * a))
	_ring_streifen(self, m, weite - 2.0 * px, weite - px, px, Color(band, 0.95 * stark * a))
	_ring_streifen(self, m, weite - 6.0 * px, weite - 2.0 * px, px, Color(scan, 0.6 * stark * a), 2)
	# 02.12. (Paul): die Abtastzeile über die ganze Scheibe ist weg – nur noch der Ring läuft bis an die Reichweite
	for st: Vector2 in stellungen:
		var d := m.distance_to(st)
		var z := float(Werte.ZELLE)
		var i := clampf(1.0 - (d - weite) / (0.3 * z), 0.0, 1.0) if weite < d else clampf(1.0 - (weite - d) / (0.8 * z), 0.0, 1.0)
		if i > 0.03:
			_stellung_aufleuchten(st, i, peil, hell)


## Rahmen einer Stellung: vier Eckwinkel (2 Sprite-Pixel stark, Kontur), Ecke hell. Peilsender: Cyan und quer ein
## Visierschlitz mit wanderndem Glanz.
func _stellung_aufleuchten(mitte: Vector2, i: float, peil: bool, hell: bool) -> void:
	var c := mitte.snapped(Vector2(2, 2))
	var h := Werte.ZELLE * 0.5 - 6.0
	var arm := 12.0
	var dick := 4.0
	var farbe: Color = LINSE if peil else (LICHT if hell else VIOLETT[4])
	var k := Color(KONTUR, i * i * 0.85)
	var stuecke: Array = []   # Rect2 der Winkel
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var ecke := c + Vector2(sx * h, sy * h)
			stuecke.append(Rect2(Vector2(minf(ecke.x, ecke.x - sx * arm), ecke.y - (dick if sy > 0 else 0.0)), Vector2(arm, dick)))
			stuecke.append(Rect2(Vector2(ecke.x - (dick if sx > 0 else 0.0), minf(ecke.y, ecke.y - sy * arm)), Vector2(dick, arm)))
	for q: Rect2 in stuecke:
		draw_rect(q.grow(2.0), k)
	for q: Rect2 in stuecke:
		draw_rect(q, Color(farbe, i))
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var ecke := c + Vector2(sx * h, sy * h)
			draw_rect(Rect2(ecke - Vector2(dick if sx > 0 else 0.0, dick if sy > 0 else 0.0), Vector2(dick, dick)), Color(LICHT, i))
	if peil:
		var breite := 28.0
		var o := c + Vector2(-breite * 0.5, -10.0)
		draw_rect(Rect2(o - Vector2(2, 2), Vector2(breite + 4.0, 8.0)), k)
		draw_rect(Rect2(o, Vector2(breite, 4.0)), Color(LINSE, i))
		var glanz := snappedf((1.0 - i) * (breite - 6.0), 2.0)
		draw_rect(Rect2(o + Vector2(glanz, 0), Vector2(6.0, 4.0)), Color(LICHT, i))


const HEIL := Color("257c4e")        # Signal-Grün: nur Heilung, immer mit Kreuz
const FUNKE := [Color("e5e8e7"), Color("e3d4b6"), Color("c87743")]   # Schweißfunken: weiß → beige → orange
const KREUZ := ["..ggg..", "..gwg..", "gggwggg", "gwwwwwg", "gggwggg", "..gwg..", "..ggg.."]
const PLUS_MAX := 24                 # Plus-Zeichen gleichzeitig (neue Grafik)
var _funken_nr := 0

## Heilturm (neue Grafik): Plus über einer geheilten Truppe als 3×5-Glyphe wie die Stufenzeichen
## (StufenZeichen.ZIFFERN["+"]), grün mit hellem Kern. Klassisch das bisherige Plus.
func heilplus(punkt: Vector2, farbe: Color) -> void:
	if not Werte.grafik_neu:
		plus(punkt, farbe)
		return
	var neue := 0
	for p: Array in _pluse:
		if p.size() > 3:
			neue += 1
	if neue >= PLUS_MAX:
		for i in _pluse.size():
			if (_pluse[i] as Array).size() > 3:
				_pluse.remove_at(i)
				break
	_pluse.append([punkt, 0.0, farbe, true])


func _zeichne_heilplus(p: Array) -> void:
	var k: float = p[1] / PLUS_SEK
	var o: Vector2 = (p[0] as Vector2) + Vector2(0, -34 - 24.0 * k)
	var a := minf(1.0, k * 10.0) * (1.0 - k * k)
	var reihen: Array = []
	for r: String in StufenZeichen.ZIFFERN["+"]:
		reihen.append(r)
	reihen[2] = "#w#"   # heller Kern
	_glyphe_px(self, o, reihen, {"#": HEIL, "w": LICHT}, 4.0, a)


## Feldlazarett (neue Grafik): Aufsteh-Blitz – Lichtsäule vom Boden, grüner Bodenkreis, darüber ein Kreuz.
## Klassisch wie bisher die Fläche in der Turmfarbe.
func aufstehen(punkt: Vector2, farbe: Color) -> void:
	if not Werte.grafik_neu:
		flaeche(punkt, Werte.ZELLE * 0.6, farbe)
		return
	_obergrenze("lazarett")
	_ringe.append([punkt, Werte.ZELLE * 0.6, farbe, 0.0, 0.7, "lazarett"])


## Instandsetzung (neue Grafik): Schweißfunken am Turm, solange er repariert wird; `menge` 1 = kleiner Stoß.
## Klassisch nichts (die Fläche beim Abschluss bleibt in turmfeuer).
func funken(punkt: Vector2, menge: float = 1.0) -> void:
	if not Werte.grafik_neu:
		return
	_obergrenze("funken")
	_funken_nr += 1
	_ringe.append([punkt, menge, Color.WHITE, 0.0, 0.55, "funken", float(_funken_nr % 997)])


## Heil-Aura (neue Grafik): weiche grüne Pixelwolke aus durchscheinenden Ballen, die sich bis an die Reichweite
## ausbreitet, in der Mitte ein Kreuz mit hellem Kern.
func _zeichne_heilaura(m: Vector2, radius: float, k: float) -> void:
	var px := RASTER
	m = m.snapped(Vector2(px, px))
	var e := 1.0 - (1.0 - k) * (1.0 - k)
	var a := minf(1.0, k * 6.0) * (1.0 - k)
	var z := float(Werte.ZELLE)
	for i in 10:
		var w := TAU * float(i) / 10.0 + _rausch(float(i), m.x) * 0.6
		var abstand := radius * e * (0.3 + 0.55 * _rausch(float(i) + 3.0, m.y))
		var p := (m + Vector2.RIGHT.rotated(w) * abstand + Vector2(0, -10.0 * k)).snapped(Vector2(px, px))
		var r := z * (0.35 + 0.2 * _rausch(float(i) + 7.0, m.x + m.y)) * (0.6 + 0.4 * e)
		_ring_streifen(self, p, 0.0, r, px, Color(HEIL, 0.26 * a))
		_ring_streifen(self, p + Vector2(-px, -px) * 2.0, 0.0, r * 0.5, px, Color(LICHT, 0.12 * a))
	_ring_streifen(self, m, radius * e - 2.0 * px, radius * e - px, px, Color(HEIL, 0.7 * a))
	_ring_streifen(self, m, radius * e - px, radius * e, px, Color(LICHT, 0.45 * a))
	var ka := minf(1.0, k * 10.0) * (1.0 if k < 0.6 else (1.0 - k) / 0.4)
	_glyphe_px(self, m + Vector2(0, -26.0 - 8.0 * k), KREUZ, {"g": HEIL, "w": LICHT}, 4.0, ka)


## 02.12. (Paul): Heilung direkt an der Truppe – ein kleiner grüner Pixelring am Fuß, der sich kurz öffnet und verblasst.
func _zeichne_heilfuss(m: Vector2, radius: float, k: float) -> void:
	var px := RASTER
	m = (m + Vector2(0, 10)).snapped(Vector2(px, px))
	var e := 1.0 - (1.0 - k) * (1.0 - k)
	var a := minf(1.0, k * 8.0) * (1.0 - k)
	var r := maxf(2.0 * px, radius * (0.5 + 0.5 * e))
	_ring_streifen(self, m, 0.0, r - px, px, Color(HEIL, 0.18 * a))
	_ring_streifen(self, m, r - px, r, px, Color(LICHT, 0.7 * a))


func _zeichne_lazarett(m: Vector2, radius: float, k: float) -> void:
	var px := RASTER
	m = m.snapped(Vector2(px, px))
	var a := 1.0 - k
	var e := 1.0 - (1.0 - k) * (1.0 - k)
	_ring_streifen(self, m + Vector2(0, 10), 0.0, radius * e, px, Color(HEIL, 0.35 * a))
	_ring_streifen(self, m + Vector2(0, 10), radius * e - px, radius * e, px, Color(LICHT, 0.8 * a))
	# Lichtsäule: breit und weiß, wird schmal und grün
	var b := snappedf(lerpf(20.0, 4.0, e), 4.0)
	var h := 84.0 * minf(1.0, k * 5.0)
	draw_rect(Rect2(m.x - b * 0.5 - 4.0, m.y + 10.0 - h, b + 8.0, h), Color(HEIL, 0.6 * a))
	draw_rect(Rect2(m.x - b * 0.5, m.y + 10.0 - h, b, h), Color(LICHT, 0.9 * a))
	_glyphe_px(self, m + Vector2(0, -50.0 - 16.0 * e), KREUZ, {"g": HEIL, "w": LICHT}, 4.0, minf(1.0, k * 8.0) * a)


func _zeichne_funken(m: Vector2, menge: float, alter: float, saat: float) -> void:
	var n := int(10.0 * menge)
	m += Vector2(0, -12)   # am Turmkörper, nicht am Fuß
	for i in n:
		var z1 := _rausch(float(i), saat)
		var z2 := _rausch(float(i) + 11.0, saat)
		var leben := 0.25 + 0.3 * z1
		var t := alter - 0.04 * z2   # nicht alle auf einmal
		if t < 0.0 or t > leben:
			continue
		var w := -PI * 0.5 + (z1 - 0.5) * 2.6
		var v := (80.0 + 150.0 * z2) * sqrt(menge)
		var p := m + Vector2(0, -16) + Vector2.RIGHT.rotated(w) * v * t + Vector2(0, 320.0 * t * t)
		var q := m + Vector2(0, -16) + Vector2.RIGHT.rotated(w) * v * maxf(0.0, t - 0.03) + Vector2(0, 320.0 * maxf(0.0, t - 0.03) * maxf(0.0, t - 0.03))
		var s := t / leben
		var c: Color = FUNKE[0] if s < 0.3 else (FUNKE[1] if s < 0.65 else FUNKE[2])
		draw_rect(Rect2(q.snapped(Vector2(2, 2)) - Vector2(2, 2), Vector2(4, 4)), Color(FUNKE[2], 0.85))
		draw_rect(Rect2(p.snapped(Vector2(2, 2)) - Vector2(2, 2), Vector2(4, 4)), c)
		if s < 0.25:   # weißglühend: ein Pixel Schein ringsum
			draw_rect(Rect2(p.snapped(Vector2(2, 2)) - Vector2(4, 4), Vector2(8, 8)), Color(FUNKE[1], 0.35))


## Geschützturm (neue Grafik, Block E6): kleiner Splitterring am Treffer – ein dünner Ring in der Turmfarbe läuft
## auf ~22 Pixel auf, acht Splitter fliegen nach außen. Nur aus turmfeuer._turm_schuss (neue Grafik).
func splitter(punkt: Vector2, art: String) -> void:
	_obergrenze("splitter")
	_funken_nr += 1
	_ringe.append([punkt, 22.0, Color.WHITE, 0.0, 0.28, "splitter", float(_funken_nr % 997), art])


func _zeichne_splitter(m: Vector2, radius: float, k: float, r: Array) -> void:
	var t: Array = turm_toene(str(r[7]) if r.size() > 7 else "geschuetz")
	var hell := Color(str(t[2]))
	var mitte := Color(str(t[1]))
	var e := 1.0 - (1.0 - k) * (1.0 - k)
	var a := 1.0 - k
	m = m.snapped(Vector2(2, 2))
	if k < 0.6:
		KuppelWaben._ring(self, m, maxf(4.0, radius * e), Color(hell, a))
	var saat := float(r[6])
	for i in 8:
		var w := TAU * (float(i) + _rausch(float(i), saat) * 0.6) / 8.0
		var p := (m + Vector2.from_angle(w) * radius * (0.4 + 1.1 * e) * (0.7 + 0.5 * _rausch(float(i) + 5.0, saat))).snapped(Vector2(2, 2))
		var gr := 4.0 if k < 0.4 else 2.0
		draw_rect(Rect2(p - Vector2(gr, gr) * 0.5 - Vector2(1, 1), Vector2(gr + 2.0, gr + 2.0)), Color(KONTUR, a * a * 0.8))
		draw_rect(Rect2(p - Vector2(gr, gr) * 0.5, Vector2(gr, gr)), Color(hell if i % 2 == 0 else mitte, a))


## Batterie (neue Grafik, Block E6): Druckring – heller Ring mit dunklem Saum läuft über den Wirkungsradius hinaus.
func _zeichne_druckring(m: Vector2, weite: float, k: float) -> void:
	var a := 1.0 - k
	m = m.snapped(Vector2(RASTER, RASTER))
	_ring_streifen(self, m, weite, weite + RASTER, RASTER, Color(KONTUR, 0.5 * a))
	_ring_streifen(self, m, weite - RASTER, weite, RASTER, Color(LICHT, 0.85 * a))
	_ring_streifen(self, m, weite - 3.0 * RASTER, weite - RASTER, RASTER, Color(Color("b4905c"), 0.45 * a))


const KUPFER := [Color("573626"), Color("7b5034"), Color("a17045"), Color("d2a866")]   # Myriaden-Kupfer: dunkel → hell
const SPUR_MAX := 60                 # Spurpunkte, die gezeichnet werden (die neuesten)
const SCHWEIF_MAX := 40              # Gegner mit Kupfer-Schweif gleichzeitig
const SCHWEIF_LAENGE := 5
var _schweife := {}                  # Gegner-ID -> letzte Bodenpunkte (alt → neu)

## Fahnenträger (neue Grafik, Bodenebene): Kupfer-Spur mit Glutpunkten. Der Bonus-Umkreis (FAHNE_SPUR_RADIUS) als
## lockerer Kupferstaub, der mit der Spur ausdünnt (je Rasterpunkt zählt der frischeste Spurpunkt, nichts stapelt sich),
## darin die Spur selbst: Kern hell → dunkel und schmaler über FAHNE_SPUR_SEK, darauf flackernde Glut.
## Gegner im Fahnen-Bonus ziehen einen kleinen Kupfer-Schweif hinter sich her.
func _male_fahnenspur() -> void:
	var b := _boden
	var punkte: Array = _spuren.slice(maxi(0, _spuren.size() - SPUR_MAX))
	if not punkte.is_empty():
		var staub := 16.0
		var r := Werte.FAHNE_SPUR_RADIUS * Werte.ZELLE
		var feld := {}   # Rasterpunkt -> frischester Anteil
		for s: Array in punkte:
			var p: Vector2 = s[0] + FUSS
			var anteil := clampf(float(s[1]) / float(s[2]), 0.0, 1.0)
			var y0 := floorf((p.y - r) / staub)
			var y1 := floorf((p.y + r) / staub)
			for gy in range(int(y0), int(y1) + 1):
				var dy := gy * staub - p.y
				var xa := sqrt(maxf(0.0, r * r - dy * dy))
				for gx in range(int(floorf((p.x - xa) / staub)), int(floorf((p.x + xa) / staub)) + 1):
					var key := Vector2i(gx, gy)
					if anteil > float(feld.get(key, -1.0)):
						feld[key] = anteil
		for key: Vector2i in feld:
			var z := _rausch(float(key.x), float(key.y))
			var anteil: float = feld[key]
			if z < 0.35 * anteil:   # dünnt mit der Zeit aus
				var o := Vector2(key) * staub + Vector2(fposmod(z * 97.0, 2.0) * 4.0, fposmod(z * 53.0, 2.0) * 4.0)
				b.draw_rect(Rect2(o, Vector2(4, 4)), KUPFER[1] if z > 0.15 * anteil else KUPFER[2])
		# Spur: älteste zuerst, die frischen liegen oben; jeder Punkt wird mit seinem Vorgänger desselben Trägers
		# (0,2 s älter, nah) zu einem Band verbunden. Erst alle Ränder, dann alle Kerne (sonst schneiden Ränder ins Band).
		var takt := floorf(Time.get_ticks_msec() / 125.0)
		for lage in 2:
			for i in punkte.size():
				var s: Array = punkte[i]
				var p: Vector2 = (s[0] + FUSS).snapped(Vector2(RASTER, RASTER))
				var anteil := clampf(float(s[1]) / float(s[2]), 0.0, 1.0)
				var stufe := clampi(int(anteil * 3.0), 0, 2)   # a17045 frisch → 7b5034 → 573626
				var breite := RASTER * (1.0 + roundf(anteil))
				var vor := p
				for j in range(i - 1, maxi(-1, i - 6), -1):
					var v: Array = punkte[j]
					if absf(float(v[1]) - float(s[1]) - 0.2) < 0.08 and (v[0] as Vector2).distance_to(s[0]) < 64.0:
						vor = (v[0] + FUSS).snapped(Vector2(RASTER, RASTER))
						break
				var schritte := maxi(1, int(ceilf(p.distance_to(vor) / (RASTER * 2.0))))
				for n in schritte:
					var q := vor.lerp(p, float(n + 1) / float(schritte)).snapped(Vector2(RASTER, RASTER))
					if lage == 0:
						_ring_streifen(b, q, 0.0, breite + RASTER, RASTER, Color(KUPFER[0], minf(1.0, anteil * 3.0)))
					else:
						_ring_streifen(b, q, 0.0, breite, RASTER, KUPFER[stufe])
		for s: Array in punkte:
			var p: Vector2 = (s[0] + FUSS).snapped(Vector2(RASTER, RASTER))
			var anteil := clampf(float(s[1]) / float(s[2]), 0.0, 1.0)
			var z := _rausch(p.x * 0.1, p.y * 0.1)
			if anteil > 0.15 and _rausch(z * 31.0, takt) < 0.4 + 0.5 * anteil:
				var g := p + Vector2(roundf(z * 4.0 - 2.0), roundf(fposmod(z * 13.0, 3.0) - 1.0)) * RASTER * 0.5
				b.draw_rect(Rect2(g.snapped(Vector2(2, 2)) - Vector2(2, 2), Vector2(4, 4)), GLUT[2])   # Glut e8945a
				if anteil > 0.7:
					b.draw_rect(Rect2(g.snapped(Vector2(2, 2)) - Vector2(1, 1), Vector2(2, 2)), GLUT[3])
	_male_schweife(b)


func _male_schweife(b: CanvasItem) -> void:
	var sp := get_parent()
	var liste: Variant = sp.get("gegner") if sp != null else null
	if not (liste is Array):
		_schweife.clear()
		return
	var gesehen := {}
	for g in liste:
		if gesehen.size() >= SCHWEIF_MAX:
			break
		if not is_instance_valid(g) or not g.has_method("im_fahnenbonus") or not g.im_fahnenbonus():
			continue
		var id: int = g.get_instance_id()
		gesehen[id] = true
		var pos: Vector2 = (g as Node2D).position + FUSS
		var spur: Array = _schweife.get(id, [])
		if spur.is_empty() or (spur[-1] as Vector2).distance_to(pos) > 6.0:
			spur.append(pos)
			if spur.size() > SCHWEIF_LAENGE:
				spur.pop_front()
		_schweife[id] = spur
		# Schweif: vom Gegner nach hinten ein Band aus Pixeln, vorn Glut und breit, hinten dunkles Kupfer und schmal
		var weg: Array = spur.duplicate()
		weg[-1] = pos
		var gesamt := 0.0
		for i in range(weg.size() - 1, 0, -1):
			var a: Vector2 = weg[i]
			var c: Vector2 = weg[i - 1]
			var stuecke := maxi(1, int(a.distance_to(c) / 4.0))
			for n in stuecke:
				var q := a.lerp(c, float(n) / float(stuecke)).snapped(Vector2(2, 2))
				var t := clampf((gesamt + a.distance_to(q)) / 44.0, 0.0, 1.0)
				if t >= 1.0:
					break
				var gr := 6.0 if t < 0.35 else (4.0 if t < 0.7 else 2.0)
				var f: Color = GLUT[2] if t < 0.2 else (KUPFER[2] if t < 0.55 else KUPFER[1])
				b.draw_rect(Rect2(q - Vector2(gr, gr) * 0.5 + Vector2(0, 2), Vector2(gr, gr)), Color("0c0103", 0.6))
				b.draw_rect(Rect2(q - Vector2(gr, gr) * 0.5, Vector2(gr, gr)), f)
			gesamt += a.distance_to(c)
	for id in _schweife.keys():
		if not gesehen.has(id):
			_schweife.erase(id)


## Eisrest und Eisplatten am Boden (neue Grafik, Bodenebene: liegt unter den Figuren, Mauerfelder bleiben frei).
## Eisrest: kleine Eiskristalle unter jedem vom Frost gebremsten Gegner; sie werden weniger, je mehr die Bremse
## abläuft. Eisplatte: Schockfrost, zerspringt am Ende.
func _male_eis() -> void:
	var sp := get_parent()
	var liste: Variant = sp.get("gegner") if sp != null else null
	var mit_platte := {}
	for p: Array in _platten:
		var g: Variant = p[0]
		if not is_instance_valid(g):
			continue
		mit_platte[g] = true
		var ort: Vector2 = ((g as Node2D).position + FUSS).snapped(Vector2(2, 2))
		if _verdeckt(ort):
			continue
		var rest := float(p[1]) / maxf(0.01, float(p[2]))
		var stufe := 0 if rest > 0.45 else (1 if rest > 0.18 else 2)
		var tex := _eisbild("platte", stufe)
		_boden.draw_texture(tex, ort - tex.get_size() * 0.5, Color(1, 1, 1, clampf(rest / 0.18, 0.4, 1.0) if stufe == 2 else 1.0))
	if not (liste is Array):
		return
	var n := 0
	for g: Variant in liste:
		if n >= EISREST_MAX:
			break
		if not is_instance_valid(g) or mit_platte.has(g):
			continue
		var gf := float((g as Object).get("gefroren"))
		if gf <= 0.0:
			continue
		var ort: Vector2 = ((g as Node2D).position + FUSS).snapped(Vector2(2, 2))
		if _verdeckt(ort):
			continue
		n += 1
		var a := clampf(gf / 1.2, 0.0, 1.0)   # verblasst in der letzten Zeit der Bremse
		var stufe := 0 if a > 0.66 else (1 if a > 0.33 else 2)
		var tex := _eisbild("rest%d" % (int((g as Object).get_instance_id()) % 4), stufe)
		_boden.draw_texture(tex, ort - tex.get_size() * 0.5, Color(1, 1, 1, lerpf(0.45, 1.0, a * 3.0) if stufe == 2 else 1.0))


## Eisbilder einmal im Code malen (Pixel = 1 Sprite-Pixel, gezeichnet in doppelter Größe über die halbe Bildgröße als
## Versatz): "rest0"–"rest3" Eisreste in drei Stufen (voll, halb, wenig), "platte" Eisplatte (ganz, gesprungen, zerfallen).
var _eisbilder := {}

func _eisbild(name: String, stufe: int) -> Texture2D:
	var schl := "%s|%d" % [name, stufe]
	if not _eisbilder.has(schl):
		var bild: Image = _male_eisplatte(stufe) if name == "platte" else _male_eisrest(int(name.substr(4)), stufe)
		bild.resize(bild.get_width() * 2, bild.get_height() * 2, Image.INTERPOLATE_NEAREST)
		_eisbilder[schl] = ImageTexture.create_from_image(bild)
	return _eisbilder[schl]


## Eisrest: flacher Reif-Fleck mit ausgefranstem Rand (innen Eisblau, Rand dunkler, oben links Glanzpixel), darauf
## kleine aufrechte Eiszacken mit Kontur. Stufe 1 kleiner, Stufe 2 nur noch Schollen.
static func _male_eisrest(variante: int, stufe: int) -> Image:
	var b := 14
	var h := 8
	var bild := Image.create(b * 2, h * 2, false, Image.FORMAT_RGBA8)   # Mitte = Fußpunkt
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + variante * 104729
	var phasen := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var rx: float = [11.5, 8.5, 7.0][stufe]
	var ry: float = [4.6, 3.6, 3.2][stufe]
	for y in h * 2:
		for x in b * 2:
			var dx := (float(x) + 0.5 - b) / rx
			var dy := (float(y) + 0.5 - h) / ry
			var w := atan2(dy, dx)
			var rand := 1.0 + 0.16 * sin(w * 3.0 + phasen[0]) + 0.1 * sin(w * 5.0 + phasen[1])
			var d := sqrt(dx * dx + dy * dy) / rand
			if d > 1.0:
				continue
			if stufe == 2 and _rausch(floorf(x / 3.0) + variante, floorf(y / 2.0)) < 0.5:
				continue   # nur noch Schollen
			var c: Color = EIS[1]
			if d > 0.72:
				c = EIS[0]
			elif dy < -0.1 and dx < 0.2 and _rausch(float(x) + variante * 7.0, float(y)) > 0.72:
				c = EIS[3]
			elif _rausch(float(x) * 1.7 + variante, float(y) * 2.3) > 0.86:
				c = EIS[2]
			bild.set_pixel(x, y, c)
	# Eiszacken: unten 2 Pixel breit, oben eine Spitze, mit Kontur
	var punkte := {}
	var zacken: int = [3, 2, 0][stufe]
	for i in zacken:
		var zx := int(b + (float(i) - (zacken - 1) * 0.5) * rx * 0.62 + rng.randi_range(-1, 1))
		var zy := int(h + rng.randi_range(-1, 1))
		var hoch := rng.randi_range(3, 4)
		for k in hoch - 1:
			punkte[Vector2i(zx, zy - k)] = EIS[3] if k > 0 else EIS[2]
			punkte[Vector2i(zx + 1, zy - k)] = EIS[2] if k > 0 else EIS[0]
		punkte[Vector2i(zx + (i % 2), zy - hoch + 1)] = EIS[3]
	_mit_kontur(bild, punkte)
	return bild


static func _male_eisplatte(stufe: int) -> Image:
	var b := 15
	var h := 8
	var bild := Image.create(b * 2, h * 2, false, Image.FORMAT_RGBA8)
	var punkte := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	for y in range(1, h * 2 - 1):
		for x in range(1, b * 2 - 1):
			var dx := (float(x) + 0.5 - b) / float(b - 1)
			var dy := (float(y) + 0.5 - h) / float(h - 1)
			var d := dx * dx + dy * dy
			if d > 1.0:
				continue
			var c: Color = EIS[1]
			if dy < -0.35 and d > 0.55:
				c = EIS[3]          # helle Oberkante (Licht von oben)
			elif dy > 0.3 and d > 0.5:
				c = EIS[0]          # dunkle Unterkante
			elif (x + y * 3) % 11 == 0 or (dx < -0.2 and dy < 0.0 and d < 0.3):
				c = EIS[2]          # Glanz
			punkte[Vector2i(x, y)] = c
	if stufe >= 1:
		# Sprünge: zwei helle Linien von der Mitte aus
		for richtung: Vector2 in [Vector2(1.0, 0.35), Vector2(-0.8, 0.5), Vector2(0.3, -1.0)]:
			var p := Vector2(b, h)
			for i in 12:
				p += richtung.normalized()
				var q := Vector2i(p.round())
				if punkte.has(q):
					punkte[q] = EIS[3] if stufe == 1 else Color(0, 0, 0, 0)
	if stufe >= 2:
		# zerfallen: nur Schollen bleiben, die äußeren fliegen weg
		for q: Vector2i in punkte.keys():
			var dx := (float(q.x) - b) / float(b)
			var dy := (float(q.y) - h) / float(h)
			if dx * dx + dy * dy > 0.45 and ((q.x / 3 + q.y / 2) % 2 == 0):
				punkte.erase(q)
	_mit_kontur(bild, punkte)
	return bild


## Punkte (Vector2i -> Farbe) ins Bild, rundum 1 Pixel Kontur #150520 (Diagonalen ausgenommen); durchsichtige Punkte
## bleiben Lücken.
static func _mit_kontur(bild: Image, punkte: Dictionary) -> void:
	for q: Vector2i in punkte:
		if (punkte[q] as Color).a <= 0.0:
			continue
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := q + d
			if n.x >= 0 and n.y >= 0 and n.x < bild.get_width() and n.y < bild.get_height() and not punkte.has(n):
				bild.set_pixel(n.x, n.y, KONTUR)
	for q: Vector2i in punkte:
		if q.x >= 0 and q.y >= 0 and q.x < bild.get_width() and q.y < bild.get_height():
			bild.set_pixel(q.x, q.y, punkte[q])


## Kurzer Kreis für einen Flächentreffer.
func flaeche(mitte: Vector2, radius: float, farbe: Color) -> void:
	for i in 12:
		linie(mitte + Vector2.RIGHT.rotated(TAU * i / 12.0) * radius, mitte + Vector2.RIGHT.rotated(TAU * (i + 1) / 12.0) * radius, farbe)


## Warnkreis am Landepunkt eines Wurfs.
func warnung(mitte: Vector2, dauer: float) -> void:
	_warnungen.append([mitte, dauer])


func leeren() -> void:
	_splitter.clear()
	wackeln = 0.0
	_ringe.clear()
	_pluse.clear()
	_warnungen.clear()
	_linien.clear()
	_wuerfe.clear()
	_wolken.clear()
	_spuren.clear()
	_strahlen.clear()
	_lanzen.clear()
	_bolzen.clear()
	leucht.clear()
	_braende.clear()
	_gele.clear()
	_platten.clear()
	_fx.clear()
	_geschosse.clear()


func _physics_process(_takt: float) -> void:
	var delta := Werte.sim_schritt()   # 9a: feste Schrittweite, unabhaengig von Tempo und Bildrate
	for l in leucht:
		l[5] += delta
	leucht = leucht.filter(func(l): return l[5] < l[6])
	for b in _bolzen:
		var vorher: float = b[2]
		b[2] += delta
		if vorher < BOLZEN_FLUG and b[2] >= BOLZEN_FLUG:
			_bolzen_einschlag(b)
	_bolzen = _bolzen.filter(func(b): return b[2] < BOLZEN_FLUG + BOLZEN_ZIEL)
	for r in _ringe:
		r[3] += delta
	_ringe = _ringe.filter(func(r): return r[3] < r[4])
	for p in _pluse:
		p[1] += delta
	_pluse = _pluse.filter(func(p): return p[1] < PLUS_SEK)
	if not _platten.is_empty():
		for p in _platten:
			p[1] -= delta
		_platten = _platten.filter(func(p): return p[1] > 0.0 and is_instance_valid(p[0]))
	for w in _warnungen:
		w[1] -= delta
	_warnungen = _warnungen.filter(func(w): return w[1] > 0.0)
	for l in _linien:
		l[3] -= delta
	_linien = _linien.filter(func(l): return l[3] > 0.0)
	for s in _spuren:
		s[1] -= delta
	_spuren = _spuren.filter(func(s): return s[1] > 0.0)
	for s in _strahlen:
		s[3] -= delta
	_strahlen = _strahlen.filter(func(s): return s[3] > 0.0)
	for s in _lanzen:
		s[2] -= delta
	_lanzen = _lanzen.filter(func(s): return s[2] > 0.0)
	for b in _braende:
		b[2] -= delta
	_braende = _braende.filter(func(b): return b[2] > 0.0)
	for b in _gele:
		b[2] -= delta
	_gele = _gele.filter(func(b): return b[2] > 0.0)
	for w in _wolken:
		w[2] -= delta
	_wolken = _wolken.filter(func(w): return w[2] > 0.0)
	var gelandet: Array = []
	for w in _wuerfe:
		w[2] += delta
		if w[2] >= w[3]:
			gelandet.append(w)
	if not _fx.is_empty() or not _geschosse.is_empty():
		_fx_weiter(delta)
	for w in gelandet:
		_wuerfe.erase(w)
		_einschlag(w)
		(w[4] as Callable).call()
	for sp in _splitter:
		sp[2] += delta
		sp[1] += Vector2(0, 520.0) * delta
		sp[0] += (sp[1] as Vector2) * delta
	_splitter = _splitter.filter(func(sp): return sp[2] < SPLITTER_SEK)
	wackeln = maxf(0.0, wackeln - delta * 14.0)


var _ruhe_rest := 0.0

## 2.12. (Block R): je Bild einmal zeichnen (vorher je Simulationsschritt, bei langsamen Bildern also mehrfach). Bauphase ohne
## laufenden Effekt: nur noch viermal je Sekunde, falls sich doch etwas geändert hat.
func _process(delta: float) -> void:
	_ruhe_rest -= delta
	if ruhe() and _ruhe_rest > 0.0:
		return
	_ruhe_rest = 0.25
	queue_redraw()


func ruhe() -> bool:
	var sp := get_parent()
	if sp == null or sp.get("phase") != 0:
		return false
	for liste: Array in [_splitter, _ringe, _pluse, _warnungen, _linien, _wuerfe, _wolken, _spuren, _strahlen, _lanzen, _bolzen, leucht, _braende, _gele, _platten, _fx, _geschosse, bat_drohnen]:
		if not liste.is_empty():
			return false
	return true


## Ein Stück Spur hinter einem Fahnenträger (verblasst über `dauer` Sekunden).
func spur(punkt: Vector2, dauer: float) -> void:
	_spuren.append([punkt, dauer, dauer])


## Railgun-Batterie (16.11.): Mündungsblitz, ein heller Bolzen mit Schweif fliegt zum Ziel, dort steht ein Zielkreuz
## mit dem echten Wirkungsradius; beim Einschlag Lichtscheibe, Druckring in Trefferweite, Funken und ein kurzes Beben.
## 10.12. (Paul): `stil` je Pfad – "" Railgun-Bolzen, "k"/"k3" schwere Ladung (dicker, glüht orange, größerer Einschlag),
## "nach" Nachschlag der Feuerwalze (fällt von oben, siehe bat_nachschlag).
## `muendung` (10.12., neue 2D-Grafik): Weltpunkt der Rohrmündung – Bolzen und Mündungsfeuer starten dort, das Feuer
## reicht über den Rand des Batterie-Bilds hinaus (INF = wie bisher über der Batterie).
func batterie_schuss(von: Vector2, nach: Vector2, radius: float, stil: String = "", muendung: Vector2 = Vector2.INF) -> void:
	var h := 46.0
	if muendung != Vector2.INF and not Werte.grafik_hd:
		von = muendung
		h = 0.0
		var links := nach.x < von.x
		fx("muendung", von, 0.75 if stil == "k3" else 0.6, links, "glut" if stil.begins_with("k") else "")
	_bolzen.append([von, nach, 0.0, radius, stil])
	match stil:
		"k":
			leuchtschuss(von, h, nach, 8.0, KALIBER_FARBE, BOLZEN_FLUG, 28.0)
		"k3":
			leuchtschuss(von, h + 6.0 if h > 0.0 else 0.0, nach, 8.0, KALIBER_FARBE, BOLZEN_FLUG, 36.0)
		_:
			leuchtschuss(von, h, nach, 8.0, BATTERIE_FARBE, BOLZEN_FLUG, 22.0)


## 10.12. (Paul): Feuerwalze – ein Nachschlag fällt senkrecht auf `p` (Einschlag nach NACHSCHLAG_FLUG).
func bat_nachschlag(p: Vector2, radius: float) -> void:
	_bolzen.append([p, p, BOLZEN_FLUG - NACHSCHLAG_FLUG, radius, "nach"])
	leuchtschuss(p, 190.0, p, 0.0, BATTERIE_FARBE, NACHSCHLAG_FLUG, 14.0)


## Leuchtgeschoss von `von` (Höhe `von_h` über dem Boden) nach `nach` (Höhe `nach_h`) in `dauer` Sekunden.
func leuchtschuss(von: Vector2, von_h: float, nach: Vector2, nach_h: float, farbe: Color, dauer: float, dicke: float) -> void:
	leucht.append([von, von_h, nach, nach_h, farbe, 0.0, maxf(dauer, 0.01), dicke])


## Lage eines Leuchtgeschosses im Anteil `t` (0..1) seines Flugs: [Bodenpunkt, Höhe].
static func leucht_lage(l: Array, t: float) -> Array:
	t = clampf(t, 0.0, 1.0)
	return [(l[0] as Vector2).lerp(l[2], t), lerpf(l[1], l[3], t)]


func _bolzen_einschlag(b: Array) -> void:
	var m: Vector2 = b[1]
	var r: float = b[3] * (1.2 if Werte.grafik_neu else 1.0)   # 1.12. (Block E6): neue Grafik größer
	var stil: String = str(b[4]) if b.size() > 4 else ""
	var schwer := stil.begins_with("k")
	welle(m, r, KALIBER_FARBE if schwer else BATTERIE_FARBE, "batterie", 0.55)
	welle(m, b[3] * 0.55, Color.WHITE, "", 0.25)
	# 10.12. (Paul): Einschlagbilder je Pfad (PixelFX-Blätter, wenn vorhanden)
	if Werte.grafik_neu and schwer and FX.has("bat_schwer"):
		fx("bat_schwer", m, r / 60.0 * (1.25 if stil == "k3" else 1.0))
		wackeln = maxf(wackeln, 5.0 if stil == "k3" else 4.0)
	elif Werte.grafik_neu and stil == "nach" and FX.has("bat_klein"):
		fx("bat_klein", m, r / 50.0)
		wackeln = maxf(wackeln, 1.5)
		return
	elif Werte.grafik_neu and stil == "" and FX.has("bat_klein"):
		fx("bat_klein", m, r / 50.0)
	if Werte.grafik_neu:
		_obergrenze("druckring")
		_ringe.append([m, r * 1.3, BATTERIE_FARBE, 0.0, 0.4, "druckring"])   # Druckring über den Wirkungsradius hinaus
		if _fx.filter(func(f): return f["n"] == "staub").size() < 6:   # höchstens 6 Staubwolken gleichzeitig
			fx("staub", m + Vector2(0, 30.0 * r / 70.0), r / 70.0)   # Staubring (pixelfx impacts/blunt-hit), um den Einschlag
	wackeln = maxf(wackeln, 3.0)


func _zeichne_bolzen() -> void:
	for b in _bolzen:
		var von: Vector2 = b[0]
		var nach: Vector2 = b[1]
		var t: float = b[2]
		var r: float = b[3]
		var flug := clampf(t / BOLZEN_FLUG, 0.0, 1.0)
		# Zielkreuz mit Wirkungsradius: zieht sich bis zum Einschlag zusammen, steht dann kurz und verblasst
		var nach_t := maxf(0.0, t - BOLZEN_FLUG)
		var a := 1.0 - nach_t / BOLZEN_ZIEL
		var rr := r * (1.25 - 0.25 * flug)
		draw_arc(nach, rr, 0.0, TAU, 40, Color(BATTERIE_FARBE, 0.75 * a), 3.0)
		for i in 4:
			var w := TAU * i / 4.0 + PI / 4.0
			var d := Vector2.RIGHT.rotated(w)
			draw_line(nach + d * rr * 0.55, nach + d * rr * 0.95, Color(BATTERIE_FARBE, 0.9 * a), 4.0)
		draw_rect(Rect2(nach - Vector2(3, 3), Vector2(6, 6)), Color(Color.WHITE, 0.9 * a))
		if t < BOLZEN_FLUG + 0.12 and not Werte.grafik_hd:
			# Mündungsblitz
			if t < 0.08:
				draw_circle(von, 14.0 * (1.0 - t / 0.08) + 4.0, Color(Color.WHITE, 0.8))
				draw_circle(von, 22.0 * (1.0 - t / 0.08) + 6.0, Color(BATTERIE_FARBE, 0.45))
			# Bahn: dünne Spur über die ganze Strecke, die schnell verglimmt
			var spur_a := clampf(1.0 - (t - BOLZEN_FLUG) / 0.12, 0.0, 1.0) if t > BOLZEN_FLUG else 1.0
			draw_line(von, von.lerp(nach, flug), Color(BATTERIE_FARBE, 0.35 * spur_a), 6.0)
			draw_line(von, von.lerp(nach, flug), Color(Color.WHITE, 0.5 * spur_a), 2.0)


func strahl(von: Vector2, nach: Vector2, farbe: Color, breite: float) -> void:
	_strahlen.append([von, nach, farbe, 0.09, breite])


## 1.12. (E6 C): Lanzenstrahl in der Waffenglut-Rampe (STIL.md: #7a4a2f #d0503a #e8945a #eed7d1) – breiter Glutsaum,
## heller Kern, der in LANZE_SEK schmaler wird und verglimmt, Funken entlang der Linie, Mündungs- und Trefferblitz.
func lanzenstrahl(von: Vector2, nach: Vector2, breite: float) -> void:
	_lanzen.append([von, nach, LANZE_SEK, breite])
	fx("muendung", von, 0.4, nach.x < von.x, "glut")
	fx("treffer_c", nach, 0.6, nach.x < von.x, "glut")


func _zeichne_lanzen() -> void:
	for s in _lanzen:
		var von: Vector2 = s[0]
		var nach: Vector2 = s[1]
		var rest: float = clampf(float(s[2]) / LANZE_SEK, 0.0, 1.0)   # 1 = gerade gefeuert, 0 = verglüht
		var k := minf(1.0, rest * 2.0)   # erste Hälfte voll deckend, dann verglimmen
		var b: float = float(s[3])
		var w := roundf((b + 6.0) * (0.5 + 0.5 * rest) / 2.0) * 2.0   # in 2-px-Stufen (Pixelraster)
		draw_line(von, nach, Color(Color("7a4a2f"), 0.45 * k), w + 10.0)
		draw_line(von, nach, Color(Color("d0503a"), 0.85 * k), w + 4.0)
		draw_line(von, nach, Color(Color("e8945a"), k), w)
		draw_line(von, nach, Color(Color("eed7d1"), k), maxf(2.0, roundf(w * 0.4 / 2.0) * 2.0))
		var lang := von.distance_to(nach)
		if lang < 1.0:
			continue
		var r := (nach - von) / lang
		var quer := Vector2(-r.y, r.x)
		var n := int(lang / 14.0)
		for i in n:
			var z := fposmod(sin(float(i) * 12.9898 + von.x * 0.031 + von.y * 0.017) * 43758.5, 1.0)
			if z > 0.55:
				continue
			var seite := -1.0 if z < 0.27 else 1.0
			var p := (von + r * (i * 14.0 + 7.0) + quer * seite * (w * 0.5 + 3.0 + (1.0 - k) * 8.0 * z)).round()
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(Color("e8945a") if z < 0.4 else Color("eed7d1"), k))


## 10.12. (Paul): Spähdrohne der Batterie (Pfad Bodenpersonal) – schwebt über ihrem Bodenpunkt, Schatten darunter,
## violetter Sichtkreis (so weit darf die Batterie um sie herum schießen).
func _zeichne_drohnen() -> void:
	if bat_drohnen.is_empty():
		return
	if _drohne_tex == null and ResourceLoader.exists(Werte.NEU + "batterie/drohne.png"):
		_drohne_tex = load(Werte.NEU + "batterie/drohne.png")
	var jetzt := Time.get_ticks_msec() / 1000.0
	var sicht := float(Werte.BATTERIE_WERTE["c2_sicht"]) * Werte.ZELLE
	for d: Array in bat_drohnen:
		var p: Vector2 = d[0]
		var bob := sin(jetzt * 3.0 + float(d[1])) * 3.0
		draw_arc(p, sicht, 0.0, TAU, 48, Color(Color("c8a8ff"), 0.22), 2.0)
		draw_set_transform(p, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.28))
		draw_set_transform(Vector2.ZERO)
		if Werte.grafik_hd:
			continue   # HD-2D: die Drohne selbst schwebt als Sprite3D (hd_ansicht._drohnen_weiter)
		# Suchkegel nach unten
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -50 + bob), p + Vector2(-16, -2), p + Vector2(16, -2)]), Color(Color("c8a8ff"), 0.14))
		var oben := (p + Vector2(0, -54.0 + bob)).round()
		if _drohne_tex != null:   # Blatt: Bilder à 32 px nebeneinander (Rotoren)
			var n := maxi(1, _drohne_tex.get_width() / 32)
			var q := Rect2((int(jetzt * 12.0 + float(d[1])) % n) * 32, 0, 32, _drohne_tex.get_height())
			var g := q.size * 2.0
			draw_texture_rect_region(_drohne_tex, Rect2(oben - g / 2.0, g), q)
		else:
			draw_rect(Rect2(oben - Vector2(10, 4), Vector2(20, 8)), Color("4a3a5e"))
			draw_rect(Rect2(oben - Vector2(14, 6), Vector2(6, 2)), Color("c8a8ff"))
			draw_rect(Rect2(oben + Vector2(8, -6), Vector2(6, 2)), Color("c8a8ff"))
			draw_rect(Rect2(oben - Vector2(2, -2), Vector2(4, 2)), Color("7fe0ff"))


## 10.12. (Paul): Furche der Feuerwalze – aufgewühlte dunkle Erde mit verglühenden Funken, in 2-px-Pixeln.
func _male_furchen() -> void:
	for fu: Array in bat_furchen:
		var m: Vector2 = fu[0]
		var a := clampf(float(fu[1]), 0.0, 1.0)
		var r: float = fu[2]
		var k := minf(1.0, a * 2.5)
		_boden.draw_set_transform(m, 0.0, Vector2(1.0, 0.6))
		_boden.draw_circle(Vector2.ZERO, r, Color(Color("2a1c18"), 0.55 * k))
		_boden.draw_circle(Vector2.ZERO, r * 0.65, Color(Color("1a1210"), 0.6 * k))
		_boden.draw_set_transform(Vector2.ZERO)
		for i in 10:
			var z := fposmod(sin(float(i) * 12.9898 + m.x * 0.021 + m.y * 0.013) * 43758.5, 1.0)
			var w := TAU * (float(i) + z) / 10.0
			var p := (m + Vector2(cos(w), sin(w) * 0.6) * r * (0.35 + 0.6 * z)).round()
			var glut := Color("ffb46a") if z < 0.5 else Color("7fe0ff")
			_boden.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(Color("4a3226") if z > 0.7 else glut, (0.9 if z > 0.7 else 0.8 * a) * k))


# ------------------------------------------------------------ Bodeneffekte (17.11. abends)
## Brandfeld, Plasmagel und der Bodenrand der Rauchwolke liegen auf dem Boden: Sie werden in eine eigene Ebene gezeichnet,
## die in HD-2D zur Karte gehört (also unter Mauern und Figuren liegt, statt in der Luft über allem). Felder mit Erdwall
## oder Bau spart die Fläche aus – liegt eine Lache neben einer Mauer, sieht man sie nur auf den freien Feldern.
class BodenEbene extends Node2D:
	var malen: Callable
	func _draw() -> void:
		if malen.is_valid():
			malen.call()

var _boden: BodenEbene
var _feuer: BodenFeuer      # 2.12. (Block R): Flammenteppich und Plasmagel als Shader (bodenfeuer.gd), über der Bodenebene
var _gel: BodenFeuer
var _plasma: BodenFeuer     # 9.12. (Paul): Plasmaleitung – Pfützen am Boden statt über allem (vorher StufenZeichen)
var _eis: BodenFeuer
var _huelsen: BodenEbene
## 9.12.: Farbrampen der Plasmaleitungs-Pfützen (wie StufenZeichen.PFUETZE_PINK / _EIS, dunkel → hell)
const PFUETZE_PINK := [Color("2a1030"), Color("644170"), Color("8a3a7e"), Color("b0479a"), Color("ff6ad5"), Color("eed7d1")]
const PFUETZE_EIS := [Color("12303a"), Color("3f7c86"), Color("5a98a2"), Color("74b3bb"), Color("bfefff"), Color("e5e8e7")]


func _ready() -> void:
	_boden = BodenEbene.new()
	_boden.name = "Bodeneffekte"
	_boden.malen = _male_boden
	_feuer = BodenFeuer.new(true)
	_gel = BodenFeuer.new(false)
	_plasma = BodenFeuer.new(false, PFUETZE_PINK)
	_eis = BodenFeuer.new(false, PFUETZE_EIS)
	_huelsen = BodenEbene.new()
	_huelsen.malen = _male_huelsen
	for n: Node2D in [_feuer, _gel, _plasma, _eis, _huelsen]:
		_boden.add_child(n)
	_haenge_boden.call_deferred()


func _haenge_boden() -> void:
	var spiel := get_parent()
	if spiel == null or _boden.is_inside_tree():
		return
	spiel.add_child(_boden)
	var k = spiel.get("karte")
	if k != null and (k as Node).get_parent() == spiel:
		spiel.move_child(_boden, (k as Node).get_index() + 1)   # gleich über der Karte, unter Figuren und Effekten


func _boden_pflegen() -> void:
	if _boden == null or not _boden.is_inside_tree():
		return
	var hd = get_parent().get("hd")
	_boden.visibility_layer = HdAnsicht.SCHICHT_KARTE if hd != null else visibility_layer
	for n: Node2D in [_feuer, _gel, _plasma, _eis, _huelsen]:
		n.visibility_layer = _boden.visibility_layer
	_boden.queue_redraw()
	_huelsen.queue_redraw()


func _male_boden() -> void:
	var jetzt := Time.get_ticks_msec() / 1000.0
	_male_furchen()
	if Werte.grafik_neu:
		_male_eis()   # Block E1: Eisrest und Eisplatten unter den Gegnern
		_male_fahnenspur()   # Block E5: Kupfer-Spur des Fahnenträgers und Schweif der Gegner im Bonus
	for w in _wolken:
		_zeichne_rauch_boden(w[0], w[1], w[2], w[3], jetzt)
	_teppich.clear()
	for b in _braende:
		_zeichne_brand(b[0], b[1], b[2], jetzt, float(b[3]) if b.size() > 3 else Werte.BRANDFELD_SEK)
	_feuer.setze(_teppich, _karte(), jetzt)
	_gelteppich.clear()
	for b in _gele:
		_zeichne_gel(b[0], b[1], b[2], jetzt, float(b[3]) if b.size() > 3 else Werte.PLASMAGEL_SEK)
	_gel.setze(_gelteppich, _karte(), jetzt)
	# 9.12. (Paul): Pfützen der Plasmaleitung (Turmsynergie) liegen am Boden wie Gel und Brand – unter Mauern,
	# Figuren und Türmen, Wall- und Baufelder bleiben frei
	var pink: Array = []
	var eis: Array = []
	var sw = get_parent().get("stufenwerk") if get_parent() != null else null
	if sw != null:
		for p: Dictionary in sw.pfuetzen:
			var rest := float(p["rest"])
			var a := clampf(rest / 0.6, 0.0, 1.0)
			var r := float(p.get("radius", Werte.PFUETZE_RADIUS)) * Werte.ZELLE
			(eis if bool(p["bremse"]) else pink).append([p["ort"], r * lerpf(0.85, 1.0, a), a])
	_plasma.setze(pink, _karte(), jetzt)
	_eis.setze(eis, _karte(), jetzt)


func _male_huelsen() -> void:
	var sp := get_parent()
	if sp != null and sp.has_method("mg_huelsen_punkte"):
		# 20.11. (Paul): MG-Stellung, Hülsenregen – liegende Hülsen als kleine goldene Stäbchen
		for p: Vector2 in sp.mg_huelsen_punkte():
			var q := p.round()
			_huelsen.draw_rect(Rect2(q + Vector2(-3, -1), Vector2(6, 3)), Color("6b4a12"))
			_huelsen.draw_rect(Rect2(q + Vector2(-2, -1), Vector2(4, 2)), Color("ffd34d"))


func _karte() -> Karte:
	return get_parent().get("karte") as Karte if get_parent() != null else null


## Liegt der Punkt auf einem Feld, das die Bodenfläche aussparen soll (Erdwall oder Bau)?
func _verdeckt(p: Vector2) -> bool:
	var k := _karte()
	return k != null and k.feld.has(k.zelle_bei(p))


## Fläche nur auf freien Feldern zeichnen: das Vieleck wird mit jedem freien Feld im Umkreis geschnitten.
func _flaeche_frei(punkte: PackedVector2Array, farbe: Color) -> void:
	var k := _karte()
	if k == null:
		_boden.draw_colored_polygon(punkte, farbe)
		return
	var box := Rect2(punkte[0], Vector2.ZERO)
	for p in punkte:
		box = box.expand(p)
	var a := k.zelle_bei(box.position)
	var b := k.zelle_bei(box.end)
	var frei := true
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			if k.feld.has(Vector2i(x, y)):
				frei = false
	if frei:
		_boden.draw_colored_polygon(punkte, farbe)
		return
	var z := float(Werte.ZELLE)
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			if k.feld.has(Vector2i(x, y)):
				continue
			var o := k.mitte(Vector2i(x, y)) - Vector2(z, z) * 0.5
			var feld := PackedVector2Array([o, o + Vector2(z, 0), o + Vector2(z, z), o + Vector2(0, z)])
			for teil in Geometry2D.intersect_polygons(punkte, feld):
				if (teil as PackedVector2Array).size() >= 3 \
						and not Geometry2D.triangulate_polygon(teil).is_empty():
					_boden.draw_colored_polygon(teil, farbe)


## Randlinie in Stücken, Stücke über Mauerfeldern fallen weg.
func _rand_frei(punkte: PackedVector2Array, farbe: Color, breite: float) -> void:
	for i in punkte.size():
		var p := punkte[i]
		var q := punkte[(i + 1) % punkte.size()]
		if not _verdeckt((p + q) * 0.5):
			_boden.draw_line(p, q, farbe, breite)


func _kreis(m: Vector2, r: float, n: int = 28) -> PackedVector2Array:
	var punkte := PackedVector2Array()
	for i in n:
		var w := TAU * float(i) / float(n)
		punkte.append(m + Vector2(cos(w), sin(w)) * r)
	return punkte


## Brandfeld – klar umrissene Glutfläche mit gestricheltem Rand, darauf Flammenzungen (klassische Grafik).
## Neue Grafik (1.12., E6 Paket B, Paul): Pixel-Flammenteppich ohne Ring – die Flammen füllen den Wirkungsbereich selbst
## (_flammenteppich), der Rand franst aus und endet am Radius; überlappende Felder werden eine Feuerfläche.
func _zeichne_brand(m: Vector2, r: float, rest: float, t: float, dauer: float = Werte.BRANDFELD_SEK) -> void:
	var alter := dauer - rest   # 9.12.: Dauer je Feld (Brakk-Modus-Pfützen halten länger)
	var a := clampf(alter / 0.15, 0.0, 1.0) * clampf(rest / 0.6, 0.0, 1.0)
	if Werte.grafik_neu:
		_flammenteppich(m, r * lerpf(0.55, 1.0, clampf(alter / 0.2, 0.0, 1.0)), a, t)
		return
	_flaeche_frei(_kreis(m, r), Color(0.9, 0.25, 0.04, 0.38 * a))
	_flaeche_frei(_kreis(m, r * 0.55, 20), Color(1.0, 0.5, 0.1, 0.28 * a))
	for i in 16:
		var w0 := TAU * float(i) / 16.0 + t * 0.5
		var mitte_w := w0 + TAU / 64.0
		if _verdeckt(m + Vector2(cos(mitte_w), sin(mitte_w)) * r):
			continue
		_boden.draw_arc(m, r, w0, w0 + TAU / 32.0, 3, Color(1.0, 0.55, 0.15, 0.9 * a), 5.0)
	for i in 7:
		var z := fposmod(sin(float(i) * 12.9898 + m.x * 0.071 + m.y * 0.013) * 43758.5453, 1.0)
		var w := TAU * (float(i) + z) / 7.0
		var p := (m + Vector2(cos(w), sin(w) * 0.8) * r * (0.2 + 0.6 * z)).round()
		if _verdeckt(p):
			continue
		var h := roundf((20.0 + 12.0 * z) * (0.7 + 0.3 * sin(t * 13.0 + float(i) * 1.7)) * a)
		if h < 3.0:
			continue
		_boden.draw_rect(Rect2(p + Vector2(-8, -roundf(h * 0.45)), Vector2(16, roundf(h * 0.45))), Color(0.95, 0.3, 0.05, 0.9 * a))
		_boden.draw_rect(Rect2(p + Vector2(-5, -roundf(h * 0.8)), Vector2(10, roundf(h * 0.4))), Color(1.0, 0.62, 0.12, 0.95 * a))
		_boden.draw_rect(Rect2(p + Vector2(-2, -h), Vector2(4, roundf(h * 0.25))), Color(1.0, 0.92, 0.55, a))


var _teppich: Array = []     # [Mitte, Radius, Deckkraft], je Bild neu gesammelt (bodenfeuer.gd zeichnet)
const TEPPICH_ZELLE := 4.0   # Weltpixel je Teppich-Pixel (= 2 Sprite-Pixel, wie die Grafik)
const GLUT := [Color("7a4a2f"), Color("d0503a"), Color("e8945a"), Color("eed7d1")]

static func _rausch(x: float, y: float) -> float:
	return fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)


## Pixel-Flammenteppich: Die Fläche zeichnet bodenfeuer.gd (Shader), hier kommen nur die Funken dazu.
func _flammenteppich(m: Vector2, r: float, a: float, t: float) -> void:
	if a <= 0.0 or r < 4.0:
		return
	var z := TEPPICH_ZELLE
	_teppich.append([m, r, a])
	# Funken über der Fläche: einzelne helle Pixel, die aufsteigen und verlöschen
	for i in int(r / 7.0):
		var s0 := _rausch(float(i), m.x * 0.01 + m.y * 0.003)
		var phase := fposmod(t * (0.8 + s0) + s0, 1.0)
		var w := TAU * _rausch(float(i) + 3.0, s0)
		var basis := m + Vector2(cos(w), sin(w)) * r * 0.8 * _rausch(float(i) + 7.0, s0)
		var p2 := (basis + Vector2(0, -phase * 30.0)).snapped(Vector2(z, z))
		if not _verdeckt(p2):
			_boden.draw_rect(Rect2(p2, Vector2(z, z)), Color(GLUT[3] if phase < 0.4 else GLUT[2], a * (1.0 - phase)))


## Plasmagel – grüne Lache mit weich wabernder Kante und deutlichem Rand, darin platzende Blasen (klassische Grafik).
## Neue Grafik (1.12., E6 Paket B, Paul): zähe Pixel-Lache ohne Ring in den Violett-Tönen des Plasmagel-Plasmas
## (bodenfeuer.gd, gleiches Verfahren wie der Flammenteppich: Felder verschmelzen, Rand franst aus).
func _zeichne_gel(m: Vector2, r: float, rest: float, t: float, dauer: float = Werte.PLASMAGEL_SEK) -> void:
	var alter := dauer - rest
	var aus := clampf(rest / 0.6, 0.0, 1.0)
	var r_jetzt := r * lerpf(0.6, 1.0, clampf(alter / 0.2, 0.0, 1.0)) * lerpf(0.85, 1.0, aus)
	if Werte.grafik_neu:
		_gel_sammeln(m, r_jetzt, aus)
		return
	var saat := m.x * 0.053 + m.y * 0.031
	var punkte := PackedVector2Array()
	for i in 24:
		var w := TAU * float(i) / 24.0
		var rr := r_jetzt * (0.93 + 0.07 * sin(w * 3.0 + saat + t * 2.2))
		punkte.append(m + Vector2(cos(w), sin(w)) * rr)
	_flaeche_frei(punkte, Color(0.25, 0.9, 0.45, 0.42 * aus))
	_rand_frei(punkte, Color(0.05, 0.25, 0.1, 0.65 * aus), 8.0)
	_rand_frei(punkte, Color(0.55, 1.0, 0.65, 0.95 * aus), 4.0)
	for i in 5:
		var z := fposmod(sin(float(i) * 78.233 + saat * 10.0) * 43758.5453, 1.0)
		var w := TAU * (float(i) + z) / 5.0
		var p := (m + Vector2(cos(w), sin(w)) * r_jetzt * (0.2 + 0.55 * z)).round()
		if _verdeckt(p):
			continue
		var phase := fposmod(t * 0.9 + z, 1.0)
		var g := 4.0 + 7.0 * phase
		_boden.draw_arc(p, g, 0.0, TAU, 12, Color(0.75, 1.0, 0.8, (1.0 - phase) * 0.95 * aus), 3.0)


var _gelteppich: Array = []     # wie _teppich

func _gel_sammeln(m: Vector2, r: float, a: float) -> void:
	if a > 0.0 and r >= 4.0:
		_gelteppich.append([m, r, a])


## Rauchwolke am Boden (17.11. abends): Wirkungsbereich als grau-violette Fläche mit gestricheltem Rand, dazu ein
## Ring, der abläuft, solange der Rauch noch wirkt. Gilt auch auf Mauerfeldern (die Truppen dort sind ja betroffen),
## deshalb wird hier nichts ausgespart.
func _zeichne_rauch_boden(m: Vector2, r: float, rest: float, dauer: float, t: float) -> void:
	var a := clampf((dauer - rest) / 0.25, 0.0, 1.0) * clampf(rest / 0.5, 0.0, 1.0)
	_boden.draw_colored_polygon(_kreis(m, r, 36), Color(0.55, 0.52, 0.62, 0.3 * a))
	for i in 20:
		var w0 := TAU * float(i) / 20.0 - t * 0.35
		_boden.draw_arc(m, r, w0, w0 + TAU / 40.0, 3, Color(0.85, 0.82, 0.95, 0.85 * a), 4.0)
	# Restzeit als Ring nach innen versetzt
	var anteil := clampf(rest / maxf(dauer, 0.01), 0.0, 1.0)
	_boden.draw_arc(m, r - 10.0, -PI / 2.0, -PI / 2.0 + TAU * anteil, 48, Color(0.95, 0.92, 1.0, 0.6 * a), 3.0)
	# in der Mitte: durchgestrichenes Fadenkreuz = hier kann keine Truppe schießen
	var f := Color(1.0, 0.85, 0.9, 0.8 * a)
	_boden.draw_circle(m, 22.0, Color(0.12, 0.08, 0.16, 0.55 * a))
	_boden.draw_arc(m, 16.0, 0.0, TAU, 24, f, 3.0)
	for d in [Vector2(1, 0), Vector2(0, 1)]:
		_boden.draw_line(m + d * 9.0, m + d * 21.0, f, 3.0)
		_boden.draw_line(m - d * 9.0, m - d * 21.0, f, 3.0)
	_boden.draw_line(m + Vector2(-17, -17), m + Vector2(17, 17), Color(1.0, 0.35, 0.4, 0.95 * a), 4.0)


## Rauch in der Luft (Deckschicht): dicke, langsam quellende Schwaden über dem ganzen Bereich – durchscheinend genug,
## dass man die Truppen darunter noch erkennt.
func _zeichne_rauch_schwaden(m: Vector2, r: float, rest: float, dauer: float, t: float) -> void:
	var a := clampf((dauer - rest) / 0.35, 0.0, 1.0) * clampf(rest / 0.8, 0.0, 1.0)
	var alter := dauer - rest
	var auf := lerpf(0.55, 1.0, clampf(alter / 0.5, 0.0, 1.0))
	var saat := m.x * 0.041 + m.y * 0.067
	for i in 14:
		var z := fposmod(sin(float(i) * 45.164 + saat) * 43758.5453, 1.0)
		var z2 := fposmod(sin(float(i) * 91.711 + saat * 3.0) * 24634.6345, 1.0)
		var w := TAU * (float(i) + z) / 14.0 + t * (0.08 + 0.05 * z)
		var abst := r * auf * (0.15 + 0.62 * z2)
		var p := m + Vector2(cos(w), sin(w) * 0.85) * abst + Vector2(0, -6.0 * sin(t * 0.9 + z * 6.0))
		var g := r * (0.26 + 0.12 * z) * auf * (1.0 + 0.06 * sin(t * 1.3 + float(i)))
		var hell := 0.62 + 0.18 * z2
		draw_circle(p, g, Color(hell, hell * 0.97, hell + 0.06, 0.2 * a))
		draw_circle(p + Vector2(-g * 0.2, -g * 0.25), g * 0.62, Color(hell + 0.12, hell + 0.1, hell + 0.16, 0.16 * a))


func brand(mitte: Vector2, radius: float, dauer: float) -> void:
	_braende.append([mitte, radius, dauer, dauer])


func gel(mitte: Vector2, radius: float, dauer: float) -> void:
	_gele.append([mitte, radius, dauer, dauer])


func _draw() -> void:
	_zeichne_schilde()
	_zeichne_ringe()
	_zeichne_bolzen()
	_zeichne_drohnen()
	if not Werte.grafik_hd:
		for l in leucht:
			var t: float = l[5] / l[6]
			var kopf: Array = leucht_lage(l, t)
			var schweif: Array = leucht_lage(l, t - 0.35)
			var a: Vector2 = schweif[0] + Vector2(0, -float(schweif[1]))
			var b: Vector2 = kopf[0] + Vector2(0, -float(kopf[1]))
			draw_line(a, b, Color(l[4], 0.5), float(l[7]) * 0.6)
			draw_line(a.lerp(b, 0.5), b, Color.WHITE, float(l[7]) * 0.25)
			draw_circle(b, float(l[7]) * 0.3, Color.WHITE)
	for w in _warnungen:
		var m: Vector2 = w[0]
		var puls := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
		draw_arc(m, Werte.ZELLE * 0.55, 0.0, TAU, 28, Color(1.0, 0.25, 0.3, 0.55 + 0.4 * puls), 3.0)
		draw_arc(m, Werte.ZELLE * 0.3, 0.0, TAU, 20, Color(1.0, 0.25, 0.3, 0.35 + 0.3 * puls), 2.0)
		draw_line(m + Vector2(-8, -8), m + Vector2(8, 8), Color(1.0, 0.3, 0.3, 0.9), 3.0)
		draw_line(m + Vector2(8, -8), m + Vector2(-8, 8), Color(1.0, 0.3, 0.3, 0.9), 3.0)
	var jetzt := Time.get_ticks_msec() / 1000.0
	_boden_pflegen()   # Brandfeld, Plasmagel, Rauch-Bodenrand: eigene Bodenebene (siehe oben)
	if Werte.grafik_neu:
		for w in _wolken:
			_zeichne_rauch_schwaden(w[0], w[1], w[2], w[3], jetzt)
	for s in _strahlen:
		draw_line(s[0], s[1], Color(s[2], 0.35), s[4] + 4.0)
		draw_line(s[0], s[1], s[2], s[4])
	_zeichne_lanzen()
	for s in (_spuren if not Werte.grafik_neu else []):   # neue Grafik: _male_fahnenspur (Block E5)
		var anteil := clampf(s[1] / s[2], 0.0, 1.0)
		draw_rect(Rect2(s[0] + Vector2(-10, 6), Vector2(20, 8)), Color(1.0, 0.35, 0.82, 0.38 * anteil))
		draw_rect(Rect2(s[0] + Vector2(-4, 8), Vector2(8, 4)), Color(1.0, 0.8, 0.95, 0.5 * anteil))
	for w in (_wolken if not Werte.grafik_neu else []):
		# grob gerasterte Wolke, die zum Ende hin ausdünnt
		var staerke := clampf(w[2] / 1.0, 0.0, 1.0) * 0.55
		var r: float = w[1]
		var schritt := 16.0
		var y := -r
		while y < r:
			var x := -r
			while x < r:
				if Vector2(x + 8, y + 8).length() <= r:
					var hell := 0.75 + 0.15 * sin((x * 0.13) + (y * 0.21))
					draw_rect(Rect2((w[0] as Vector2) + Vector2(x, y), Vector2(schritt, schritt)), Color(hell, hell, hell + 0.03, staerke))
				x += schritt
			y += schritt
	for l in _linien:
		draw_line(l[0], l[1], l[2], 2.0)
		draw_rect(Rect2(l[1] - Vector2(3, 3), Vector2(6, 6)), l[2])
	for w in _wuerfe:
		var lage := wurf_lage(w)
		if not lage[3]:
			continue
		var boden: Vector2 = lage[0]
		var hoehe: float = lage[1]
		var schatten := lerpf(1.0, 0.45, hoehe / 150.0)
		draw_set_transform(boden, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 20.0 * schatten, Color(0, 0, 0, 0.4 * schatten))   # Schatten wird kleiner, je höher
		draw_set_transform(Vector2.ZERO)
		if Werte.grafik_hd or (w[6] as Dictionary).is_empty():
			continue   # HD-2D: das Geschoss selbst fliegt als Sprite3D in echter Höhe (hd_ansicht.gd)
		var b: Dictionary = w[6]
		var q: Rect2 = b["quelle"]
		var gr: Vector2 = q.size * float(b["massstab"])
		draw_set_transform(boden + Vector2(0, -hoehe - gr.y * 0.4), float(lage[2]), Vector2.ONE)
		draw_texture_rect_region(b["tex"], Rect2(-gr / 2.0, gr), q)
		draw_set_transform(Vector2.ZERO)
	for sp in _splitter:
		var k: float = sp[2] / SPLITTER_SEK
		var g: float = sp[3]
		draw_rect(Rect2((sp[0] as Vector2) - Vector2(g, g) / 2.0, Vector2(g, g)), Color(Color("7a5a3a"), 1.0 - k * k))
	_zeichne_fx()


# --- Neue Grafik: PixelFX-Effekte als Bildfolgen (16.11.) -------------------------------------
# Name -> [Datei, Bildbreite, Bildhöhe, Bilder, Spalten, Anker x, Anker y, Bilder je Sekunde, Schleife, höchstens Bilder]
# Ein Pixel im Blatt = 2 Bildpunkte im Spiel (wie die Truppen); `groesse` skaliert zusätzlich.
# 19.11.: Optional [10] = Teiler – das Blatt liegt in 1/Teiler Auflösung vor und wird so viel größer gezeichnet (Maße und
# Anker in Blattpixeln). Rauch, Sprengung und Gegner-Tod sind halbiert: zusammen ~23 MB weniger Grafikspeicher (Handy).
const FX := {
	"muendung": ["muendung", 96, 72, 55, 7, 44, 40, 30, false, 18],
	"treffer_c": ["treffer_c", 136, 80, 16, 4, 44, 44, 30, false, 0],
	"treffer_g": ["treffer_g", 136, 80, 16, 4, 44, 44, 30, false, 0],
	"treffer_p": ["treffer_p", 136, 80, 16, 4, 44, 44, 30, false, 0],
	"laser": ["laser", 128, 32, 15, 2, 108, 16, 30, true, 0],
	"plasma": ["plasma", 144, 60, 24, 4, 108, 30, 30, true, 0],
	"sph": ["sph", 128, 32, 15, 2, 108, 16, 30, true, 0],
	"g_tod": ["g_tod", 112, 92, 33, 6, 56, 80, 20, false, 0],
	"v_tod": ["v_tod", 112, 100, 35, 6, 56, 50, 20, false, 0, 2],
	"spreng": ["spreng", 130, 120, 55, 8, 65, 103, 15, false, 0, 2],
	"heil": ["heil", 256, 136, 45, 5, 128, 104, 15, false, 0],
	"rauch": ["rauch", 130, 88, 61, 7, 65, 78, 12, false, 0, 2],
	"staub": ["staub", 128, 88, 28, 5, 64, 72, 30, false, 0],   # 1.12. (Block E6): pixelfx impacts/blunt-hit in Erdtönen, auf palette.png reduziert
	"bat_schwer": ["bat_schwer", 72, 64, 16, 4, 36, 52, 24, false, 0],   # 10.12. (Paul): Batterie Kaliber – Feuerball, Druckring, Splitter, Rauch
	"bat_klein": ["bat_klein", 48, 44, 12, 4, 24, 36, 24, false, 0],     # 10.12.: Batterie – Railgun-Einschlag und Nachschlag der Feuerwalze
}
var _fx_blaetter := {}
var _fx: Array = []        # {"n", "pos", "t", "gr", "flip", "rot"} – einmalige Effekte
var _geschosse: Array = []  # {"n", "von", "nach", "t", "dauer", "gr", "bei"} – fliegende Effekte


func _fx_blatt(n: String) -> Texture2D:
	if not _fx_blaetter.has(n):
		_fx_blaetter[n] = load(Werte.NEU + "fx/%s.png" % str(FX[n][0]))
	return _fx_blaetter[n]


## Einmaliger Effekt an `pos` (Ankerpunkt laut Blatt, meist der Boden).
func fx(n: String, pos: Vector2, groesse: float = 1.0, spiegeln: bool = false, kenn: String = "") -> void:
	_fx.append({"n": n, "pos": pos, "t": 0.0, "gr": groesse, "flip": spiegeln, "rot": 0.0, "k": kenn})


## Fliegender Effekt von `von` nach `nach` (Tempo in Bildpunkten je Sekunde); `bei_einschlag` beim Ankommen.
func geschoss(n: String, von: Vector2, nach: Vector2, tempo: float, groesse: float, bei_einschlag: Callable = Callable(), kenn: String = "") -> void:
	_geschosse.append({"n": n, "von": von, "nach": nach, "t": 0.0, "dauer": maxf(0.02, von.distance_to(nach) / tempo), "gr": groesse, "bei": bei_einschlag, "k": kenn})


## Schuss in der neuen Grafik, je nach Schussfarbe: Laser (Scharfschütze), Plasma, Laser der Battlesphäre oder Feuerstoß.
func neu_schuss(von: Vector2, nach: Vector2, farbe: Color, kenn: String = "") -> void:
	var links := nach.x < von.x
	if kenn != "" and TruppenGrafik.KENNFARBE.has(kenn):
		_kenn_schuss(von, nach, farbe, kenn, links)
		return
	match farbe.to_html(false):
		"9dff8a":
			geschoss("laser", von, nach, 1100.0, 0.5, fx.bind("treffer_g", nach, 0.5, links))
		"ff8ad8":
			geschoss("plasma", von, nach, 520.0, 0.5, fx.bind("treffer_p", nach, 0.55, links))
		"ff7ad9", "ff3ad0":
			strahl(von, nach, Color("ff4fd8"), 2.0)
			geschoss("sph", von, nach, 1300.0, 0.5, fx.bind("treffer_p", nach, 0.45, links))
		_:
			linie(von, nach, farbe)
			fx("muendung", von, 0.4, links)
			fx("treffer_c", nach, 0.45, links)


## 1.12. (E6, Paul): Schuss einer Truppe mit Stufe-2-Wahl – Geschoss, Mündung und Treffer in ihrer Kennfarbe (Wucht orange,
## Takt cyan, Stellung violett, Verbund stahl; STIL.md 8). Der Technogunner schießt dann Leuchtspur statt einer Linie.
func _kenn_schuss(von: Vector2, nach: Vector2, farbe: Color, kenn: String, links: bool) -> void:
	match farbe.to_html(false):
		"9dff8a":
			geschoss("laser", von, nach, 1100.0, 0.5, fx.bind("treffer_g", nach, 0.5, links, kenn), kenn)
		"ff8ad8":
			geschoss("plasma", von, nach, 520.0, 0.5, fx.bind("treffer_p", nach, 0.55, links, kenn), kenn)
		_:
			fx("muendung", von, 0.4, links, kenn)
			geschoss("laser", von, nach, 1500.0, 0.32, fx.bind("treffer_c", nach, 0.45, links, kenn), kenn)


## Blatt eines Effekts in den Tönen einer Kennfarbe: nach Helligkeit auf dunkel/mittel/hell der Kennfarbe, der helle
## Kern bleibt Weiß/Hellgrau (Glanz). Einmal je Blatt und Wahl umgefärbt.
var _fx_kenn := {}
const FX_TOENE := {"glut": ["7a4a2f", "d0503a", "e8945a"]}   # eigene Töne für Turm-Effekte (Lanze: Waffenglut)

func _fx_blatt_kenn(n: String, kenn: String) -> Texture2D:
	if kenn == "" or not (TruppenGrafik.KENNFARBE.has(kenn) or FX_TOENE.has(kenn) or kenn.begins_with("turm:")):
		return _fx_blatt(n)
	var schluessel := n + "|" + kenn
	if not _fx_kenn.has(schluessel):
		var b := _fx_blatt(n).get_image()
		if b.is_compressed():
			b.decompress()
		b.convert(Image.FORMAT_RGBA8)
		var t: Array = FX_TOENE[kenn] if FX_TOENE.has(kenn) else (turm_toene(kenn.substr(5)) if kenn.begins_with("turm:") else TruppenGrafik.KENNFARBE[kenn])
		var toene := [Color(str(t[0])), Color(str(t[1])), Color(str(t[2])), Color("e5e8e7")]
		if kenn.begins_with("turm:"):
			toene[3] = Color(str(t[2]))   # Block E6: Turmtreffer ganz in der Turmfarbe, auch die hellen Striche
		for y in b.get_height():
			for x in b.get_width():
				var c := b.get_pixel(x, y)
				if c.a8 == 0:
					continue
				var l := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
				var neu: Color = toene[0 if l < 0.3 else (1 if l < 0.55 else (2 if l < 0.93 else 3))]
				neu.a = c.a
				b.set_pixel(x, y, neu)
		_fx_kenn[schluessel] = ImageTexture.create_from_image(b)
	return _fx_kenn[schluessel]


## 1.12. (Block E6): dunkler, mittlerer und heller Ton einer Turmart aus ihrer Farbe (TURMARTEN.farbe), je auf die
## nächste Farbe aus palette.png gesetzt (STIL.md). Einmal je Turmart berechnet.
static var _turm_toene := {}
static var _palette: Array[Color] = []

static func turm_toene(art: String) -> Array:
	if _turm_toene.has(art):
		return _turm_toene[art]
	if _palette.is_empty():
		var pal: Image = (load(Werte.NEU + "palette.png") as Texture2D).get_image()
		if pal.is_compressed():
			pal.decompress()
		for y in pal.get_height():
			for x in pal.get_width():
				var c := pal.get_pixel(x, y)
				if c.a > 0.5 and not _palette.has(Color(c, 1.0)):
					_palette.append(Color(c, 1.0))
	var f := Color(str(Werte.TURMARTEN.get(art, {}).get("farbe", "7fe0ff")))
	var toene: Array = []
	for c: Color in [f.darkened(0.5), f.darkened(0.2), f.lightened(0.1)]:
		var beste: Color = c
		var abstand := INF
		for p: Color in _palette:
			var d := (c.r - p.r) * (c.r - p.r) * 0.3 + (c.g - p.g) * (c.g - p.g) * 0.59 + (c.b - p.b) * (c.b - p.b) * 0.11
			if d < abstand:
				abstand = d
				beste = p
		toene.append(beste.to_html(false))
	_turm_toene[art] = toene
	return toene


func _fx_weiter(delta: float) -> void:
	for e: Dictionary in _fx:
		e["t"] = float(e["t"]) + delta
	_fx = _fx.filter(func(e): return int(float(e["t"]) * float(FX[e["n"]][7])) < _fx_ende(e["n"]))
	var angekommen: Array = []
	for g: Dictionary in _geschosse:
		g["t"] = float(g["t"]) + delta
		if float(g["t"]) >= float(g["dauer"]):
			angekommen.append(g)
	for g: Dictionary in angekommen:
		_geschosse.erase(g)
		if (g["bei"] as Callable).is_valid():
			(g["bei"] as Callable).call()


func _fx_ende(n: String) -> int:
	var d: Array = FX[n]
	return int(d[9]) if int(d[9]) > 0 else int(d[3])


func _fx_bild(n: String, bild: int, pos: Vector2, gr: float, spiegeln: bool, winkel: float, kenn: String = "") -> void:
	var d: Array = FX[n]
	var b := bild % int(d[3])
	var w := float(d[1])
	var h := float(d[2])
	var quelle := Rect2((b % int(d[4])) * w, (b / int(d[4])) * h, w, h)
	var s := 2.0 * gr * (float(d[10]) if d.size() > 10 else 1.0)
	draw_set_transform(pos, winkel, Vector2(s * (-1.0 if spiegeln else 1.0), s))
	draw_texture_rect_region(_fx_blatt_kenn(n, kenn), Rect2(-float(d[5]), -float(d[6]), w, h), quelle)


func _zeichne_fx() -> void:
	for e: Dictionary in _fx:
		_fx_bild(e["n"], int(float(e["t"]) * float(FX[e["n"]][7])), e["pos"], e["gr"], e["flip"], 0.0, str(e.get("k", "")))
	for g: Dictionary in _geschosse:
		var p: Vector2 = (g["von"] as Vector2).lerp(g["nach"], clampf(float(g["t"]) / float(g["dauer"]), 0.0, 1.0))
		_fx_bild(g["n"], int(float(g["t"]) * 30.0), p, g["gr"], false, ((g["nach"] as Vector2) - (g["von"] as Vector2)).angle(), str(g.get("k", "")))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
