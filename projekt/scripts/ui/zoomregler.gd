class_name Zoomregler
extends Control
## 01.12. (Block A5): Zoomregler rechts am Rand, selbst gezeichnet im UI-Raster (1 UI-Pixel = 2 Bildschirmpixel bei 720p,
## 3 bei 1080p – nur ganze Pixel, keine geglätteten Kanten). Ersetzt den VSlider mit Theme-Standard (wirkte unscharf).
## Oben „V“ (Draufsicht/schräg, nur HD-2D), dann „+“, die Holo-Schiene mit dem Sechseck-Griff, unten „−“.
## Verhalten wie vorher: oben = nah, unten = ganze Karte; Ziehen, Klick auf die Schiene, Mausrad über dem Regler.
## Anschluss in main.gd (_baue_zoomregler, _zoomregler_nachziehen).

signal gestellt(anteil: float)       # vom Spieler verstellt (0 = ganz heraus, 1 = ganz nah)
signal ansicht_gedrueckt              # „V“

const Stil := preload("res://scripts/ui/ui_stil.gd")
const B := 17                         # Breite in UI-Pixeln (ungerade: Glyphen, Schiene und Griff mittig)
const H := 105                        # Höhe mit „V“ (ohne: 14 weniger)
const KNOPF := Vector2i(11, 9)
const SCHRITT := 0.2                  # „+“ / „−“
const RAD := 0.05                     # ein Rasten des Mausrads über dem Regler
const GLYPHEN := {
	"+": ["..#..", "..#..", "#####", "..#..", "..#.."],
	"-": [".....", ".....", "#####", ".....", "....."],
	"V": ["#...#", "#...#", ".#.#.", ".#.#.", "..#.."],
}
## Griff: liegendes Sechseck, '#' Kante, '+' Fläche, '*' Mittelstrich
const GRIFF := ["..#########..", ".#+++++++++#.", "#++*******++#", ".#+++++++++#.", "..#########.."]

var wert := 1.0
var ansicht_an := true:
	set(v):
		if v != ansicht_an:
			ansicht_an = v
			size = Vector2(B, _hoehe())
			queue_redraw()
var zieht := false
var _maus := Vector2(-99, -99)
var _druck := {}                      # Knopf -> Zeit des letzten Drucks (für den kurzen Einzug)
var _zeit := 0.0


func _ready() -> void:
	scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	size = Vector2(B, _hoehe())
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_NONE
	mouse_exited.connect(func() -> void:
		_maus = Vector2(-99, -99)
		queue_redraw())


func _hoehe() -> int:
	return H if ansicht_an else H - 14


## Von außen (Kamera/Mausrad auf der Karte) nachgezogen – ohne Signal.
func setze(anteil: float) -> void:
	if zieht or is_equal_approx(anteil, wert):
		return
	wert = clampf(anteil, 0.0, 1.0)
	queue_redraw()


func _process(delta: float) -> void:
	_zeit += delta
	if not _druck.is_empty():
		queue_redraw()


# ------------------------------------------------------------------ Aufteilung (UI-Pixel, ganzzahlig)

func _oben() -> int:
	return 14 if ansicht_an else 0


func _knopf_rect(id: String) -> Rect2i:
	match id:
		"V":
			return Rect2i(Vector2i(3, 3), KNOPF)
		"+":
			return Rect2i(Vector2i(3, _oben() + 3), KNOPF)
	return Rect2i(Vector2i(3, _hoehe() - 3 - KNOPF.y), KNOPF)


## Schiene: oberer und unterer Endpunkt der Griffmitte.
func _schiene() -> Vector2i:
	return Vector2i(_oben() + 19, _hoehe() - 19)


func _griff_y() -> int:
	var s := _schiene()
	return s.y - roundi(wert * float(s.y - s.x))


# ------------------------------------------------------------------ Eingabe

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_maus = (event as InputEventMouseMotion).position
		if zieht:
			_stelle_nach_y(_maus.y)
		queue_redraw()
		accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_maus = mb.position
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_stelle(wert + RAD)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_stelle(wert - RAD)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if not mb.pressed:
				zieht = false
			else:
				var knopf := _knopf_unter(_maus)
				if knopf != "":
					_druck[knopf] = _zeit
					Ton.spiele(self, "ui-klick", -6.0)
					match knopf:
						"V":
							ansicht_gedrueckt.emit()
						"+":
							_stelle(wert + SCHRITT)
						"-":
							_stelle(wert - SCHRITT)
				elif _maus.y >= _schiene().x - 6 and _maus.y <= _schiene().y + 6:
					zieht = true   # Klick auf die Schiene: Griff springt hin und folgt der Maus
					_stelle_nach_y(_maus.y)
		queue_redraw()
		accept_event()


func _knopf_unter(p: Vector2) -> String:
	for id: String in (["V", "+", "-"] if ansicht_an else ["+", "-"]):
		if Rect2(_knopf_rect(id)).grow(1.0).has_point(p):
			return id
	return ""


func _stelle_nach_y(y: float) -> void:
	var s := _schiene()
	_stelle((float(s.y) - y) / float(s.y - s.x))


