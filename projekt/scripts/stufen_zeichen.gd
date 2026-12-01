class_name StufenZeichen
extends Node2D
## 29.11. Stufen v2, Teil Lesbarkeit: alle Zeichen der neuen Wahlen, die Verbund-Linien, das Hervorheben beim Klick
## (wie das Affendorf in Bloons) und die Klumpen-Warnung. Gezeichnet in Bildschirmkoordinaten über der Welt
## (main.welt_zu_bild) – dadurch sieht es in Klassisch, Vogelperspektive und HD-2D gleich aus. Nur mit Experimenten.

const GELB := Color("ffd34d")
const PINK := Color("ff6ad5")
const ROT := Color("ff5a4d")
const EIS := Color("bfefff")
const CYAN := Color("7fe0ff")

var spiel: Node
var werk: StufenV2
var _t := 0.0
var _s := 1.0          # Bildschirmpunkte je Weltpunkt (an der gerade gezeichneten Stelle)

## Was beim letzten Zeichnen hervorgehoben war (Tests, Fehlersuche): {"felder": [...], "truppen": n}
var hervorgehoben := {"felder": [], "truppen": 0}


func _process(delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.01)
	var an: bool = Werte.stufen_aktiv() and spiel._menue == null and spiel.ego == null
	if visible != an:
		visible = an
	if an:
		queue_redraw()


func _bild(p: Vector2) -> Vector2:
	return spiel.welt_zu_bild(p)


## Bildschirmpunkt über einer Weltstelle (Figuren stehen über ihrem Fußpunkt); setzt den Maßstab für die Stelle.
func _ueber(p: Vector2, hoch: float = 0.0) -> Vector2:
	var a := _bild(p)
	_s = maxf(0.2, _bild(p + Vector2(Werte.ZELLE, 0)).distance_to(a) / Werte.ZELLE)
	return a + Vector2(0, -hoch * _s)


## Wie _bild, aber auf der Höhe der Stelle `bezug` (HD-2D: Wallkrone oder Boden) – sonst zackten Ringe an Mauerkanten.
func _bild_wie(p: Vector2, bezug: Vector2) -> Vector2:
	if spiel.hd == null:
		return spiel.welt_zu_bild(p)
	var hoehe: float = spiel.hd.H if spiel.hd._hoch(spiel.karte.zelle_bei(bezug)) else 0.0
	return spiel.hd.kamera.unproject_position(spiel.hd._welt_3d(p, hoehe))


## Kreis am Boden bzw. auf der Wallkrone – folgt der Perspektive.
func _kreis(p: Vector2, radius: float, n: int = 24) -> PackedVector2Array:
	var punkte := PackedVector2Array()
	for i in n + 1:
		punkte.append(_bild_wie(p + Vector2.RIGHT.rotated(TAU * i / n) * radius, p))
	return punkte


func _feld_rahmen(z: Vector2i, farbe: Color, breite: float) -> void:
	var m: Vector2 = spiel.karte.mitte(z)
	var h := Werte.ZELLE * 0.5 - 2.0
	var punkte := PackedVector2Array()
	for d: Vector2 in [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h), Vector2(-h, -h)]:
		punkte.append(_bild_wie(m + d, m))
	draw_colored_polygon(punkte.slice(0, 4), Color(farbe, 0.16))
	draw_polyline(punkte, farbe, breite)


func _gestrichelt(a: Vector2, b: Vector2, farbe: Color, breite: float = 2.0) -> void:
	var l := a.distance_to(b)
	if l < 2.0:
		return
	var r := (b - a) / l
	var d := fmod(_t * 24.0, 12.0)
	while d < l:
		draw_line(a + r * d, a + r * minf(d + 7.0, l), farbe, breite)
		d += 12.0


