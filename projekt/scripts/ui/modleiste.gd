class_name ModLeiste
extends Control
## 18.11.: Mod-HUD – frei bestückbare Werkzeugleiste (9.12. (B1): im Holo-Stil, scrollt mit dem Mausrad, feste Fußleiste; UI-Raster 640×360,
## zweifach skaliert). Wer sie benutzt, setzt `inhalt`: ein Aufruf, der jedes Bild die Einträge neu baut
## (kopf, reiter, abschnitt, chips, schalter, zeile, knopf, text). Klicks gehen an die Aktion des Eintrags.
## Zuerst für den Szenario-Editor; gedacht auch für spätere Modi (Sandbox, Mod-Werkzeuge).
## Dazu `Tafel`: ein Fenster in der Mitte mit Titel, Text und Knöpfen (z. B. Einführung eines Szenarios).

const Stil := preload("res://scripts/ui/ui_stil.gd")
const ZEILE := 12.0
const GOLD_HELL := Color("ffe9a8")
const HOLO := Color("8a5cff")
const HOLO_HELL := Color("c9a8ff")
const HOLO_TEXT := Color("c8f4ff")

var inhalt: Callable              # inhalt.call(leiste) baut die Einträge
var fuss: Callable                # 9.12. (B1): fuss.call(leiste) – feste Leiste unten (scrollt nicht mit)
var vor_klick: Callable           # wird vor jeder Aktion gerufen (z. B. Stand für „Rückgängig“ merken)
var breite := 150.0
var links := true                 # links am Rand (sonst rechts)
var oben := 32.0                  # Abstand vom oberen Rand (UI-Pixel)
var unten := 6.0                  # 9.12. (B1): Abstand vom unteren Rand – darüber hinaus scrollt der Inhalt
var farbe := HOLO_TEXT            # Titel- und Akzentfarbe (9.12.: Holo statt Gold)
var _maus := Vector2(-100, -100)
var _knoepfe: Array = []          # [Rechteck, Aktion, Rechtsklick-Aktion]
var _fuss_knoepfe: Array = []
var _y := 0.0
var _scroll := 0.0                # 9.12. (B1): Mausrad über der Leiste
var _inhalt_h := 0.0
var _fuss_h := 0.0
var _fuss_oben := 0.0
var _zeit := 0.0


func _ready() -> void:
	scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func _process(delta: float) -> void:
	if not visible:
		return
	_zeit += delta
	_maus = get_local_mouse_position()
	position = Vector2((6.0 if links else 640.0 - 6.0 - breite) * Stil.UI_SKALA, oben * Stil.UI_SKALA)
	queue_redraw()


## Liegt der Punkt (Bildschirm) auf der Leiste? Für Eingaben, die sonst an die Karte gingen.
func ueber(bildschirm: Vector2) -> bool:
	return visible and get_global_rect().has_point(bildschirm)


## Höchste Höhe der Leiste (UI-Pixel).
func _max_h() -> float:
	return 360.0 - oben - unten


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll = clampf(_scroll + (-24.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 24.0), 0.0, maxf(0.0, _inhalt_h - (_fuss_oben - 2.0)))
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var liste: Array = _fuss_knoepfe if event.position.y >= _fuss_oben else _knoepfe
		for k: Array in liste:
			if (k[0] as Rect2).has_point(event.position):
				var aktion: Callable = k[1] if event.button_index == MOUSE_BUTTON_LEFT else k[2]
				if aktion.is_valid():
					Ton.klick(self)
					if vor_klick.is_valid():
						vor_klick.call()
					aktion.call()
				break
		accept_event()
	elif event is InputEventMouseButton:
		accept_event()


