class_name BrakkHandbild
extends RefCounted
## 1.12. (Block G2): Brakks linke Hand als Handschuh nach dem neuen Brakk-Design (PixelLab, `assets/neu/ego/g/handschuh.png`,
## 64×96 je Bild, 6 Spalten × 5 Zeilen). Zeilen = Zustände, jedes Bild bringt seine Ankerpunkte mit (Ringe je Finger,
## Lichtpunkt, Fingerspitze). Die Ringe sitzen als kleine Fassungen (RingBilder.finger) auf den Fingern: der aktive
## leuchtet, die übrigen glimmen; beim Ringwechsel verglimmt der alte und der neue leuchtet mit Lichtkreis und Funken auf.
## Fehlt das Sheet, zeichnet BrakkAnzeige wie bisher die alte Ringhand (Rückfall). Nur Brakk, nur am PC.
## Teil der Ego-Sicht wie BrakkRinge (`ego.hand`, angelegt in EgoModus._init).

const SHEET := "res://assets/neu/ego/g/handschuh.png"
const ZELLE := Vector2(64, 96)

enum { RUHE, ZEIGEN, TREPPE, FAUST, WECHSEL }
const BILDER := [4, 3, 4, 4, 6]          # Bilder je Zeile
const TAKT := [3.0, 6.0, 14.0, 16.0, 10.0]   # Bilder je Sekunde

## Anker je Zeile und Bild (Bildpunkte im 64×96-Bild). Ringe in der Reihenfolge der Finger aus BrakkFortschritt:
## Mittelfinger, Ringfinger, Zeigefinger, kleiner Finger, Daumen (Mitte des Bands).
const _R0 := [Vector2(30, 39), Vector2(22, 40), Vector2(40, 40), Vector2(16, 42), Vector2(50, 50)]
const _RZ := [Vector2(32, 41), Vector2(24, 42), Vector2(41, 42), Vector2(18, 44), Vector2(48, 48)]   # Zeigen: Finger eingerollt
const _RF2 := [Vector2(30, 41), Vector2(23, 42), Vector2(40, 42), Vector2(17, 44), Vector2(48, 50)]  # Faust halb
const _RF := [Vector2(31, 43), Vector2(24, 44), Vector2(40, 44), Vector2(18, 46), Vector2(47, 50)]   # Faust zu
const RING_ANKER := [
	[_R0, [Vector2(29, 39), Vector2(22, 40), Vector2(39, 40), Vector2(15, 42), Vector2(50, 50)],
		[Vector2(28, 40), Vector2(21, 40), Vector2(38, 40), Vector2(14, 42), Vector2(49, 50)],
		[Vector2(29, 39), Vector2(22, 40), Vector2(39, 40), Vector2(15, 42), Vector2(50, 50)]],
	[_RZ, _RZ, _RZ],
	[_R0, _R0, _R0, _R0],
	[_R0, _RF2, _RF, _RF],
	[_R0, [Vector2(29, 40), Vector2(21, 41), Vector2(39, 39), Vector2(15, 42), Vector2(50, 51)],
		[Vector2(30, 41), Vector2(22, 41), Vector2(40, 41), Vector2(16, 43), Vector2(51, 52)],
		[Vector2(30, 40), Vector2(22, 40), Vector2(40, 40), Vector2(16, 42), Vector2(50, 50)],
		[Vector2(29, 40), Vector2(21, 41), Vector2(39, 39), Vector2(15, 42), Vector2(50, 51)], _R0],
]
const LICHT := Vector2(29, 59)           # Energieknoten auf dem Handrücken
const SPITZE := Vector2(40, 26)          # Zeigefingerspitze (Ruhe)
const SPITZE_ZEIGEN := Vector2(41, 18)   # über der Fingerspitze, wo das Hologramm schwebt
const SPITZE_FAUST := Vector2(31, 37)    # Knöchel der geschlossenen Faust
const WECHSEL_ALT := 3                   # Bilder: der alte Ring verglimmt, dann leuchtet der neue auf

var ego: EgoModus
var _tex: Texture2D = null
var _geladen := false
var _zeile := RUHE
var _bild := 0
var _start_ms := 0                       # Beginn der laufenden Einmal-Bewegung (Treppe, Faust)
var _treppe_vorher := false
var _faust_vorher := false
var _funken: Array = []                  # [Lage (Bildpunkte im Handbild), Tempo, Rest (s), Farbe]
var _funken_ms := 0
var wechsel_alt := -1                    # Index des vorher aktiven Rings (BrakkRinge._ring_waehlen)
var zwang := -1                          # nur für Bild-Werkzeuge: diese Zeile zeigen (-1 = nach Spiellage)