## 1.12. (E6 Paket D): Zeichen als Pixel-Glyphen statt Vektorformen und Systemschrift – gleiche Pixelgröße wie die
## Figuren (2 Weltpixel je Glyphenpixel, mit dem Maßstab der Stelle), 1 px dunkle Kontur (#150520) rundum.
const KONTUR := Color("150520")
const ZIFFERN := {
	"0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"],
	"2": ["###", "..#", "###", "#..", "###"], "3": ["###", "..#", ".##", "..#", "###"],
	"4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "###", "..#", "###"],
	"6": ["###", "#..", "###", "#.#", "###"], "7": ["###", "..#", ".#.", ".#.", ".#."],
	"8": ["###", "#.#", "###", "#.#", "###"], "9": ["###", "#.#", "###", "..#", "###"],
	"+": ["...", ".#.", "###", ".#.", "..."], "−": ["...", "...", "###", "...", "..."],
	"-": ["...", "...", "###", "...", "..."], "%": ["#.#", "..#", ".#.", "#..", "#.#"],
	"×": ["...", "#.#", ".#.", "#.#", "..."],
}
const STERN := ["...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", "##...##"]
const KREUZ := ["...#...", "...#...", ".......", "##.#.##", ".......", "...#...", "...#..."]
const WARNUNG := ["....#....", "...###...", "...#o#...", "..##o##..", "..##o##..", ".#######.", ".###o###.", "#########"]   # o = Ausrufezeichen


func _px() -> float:
	return maxf(1.5, roundf(2.0 * _s * 2.0) / 2.0)


## Glyphe aus Zeichenreihen: "#" = farbe, "o" = hell (Glanz), "." = frei; mittig auf `mitte`, mit Kontur.
func _glyphe(mitte: Vector2, reihen: Array, farbe: Color, px: float, hell: Color = Color.WHITE) -> void:
	var h := reihen.size()
	var w := str(reihen[0]).length()
	var o := (mitte - Vector2(w, h) * px * 0.5).round()
	var kontur := Color(KONTUR, farbe.a * 0.9)
	for y in h:
		var r := str(reihen[y])
		for x in w:
			if r[x] != ".":
				draw_rect(Rect2(o + Vector2(x - 1, y - 1) * px, Vector2(px * 3.0, px * 3.0)), kontur)
	for y in h:
		var r := str(reihen[y])
		for x in w:
			if r[x] == "#":
				draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), farbe)
			elif r[x] == "o":
				draw_rect(Rect2(o + Vector2(x, y) * px, Vector2(px, px)), Color(hell, farbe.a))


## Zahl/Zeichenfolge in der 3×5-Pixelschrift (Ziffern, + − % ×); `groesse` wie früher die Schriftgröße (≈ Höhe).
func _text(p: Vector2, text: String, groesse: int, farbe: Color) -> void:
	var px := maxf(2.0, roundf(groesse / 5.0 * 2.0) / 2.0)
	var reihen: Array = ["", "", "", "", ""]
	for i in text.length():
		var g: Array = ZIFFERN.get(text[i], ["...", "...", "...", "...", "..."])
		for y in 5:
			reihen[y] += ("." if i > 0 else "") + str(g[y])
	_glyphe(p + Vector2(0, -2.5 * px), reihen, farbe, px)


func _stern(p: Vector2, r: float, farbe: Color) -> void:
	var px := maxf(2.0, roundf(r / 2.5 * 2.0) / 2.0)
	var reihen := STERN.duplicate()
	reihen[3] = ".##o##."   # Glanzpunkt in der Mitte
	_glyphe(p, reihen, farbe, px)


func _fadenkreuz(p: Vector2, r: float, farbe: Color) -> void:
	_pixelring(p, r, farbe)
	_glyphe(p, KREUZ, farbe, _px())


## Ring auf dem Pixelraster (Pixel an der Kreislinie, mit Kontur) statt einer glatten Linie.
func _pixelring(p: Vector2, r: float, farbe: Color) -> void:
	var px := _px()
	var n := maxi(8, int(TAU * r / px))
	var punkte := {}
	for i in n:
		var q := (p + Vector2.RIGHT.rotated(TAU * i / n) * r).snapped(Vector2(px, px))
		punkte[q] = true
	var g := maxf(2.0, px)
	var kontur := Color(KONTUR, farbe.a * 0.55)
	for q: Vector2 in punkte:
		draw_rect(Rect2(q - Vector2(1, 1), Vector2(g + 2.0, g + 2.0)), kontur)   # schmale Kontur, damit die Farbe trägt
	for q: Vector2 in punkte:
		draw_rect(Rect2(q, Vector2(g, g)), farbe)


