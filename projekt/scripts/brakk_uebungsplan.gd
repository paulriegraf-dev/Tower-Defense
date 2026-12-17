class_name BrakkUebungsplan
extends RefCounted
## Plan der Übungshalle (Brakk-Tutorial): drei getrennte Bereiche, die man vom Start aus sieht – Schießstand (cyan),
## Parkour (gelb) und Gefecht (rot, in einer eigenen Ecke). Zwischen den Bereichen liegen mindestens LUECKE freie Felder;
## keiner berührt die Basis oder Brakks Start. Passt der Parkour nicht mit voller Lücke, wird er weiter weg gesucht,
## nicht enger gelegt (die Lücke zählt vor der Nähe). Gerechnet in Feldern; gebaut wird in BrakkTutorial.

const LUECKE := 3                       # freie Felder zwischen zwei Bereichen
const STAND_VOR := [3, 4, 5, 6, 7, 8]          # Abstände Start → Standplatz des Schützen
const STAND_SUCHE := 5                  # so weit quer zum Start wird der Schießstand gesucht
const PARKOUR_LANG := 18                # Parkour: Startfeld bis spätestes Ziel (nach links)
const BASIS_LUFT := 1                   # Felder Luft um die Basis
const PULT_TERMINAL := 3.5              # Pult mindestens so weit von der Basismitte (Lichtterminal 2,5)
const BOGEN_SPANNE := 75.0              # Grad zwischen den beiden Torbögen, vom Start gesehen (Sichtfeld quer 94° bei 4:3)
const BOGEN_ABSTAND := 3.0              # Felder: näher ragt das Schild oben aus dem Bild (Startblick leicht gehoben)

var tut: BrakkTutorial
var stand := Karte.KEINE                # Standplatz des Schützen hinter der Theke
var richtung := Vector2.LEFT            # Schussrichtung
var parkour := Karte.KEINE              # Startfeld des Parkours (der Lauf geht nach links)
var gefecht := Karte.KEINE              # Pult des Gefechts
var zellen := {}                        # Bereich ("stand", "parkour", "gefecht") -> Array[Vector2i]
var luecke_parkour := 0                 # tatsächliche Lücke des Parkours (zur Prüfung)
var blick_start := Vector2.ZERO         # Brakk landet mit diesem Blick: mitten zwischen den beiden Torbögen
var alles_im_blick := false             # beide Torbögen passen in den Startblick (sonst ging die Lücke vor)
var _parkour_liste: Array = []          # mögliche Parkours [Startfeld, Felder]; hängen nicht vom Schießstand ab


func _init(t: BrakkTutorial) -> void:
	tut = t


## Alles planen. `b`: Brakks Start, `blick`: Blickrichtung beim Start.
func planen(b: Vector2i, blick: Vector2) -> void:
	# Reihenfolge der Ziele: volle Lücke zum Parkour, dann beide Torbögen in einem Blick, dann der Wert des Schießstands.
	# Schießstände mit weit genug entferntem Bogen kommen zuerst dran; gesucht wird, bis ein Plan alles erfüllt.
	var staende := _stand_kandidaten(b, blick)
	var sichtbare := staende.filter(func(st: Array) -> bool: return _weit(stand_bogen(st[0], st[1]), b))
	staende = sichtbare.slice(0, 40) + staende.filter(func(st: Array) -> bool: return not sichtbare.has(st)).slice(0, 8)
	var bester := -INF
	for st: Array in staende:
		var s: Vector2i = st[0]
		var d: Vector2 = st[1]
		var sz := _stand_zellen(s, d, st[2])
		var p := _parkour_suchen(b, stand_bogen(s, d), _gesperrt(sz))
		if p[0] == Karte.KEINE:
			continue
		var im_blick := beide_im_blick(stand_bogen(s, d), parkour_bogen(p[0]), b)
		var wert := 1000.0 * float(mini(p[1], LUECKE)) + (100.0 if im_blick else 0.0) + float(st[3])
		if wert > bester:
			bester = wert
			stand = s
			richtung = d
			zellen["stand"] = sz
			parkour = p[0]
			luecke_parkour = p[1]
			alles_im_blick = im_blick
		if int(p[1]) >= LUECKE and im_blick:
			break
	if parkour != Karte.KEINE:
		var mitte := Vector2(b) + Vector2(0.5, 0.5)
		blick_start = ((stand_bogen(stand, richtung) - mitte).normalized() + (parkour_bogen(parkour) - mitte).normalized()).normalized()
	if stand == Karte.KEINE and not staende.is_empty():
		stand = staende[0][0]   # kein Parkour möglich: nur der Schießstand
		richtung = staende[0][1]
		zellen["stand"] = _stand_zellen(stand, richtung, staende[0][2])
	if stand == Karte.KEINE:
		return
	if parkour != Karte.KEINE:
		zellen["parkour"] = parkour_zellen(parkour)
	var alle: Array[Vector2i] = []
	for n: String in zellen:
		alle.append_array(zellen[n])
	gefecht = _gefecht_suchen(b, _gesperrt(alle))
	if gefecht != Karte.KEINE:
		zellen["gefecht"] = _block(gefecht, 1)