func _init(e: EgoModus) -> void:
	ego = e


## Sheet da? (sonst Rückfall auf die alte Ringhand)
func da() -> bool:
	if not _geladen:
		_geladen = true
		if ResourceLoader.exists(SHEET):
			_tex = load(SHEET)
	return _tex != null


## Zustand nach Brakks Lage: Ringwechsel > Treppe (einmal) > Faust (Säule bestätigt, Anker) > Zeigen (Bauen, Säule zielen) > Ruhe.
func _zustand() -> void:
	var jetzt := Time.get_ticks_msec()
	var f := ego.brakk.fortschritt if ego.brakk != null else null
	var treppe: bool = ego.lichtwerk._treppe_aufbau >= 0.0 or ego._klettern >= 0.0
	var faust: bool = ego.saeule._saeule_ziel != Vector2.INF or ego.lichtwerk._anker >= 0.0 or ego.lichtwerk._haken >= 0.0
	if treppe and not _treppe_vorher:
		_start_ms = jetzt
	if faust and not _faust_vorher:
		_start_ms = jetzt
	_treppe_vorher = treppe
	_faust_vorher = faust
	var lauf := float(jetzt - _start_ms) / 1000.0
	if zwang >= 0:
		_zeile = zwang   # Bild-Werkzeuge: Zeile erzwingen, läuft in Schleife
		_bild = int(jetzt / 1000.0 * TAKT[zwang]) % BILDER[zwang]
	elif f != null and f.wechsel_rest > 0.0:
		_zeile = WECHSEL
		_bild = clampi(int((1.0 - f.wechsel_rest / BrakkFortschritt.WECHSEL_SEK) * 6.0), 0, 5)
	elif treppe and lauf * TAKT[TREPPE] < BILDER[TREPPE]:
		_zeile = TREPPE
		_bild = int(lauf * TAKT[TREPPE])
	elif faust:
		_zeile = FAUST
		_bild = mini(int(lauf * TAKT[FAUST]), BILDER[FAUST] - 1)   # schließt und bleibt zu
	elif ego.saeule._saeule_zielt or ego.spiel.werkzeug != Karte.FREI:
		_zeile = ZEIGEN
		_bild = int(jetzt / 1000.0 * TAKT[ZEIGEN]) % BILDER[ZEIGEN]
	else:
		_zeile = RUHE
		_bild = int(jetzt / 1000.0 * TAKT[RUHE]) % BILDER[RUHE]


func zeile() -> int:
	return _zeile


## Fingerspitze im Handbild (für den Wirbel der Lichtsäule): beim Zeigen über dem Finger, in der Faust über den Knöcheln.
func spitze() -> Vector2:
	if _zeile == ZEIGEN:
		return SPITZE_ZEIGEN
	return SPITZE_FAUST if _zeile == FAUST else SPITZE


## Handschuh zeichnen: `rp` = linke obere Ecke (Bildschirm), `wpx` = Bildpunkt, `auf` = 0..1 (taucht auf).
func zeichnen(rp: Vector2, wpx: float, auf: float) -> void:
	_zustand()
	var ci := ego._bild
	var o := rp.round()
	var quelle := Rect2(Vector2(_bild, _zeile) * ZELLE, ZELLE)
	ci.draw_texture_rect_region(_tex, Rect2(o, ZELLE * wpx), quelle, Color(1, 1, 1, auf))
	# Energieknoten pulsiert (nicht beim Zeigen: da wandert das Licht ins Hologramm)
	if _zeile != ZEIGEN:
		var puls := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 120.0)
		ci.draw_circle(o + LICHT * wpx, 5.0 * wpx, Color(EgoModus.LICHT, 0.14 * puls * auf))
	_ringe(o, wpx, auf)