## 30.11. (E3): Besatzung – die Figur ist im Turm unsichtbar; über dem Turm schwebt ihr Zeichen als Hologramm in der
## Kennfarbe der Stufe-2-Wahl (Pixel aus TruppenGrafik.ZEICHEN), mit Lichtkegel vom Turm und Zeilen-Flimmern.
func _besatzung_zeichen(e: Einheit) -> void:
	var sonst := Color(str(e.daten["schussfarbe"]))
	var hell := TruppenGrafik.kennton(e.wahl2, 2, sonst)
	var mittel := TruppenGrafik.kennton(e.wahl2, 1, sonst)
	var fuss: Vector2 = spiel.karte.mitte(e.posten_zelle) if e.posten_zelle != Karte.KEINE else e.position
	var boden := _ueber(fuss)
	if spiel.hd != null:
		boden = _bild_wie(fuss, fuss) - Vector2(0, 20.0 * _s)   # HD-2D: der Turm steht auf der Wallkrone und wirkt höher
	var spitze := boden - Vector2(0, 50.0 * _s)
	var px := 2.4 * maxf(0.7, _s)
	var unten := boden - Vector2(0, 72.0 * _s) + Vector2(0, sin(_t * 2.2 + fuss.x) * 2.0 * _s)
	var o := unten - Vector2(6.5 * px, 12.0 * px)
	var a := 0.82 + 0.12 * sin(_t * 11.0)
	var stoerung := fmod(_t + fuss.x * 0.01, 2.6) < 0.12   # kurzes Bildstören: jede dritte Zeile springt zur Seite
	draw_colored_polygon(PackedVector2Array([spitze, unten + Vector2(-5.5 * px, 0), unten + Vector2(5.5 * px, 0)]), Color(hell, 0.18))
	draw_circle(unten - Vector2(0, 6.0 * px), 9.5 * px, Color(hell, 0.14))   # Schein: hebt auch das graue Verbund-Zeichen ab
	draw_circle(unten - Vector2(0, 6.0 * px), 6.5 * px, Color(hell, 0.12))
	var reihen := TruppenGrafik.zeichen(e.wahl2)
	for y in reihen.size():
		var r := str(reihen[y])
		for x in r.length():
			if r[x] == "#":
				draw_rect(Rect2(o + Vector2(x - 1, y - 1) * px, Vector2(px * 3.0, px * 3.0)), Color("150520", 0.6 * a))
	for y in reihen.size():
		var r := str(reihen[y])
		var drueber := str(reihen[y - 1]) if y > 0 else ""
		var zeile := hell if (y + int(_t * 6.0)) % 4 != 0 else mittel
		var dx := 1.0 if stoerung and y % 3 == 1 else 0.0
		for x in r.length():
			if r[x] == "#":
				var oben_frei := drueber == "" or drueber[x] != "#"
				draw_rect(Rect2(o + Vector2(x + dx, y) * px, Vector2(px, px)), Color(Color.WHITE if oben_frei else zeile, a))


static func verbund_farbe(wahl2: String) -> Color:
	return GELB if wahl2 == "feuerleitung" else (ROT if wahl2 == "spaeher_turm" else PINK)


func _draw() -> void:
	if spiel == null or werk == null:
		return
	_pfuetzen()
	_hervorhebung()
	_verbund_linien()
	_gegner_zeichen()
	_truppen_zeichen()
	_klumpen()
	_blitze()


## 1.12. (E6, Paul): Plasmapfützen als Pixel-Lache ohne Kreislinie – Zellen auf dem Bildschirmraster innerhalb der
## (perspektivisch richtigen) Pfützenform, Glanz aus langsamem Rauschen, ausfransender Rand. Pink = Plasma, Eis = bremst.
const PFUETZE_PINK := [Color("644170"), Color("b0479a"), Color("ff6ad5"), Color("eed7d1")]
const PFUETZE_EIS := [Color("3f7c86"), Color("74b3bb"), Color("bfefff"), Color("e5e8e7")]