func _draw() -> void:
	_knoepfe = []
	_fuss_knoepfe = []
	# Höhe aus dem letzten Bild: Inhalt plus Fußleiste, höchstens bis zum unteren Rand
	var h := minf(_inhalt_h + _fuss_h + 8.0, _max_h())
	var r := Rect2(Vector2.ZERO, Vector2(breite, maxf(h, 20.0)))
	draw_colored_polygon(Stil.holo_umriss(r.grow(-1.0), 10.0), Color(0.04, 0.02, 0.1, 0.86))
	Stil.holo_tafel(self, r.grow(-1.0), 1.0, _zeit, false, HOLO, true)
	_fuss_oben = r.size.y - _fuss_h - 4.0
	_scroll = clampf(_scroll, 0.0, maxf(0.0, _inhalt_h - (_fuss_oben - 2.0)))
	_y = 6.0 - _scroll
	var y0 := _y
	if inhalt.is_valid():
		inhalt.call(self)
	_inhalt_h = _y - y0 + 6.0
	# Fußleiste: dunkler Grund über dem gescrollten Inhalt, eigene Knöpfe
	if fuss.is_valid():
		var fr := Rect2(2.0, _fuss_oben - 2.0, breite - 4.0, r.size.y - _fuss_oben + 2.0)
		draw_rect(fr, Color(0.05, 0.02, 0.12, 0.97))
		draw_rect(Rect2(6.0, fr.position.y, breite - 12.0, 1.0), Color(HOLO_TEXT, 0.6))
		var merk := _knoepfe
		_knoepfe = []
		_y = _fuss_oben + 2.0
		fuss.call(self)
		_fuss_h = _y - _fuss_oben + 2.0
		_fuss_knoepfe = _knoepfe
		_knoepfe = merk
	else:
		_fuss_h = 0.0
	# Bildlaufleiste, wenn der Inhalt nicht passt
	var sichtbar := _fuss_oben - 2.0
	if _inhalt_h > sichtbar + 1.0:
		var anteil := sichtbar / _inhalt_h
		var bh := maxf(12.0, (sichtbar - 8.0) * anteil)
		var by := 4.0 + (sichtbar - 8.0 - bh) * (_scroll / maxf(1.0, _inhalt_h - sichtbar))
		draw_rect(Rect2(breite - 4.0, 4.0, 1.0, sichtbar - 8.0), Color(HOLO_HELL, 0.2))
		draw_rect(Rect2(breite - 5.0, by, 3.0, bh), Color(HOLO_TEXT, 0.7))
	size = Vector2(breite, r.size.y)


## Text in der Holo-Schrift.
func _holo_text(p: Vector2, t: String, g: int, f: Color) -> float:
	Stil.holo = true
	var w := Stil.schreibe(self, p, t, g, f)
	Stil.holo = false
	return w


# ------------------------------------------------------------ Einträge

func kopf(text: String, zuklappen: Callable = Callable()) -> void:
	if zuklappen.is_valid():
		# 9.12.: kleiner Knopf rechts – Leiste einklappen (mehr Platz für die Karte)
		var kr := Rect2(breite - 22.0, _y + 1.0, 14.0, 11.0)
		var drueber := kr.has_point(_maus)
		Stil.holo_feld(self, kr, drueber)
		var m := kr.get_center()
		draw_colored_polygon(PackedVector2Array([m + Vector2(2, -3), m + Vector2(2, 3), m + Vector2(-2, 0)]), Color.WHITE if drueber else HOLO_TEXT)
		_knoepfe.append([kr, zuklappen, Callable()])
	var w := _holo_text(Vector2(9, _y + 6.0), text.to_upper(), Stil.NORMAL, Color.WHITE)
	draw_rect(Rect2(9, _y + 12.0, minf(w + 12.0, breite - 18.0), 1.0), Color(HOLO_TEXT, 0.9))
	draw_rect(Rect2(9, _y + 13.0, minf(w + 12.0, breite - 18.0), 2.0), Color(HOLO_HELL, 0.25))
	_y += 19.0


