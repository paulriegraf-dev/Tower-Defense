class_name PaulWalzen
extends RefCounted
## Der Spielautomat über Paul im Zufallsbetrieb (Teil von PaulZauber, nur Bild; PaulAutomat ist die stillgelegte
## Timing-Fassung): drei Walzen in einem Gehäuse mit Krone, Lampen, Hebel,
## Gewinnlinie und Schild. Die Walzen zeigen das Symbol des Zaubers (Treffer) oder Füllsymbole aus dem Casino
## (Kirsche, Glocke, BAR, 7, Jeton, PaulMons); beim QVX-Jackpot die drei Grundzauber. Zeigen die ersten beiden Walzen
## schon den Treffer, läuft die dritte langsamer aus (Spannung). Gewinn: Lampen blinken, Münzen springen heraus, das
## Schild zeigt ×N (Multicast) bzw. +N Jetons. Wann welche Walze steht, sagt `stopp`; das Ergebnis würfelt PaulZauber.

const TEX := preload("res://assets/neu/ego/paul/symbole/walzen_paul.png")
const FUELL := ["kirsche", "glocke", "bar", "sieben", "jeton", "pm_frosch", "pm_bombe", "pm_sonne"]
const GRUND := ["goldregen", "gluecksbombe", "bannkreis"]   # QVX-Walzen: Q, X, V
const TEMPO := 14.0      # Symbole je Sekunde beim Drehen
const BREMS := 0.12      # Sekunden Auslauf einer Walze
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

var _rng := RandomNumberGenerator.new()   # eigene Würfel: die Spiel-Würfel (Prüfungen, Startwerte) bleiben unberührt
var _tex: Texture2D = TEX
var _saat := 0
var _qvx := false
var _spell := ""
var _ziel: Array[String] = []     # Symbol, auf dem jede Walze stehen bleibt
var _treffer: Array[bool] = []
var _stopp: Array[float] = []     # Sekunden, bis jede Walze steht
var _brems: Array[float] = []
var _land: Array[int] = []        # Index des Zielsymbols auf der Walze
var _gewinn_t := -1.0
var _muenzen: Array = []          # {p, v, rot, t} in Einheiten relativ zur Mitte


func _init() -> void:
	_rng.randomize()


## Neue Drehung: `walzen` = Elemente aus PaulZauber.rolle_walzen, `basis` = Zeit, bis die dritte Walze ohne Spannung
## stünde, `ende` = wann sie wirklich steht (länger bei Spannung).
func start(walzen: Array[String], element: String, spell: String, qvx: bool, basis: float, ende: float) -> void:
	_saat = _rng.randi()
	_qvx = qvx
	_spell = spell
	_ziel.clear()
	_treffer.clear()
	for e: String in walzen:
		var hit := (e == walzen[0] and walzen.count(e) == 3) if qvx else element.contains(e)   # `element`: alle Treffer-Elemente, z. B. "QX"
		_treffer.append(hit)
		if qvx:
			_ziel.append(GRUND[["Q", "X", "V"].find(e)])
		else:
			_ziel.append(spell if hit else FUELL[_rng.randi_range(0, FUELL.size() - 1)])
	_stopp = [basis / 3.0, basis * 2.0 / 3.0, ende]
	_brems = [BREMS, BREMS, BREMS + maxf(0.0, ende - basis)]
	_land.clear()
	for i in 3:
		_land.append(int(ceil(TEMPO * _stopp[i])) + 2)
	_gewinn_t = -1.0
	_muenzen.clear()


func stopp(i: int) -> float:
	return _stopp[i] if i < _stopp.size() else 0.0


## Gewinn steht fest: Lampen blinken, Münzen springen aus der Schale (`gross` = Jackpot: mehr).
func gewinn(gross: bool) -> void:
	_gewinn_t = 0.0
	for i in (16 if gross else 6):
		_muenzen.append({"p": Vector2(_rng.randf_range(-8.0, 8.0), HOCH - 2.0),
			"v": Vector2(_rng.randf_range(-45.0, 45.0), _rng.randf_range(-110.0, -60.0)),
			"rot": _rng.randf() * TAU, "t": -_rng.randf() * 0.25})