func _pfuetzen() -> void:
	for p: Dictionary in werk.pfuetzen:
		var rampe: Array = PFUETZE_EIS if bool(p["bremse"]) else PFUETZE_PINK
		var a := clampf(float(p["rest"]) / 0.6, 0.0, 1.0)
		var rand := _kreis(p["ort"], Werte.PFUETZE_RADIUS * Werte.ZELLE, 20)
		var form := rand.slice(0, rand.size() - 1)
		var mitte: Vector2 = _bild_wie(p["ort"], p["ort"])
		var box := Rect2(form[0], Vector2.ZERO)
		for q in form:
			box = box.expand(q)
		var px := _px()
		var x := floorf(box.position.x / px) * px
		while x <= box.end.x:
			var y := floorf(box.position.y / px) * px
			while y <= box.end.y:
				var c := Vector2(x, y) + Vector2(px, px) * 0.5
				if Geometry2D.is_point_in_polygon(c, form):
					var k := (c - mitte).length() / maxf(1.0, (box.size.x * 0.5))
					var fein := fposmod(sin(floorf(c.x / px) * 12.9898 + floorf(c.y / px) * 78.233 + floorf(_t * 6.0) * 3.1) * 43758.5, 1.0)
					if not (k > 0.8 and fein < (k - 0.8) * 4.0):
						var glanz := 0.5 + 0.5 * sin(c.x * 0.09 + c.y * 0.05 - _t * 2.0)
						var stufe := 0 if k > 0.86 else (1 if glanz < 0.5 else (2 if glanz < 0.9 else 3))
						draw_rect(Rect2(x, y, px, px), Color(rampe[stufe], a))
				y += px
			x += px


func _gegner_zeichen() -> void:
	for g: Gegner in spiel.gegner:
		if not is_instance_valid(g) or g._tot or (g.v2z.is_empty() and g.betaeubt <= 0.0):
			continue
		if g.v2z.has("ionen"):
			var fuss := _ueber(g.position, -8.0)
			var puls := 0.5 + 0.5 * sin(_t * 8.0)
			_pixelring(fuss, (14.0 + 3.0 * puls) * _s, Color(PINK, 0.8 + 0.2 * puls))
			_pixelring(fuss, (14.0 + 3.0 * puls) * _s - _px(), Color(Color("eed7d1"), 0.5 + 0.4 * puls))   # heller Innenring
			draw_circle(_ueber(g.position, 14.0), (8.0 + 2.0 * puls) * _s, Color(PINK, 0.18))
		if g.v2z.has("panzer"):
			var kopf := _ueber(g.position, 52.0)
			for i in 3:
				var o := kopf + Vector2(-16 + i * 6, -2 + (i % 2) * 5) * _s
				_glyphe(o, ["..#", ".o#", "###", "##.", "#.."], Color("b8c0c6"), _px(), Color("e5e8e7"))
			_text(kopf + Vector2(10, 5) * _s, "−%d" % roundi(float(g.v2z["panzer"])), 14, Color("e8eef6"))
		if g.betaeubt > 0.0:
			var oben := _ueber(g.position, 48.0)
			for i in 3:
				var w := _t * 7.0 + TAU * i / 3.0
				_stern(oben + Vector2(cos(w) * 14.0, sin(w) * 4.0) * _s, 5.0 * _s, GELB)