## Reiter nebeneinander; `aktiv` ist der Schlüssel des gewählten. 9.12. (B1): als Schrittleiste – Nummer, Name, und
## ein Häkchen für erledigte Schritte (dritter Eintrag true).
func reiter(liste: Array, aktiv: String, aktion: Callable) -> void:
	var x := 6.0
	var bw := (breite - 12.0 - (liste.size() - 1) * 2.0) / liste.size()
	for i in liste.size():
		var e: Array = liste[i]
		var r := Rect2(roundf(x), _y + 4.0, roundf(bw), 15)
		var an: bool = e[0] == aktiv
		var drueber := r.has_point(_maus)
		Stil.holo_feld(self, r, an or drueber)
		if an:
			Stil.holo_doppelkante(self, r, HOLO_TEXT)
		var fertig: bool = e.size() > 2 and bool(e[2])
		Stil.schreibe(self, Vector2(r.position.x + 3.0, r.position.y + 5.0), str(i + 1), Stil.KLEIN, Color(Stil.GOLD if fertig else HOLO_TEXT, 0.8))
		Stil.schreibe_mittig(self, Vector2(r.get_center().x + 2.0, r.position.y + 10.0), str(e[1]), Stil.KLEIN, Color.WHITE if an else Color(HOLO_TEXT, 0.75))
		if fertig:
			draw_rect(Rect2(r.end.x - 5.0, r.position.y + 2.0, 3.0, 3.0), Color("8fe08f"))
		_knoepfe.append([r, aktion.bind(e[0]), Callable()])
		x += bw + 2.0
	_y += 23.0


func trenner() -> void:
	draw_rect(Rect2(8, _y + 2.0, breite - 16.0, 1), Color(HOLO_HELL, 0.25))
	_y += 6.0


## Abschnittstitel in der Holo-Schrift mit feiner Linie.
func abschnitt(text: String, akzent: Color = HOLO_TEXT) -> void:
	var w := _holo_text(Vector2(8, _y + 6.0), text.to_upper(), Stil.KLEIN, akzent)
	draw_rect(Rect2(8.0 + w + 5.0, _y + 6.0, maxf(0.0, breite - 22.0 - w), 1.0), Color(akzent, 0.3))
	_y += 12.0


## Mehrzeiliger kleiner Text (Hinweise, Fehlermeldungen).
func text(inhalt_text: String, text_farbe: Color = Stil.TEXT_BLASS) -> void:
	if text_farbe == Stil.TEXT_BLASS:
		text_farbe = Color(HOLO_TEXT, 0.6)
	elif text_farbe == Stil.TEXT:
		text_farbe = HOLO_TEXT
	var weite := breite - 16.0
	var g := Stil.absatz_groesse(inhalt_text, weite, Stil.KLEIN)
	Stil.absatz(self, Vector2(8, _y), inhalt_text, weite, Stil.KLEIN, text_farbe)
	_y += g.y + 3.0


## Auswahlknöpfe, die umbrechen. liste = [[Schlüssel, Text(, Farbmarke)], …]; `aktiv` = gewählter Schlüssel (oder Liste
## davon). `rechts` (optional) wird mit dem Schlüssel bei Rechtsklick gerufen. `aus` = Schlüssel, die ausgegraut sind.
func chips(liste: Array, aktiv: Variant, aktion: Callable, rechts: Callable = Callable(), aus: Array = []) -> void:
	var x := 7.0
	for e: Array in liste:
		var marke: Variant = e[2] if e.size() > 2 else null
		var bw := Stil.breite(str(e[1]), Stil.KLEIN) + 8.0 + (7.0 if marke is Color else 0.0)
		if x + bw > breite - 7.0 and x > 7.0:
			x = 7.0
			_y += 14.0
		var r := Rect2(x, _y, bw, 11)
		var an: bool = (aktiv is Array and (aktiv as Array).has(e[0])) or (not (aktiv is Array) and aktiv == e[0])
		_chip(r, str(e[1]), an, marke, aus.has(e[0]))
		_knoepfe.append([r, aktion.bind(e[0]), rechts.bind(e[0]) if rechts.is_valid() else Callable()])
		x += bw + 3.0
	_y += 15.0