func weiter(dt: float) -> void:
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
	return px * 0.5


## Zeichnet den Automaten mit der Unterkante auf `anker`. `t` = Sekunden seit Beginn, `a` = Deckkraft,
## `schild` = Text im Gewinnschild (leer: keins).
func male(ci: CanvasItem, anker: Vector2, px: float, t: float, a: float, schild: String) -> void:
	var u := _einheit(px)
	var m := (anker - Vector2(0, HOCH * u)).round()
	var dreht := t < _stopp[2]
	var gewonnen := _gewinn_t >= 0.0
	var blink := gewonnen and int(_gewinn_t * 8.0) % 2 == 0
	# Krone mit dem Zaubersymbol
	var kr := m + Vector2(0, -HOCH * u)
	ci.draw_circle(kr, (KRONE + 1.5) * u, Color(GOLD.darkened(0.35), a))
	ci.draw_circle(kr, KRONE * u, Color(GOLD, a))
	ci.draw_circle(kr, (KRONE - 1.5) * u, Color(KORPUS, a))
	var sym := "jackpot" if _qvx else _spell
	PaulSymbole.zeichne(ci, sym, kr + Vector2(0, -2.0 * u), u * 0.38, Color(1, 1, 1, a))
	# Hebel (rechts): beim Start nach unten gezogen, federt zurück
	var zug := clampf(t / 0.12, 0.0, 1.0) if t < 0.12 else 1.0 - _feder(clampf((t - 0.12) / 0.35, 0.0, 1.0))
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
	# Lampen: drehen = Lauflicht, Gewinn = alle blinken, sonst gedimmt
	for i in LAMPEN:
		var lp := m + Vector2(lerpf(-30.0, 30.0, float(i) / (LAMPEN - 1)), -HOCH + 4.5) * u
		var an := false
		if gewonnen:
			an = (i % 2 == 0) == blink
		elif dreht:
			an = (int(t * (22.0 if _spannung(t) else 12.0)) + i) % 3 == 0
		var f := (GOLD if i % 2 == 0 else ROT) if an else Color(0.35, 0.3, 0.4)
		ci.draw_circle(lp, 1.8 * u, Color(f, a))
		if an:
			ci.draw_circle(lp, 3.0 * u, Color(f, 0.25 * a))
	# Walzen
	for i in 3:
		var wm := m + Vector2((i - 1) * (FENSTER.x + LUECKE), 1.0) * u
		var fen := Rect2(wm - FENSTER * u / 2.0, FENSTER * u)
		ci.draw_rect(fen, Color(CREME, a))
		var pos := _pos(i, t)
		var nach := t - _stopp[i]
		var hopser := 0.0
		if nach >= 0.0 and nach < 0.2:
			hopser = sin(nach / 0.2 * PI) * 2.5 * (1.0 - nach / 0.2)
		var tempo := _tempo(i, t)
		for j in range(int(floor(pos)) - 1, int(floor(pos)) + 3):
			var y := ((pos - float(j)) * SCHRITT + hopser) * u
			var name := _symbol(i, j)
			if tempo > 6.0:   # Bewegungsunschärfe
				_symbol_malen(ci, name, wm + Vector2(0, y - 4.0 * u), u, fen, Color(1, 1, 1, 0.3 * a))
			_symbol_malen(ci, name, wm + Vector2(0, y), u, fen, Color(1, 1, 1, (0.75 if tempo > 6.0 else 1.0) * a))
		# Schatten oben und unten: die Walze ist rund
		ci.draw_rect(Rect2(fen.position, Vector2(fen.size.x, 3.0 * u)), Color(0, 0, 0, 0.25 * a))
		ci.draw_rect(Rect2(fen.position + Vector2(0, fen.size.y - 3.0 * u), Vector2(fen.size.x, 3.0 * u)), Color(0, 0, 0, 0.25 * a))
		var rand := Color(0.55, 0.45, 0.6)
		if gewonnen and _treffer[i]:
			rand = GOLD if blink else GOLD.lightened(0.4)
		elif i == 2 and _spannung(t):
			rand = GOLD.lerp(ROT, 0.5 + 0.5 * sin(t * 30.0))
		ci.draw_rect(fen, Color(rand, a), false, maxf(1.0, (1.6 if rand != Color(0.55, 0.45, 0.6) else 0.8) * u))
	# Gewinnlinie
	var lf := (GOLD if blink else ROT) if gewonnen else ROT
	var lx := BREITE - 3.0
	ci.draw_line(m + Vector2(-lx, 1.0) * u, m + Vector2(lx, 1.0) * u, Color(lf, 0.55 * a), maxf(1.0, 0.6 * u))
	for s: float in [-1.0, 1.0]:
		var sp := m + Vector2(s * lx, 1.0) * u
		ci.draw_colored_polygon(PackedVector2Array([sp + Vector2(s * 2.0, -2.0) * u, sp + Vector2(s * 2.0, 2.0) * u, sp]), Color(lf, a))
	# Schild unten
	var sr := Rect2(m + Vector2(-14.0, HOCH - 7.0) * u, Vector2(28.0, 5.5) * u)
	ci.draw_rect(sr, Color(0.06, 0.03, 0.08, a))
	if schild != "" and gewonnen:
		var gr := int(maxf(12.0, 5.0 * u))
		Stil.schreibe_mittig(ci, sr.get_center() + Vector2(0, -gr * 0.05), schild, gr, Color(GOLD.lightened(0.3 if blink else 0.0), a))
	# Münzen aus der Schale
	for mz: Dictionary in _muenzen:
		if float(mz["t"]) < 0.0:
			continue
		var mp: Vector2 = m + (mz["p"] as Vector2) * u
		var br := absf(cos(float(mz["rot"])))
		var ma := a * clampf((1.3 - float(mz["t"])) / 0.3, 0.0, 1.0)
		if _tex != null:
			var g := Vector2(10.0 * maxf(0.15, br), 10.0) * u
			ci.draw_texture_rect_region(_tex, Rect2(mp - g / 2.0, g), Rect2(FUELL.find("jeton") * 16, 0, 16, 16), Color(1, 1, 1, ma))
		else:
			ci.draw_circle(mp, 3.0 * u, Color(GOLD, ma))