func _truppen_zeichen() -> void:
	for e: Einheit in spiel.einheiten:
		if not is_instance_valid(e) or e.wahl2 == "" and e.faehigkeit != "besatzung":
			continue
		if e.im_turm():
			_besatzung_zeichen(e)
		if e.in_batterie() and not e.im_turm():
			continue
		var richtung := 1.0
		if is_instance_valid(e.visier):
			richtung = signf(e.visier.position.x - e.position.x)
		match e.wahl2:
			"sperrfeuer":
				if is_instance_valid(e.visier) and e.sf_n >= 1:
					var plus := roundi(minf(Werte.SPERRFEUER_HOECHST, Werte.SPERRFEUER_JE * e.sf_n) * 100.0)
					_text(_ueber(e.position, 44.0), "+%d%%" % plus, 11 + plus / 10, GELB if plus < 50 else Color("ff9f1c"))
					draw_circle(_ueber(e.position + Vector2(18.0 * richtung, -10.0), 0.0), (2.0 + plus / 12.0) * _s, Color(1.0, 0.85, 0.4, 0.7))
			"ueberladung":
				if is_instance_valid(e.visier) and e._abkling > 0.0 and e._abkling < 0.8:
					var laden := 1.0 - e._abkling / 0.8
					var m := _ueber(e.position + Vector2(18.0 * richtung, -10.0), 0.0)
					draw_circle(m, (3.0 + 8.0 * laden) * _s, Color(PINK, 0.25 + 0.4 * laden))
					draw_circle(m, (1.5 + 3.0 * laden) * _s, Color(1, 1, 1, 0.5 + 0.5 * laden))
			"rueckstoss":
				if e.auf_wall() and is_instance_valid(e.visier):
					# „Lange Düse“: das längere Rohr zeigt zum Ziel
					var a := _ueber(e.position + Vector2(12.0 * richtung, -10.0), 0.0)
					var r := (_bild(e.visier.position) - a).normalized()
					draw_line(a, a + r * 20.0 * _s, Color("3a2436"), 5.0 * _s)
					draw_line(a + r * 4.0 * _s, a + r * 20.0 * _s, PINK, 2.0 * _s)


func _verbund_linien() -> void:
	var kreuze := {}   # Turm -> true: je Turm ein gemeinsames Fadenkreuz
	for e: Einheit in spiel.einheiten:
		if not is_instance_valid(e) or not StufenV2.ist_verbund(e.wahl2):
			continue
		var t := werk.verbund_turm(e)
		if t == Karte.KEINE:
			continue
		var farbe := verbund_farbe(e.wahl2)
		var turm_welt: Vector2 = spiel.karte.mitte(t)
		var turm := _ueber(turm_welt, 18.0)
		if not e.im_turm():
			_gestrichelt(_ueber(e.position, 18.0), turm, Color(farbe, 0.6), 2.0)
		if e.wahl2 != "plasmaleitung" and is_instance_valid(e.visier) and not kreuze.has(t):
			kreuze[t] = true
			var ziel := _ueber((e.visier as Node2D).position, 14.0)
			if e.wahl2 == "spaeher_turm":
				_gestrichelt(turm, ziel, Color(ROT, 0.85), 2.0)
				_pixelring(ziel, 9.0 * _s, ROT)
				_glyphe(ziel, ["#"], ROT, _px())
			else:
				draw_line(turm, ziel, Color(GELB, 0.35), 1.5)
				_fadenkreuz(ziel, 11.0 * _s, GELB)


## Klumpen-Warnung: ab HAUFEN_MIN eigenen Bodentruppen innerhalb HAUFEN_RADIUS (so sucht sich auch die Schleuder ihr Ziel).
func haufen() -> Array:
	var radius := Werte.HAUFEN_RADIUS * Werte.ZELLE
	var kandidaten: Array = []
	for e: Einheit in spiel.einheiten:
		if not is_instance_valid(e) or not e.bodentruppe():
			continue
		var nah: Array = []
		for f: Einheit in spiel.einheiten:
			if is_instance_valid(f) and f.bodentruppe() and e.position.distance_to(f.position) <= radius:
				nah.append(f)
		if nah.size() >= Werte.HAUFEN_MIN:
			kandidaten.append(nah)
	kandidaten.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	var gesehen := {}
	var orte: Array = []
	for nah: Array in kandidaten:
		if nah.any(func(f: Einheit) -> bool: return gesehen.has(f)):
			continue
		var mitte := Vector2.ZERO
		for f: Einheit in nah:
			gesehen[f] = true
			mitte += f.position
		orte.append(mitte / nah.size())
	return orte