func schalter(beschriftung: String, an: bool, aktion: Callable) -> void:
	var r := Rect2(7, _y, breite - 14.0, 11)
	var drueber := r.has_point(_maus)
	Stil.holo_feld(self, r, drueber)
	var k := Rect2(r.position.x + 3.0, r.position.y + 2.5, 6.0, 6.0)
	draw_rect(k, Color(HOLO_TEXT, 0.8), false, 1.0)
	if an:
		draw_rect(k.grow(-1.5), Color("8fe08f"))
	Stil.schreibe(self, Vector2(r.position.x + 13.0, r.get_center().y), beschriftung, Stil.KLEIN, Color.WHITE if an else Color(HOLO_TEXT, 0.75))
	_knoepfe.append([r, aktion, Callable()])
	_y += 14.0


## Zahl mit −/+. aendere(d) bekommt −1 oder +1 (mit Umschalt ×5 – das erledigt der Aufrufer über schritt()).
func zeile(beschriftung: String, wert: String, aendere: Callable, hervor: bool = false) -> void:
	Stil.schreibe(self, Vector2(9, _y + ZEILE / 2.0), beschriftung, Stil.KLEIN, Color(HOLO_TEXT, 0.85))
	var minus := Rect2(breite - 52.0, _y + 1.0, 10, ZEILE - 2.0)
	var plus := Rect2(breite - 18.0, _y + 1.0, 10, ZEILE - 2.0)
	for k: Array in [[minus, "−", -1], [plus, "+", 1]]:
		var r: Rect2 = k[0]
		var drueber := r.has_point(_maus)
		Stil.holo_feld(self, r, drueber)
		Stil.schreibe_mittig(self, r.get_center(), k[1], Stil.KLEIN, Color.WHITE if drueber else HOLO_TEXT)
		_knoepfe.append([r, aendere.bind(k[2]), Callable()])
	Stil.schreibe_mittig(self, Vector2(breite - 30.0, _y + ZEILE / 2.0), wert, Stil.KLEIN, Stil.GOLD if hervor else Color.WHITE)
	_y += ZEILE + 1.0


## Breiter Knopf. Mehrere Knöpfe in einer Reihe: knoepfe([[Text, Aktion, Farbe], …]).
func knopf(beschriftung: String, aktion: Callable, knopf_farbe: Color = Stil.LEUCHT) -> void:
	knoepfe([[beschriftung, aktion, knopf_farbe]])


func knoepfe(liste: Array) -> void:
	var x := 7.0
	var bw := (breite - 14.0 - (liste.size() - 1) * 3.0) / liste.size()
	for e: Array in liste:
		var r := Rect2(roundf(x), _y + 3.0, roundf(bw), 13)
		var kf: Color = e[2] if e.size() > 2 else Stil.LEUCHT
		var drueber := r.has_point(_maus)
		var leucht := kf == Stil.LEUCHT
		Stil.holo_feld(self, r, drueber, HOLO if leucht else kf, Color(0, 0, 0, 0) if leucht else Color(kf, 0.8))
		Stil.holo_doppelkante(self, r, HOLO_TEXT if leucht else kf, 0.8 if drueber else 0.35)
		Stil.holo = true
		Stil.schreibe_mittig(self, r.get_center() + Vector2(0, 0.5), str(e[0]), Stil.KLEIN, Color.WHITE if drueber else (HOLO_TEXT if leucht else kf.lightened(0.3)))
		Stil.holo = false
		_knoepfe.append([r, e[1], Callable()])
		x += bw + 3.0
	_y += 19.0


