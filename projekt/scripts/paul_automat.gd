class_name PaulAutomat
extends RefCounted
## Pauls Spielautomat (Teil von PaulZauber): drei Walzen mit den Elementen Q, X, V. Immer dreht genau eine Walze,
## langsam (ein Symbol je „walzen_takt“ s), damit man das Element abpassen kann. Jeder Zauber hält sie auf dem gerade
## gezeigten Element an (`rast`), dann dreht die nächste. Steht die dritte, gibt `rast` die drei Elemente zurück –
## PaulZauber wirkt ihren großen Zauber gratis. Nach „walzen_stehen“ s beginnt Walze 1 von vorn.
## Bild: Gehäuse mit Krone, Lampen, Hebel, Gewinnlinie und Schild; die drehende Walze leuchtet.

const STREIFEN := [["Q", "X", "V"], ["V", "Q", "X"], ["X", "V", "Q"]]   # Reihenfolge der Symbole je Walze
const SYMBOL := {"Q": "el_q", "X": "el_x", "V": "el_v"}
const FARBE := {"Q": Color("ffd66b"), "X": Color("b08fb0"), "V": Color("70d0da")}
const SCHRITT := 18.0    # Abstand der Symbole auf der Walze (Einheiten)
const FENSTER := Vector2(20.0, 24.0)
const LUECKE := 3.0
const BREITE := 38.0     # halbe Gehäusebreite
const HOCH := 22.0       # halbe Gehäusehöhe
const KRONE := 9.0
const LAMPEN := 7
const GOLD := Color("ffd66b")
const KORPUS := Color("2b1a3d")
const CREME := Color("f3e2c7")
const ROT := Color("e0503a")
const Stil := preload("res://scripts/ui/ui_stil.gd")

var stand: Array[String] = []     # angehaltene Walzen (0–3)
var tempo := 1.25                 # Symbole je Sekunde der drehenden Walze (PaulZauber setzt es jedes Bild)
var stehen_sek := 1.6
var krone := "jackpot"            # Symbol in der Krone (alle drei stehen: der Gratiszauber)
var _rng := RandomNumberGenerator.new()
var _pos: Array[float] = [0.0, 0.0, 0.0]    # Stellung je Walze in Symbolen
var _ziel: Array[float] = [0.0, 0.0, 0.0]   # hier rastet eine angehaltene Walze ein
var _rast_t: Array[float] = [-1.0, -1.0, -1.0]
var _voll_t := -1.0               # läuft: alle drei stehen
var _hebel_t := -1.0
var _t := 0.0
var _gewinn_t := -1.0
var _gross := false
var _muenzen: Array = []          # {p, v, rot, t} in Einheiten relativ zur Mitte


func _init() -> void:
	_rng.randomize()
	for i in 3:
		_pos[i] = float(_rng.randi_range(0, 2))


## Element, das die Walze `i` gerade auf der Gewinnlinie zeigt.
func zeigt(i: int) -> String:
	return STREIFEN[i][posmod(roundi(_pos[i]), 3)]


## Die drehende Walze ist die erste, die noch nicht steht (-1: alle stehen).
func dreht() -> int:
	return stand.size() if stand.size() < 3 and _voll_t < 0.0 else -1


## Ein Zauber hält die drehende Walze an. Steht danach die dritte: die drei Elemente, sonst leer.
func rast() -> Array[String]:
	var i := dreht()
	if i < 0:
		return []
	_ziel[i] = float(roundi(_pos[i]))
	_rast_t[i] = 0.0
	_hebel_t = 0.0
	stand.append(zeigt(i))
	if stand.size() < 3:
		return []
	_voll_t = 0.0
	return stand.duplicate()


## Gewinn: Lampen blinken, Münzen springen aus der Schale (`gross`: drei gleiche – mehr).
func gewinn(gross: bool) -> void:
	_gewinn_t = 0.0
	_gross = gross
	for i in (18 if gross else 7):
		_muenzen.append({"p": Vector2(_rng.randf_range(-8.0, 8.0), HOCH - 2.0),
			"v": Vector2(_rng.randf_range(-45.0, 45.0), _rng.randf_range(-110.0, -60.0)),
			"rot": _rng.randf() * TAU, "t": -_rng.randf() * 0.25})


func zuruecksetzen() -> void:
	stand.clear()
	_voll_t = -1.0
	_gewinn_t = -1.0
	_muenzen.clear()
	krone = "jackpot"
	for i in 3:
		_rast_t[i] = -1.0