func _klumpen() -> void:
	for ort: Vector2 in haufen():
		var p := _ueber(ort, 62.0)
		var gross := _px() * (1.6 + 0.1 * sin(_t * 6.0))   # pulsiert leicht in der Größe
		_glyphe(p, WARNUNG, Color("f0c040"), roundf(gross * 2.0) / 2.0, KONTUR)


func _blitze() -> void:
	for b: Dictionary in werk.blitze:
		var a := clampf(float(b["rest"]) / maxf(float(b["dauer"]), 0.01), 0.0, 1.0)
		var ort := _ueber(b["ort"], 8.0)
		match str(b["art"]):
			"doppel":
				for i in 2:
					_stern(ort + Vector2(-8 + 16 * i, -6 * i) * _s, (5.0 + 9.0 * (1.0 - a)) * _s, Color(1.0, 0.95, 0.6, a))
				_text(ort + Vector2(0, -18) * _s, "×2", 13, Color(1.0, 0.9, 0.4, a))
			"ruck":
				var bis := _ueber(b["bis"], 8.0)
				for o: float in [-5.0, 0.0, 5.0]:
					var quer := (bis - ort).orthogonal().normalized() * o * _s
					draw_line(ort + quer, bis + quer, Color(1, 1, 1, a * 0.8), 2.0)
				draw_circle(bis, 4.0 * _s * a, Color(1, 1, 1, a * 0.6))
			"stopp":
				for i in 6:
					var r := Vector2.RIGHT.rotated(TAU * i / 6.0 + 0.4)
					for j in 3:
						var q := (ort + r * (7.0 + j * 4.0 + 6.0 * (1.0 - a)) * _s).snapped(Vector2(_px(), _px()))
						draw_rect(Rect2(q, Vector2(_px(), _px())), Color(Color("f0c040") if j < 2 else Color("e8945a"), a))


# ------------------------------------------------------------------ Hervorheben beim Klick

func _truppe_markieren(e: Einheit, farbe: Color) -> void:
	draw_polyline(_kreis(e.position, 17.0 + 2.0 * sin(_t * 5.0)), farbe, 2.5)
	hervorgehoben["truppen"] = int(hervorgehoben["truppen"]) + 1


func _feld_markieren(z: Vector2i, farbe: Color, stark: bool = false) -> void:
	_feld_rahmen(z, Color(farbe, 0.75 + 0.25 * sin(_t * 5.0)), 3.0 if stark else 2.0)
	(hervorgehoben["felder"] as Array).append(z)


func _verbinde(turm: Vector2i, ziel_welt: Vector2, farbe: Color) -> void:
	var a := _ueber(spiel.karte.mitte(turm), 10.0)
	draw_line(a, _ueber(ziel_welt, 10.0), Color(farbe, 0.8), 2.0)


func _gewaehlte_zelle() -> Vector2i:
	if spiel._fabrikmenue != null and spiel._fabrikmenue.visible:
		return spiel._fabrikmenue.zelle
	if spiel._zieh_von != Karte.KEINE:
		return spiel._zieh_von
	return Karte.KEINE


func _hervorhebung() -> void:
	hervorgehoben = {"felder": [], "truppen": 0}
	var k: Karte = spiel.karte
	var z := _gewaehlte_zelle()
	if z != Karte.KEINE and k.ausbau.get(z, Karte.FREI) == Karte.TURM:
		_hebe_turm(z)
	elif z != Karte.KEINE and spiel.fabriken.has(z):
		_hebe_fabrik(z)
	if is_instance_valid(spiel._auswahl):
		var e: Einheit = spiel._auswahl
		var t := e.posten_zelle if e.im_turm() else werk.verbund_turm(e)
		if t != Karte.KEINE:
			_feld_markieren(t, verbund_farbe(e.wahl2), true)
			_verbinde(t, e.position, verbund_farbe(e.wahl2))
			_truppe_markieren(e, verbund_farbe(e.wahl2))