## 20.11. (Schritt 5b): Karte (Kachel) mit Titel, einem Satz und Kurzzeilen; Klick ruft `aktion`. `hervor` = gerade offen.
## 9.12. (B4): optional ein Vorschaubild rechts oben; `rechts` = Rechtsklick-Aktion (z. B. Löschen).
func kachel(titel: String, satz: String, zeilen: Array, aktion: Callable, hervor: bool = false, bild: Texture2D = null, rechts: Callable = Callable()) -> void:
	var bw := 48.0 if bild != null else 0.0
	var weite := breite - 24.0 - (bw + 4.0 if bild != null else 0.0)
	var hs := Stil.absatz_groesse(satz, weite, Stil.KLEIN).y if satz != "" else 0.0
	var h := maxf(16.0 + hs + float(zeilen.size()) * 9.0 + 4.0, 34.0 if bild != null else 0.0)
	var r := Rect2(7, _y + 4.0, breite - 14.0, h)
	var drueber := r.has_point(_maus)
	Stil.holo_feld(self, r, drueber or hervor)
	if hervor:
		Stil.holo_doppelkante(self, r, Stil.GOLD)
	_holo_text(Vector2(12, r.position.y + 8.0), titel, Stil.NORMAL, Stil.GOLD if hervor else Color.WHITE)
	if bild != null:
		var br := Rect2(r.end.x - bw - 4.0, r.position.y + 4.0, bw, bw / 2.0)
		draw_texture_rect(bild, br, false)
		draw_rect(br, Color(HOLO_HELL, 0.6), false, 1.0)
	var y := r.position.y + 14.0
	if satz != "":
		Stil.absatz(self, Vector2(12, y), satz, weite, Stil.KLEIN, HOLO_TEXT)
		y += hs + 1.0
	for z: Variant in zeilen:
		Stil.schreibe(self, Vector2(12, y + 4.0), "· " + str(z), Stil.KLEIN, Color(HOLO_TEXT, 0.6))
		y += 9.0
	_knoepfe.append([r, aktion, rechts])
	_y += h + 7.0


static var _bilder := {}   # 10.12.: geladene Bilder der Wahlkacheln


## 9.12. (B1): große Wahlkachel mit Symbol (Spielart): Titel, ein Satz; `an` = gewählt.
func wahl(titel: String, satz: String, symbol: String, an: bool, aktion: Callable, akzent: Color = HOLO_TEXT) -> void:
	var weite := breite - 44.0
	var hs := Stil.absatz_groesse(satz, weite, Stil.KLEIN).y
	var r := Rect2(7, _y + 4.0, breite - 14.0, maxf(30.0, 16.0 + hs + 4.0))
	var drueber := r.has_point(_maus)
	Stil.holo_feld(self, r, an or drueber)
	if an:
		Stil.holo_doppelkante(self, r, akzent)
		draw_rect(Rect2(r.position.x, r.position.y + 3.0, 2.0, r.size.y - 6.0), akzent)
	if symbol.begins_with("res://"):
		# 10.12. (Paul): Bild aus dem Spiel (Turm, Brakk, Befehl 24) statt Pixel-Symbol – in einem kleinen Holo-Sechseck
		var m := Vector2(r.position.x + 15.0, r.get_center().y)
		draw_colored_polygon(Stil.sechseck(m, 24.0, 27.0), Color(0.04, 0.02, 0.1, 0.85))
		var rand := Stil.sechseck(m, 24.0, 27.0)
		rand.append(rand[0])
		draw_polyline(rand, Color(akzent, 0.9) if an else Color(HOLO_HELL, 0.45), 1.0)
		var tex: Texture2D = _bilder.get(symbol)
		if tex == null:
			# erst geladen: im nächsten Bild noch einmal zeichnen (sonst steht beim ersten Mal ein weißes Feld da)
			tex = load(symbol)
			_bilder[symbol] = tex
			queue_redraw.call_deferred()
		elif tex != null:
			var g := tex.get_size()
			var z := 1.0 / Stil.skala() if maxf(g.x, g.y) / Stil.skala() <= 26.0 else 24.0 / maxf(g.x, g.y)   # bildpunktgenau
			draw_texture_rect(tex, Rect2((m - g * z / 2.0).round(), g * z), false, Color.WHITE if an else Color(0.8, 0.8, 0.9))
	else:
		Stil.symbol(self, symbol, Vector2(r.position.x + 15.0, r.get_center().y), 1.5, akzent if an else Color(HOLO_TEXT, 0.7))
	_holo_text(Vector2(r.position.x + 30.0, r.position.y + 8.0), titel.to_upper(), Stil.NORMAL, Color.WHITE if an else HOLO_TEXT)
	Stil.absatz(self, Vector2(r.position.x + 30.0, r.position.y + 14.0), satz, weite, Stil.KLEIN, Color(HOLO_TEXT, 0.75 if an else 0.55))
	_knoepfe.append([r, aktion, Callable()])
	_y += r.size.y + 7.0