func _stelle(anteil: float) -> void:
	anteil = clampf(anteil, 0.0, 1.0)
	if is_equal_approx(anteil, wert):
		return
	wert = anteil
	gestellt.emit(wert)
	queue_redraw()


func _get_tooltip(at: Vector2) -> String:
	if ansicht_an and Rect2(_knopf_rect("V")).has_point(at):
		return tr("Draufsicht / schräge Ansicht [V]")
	return tr("Zoom (auch Mausrad)")


# ------------------------------------------------------------------ Zeichnen (nur ganze UI-Pixel)

func _draw() -> void:
	var h := _hoehe()
	# Grund: Holo-Kasten mit Schräge oben links und unten rechts, feine Abtastzeilen
	_kasten(Rect2i(0, 0, B, h), 4, Color(0.07, 0.04, 0.18, 0.62), Color(Stil.HOLO_HELL, 0.55))
	for y in range(2, h - 2, 3):
		var l := 1 + maxi(0, 4 - y)
		var r := B - 1 - maxi(0, 4 - (h - 1 - y))
		draw_rect(Rect2(l, y, r - l, 1), Color(Stil.HOLO_HELL, 0.05))
	draw_rect(Rect2(3, 0, 1, 1), Color.WHITE)                  # Eckpunkte hell
	draw_rect(Rect2(B - 4, h - 1, 1, 1), Color.WHITE)
	draw_rect(Rect2(5, 1, 6, 1), Color(Stil.HOLO_TEXT, 0.8))   # Reiter oben
	# Knöpfe
	for id: String in (["V", "+", "-"] if ansicht_an else ["+", "-"]):
		_male_knopf(id)
	# Schiene: schmale Holo-Linie, darunter (Richtung „ganz heraus“) heller gefüllt bis zum Griff, Teilstriche je 20 %
	var s := _schiene()
	var mx := B / 2
	draw_rect(Rect2(mx, s.x - 3, 1, s.y - s.x + 6), Color(Stil.HOLO, 0.35))
	var gy := _griff_y()
	draw_rect(Rect2(mx, gy, 1, s.y + 3 - gy), Color(Stil.HOLO_HELL, 0.85))
	for k in 6:
		var ty := s.y - roundi(k * (s.y - s.x) / 5.0)
		draw_rect(Rect2(mx - 3, ty, 2, 1), Color(Stil.HOLO_HELL, 0.5))
		draw_rect(Rect2(mx + 2, ty, 2, 1), Color(Stil.HOLO_HELL, 0.5))
	# Griff
	var an := zieht or Rect2(0, gy - 4, B, 9).has_point(_maus)
	var o := Vector2i((B - 13) / 2, gy - 2)
	for y in GRIFF.size():
		var z: String = GRIFF[y]
		for x in z.length():
			var c := z[x]
			if c == ".":
				continue
			var farbe: Color = {"#": Color.WHITE if an else Stil.HOLO_TEXT, "+": Color(Stil.HOLO, 0.95 if an else 0.8),
				"*": Color.WHITE if an else Stil.HOLO_HELL}[c]
			draw_rect(Rect2(o.x + x, o.y + y, 1, 1), farbe)


func _male_knopf(id: String) -> void:
	var r := _knopf_rect(id)
	var an := Rect2(r).grow(1.0).has_point(_maus)
	var d := UiBewegung.druck(_zeit - float(_druck.get(id, -10.0)))
	if d <= 0.0:
		_druck.erase(id)
	_kasten(r, 2, Color(Stil.HOLO, 0.38 if an else 0.16).lerp(Color(Stil.HOLO_HELL, 0.6), d),
		Color(Stil.HOLO_TEXT if an else Stil.HOLO_HELL, 0.85 if an else 0.5))
	var zeilen: Array = GLYPHEN[id]
	var o := r.position + Vector2i(3, 2 + roundi(d))
	var farbe := Color.WHITE if an else Stil.HOLO_TEXT
	for y in zeilen.size():
		var z: String = zeilen[y]
		for x in z.length():
			if z[x] == "#":
				draw_rect(Rect2(o.x + x, o.y + y, 1, 1), farbe)


## Kasten aus ganzen Pixelzeilen: Schräge `c` oben links und unten rechts, Fläche `grund`, 1 px Rand `rand`.
func _kasten(r: Rect2i, c: int, grund: Color, rand: Color) -> void:
	for dy in r.size.y:
		var l := maxi(0, c - dy)
		var re := maxi(0, c - (r.size.y - 1 - dy))
		var x0 := r.position.x + l
		var x1 := r.end.x - re
		var y := r.position.y + dy
		if dy == 0 or dy == r.size.y - 1:
			draw_rect(Rect2(x0, y, x1 - x0, 1), rand)
			continue
		draw_rect(Rect2(x0 + 1, y, x1 - x0 - 2, 1), grund)
		draw_rect(Rect2(x0, y, 1, 1), rand)
		draw_rect(Rect2(x1 - 1, y, 1, 1), rand)