## Klick auf einen Turm: alle betroffenen Truppen und Stellungen.
func _hebe_turm(t: Vector2i) -> void:
	var k: Karte = spiel.karte
	var art := str(k.turm_art.get(t, ""))
	var farbe := Color(str((Werte.TURMARTEN.get(art, {}) as Dictionary).get("farbe", "7fe0ff")))
	var m := k.mitte(t)
	_feld_markieren(t, farbe, true)
	if art == "funk":
		var weite := float(k.turm_wert(t, "reichweite"))
		for s: Vector2i in k.ausbau:
			if k.ausbau[s] != Karte.STELLUNG:
				continue
			var nah := Vector2(s - t).length() <= weite
			if nah or (k.turm_aktiv(t) and werk.funk_zusatz(s) < 1.0):   # auch die Stellungen, die ein Späher dazuholt
				_feld_markieren(s, farbe)
				_verbinde(t, k.mitte(s), farbe)
				var inhaber: Variant = k.posten.get(s)
				if inhaber != null and is_instance_valid(inhaber) and inhaber.in_stellung():
					_truppe_markieren(inhaber, farbe)
	elif art == "heil":
		var weite_px := float(k.turm_wert(t, "reichweite")) * Werte.ZELLE
		for s: Vector2i in k.ausbau:
			if k.ausbau[s] == Karte.STELLUNG and k.mitte(s).distance_to(m) <= weite_px:
				_feld_markieren(s, farbe)
		for e: Einheit in spiel.einheiten:
			if is_instance_valid(e) and not e.in_batterie() and m.distance_to(e.position) <= weite_px:
				_truppe_markieren(e, farbe)
				_verbinde(t, e.position, farbe)
	# Verbund-Partner und Besatzung
	for e: Einheit in werk.partner(t):
		var f2 := verbund_farbe(e.wahl2)
		_truppe_markieren(e, f2)
		_verbinde(t, e.position, f2)
		if e.in_stellung():
			_feld_markieren(e.posten_zelle, f2)
	var drin: Variant = werk.tuerme.get(t)
	if drin != null and is_instance_valid(drin):
		_truppe_markieren(drin, Color(str(drin.daten["schussfarbe"])))
	# Fabriken, die dazugehören – auch in der Bauphase, wenn noch keine Truppe steht
	for f: Vector2i in spiel.fabriken:
		var daten: Dictionary = spiel.fabriken[f]
		if (daten.get("tuerme", []) as Array).has(t):
			_feld_markieren(f, GELB, true)
			_verbinde(t, k.mitte(f), GELB)
		var wahl := str(daten.get("wahl2", ""))
		if not StufenV2.ist_verbund(wahl):
			continue
		for s: Vector2i in spiel.zugewiesen(f):
			if werk.naechster_turm(s, StufenV2.verbund_arten(wahl)) == t:
				_feld_markieren(s, verbund_farbe(wahl))
				_feld_markieren(f, verbund_farbe(wahl))
				_verbinde(t, k.mitte(s), verbund_farbe(wahl))


## Klick auf eine Fabrik mit Verbund oder Besatzung: ihre Türme.
func _hebe_fabrik(f: Vector2i) -> void:
	var k: Karte = spiel.karte
	var daten: Dictionary = spiel.fabriken[f]
	var wahl := str(daten.get("wahl2", ""))
	if str(daten.get("faehigkeit", "")) == "besatzung":
		for t: Vector2i in werk.zugewiesene_tuerme(f):
			_feld_markieren(t, GELB, true)
			_verbinde(t, k.mitte(f), GELB)
	if StufenV2.ist_verbund(wahl):
		var farbe := verbund_farbe(wahl)
		for s: Vector2i in spiel.zugewiesen(f):
			var t := werk.naechster_turm(s, StufenV2.verbund_arten(wahl))
			if t != Karte.KEINE:
				_feld_markieren(t, farbe, true)
				_feld_markieren(s, farbe)
				_verbinde(t, k.mitte(s), farbe)
	for e: Einheit in spiel.einheiten:
		if not is_instance_valid(e) or e.fabrik_zelle != f:
			continue
		var t := e.posten_zelle if e.im_turm() else werk.verbund_turm(e)
		if t != Karte.KEINE:
			_feld_markieren(t, verbund_farbe(wahl), true)
			_verbinde(t, e.position, verbund_farbe(wahl))
			_truppe_markieren(e, verbund_farbe(wahl))