# ------------------------------------------------------------------ Schießstand

## Kandidaten [Standplatz, Richtung, Bahnen, Wert], bester zuerst: viele breite Bahnen, nah am Start, in Blickrichtung.
func _stand_kandidaten(b: Vector2i, blick: Vector2) -> Array:
	var aus: Array = []
	var k: Karte = tut.spiel.karte
	var ss := BrakkSchiessstand.new(tut)
	for d: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2.RIGHT]:
		var quer := Vector2i(Vector2(-d.y, d.x))
		for vor: int in STAND_VOR:
			for seit in range(-STAND_SUCHE, STAND_SUCHE + 1):
				var s := b + Vector2i(d) * vor + quer * seit
				if not _frei(s) or not _frei(s - Vector2i(d)) or not _frei(s + Vector2i(d) * 4):
					continue
				var bahnen := ss._bahnen_fuer(s, d)
				if bahnen.size() < 2:
					continue
				var sz := _stand_zellen(s, d, bahnen)
				if sz.has(b) or not _alle_frei_von_basis(sz):
					continue
				var wert := 0.0
				for l: Dictionary in bahnen:
					wert += 1.0 + float(l["halb"])
				wert += 2.0 * blick.dot(d) - 0.4 * float(absi(seit)) - 0.3 * float(vor)
				aus.append([s, d, bahnen, wert])
	aus.sort_custom(func(a: Array, c: Array) -> bool: return float(a[3]) > float(c[3]))
	return aus


## Felder des Schießstands: vom Torbogen hinter dem Schützen bis zum Kugelfang, quer so breit wie Theke und Kisten.
func _stand_zellen(s: Vector2i, d: Vector2, bahnen: Array) -> Array[Vector2i]:
	var tief := 2.0
	for l: Dictionary in bahnen:
		tief = maxf(tief, BrakkSchiessstand.BAHN_ABSTAND[int(l["nr"])] + 1.3)
	var quer := Vector2(-d.y, d.x)
	var aus: Array[Vector2i] = []
	var mitte := Vector2(s) + Vector2(0.5, 0.5)
	for t in range(-1, ceili(tief) + 1):
		for q in range(-3, 4):
			var z := Vector2i((mitte + d * float(t) + quer * float(q)).floor())
			if not aus.has(z):
				aus.append(z)
	return aus


# ------------------------------------------------------------------ Parkour

## Startfeld mit der größten Lücke (bis LUECKE), dann Torbogen mit dem Schießstand-Bogen `sb` in einem Blick, dann nah
## am Start. Ergebnis [Feld, Lücke].
func _parkour_suchen(b: Vector2i, sb: Vector2, sperre: Dictionary) -> Array:
	var bester := Karte.KEINE
	var beste_luecke := -1
	var bester_wert := INF
	if _parkour_liste.is_empty():
		for y in Werte.ZEILEN:
			for x in Werte.SPALTEN:
				var q := Vector2i(x, y)
				if tut._parkour_passt(q) and _ziel_von(q) != Karte.KEINE:
					var qz := parkour_zellen(q)
					if not qz.has(b) and _alle_frei_von_basis(qz):
						_parkour_liste.append([q, qz])
	for e: Array in _parkour_liste:
		var p: Vector2i = e[0]
		var pz: Array[Vector2i] = e[1]
		var luecke := LUECKE
		for z: Vector2i in pz:
			luecke = mini(luecke, int(sperre.get(z, LUECKE)))
		var wert := Vector2(p - b).length() + (0.0 if beide_im_blick(sb, parkour_bogen(p), b) else 1000.0)
		if luecke > beste_luecke or (luecke == beste_luecke and wert < bester_wert):
			beste_luecke = luecke
			bester_wert = wert
			bester = p
	return [bester, beste_luecke]


## Ziel des Parkours: das erste freie Feld 14 bis 18 Felder links vom Start.
func _ziel_von(p: Vector2i) -> Vector2i:
	var k: Karte = tut.spiel.karte
	for dx: int in [-16, -15, -17, -18, -14]:
		var z := p + Vector2i(dx, 0)
		if z.x >= Werte.ZONE_SPALTEN and k.in_karte(z) and k.ist_begehbar(z) and k.ist_frei(z) and not k.ist_basis(z):
			return z
	return Karte.KEINE


func parkour_zellen(p: Vector2i) -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	var bis := _ziel_von(p).x if _ziel_von(p) != Karte.KEINE else p.x - PARKOUR_LANG
	for x in range(bis, p.x + 1):
		for dy in [-1, 0, 1]:
			aus.append(Vector2i(x, p.y + dy))
	return aus