## Stellung der Walze `i` (in Symbolen): läuft mit TEMPO und bremst in `_brems[i]` Sekunden gleichmäßig auf das Ziel.
func _pos(i: int, t: float) -> float:
	var d := _stopp[i] - t
	var tb := _brems[i]
	var ziel := float(_land[i])
	if d <= 0.0:
		return ziel
	if d <= tb:
		return ziel - TEMPO * d * d / (2.0 * tb)
	return ziel - TEMPO * (d - tb / 2.0)


func _tempo(i: int, t: float) -> float:
	var d := _stopp[i] - t
	if d <= 0.0:
		return 0.0
	return TEMPO * minf(1.0, d / _brems[i])


## Die dritte Walze dreht noch, die ersten beiden stehen auf Treffern.
func _spannung(t: float) -> bool:
	return t >= _stopp[1] and t < _stopp[2] and _treffer[0] and _treffer[1] and _brems[2] > BREMS


func _symbol(i: int, j: int) -> String:
	if j == _land[i]:
		return _ziel[i]
	var h := absi(hash(Vector3i(_saat, i, j)))
	if _qvx:
		return GRUND[h % 3]
	if h % 4 == 0:
		return _spell
	return FUELL[(h / 4) % FUELL.size()]


## Symbol mittig bei `mitte`, auf das Walzenfenster `fen` beschnitten.
func _symbol_malen(ci: CanvasItem, name: String, mitte: Vector2, u: float, fen: Rect2, farbe: Color) -> void:
	var tex := _tex
	var quelle := Rect2()
	var i := FUELL.find(name)
	if i >= 0 and _tex != null:
		quelle = Rect2(i * 16, 0, 16, 16)
	elif PaulSymbole.hat(name):
		tex = PaulSymbole.textur()
		quelle = Rect2(PaulSymbole.feld(name) * PaulSymbole.ZELLE, 0, PaulSymbole.ZELLE, PaulSymbole.ZELLE)
	else:
		return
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