## 9.12. (B1): aufklappbarer Abschnitt („Feintuning ▸“); gibt zurück, ob er offen ist.
func klappe(text_: String, offen: bool, aktion: Callable) -> bool:
	var r := Rect2(7, _y, breite - 14.0, 12)
	var drueber := r.has_point(_maus)
	Stil.holo_feld(self, r, drueber)
	_holo_text(Vector2(r.position.x + 5.0, r.get_center().y), ("▾ " if offen else "▸ ") + text_.to_upper(), Stil.KLEIN, Color.WHITE if drueber else HOLO_TEXT)
	_knoepfe.append([r, aktion, Callable()])
	_y += 16.0
	return offen


## 9.12. (B4): Sterne (Schwierigkeit) mit Beschriftung.
func sterne(beschriftung: String, n: int, von: int = 5, zusatz: String = "") -> void:
	Stil.schreibe(self, Vector2(9, _y + 6.0), beschriftung, Stil.KLEIN, Color(HOLO_TEXT, 0.85))
	var x := breite - 10.0 - von * 9.0
	for i in von:
		var m := Vector2(x + i * 9.0 + 4.0, _y + 6.0)
		var pts := PackedVector2Array()
		for k in 10:
			var w := -PI / 2.0 + k * PI / 5.0
			pts.append(m + Vector2(cos(w), sin(w)) * (4.0 if k % 2 == 0 else 1.8))
		draw_colored_polygon(pts, Stil.GOLD if i < n else Color(HOLO_HELL, 0.25))
	_y += 13.0
	if zusatz != "":
		text(zusatz)


## 9.12. (B4): Bild (z. B. Vorschau der Karte) über die Breite.
func bild(tex: Texture2D, hoehe: float) -> void:
	if tex == null:
		return
	var w := breite - 14.0
	var h := minf(hoehe, w * tex.get_size().y / maxf(1.0, tex.get_size().x))
	var r := Rect2(7, _y + 2.0, w, h)
	draw_texture_rect(tex, r, false)
	draw_rect(r, Color(HOLO_HELL, 0.6), false, 1.0)
	_y += h + 6.0


## 9.12. (B1): Ampel – grün mit Text oder rot mit Zahl der Probleme; Klick ruft `aktion`.
func ampel(ok: bool, text_: String, aktion: Callable) -> void:
	var r := Rect2(7, _y + 1.0, breite - 14.0, 12)
	var f := Color("8fe08f") if ok else Color("ff5a6e")
	var drueber := r.has_point(_maus)
	Stil.holo_feld(self, r, drueber, f, Color(f, 0.8))
	draw_circle(Vector2(r.position.x + 7.0, r.get_center().y), 2.5, f)
	Stil.schreibe(self, Vector2(r.position.x + 13.0, r.get_center().y), text_, Stil.KLEIN, f.lightened(0.3))
	_knoepfe.append([r, aktion, Callable()])
	_y += 15.0


static func schritt(d: int) -> int:
	return d * (5 if Input.is_key_pressed(KEY_SHIFT) else 1)


func _chip(r: Rect2, beschriftung: String, an: bool, marke: Variant = null, aus: bool = false) -> void:
	var drueber := r.has_point(_maus) and not aus
	Stil.holo_feld(self, r, an or drueber)
	if an:
		draw_rect(Rect2(r.position.x + 2.0, r.end.y - 1.0, r.size.x - 4.0, 1.0), HOLO_TEXT)
	var x := r.position.x + 4.0
	if marke is Color:
		draw_rect(Rect2(x, r.get_center().y - 2.5, 5.0, 5.0), marke)
		draw_rect(Rect2(x - 0.5, r.get_center().y - 3.0, 6.0, 6.0), Color(1, 1, 1, 0.35), false, 1.0)
		x += 7.0
	var f := Color.WHITE if an else Color(HOLO_TEXT, 0.8)
	if aus:
		f = Color(HOLO_TEXT, 0.3)
	Stil.schreibe(self, Vector2(x, r.get_center().y), beschriftung, Stil.KLEIN, f)