func weiter(dt: float) -> void:
	_t += dt
	if _hebel_t >= 0.0:
		_hebel_t += dt
	if _voll_t >= 0.0:
		_voll_t += dt
		if _voll_t >= stehen_sek:
			zuruecksetzen()
	var i := dreht()
	if i >= 0:
		_pos[i] += tempo * dt
	for j in 3:
		if _rast_t[j] >= 0.0:
			_rast_t[j] += dt
			_pos[j] = move_toward(_pos[j], _ziel[j], dt * 6.0)
	if _gewinn_t >= 0.0:
		_gewinn_t += dt
	var noch: Array = []
	for m: Dictionary in _muenzen:
		m["t"] = float(m["t"]) + dt
		if float(m["t"]) < 0.0:
			noch.append(m)
			continue
		m["v"] = (m["v"] as Vector2) + Vector2(0, 240.0 * dt)
		m["p"] = (m["p"] as Vector2) + (m["v"] as Vector2) * dt
		m["rot"] = float(m["rot"]) + dt * 12.0
		if float(m["t"]) < 1.3:
			noch.append(m)
	_muenzen = noch


## Abstand vom Anker (über Pauls Kopf) bis zur Oberkante des Automaten in Bildpunkten.
static func oben(px: float) -> float:
	return (HOCH * 2.0 + KRONE) * _einheit(px)


static func _einheit(px: float) -> float:
	return px * 0.7