## Die getragenen Ringe auf ihren Fingern; aktiv = leuchtend, übrige glimmen, beim Wechsel verglimmt der alte.
func _ringe(o: Vector2, wpx: float, auf: float) -> void:
	var f := ego.brakk.fortschritt
	if f == null or f.ringe.is_empty():
		return
	var ci := ego._bild
	var anker: Array = RING_ANKER[_zeile][mini(_bild, (RING_ANKER[_zeile] as Array).size() - 1)]
	var wechsel := _zeile == WECHSEL
	var jetzt := Time.get_ticks_msec()
	for i in mini(f.ringe.size(), anker.size()):
		var ring := f.ringe[i]
		var farbe := ego._ring_farbe(ring)
		var m := o + (anker[i] as Vector2) * wpx
		var hell := 0.35   # glimmend
		if i == f.gewaehlt:
			hell = 1.0
			if wechsel:
				hell = 0.35 + 0.65 * clampf(float(_bild - WECHSEL_ALT + 1) / 3.0, 0.0, 1.0)   # leuchtet auf
		elif wechsel and i == wechsel_alt:
			hell = 1.0 - 0.65 * clampf(float(_bild + 1) / 3.0, 0.0, 1.0)   # verglimmt
		if hell > 0.5:
			# G7: kleiner Lichthof in Ringfarbe – 3 Stufen zu je 1 Waffen-Bildpunkt um den Ring, langsam pulsierend (2,4 s)
			var puls := 0.8 + 0.2 * sin(float(jetzt) / 1000.0 * TAU / 2.4)
			for s in [3, 2, 1]:
				ci.draw_circle(m, (4.0 + float(s)) * wpx, Color(farbe.lightened(0.25), [0.0, 0.16, 0.10, 0.06][s] * puls * hell * auf))
		else:
			ci.draw_circle(m, 3.5 * wpx, Color(farbe, 0.12 * auf))
		var zustand := 0 if hell > 0.8 else (1 if hell > 0.3 else 2)
		var tex := RingBilder.finger(ring, farbe, zustand)
		ci.draw_texture_rect(tex, Rect2((m - RingBilder.FINGER_MITTE * wpx).round(), Vector2(tex.get_size()) * wpx), false, Color(1, 1, 1, auf))
		if wechsel and i == f.gewaehlt and _bild >= WECHSEL_ALT:
			# Lichtkreis um den Finger (wächst und verblasst)
			var t := clampf(float(_bild - WECHSEL_ALT) / 3.0, 0.0, 1.0)
			ci.draw_arc(m, (4.0 + 9.0 * t) * wpx, 0.0, TAU, 24, Color(farbe.lightened(0.4), (1.0 - t) * auf), maxf(1.0, wpx))
			if _bild == WECHSEL_ALT and _funken.is_empty():
				_funken_los(anker[i] as Vector2, farbe)
	_funken_zeichnen(o, wpx, auf)


## Funkenstaub in Ringfarbe (Code-Partikel, im Handbild-Raum, damit er mit der Hand mitgeht).
func _funken_los(p: Vector2, farbe: Color) -> void:
	_funken.clear()
	for k in 16:
		var w := randf() * TAU
		var v := Vector2(cos(w), sin(w) - 0.6) * randf_range(10.0, 26.0)
		_funken.append([p, v, randf_range(0.25, 0.5), farbe.lightened(randf_range(0.0, 0.5))])
	_funken_ms = Time.get_ticks_msec()


func _funken_zeichnen(o: Vector2, wpx: float, auf: float) -> void:
	if _funken.is_empty():
		return
	var jetzt := Time.get_ticks_msec()
	var dt := clampf(float(jetzt - _funken_ms) / 1000.0, 0.0, 0.1)
	_funken_ms = jetzt
	var noch: Array = []
	for fk: Array in _funken:
		fk[2] = float(fk[2]) - dt
		if float(fk[2]) <= 0.0:
			continue
		fk[1] = (fk[1] as Vector2) + Vector2(0, 30.0) * dt   # sinkt leicht
		fk[0] = (fk[0] as Vector2) + (fk[1] as Vector2) * dt
		var a := clampf(float(fk[2]) / 0.25, 0.0, 1.0) * auf
		ego._bild.draw_rect(Rect2((o + (fk[0] as Vector2) * wpx).round(), Vector2(wpx, wpx)), Color(fk[3] as Color, a))
		noch.append(fk)
	_funken = noch


## Klang mit Ersatz: spielt `name`, wenn die Datei da ist, sonst `ersatz` (leer = still). So bleiben neue Klang-Haken
## („ladestrahl_laden“, „ladestrahl_loesen“, „klinge“, „ringwechsel“) stille Platzhalter, bis Paul die Dateien ablegt.
static func klang(spiel: Node, name: String, ersatz: String = "", db: float = 0.0) -> void:
	if Ton._strom(name) != null:
		Ton.spiele(spiel, name, db)
	elif ersatz != "":
		Ton.spiele(spiel, ersatz, db)