## Fenster in der Mitte: Titel, Text, Knöpfe ([Text, Aktion] – jede Aktion schließt das Fenster danach).
## Liegt auf einer eigenen Ebene über allem; ein Klick außerhalb tut nichts.
class Tafel extends CanvasLayer:
	var titel := ""
	var inhalt_text := ""
	var knoepfe: Array = []
	var _flaeche: Control
	var _rechtecke: Array = []

	func _init(t: String, text: String, k: Array) -> void:
		layer = 90
		titel = t
		inhalt_text = text
		knoepfe = k
		_flaeche = Control.new()
		_flaeche.size = Vector2(640, 360)
		_flaeche.scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
		_flaeche.mouse_filter = Control.MOUSE_FILTER_STOP
		_flaeche.draw.connect(_male)
		_flaeche.gui_input.connect(_eingabe)
		add_child(_flaeche)

	func _process(_delta: float) -> void:
		_flaeche.queue_redraw()

	func _rahmen() -> Rect2:
		var w := 300.0
		var g := Stil.absatz_groesse(inhalt_text, w - 24.0, Stil.NORMAL)
		var h := minf(g.y + 62.0, 330.0)
		return Rect2(320.0 - w / 2.0, 180.0 - h / 2.0, w, h)

	func _male() -> void:
		var ci := _flaeche
		ci.draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.01, 0.05, 0.6))
		var r := _rahmen()
		Stil.holo_insel(ci, r, Time.get_ticks_msec() / 1000.0)   # 9.12. (B1): Holo-Tafel wie im Startmenü
		Stil.holo = true
		var tw := Stil.schreibe(ci, Vector2(r.position.x + 12.0, r.position.y + 14.0), titel.to_upper(), Stil.GROSS, Color.WHITE)
		Stil.holo = false
		ci.draw_rect(Rect2(r.position.x + 12.0, r.position.y + 22.0, tw + 14.0, 1.0), Color(Stil.HOLO_TEXT, 0.9))
		Stil.absatz(ci, r.position + Vector2(12, 28), inhalt_text, r.size.x - 24.0, Stil.NORMAL, Stil.HOLO_TEXT)
		_rechtecke = []
		var x := r.end.x - 12.0
		var maus := ci.get_local_mouse_position()
		for i in range(knoepfe.size() - 1, -1, -1):
			var t: String = knoepfe[i][0]
			Stil.holo = true
			var bw := Stil.breite(t, Stil.NORMAL) + 18.0
			Stil.holo = false
			var kr := Rect2(x - bw, r.end.y - 22.0, bw, 15)
			var drueber := kr.has_point(maus)
			Stil.holo_feld(ci, kr, drueber or i == 0)
			if i == 0:
				Stil.holo_doppelkante(ci, kr, Stil.HOLO_TEXT, 0.8)
			Stil.holo = true
			Stil.schreibe_mittig(ci, kr.get_center() + Vector2(0, 0.5), t, Stil.NORMAL, Color.WHITE if drueber else Stil.HOLO_TEXT)
			Stil.holo = false
			_rechtecke.push_front([kr, knoepfe[i][1]])
			x -= bw + 6.0

	func _eingabe(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for k: Array in _rechtecke:
				if (k[0] as Rect2).has_point(event.position):
					Ton.klick(self)
					queue_free()
					if (k[1] as Callable).is_valid():
						(k[1] as Callable).call()
					return

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()   # 18.11.: Esc schließt das Fenster (wie „Abbrechen“)
			queue_free()
			return
		if event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not knoepfe.is_empty():
			get_viewport().set_input_as_handled()
			queue_free()
			if (knoepfe[0][1] as Callable).is_valid():
				(knoepfe[0][1] as Callable).call()