## Zeichnet den Automaten mit der Unterkante auf `anker`. `a` = Deckkraft, `schild` = Text im Schild (leer: keins).
func male(ci: CanvasItem, anker: Vector2, px: float, a: float, schild: String) -> void:
	var u := _einheit(px)
	var m := (anker - Vector2(0, HOCH * u)).round()
	var gewonnen := _gewinn_t >= 0.0 and _voll_t >= 0.0
	var blink := gewonnen and int(_gewinn_t * 8.0) % 2 == 0
	var laeuft := dreht()
	# Krone mit dem Symbol des Gratiszaubers
	var kr := m + Vector2(0, -HOCH * u)
	ci.draw_circle(kr, (KRONE + 1.5) * u, Color(GOLD.darkened(0.35), a))
	ci.draw_circle(kr, KRONE * u, Color(GOLD, a))
	ci.draw_circle(kr, (KRONE - 1.5) * u, Color(KORPUS, a))
	PaulSymbole.zeichne(ci, krone, kr + Vector2(0, -2.0 * u), u * 0.38, Color(1, 1, 1, a))
	# Hebel (rechts): bei jedem Anhalten kurz nach unten, federt zurück
	var zug := 0.0
	if _hebel_t >= 0.0 and _hebel_t < 0.5:
		zug = clampf(_hebel_t / 0.1, 0.0, 1.0) if _hebel_t < 0.1 else 1.0 - _feder(clampf((_hebel_t - 0.1) / 0.35, 0.0, 1.0))
	var winkel := lerpf(-1.25, 0.55, zug)
	var dreh := m + Vector2(BREITE * u, 4.0 * u)
	var kugel := dreh + Vector2(cos(winkel), sin(winkel)) * 18.0 * u
	ci.draw_line(dreh, kugel, Color(Color("c8c8d0"), a), maxf(1.0, 1.6 * u))
	ci.draw_circle(dreh, 2.2 * u, Color(KORPUS.lightened(0.2), a))
	ci.draw_circle(kugel, 3.2 * u, Color(ROT, a))
	ci.draw_circle(kugel + Vector2(-1.0, -1.0) * u, 1.2 * u, Color(1, 0.8, 0.75, a))
	# Gehäuse
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(KORPUS, 0.95 * a)
	sb.border_color = Color(GOLD, a)
	sb.set_border_width_all(int(maxf(2.0, 1.6 * u)))
	sb.set_corner_radius_all(int(5.0 * u))
	ci.draw_style_box(sb, Rect2(m - Vector2(BREITE, HOCH) * u, Vector2(BREITE, HOCH) * 2.0 * u))
	# Lampen: Lauflicht, Gewinn = alle blinken
	for i in LAMPEN:
		var lp := m + Vector2(lerpf(-30.0, 30.0, float(i) / (LAMPEN - 1)), -HOCH + 4.5) * u
		var an := (i % 2 == 0) == blink if gewonnen else (int(_t * 6.0) + i) % 3 == 0
		var f := (GOLD if i % 2 == 0 else ROT) if an else Color(0.35, 0.3, 0.4)
		ci.draw_circle(lp, 1.8 * u, Color(f, a))
		if an:
			ci.draw_circle(lp, 3.0 * u, Color(f, 0.25 * a))
	# Walzen
	for i in 3:
		var wm := m + Vector2((i - 1) * (FENSTER.x + LUECKE), 1.0) * u
		var fen := Rect2(wm - FENSTER * u / 2.0, FENSTER * u)
		var wartet := laeuft >= 0 and i > laeuft
		ci.draw_rect(fen, Color(CREME.darkened(0.45 if wartet else 0.0), a))
		var pos := _pos[i]
		var hopser := 0.0
		if _rast_t[i] >= 0.0 and _rast_t[i] < 0.2:
			hopser = sin(_rast_t[i] / 0.2 * PI) * 2.5 * (1.0 - _rast_t[i] / 0.2)
		for j in range(int(floor(pos)) - 1, int(floor(pos)) + 3):
			var y := ((pos - float(j)) * SCHRITT + hopser) * u
			var e: String = STREIFEN[i][posmod(j, 3)]
			_symbol_malen(ci, SYMBOL[e], wm + Vector2(0, y), u, fen, Color(1, 1, 1, (0.55 if wartet else 1.0) * a))
		ci.draw_rect(Rect2(fen.position, Vector2(fen.size.x, 3.0 * u)), Color(0, 0, 0, 0.25 * a))
		ci.draw_rect(Rect2(fen.position + Vector2(0, fen.size.y - 3.0 * u), Vector2(fen.size.x, 3.0 * u)), Color(0, 0, 0, 0.25 * a))
		var rand := Color(0.55, 0.45, 0.6)
		var dick := 0.8
		if i == laeuft:   # die drehende Walze leuchtet in der Farbe des gezeigten Elements
			rand = (FARBE[zeigt(i)] as Color).lightened(0.15 + 0.15 * sin(_t * 8.0))
			dick = 1.8
		elif i < stand.size():
			rand = GOLD if not gewonnen or blink else GOLD.lightened(0.4)
			dick = 1.4
		ci.draw_rect(fen, Color(rand, a), false, maxf(1.0, dick * u))
	# Gewinnlinie
	var lf := (GOLD if blink else ROT) if gewonnen else ROT
	var lx := BREITE - 3.0
	ci.draw_line(m + Vector2(-lx, 1.0) * u, m + Vector2(lx, 1.0) * u, Color(lf, 0.55 * a), maxf(1.0, 0.6 * u))
	for s: float in [-1.0, 1.0]:
		var sp := m + Vector2(s * lx, 1.0) * u
		ci.draw_colored_polygon(PackedVector2Array([sp + Vector2(s * 2.0, -2.0) * u, sp + Vector2(s * 2.0, 2.0) * u, sp]), Color(lf, a))
	# Schild unten
	var sr := Rect2(m + Vector2(-26.0, HOCH - 7.5) * u, Vector2(52.0, 6.5) * u)
	ci.draw_rect(sr, Color(0.06, 0.03, 0.08, a))
	if schild != "":
		var gr := int(maxf(12.0, 4.6 * u))
		Stil.schreibe_mittig(ci, sr.get_center() + Vector2(0, -gr * 0.05), schild, gr, Color(GOLD.lightened(0.3 if blink else 0.0), a))
	# Münzen aus der Schale
	for mz: Dictionary in _muenzen:
		if float(mz["t"]) < 0.0:
			continue
		var mp: Vector2 = m + (mz["p"] as Vector2) * u
		var br := absf(cos(float(mz["rot"])))
		var ma := a * clampf((1.3 - float(mz["t"])) / 0.3, 0.0, 1.0)
		var jt := PaulZauber.bild("jeton")
		if jt != null:
			var g := Vector2(10.0 * maxf(0.15, br), 10.0) * u
			ci.draw_texture_rect(jt, Rect2(mp - g / 2.0, g), false, Color(1, 1, 1, ma))
		else:
			ci.draw_circle(mp, 3.0 * u, Color(GOLD, ma))


## Symbol mittig bei `mitte`, auf das Walzenfenster `fen` beschnitten.
func _symbol_malen(ci: CanvasItem, name: String, mitte: Vector2, u: float, fen: Rect2, farbe: Color) -> void:
	var tex := PaulSymbole.textur()
	if tex == null or not PaulSymbole.hat(name):
		return
	var quelle := Rect2(PaulSymbole.feld(name) * PaulSymbole.ZELLE, 0, PaulSymbole.ZELLE, PaulSymbole.ZELLE)
	var ziel := Rect2(mitte - Vector2(8.0, 8.0) * u, Vector2(16.0, 16.0) * u)
	var r := ziel.intersection(fen)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var sk := quelle.size / ziel.size
	ci.draw_texture_rect_region(tex, r, Rect2(quelle.position + (r.position - ziel.position) * sk, r.size * sk), farbe)


## 0..1 → 0..1 mit Überschwingen (der Hebel federt zurück).
static func _feder(k: float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(k - 1.0, 3.0) + c * pow(k - 1.0, 2.0)