# ------------------------------------------------------------------ Gefecht

## Pult des Gefechts: möglichst in einer Hallenecke, mit voller Lücke zu den anderen Bereichen, nicht auf einem Weg.
func _gefecht_suchen(b: Vector2i, sperre: Dictionary) -> Vector2i:
	var k: Karte = tut.spiel.karte
	var weg := {}
	for r: Dictionary in k.routen:
		for z: Vector2i in r.get("weg", []):
			weg[z] = true
	var ecken: Array[Vector2] = [Vector2(0, 0), Vector2(Werte.SPALTEN, 0), Vector2(0, Werte.ZEILEN), Vector2(Werte.SPALTEN, Werte.ZEILEN)]
	var bester := Karte.KEINE
	var bester_wert := INF
	for y in range(1, Werte.ZEILEN - 1):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 1):
			var g := Vector2i(x, y)
			var block := _block(g, 1)
			if block.has(b) or not _alle_frei_von_basis(block):
				continue
			var ok := true
			var luecke := LUECKE
			for z: Vector2i in block:
				ok = ok and k.in_karte(z) and k.ist_begehbar(z) and k.ist_frei(z) and not k.checkpoints.has(z)
				luecke = mini(luecke, int(sperre.get(z, LUECKE)))
			if not ok or Vector2(g).distance_to(Vector2(k.basis)) < PULT_TERMINAL:
				continue
			var ecke := INF
			for e: Vector2 in ecken:
				ecke = minf(ecke, (Vector2(g) + Vector2(0.5, 0.5)).distance_to(e))
			var wert := 100.0 * float(LUECKE - luecke) + ecke + (6.0 if weg.has(g) else 0.0) + 0.15 * Vector2(g - b).length()
			if wert < bester_wert:
				bester_wert = wert
				bester = g
	return bester


# ------------------------------------------------------------------ Hilfen

## Mitte des Torbogens hinter dem Schützen (Felder, wie BrakkUebung).
static func stand_bogen(s: Vector2i, d: Vector2) -> Vector2:
	return Vector2(s) + Vector2(0.5, 0.5) - d * 1.5


## Mitte des Startbogens am Parkour (Felder, wie BrakkUebung).
static func parkour_bogen(p: Vector2i) -> Vector2:
	return Vector2(float(p.x) + 1.0, float(p.y) + 0.5)


static func _weit(punkt: Vector2, b: Vector2i) -> bool:
	return punkt.distance_to(Vector2(b) + Vector2(0.5, 0.5)) >= BOGEN_ABSTAND


## Passen beide Torbögen vom Start aus in einen Blick (und stehen weit genug weg, dass ihre Schilder im Bild sind)?
static func beide_im_blick(a: Vector2, c: Vector2, b: Vector2i) -> bool:
	var m := Vector2(b) + Vector2(0.5, 0.5)
	return _weit(a, b) and _weit(c, b) and rad_to_deg(absf((a - m).angle_to(c - m))) <= BOGEN_SPANNE


func _frei(z: Vector2i) -> bool:
	var k: Karte = tut.spiel.karte
	return z.x >= Werte.ZONE_SPALTEN and k.in_karte(z) and k.ist_begehbar(z) and k.ist_frei(z) and not k.ist_basis(z)


func _alle_frei_von_basis(zs: Array[Vector2i]) -> bool:
	var k: Karte = tut.spiel.karte
	for z: Vector2i in zs:
		for dy in range(-BASIS_LUFT, BASIS_LUFT + 1):
			for dx in range(-BASIS_LUFT, BASIS_LUFT + 1):
				if k.ist_basis(z + Vector2i(dx, dy)):
					return false
	return true


func _block(m: Vector2i, r: int) -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			aus.append(m + Vector2i(dx, dy))
	return aus


## Felder um einen Bereich herum mit ihrem Abstand an freien Feldern (−1 = im Bereich, 0 = daneben … LUECKE − 1).
func _gesperrt(zs: Array[Vector2i]) -> Dictionary:
	var aus := {}
	for z: Vector2i in zs:
		for dy in range(-LUECKE, LUECKE + 1):
			for dx in range(-LUECKE, LUECKE + 1):
				var n := maxi(absi(dx), absi(dy)) - 1
				var f := z + Vector2i(dx, dy)
				aus[f] = mini(int(aus.get(f, LUECKE)), n)
	return aus


## Kleinste Zahl freier Felder zwischen zwei Bereichen (Prüfung).
func luecke(a: String, c: String) -> int:
	var m := 1000
	for z: Vector2i in zellen.get(a, []):
		for w: Vector2i in zellen.get(c, []):
			m = mini(m, maxi(absi(z.x - w.x), absi(z.y - w.y)) - 1)
	return m
