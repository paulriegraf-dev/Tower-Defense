class_name Touch
extends CanvasLayer
## Handy und Tablet (17.11.): Ein Tipp ist ein Linksklick (Godot macht das selbst), Ziehen mit einem Finger schwenkt
## die Karte (hd_ansicht.gd). Hier kommt dazu:
##  - Lange drücken (0,5 s, ohne zu ziehen) = Rechtsklick: Abreißen, Werkzeug abbrechen, Menüs zurück.
##  - Zwei Finger auseinander/zusammen = Zoomen (wie das Mausrad).
##  - Hochkant gehalten: Hinweis, das Gerät quer zu drehen (das Spiel ist für Querformat gebaut).
##  - Mauer: vom vorgemerkten Feld aus ziehen plant eine Linie, die erst mit dem Haken gebaut wird (Kreuz verwirft).
## Nur aktiv, wenn das Gerät einen Touchscreen hat.

const LANG_SEK := 0.5
const ZITTERN := 14.0          # so weit darf der Finger beim langen Drücken wandern (Bildpunkte)
const PINCH_SCHRITT := 1.07    # so viel Abstandsänderung ergibt einen Zoomschritt (2D-Ansicht)
const PINCH_STAERKE := 0.3     # HD-Ansicht: Zoomänderung je Verdopplung des Fingerabstands (× ln 2)
const WISCH := 14.0            # ab so viel Bewegung (Bildpunkte) ist ein Tippen ein Wischen
var _zwei_finger := false      # während zwei Finger liegen: nichts bauen, nichts wählen
# Bauen am Handy (17.11.): Mit Werkzeug baut ein Tipp nicht sofort, sondern merkt das Feld vor (Rahmen);
# ein zweiter Tipp auf dasselbe Feld baut. Wischen schwenkt die Karte und baut nie.
var _druck := Vector2.INF
var _gewischt := false
var _vormerk := Vector2i(-999, -999)
var _vormerk_werkzeug := -1
var _linie: Array[Vector2i] = []   # geplante Mauerlinie (ab dem vorgemerkten Feld gezogen)
var _linie_zieht := false
var _linie_fragt := false          # Linie steht, Haken/Kreuz warten auf einen Tipp
const LINIE_KNOPF_R := 42.0        # Haken und Kreuz: 44 Bildpunkte auch bei 915×412
var _durchlassen := false

var _finger := {}              # Index -> Position
var _lang_zeit := -1.0
var _lang_pos := Vector2.ZERO
var _pinch_abstand := 0.0
var _hochkant: Control
# Brakk am Handy (17.11.): Ist er angetippt, erscheinen links ein Steuerkreuz-Joystick und rechts drei Knöpfe (Q, E, R).
const STICK := Vector2(150, 560)
const STICK_R := 90.0
const KNOPF_R := 46.0
const KNOEPFE := [["Q", "Sammeln", Vector2(1150, 290)], ["E", "Klettern", Vector2(1150, 395)], ["R", "Klonen", Vector2(1150, 500)]]
var spiel: Node
var _brakk: Control
var _stick_finger := -1
var _stick_aus := Vector2.ZERO        # Auslenkung -1..1
var _blick := Vector2.RIGHT           # letzte Richtung (Ziel für Losschlagen, Klettern, Klonmaschine)


static func noetig() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("web_ios") or OS.has_feature("web_android")


## Handy/Tablet ohne Maus und Tastatur (nicht ein Laptop mit Touchscreen) – dann bekommt der Brakk-Mode die
## Touch-Steuerung (ego_touch.gd). TD_TOUCH simuliert das am PC.
static func ohne_maus() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.get_environment("TD_TOUCH") != ""


## Kam die letzte Zeigereingabe vom Finger? Dann bleibt die nachgemachte Maus nach dem Tipp liegen, und is_hovered() gilt
## nicht. Bewegt sich eine echte Maus (Laptop mit Touchscreen), zählt sie wieder.
static var finger := false


static func merke(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		finger = true
	elif event is InputEventMouseMotion:
		finger = event.device == InputEvent.DEVICE_ID_EMULATION
	elif event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		finger = true


## Schwebt die Maus über dem Knopf? Beim Finger nur, solange er drückt.
static func drueber(b: BaseButton) -> bool:
	return b.is_hovered() and (not finger or b.is_pressed())


## Läuft die Ego-Sicht mit eigener Touch-Steuerung? Dann hält sich diese Ebene raus.
func _ego_an() -> bool:
	return spiel != null and spiel.get("ego") != null


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	spiel = get_parent()
	_vollbild_hinweis.call_deferred()
	_brakk = Control.new()
	_brakk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brakk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_brakk.draw.connect(_male_brakk)
	add_child(_brakk)
	_hochkant = Control.new()
	_hochkant.mouse_filter = Control.MOUSE_FILTER_STOP
	_hochkant.visible = false
	_hochkant.draw.connect(_male_hochkant)
	add_child(_hochkant)


func _brakk_an() -> bool:
	return spiel != null and spiel.get("brakk_modus") == true and spiel.has_method("kommandant_gewaehlt") and spiel.kommandant_gewaehlt() and spiel.phase != 2


func _knopf_bei(p: Vector2) -> int:
	for i in KNOEPFE.size():
		if p.distance_to(KNOEPFE[i][2] + Bildflaeche.ueberstand()) <= KNOPF_R + 10.0:
			return i
	return -1


func _in_steuerung(p: Vector2) -> bool:
	return p.distance_to(_stick()) <= STICK_R + 40.0 or _knopf_bei(p) >= 0


func _input(event: InputEvent) -> void:
	if _ego_an():
		return   # Brakk-Mode am Handy – ego_touch.gd steuert
	# Brakk-Steuerung: Berührungen auf Joystick und Knöpfen gehen nicht ans Spiel (auch nicht als Klick)
	if _brakk_an():
		if event is InputEventScreenTouch:
			var t := event as InputEventScreenTouch
			if t.pressed and t.position.distance_to(_stick()) <= STICK_R + 40.0:
				_stick_finger = t.index
				_setze_stick(t.position)
				get_viewport().set_input_as_handled()
				return
			if not t.pressed and t.index == _stick_finger:
				_stick_finger = -1
				_setze_stick(_stick())
				get_viewport().set_input_as_handled()
				return
			if t.pressed and _knopf_bei(t.position) >= 0:
				_druecke(_knopf_bei(t.position))
				get_viewport().set_input_as_handled()
				return
		elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _stick_finger:
			_setze_stick((event as InputEventScreenDrag).position)
			get_viewport().set_input_as_handled()
			return
		elif (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
			if _stick_finger >= 0 or _in_steuerung(event.position):
				get_viewport().set_input_as_handled()   # der nachgemachte Mausklick würde Brakk sonst abwählen
				return
	elif _stick_finger >= 0:
		_stick_finger = -1
		_setze_stick(_stick())
	if _zwei_finger and (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()   # beim Zoomen mit zwei Fingern nicht zugleich schwenken oder klicken
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_finger[t.index] = t.position
		else:
			_finger.erase(t.index)
			if _finger.is_empty():
				_zwei_finger = false
		if _finger.size() == 1 and t.pressed:
			_lang_zeit = 0.0
			_lang_pos = t.position
		else:
			_lang_zeit = -1.0
		if _finger.size() == 2:
			var p: Array = _finger.values()
			_pinch_abstand = (p[0] as Vector2).distance_to(p[1])
			_zwei_finger = true
			_druck = Vector2.INF   # der erste Finger war kein Tipp
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_finger[d.index] = d.position
		if _lang_zeit >= 0.0 and d.position.distance_to(_lang_pos) > ZITTERN:
			_lang_zeit = -1.0
		if _finger.size() == 2 and _pinch_abstand > 1.0:
			var p: Array = _finger.values()
			var jetzt := (p[0] as Vector2).distance_to(p[1])
			var hd = spiel.get("hd") if spiel != null else null
			if hd != null:
				# zoomt mittig (die Kamera bleibt, wo sie ist) und gleichmäßig mit dem Fingerabstand
				hd._tz = clampf(hd._tz + log(jetzt / _pinch_abstand) * PINCH_STAERKE, hd._z_min, 1.0)
				_pinch_abstand = jetzt
			else:
				var mitte := get_viewport().get_visible_rect().size / 2.0
				while jetzt > _pinch_abstand * PINCH_SCHRITT:
					_rad(MOUSE_BUTTON_WHEEL_UP, mitte)
					_pinch_abstand *= PINCH_SCHRITT
				while jetzt < _pinch_abstand / PINCH_SCHRITT:
					_rad(MOUSE_BUTTON_WHEEL_DOWN, mitte)
					_pinch_abstand /= PINCH_SCHRITT
			_zwei_finger = true


func _process(delta: float) -> void:
	var echt := delta / maxf(Engine.time_scale, 0.01)
	if _ego_an():
		_lang_zeit = -1.0   # kein langes Drücken = Rechtsklick in der Ego-Sicht
	if _lang_zeit >= 0.0:
		_lang_zeit += echt
		if _lang_zeit >= LANG_SEK:
			_lang_zeit = -1.0
			# Auf einem Knopf der Oberfläche zeigt langes Drücken dessen Tipp; sonst wie bisher Rechtsklick.
			var hud: Node = spiel.get("_hud") as Node if spiel != null else null
			if hud != null and hud.has_method("touch_tipp") and hud.touch_tipp(_lang_pos):
				_knopf_loslassen()
			else:
				_klick(MOUSE_BUTTON_RIGHT, _lang_pos)
	_brakk.queue_redraw()
	var g := get_viewport().get_visible_rect().size
	var fenster := DisplayServer.window_get_size()
	_hochkant.visible = fenster.y > fenster.x
	_hochkant.size = g
	if _hochkant.visible:
		_hochkant.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _ego_an():
		return
	if spiel == null or not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	if event.device != InputEvent.DEVICE_ID_EMULATION:
		return   # echte Maus oder unser eigener Klick (siehe unten): normal weiter
	if _zwei_finger:
		get_viewport().set_input_as_handled()
		return
	var werkzeug: int = spiel.werkzeug
	if _linie_fragt and _linie_antwort(event):
		get_viewport().set_input_as_handled()
		return
	if werkzeug == Karte.FREI or spiel.phase == 2:
		_vormerk = Vector2i(-999, -999)
		_linie_weg()
		return
	if werkzeug != _vormerk_werkzeug:
		_vormerk_werkzeug = werkzeug
		_vormerk = Vector2i(-999, -999)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		get_viewport().set_input_as_handled()
		if mb.pressed:
			_druck = mb.position
			_gewischt = false
			_linie_zieht = werkzeug == Karte.WALL and spiel.karte.zelle_bei(spiel.maus_welt()) == _vormerk
			_linie.clear()
			if _linie_zieht:
				_linie.append(_vormerk)
			return
		if _druck == Vector2.INF:
			return
		_druck = Vector2.INF
		if _linie_zieht:
			_linie_zieht = false
			if _linie.size() > 1:
				_linie_fragt = true   # erst der Haken baut
				return
			_linie = []
		if _gewischt:
			return
		var z: Vector2i = spiel.karte.zelle_bei(spiel.maus_welt())
		if z == _vormerk:
			_vormerk = Vector2i(-999, -999)
			for gedrueckt in [true, false]:   # zweiter Tipp: jetzt wirklich bauen
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = gedrueckt
				e.position = _ins_fenster(mb.position)
				e.global_position = e.position
				e.device = 0
				Input.parse_input_event(e)
		else:
			_vormerk = z
	elif event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()   # mit Werkzeug wird am Handy nie über Felder gemalt
		var mm := event as InputEventMouseMotion
		if _druck != Vector2.INF and mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if not _gewischt and mm.position.distance_to(_druck) > WISCH:
				_gewischt = true
			if _linie_zieht:
				_linie_bis(spiel.karte.zelle_bei(spiel.maus_welt()))
			elif _gewischt and spiel.get("hd") != null:
				spiel.hd._schwenke(mm.relative)


## Mauerlinie vom vorgemerkten Feld bis zum Finger, Schritt für Schritt wie beim Ziehen mit der Maus (main._ziehe_waelle).
func _linie_bis(ziel: Vector2i) -> void:
	var z := _vormerk
	_linie = [z]
	while z != ziel and _linie.size() < 64:
		var d := ziel - z
		if absi(d.x) >= absi(d.y):
			z.x += signi(d.x)
		else:
			z.y += signi(d.y)
		_linie.append(z)


func _linie_weg() -> void:
	_linie = []
	_linie_zieht = false
	_linie_fragt = false


## Haken und Kreuz über dem Ende der Linie (über dem Finger, nicht darunter).
func _linie_knoepfe() -> Array:
	var ende: Vector2 = spiel.welt_zu_bild(spiel.karte.mitte(_linie[-1]))
	var g := _brakk.size
	var m := Vector2(clampf(ende.x, 110.0, g.x - 110.0), clampf(ende.y - 110.0, 60.0, g.y - 60.0))
	return [m + Vector2(-56, 0), m + Vector2(56, 0)]


## Tipp, solange die Linie fragt: Haken baut, Kreuz oder anderswo verwirft. true = verbraucht.
func _linie_antwort(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton):
		return event is InputEventMouseMotion
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return true
	var k := _linie_knoepfe()
	if mb.position.distance_to(k[0]) <= LINIE_KNOPF_R + 8.0:
		var zellen := _linie.duplicate()
		_linie_weg()
		_vormerk = Vector2i(-999, -999)
		spiel.bau_zurueck.beginne()   # die ganze Linie = ein Schritt für [Z]
		for i in zellen.size():
			spiel.baue(zellen[i], Karte.WALL, i > 0)
		spiel.bau_zurueck.schliesse()
	else:
		_linie_weg()
	return true


func _male_linie() -> void:
	if _linie.size() < 2 or spiel.werkzeug != Karte.WALL:
		return
	var k = spiel.karte
	var n: Vector2 = spiel.welt_zu_bild(k.mitte(_linie[0]) + Vector2(Werte.ZELLE, 0))
	var h := maxf(8.0, absf(n.x - (spiel.welt_zu_bild(k.mitte(_linie[0])) as Vector2).x) * 0.45)
	for z: Vector2i in _linie:
		var m: Vector2 = spiel.welt_zu_bild(k.mitte(z))
		var frei: bool = k.inhalt(z) == Karte.FREI
		var farbe := Color(1.0, 0.9, 0.4) if frei else Color(1.0, 0.45, 0.4)
		_brakk.draw_rect(Rect2(m - Vector2(h, h * 0.7), Vector2(h * 2.0, h * 1.4)), Color(farbe, 0.3))
		_brakk.draw_rect(Rect2(m - Vector2(h, h * 0.7), Vector2(h * 2.0, h * 1.4)), farbe, false, 2.0)
	if not _linie_fragt:
		return
	var kn := _linie_knoepfe()
	var schrift := ThemeDB.fallback_font
	for i in 2:
		var m: Vector2 = kn[i]
		var farbe := Color("9be37b") if i == 0 else Color("ff7a6b")
		_brakk.draw_circle(m, LINIE_KNOPF_R, Color(0.03, 0.05, 0.08, 0.75))
		_brakk.draw_arc(m, LINIE_KNOPF_R, 0.0, TAU, 40, farbe, 3.0)
		if i == 0:
			_brakk.draw_polyline(PackedVector2Array([m + Vector2(-16, 0), m + Vector2(-5, 12), m + Vector2(17, -13)]), farbe, 6.0)
		else:
			_brakk.draw_line(m + Vector2(-13, -13), m + Vector2(13, 13), farbe, 6.0)
			_brakk.draw_line(m + Vector2(-13, 13), m + Vector2(13, -13), farbe, 6.0)
	_brakk.draw_string(schrift, kn[0] + Vector2(-60, -LINIE_KNOPF_R - 10), "×%d" % _linie.size(), HORIZONTAL_ALIGNMENT_CENTER, 232, 22, Color.WHITE)   # sprache: fest


func _male_vormerk() -> void:
	_male_linie()
	if spiel == null or _vormerk.x < -100 or spiel.werkzeug == Karte.FREI or _linie.size() > 1:
		return
	var k = spiel.karte
	var m: Vector2 = spiel.welt_zu_bild(k.mitte(_vormerk))
	var n: Vector2 = spiel.welt_zu_bild(k.mitte(_vormerk) + Vector2(Werte.ZELLE, 0))
	var h := maxf(10.0, absf(n.x - m.x) * 0.5)
	var puls := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0)
	_brakk.draw_rect(Rect2(m - Vector2(h, h * 0.7), Vector2(h * 2.0, h * 1.4)), Color(1.0, 0.9, 0.4, 0.25 * puls))
	_brakk.draw_rect(Rect2(m - Vector2(h, h * 0.7), Vector2(h * 2.0, h * 1.4)), Color(1.0, 0.9, 0.4, puls), false, 3.0)
	_brakk.draw_string(ThemeDB.fallback_font, m + Vector2(-180, -h - 10), tr("Nochmal tippen = bauen") if spiel.werkzeug != Karte.WALL else tr("Nochmal tippen = bauen · ziehen = Linie"), HORIZONTAL_ALIGNMENT_CENTER, 360, 20, Color.WHITE)


func _setze_stick(p: Vector2) -> void:
	var d := (p - _stick()) / STICK_R
	if d.length() > 1.0:
		d = d.normalized()
	_stick_aus = d if d.length() > 0.2 else Vector2.ZERO
	if _stick_aus != Vector2.ZERO:
		_blick = _stick_aus.normalized()
	var k = spiel.get("kommandant") if spiel != null else null
	if k != null and is_instance_valid(k):
		k.touch_richtung = _stick_aus


func _druecke(i: int) -> void:
	var k = spiel.kommandant
	if k == null or not is_instance_valid(k):
		return
	var ziel: Vector2 = k.position + _blick * Werte.ZELLE * 3.0
	match KNOEPFE[i][0]:
		"Q":
			spiel._kommandant_meldung(k.taste_q(ziel))
		"E":
			spiel._kommandant_meldung(k.taste_e(k.position + _blick * Werte.ZELLE))
		"R":
			spiel._kommandant_meldung(spiel.stelle_klonmaschine(spiel.karte.zelle_bei(k.position + _blick * Werte.ZELLE)))


func _male_brakk() -> void:
	_male_vormerk()
	if not _brakk_an():
		return
	var c := _brakk
	c.draw_circle(_stick(), STICK_R, Color(0.03, 0.05, 0.08, 0.45))
	c.draw_arc(_stick(), STICK_R, 0.0, TAU, 48, Color("7fe0ff"), 3.0)
	c.draw_circle(_stick() + _stick_aus * STICK_R * 0.7, 34.0, Color(0.5, 0.88, 1.0, 0.8))
	var schrift := ThemeDB.fallback_font
	c.draw_string(schrift, _stick() + Vector2(-STICK_R, -STICK_R - 14), "Brakk", HORIZONTAL_ALIGNMENT_CENTER, STICK_R * 2.0, 22, Color("ffe9a8"))   # sprache: fest
	for k: Array in KNOEPFE:
		var m: Vector2 = k[2] + Bildflaeche.ueberstand()   # Knöpfe an der Ecke unten rechts
		# Klonmaschine lädt noch – Knopf grau, darunter der Rest
		var rest: String = spiel.kommandant.klon_anzeige() if k[0] == "R" and spiel.kommandant != null else ""
		c.draw_circle(m, KNOPF_R, Color(0.03, 0.05, 0.08, 0.6))
		c.draw_arc(m, KNOPF_R, 0.0, TAU, 40, Color("ffd34d") if rest == "" else Color("6b6b75"), 3.0)
		c.draw_string(schrift, m + Vector2(-KNOPF_R, 10), k[0], HORIZONTAL_ALIGNMENT_CENTER, KNOPF_R * 2.0, 34, Color.WHITE if rest == "" else Color("8a8a94"))
		c.draw_string(schrift, m + Vector2(-KNOPF_R - 30, KNOPF_R + 18), tr(k[1]) if rest == "" else rest, HORIZONTAL_ALIGNMENT_CENTER, KNOPF_R * 2.0 + 60, 16, Color("d8cfe6"))


## Nachgemachte Klicks gehen über Input.parse_input_event und damit durchs Fenster: Ihre Position muss in
## Fensterpunkten stehen, nicht in Spielpunkten (1280×720). Am Handy ist das Fenster viel größer (echte Bildpunkte),
## sonst landet der Klick weit links oben (Fehler 17.11. abends: Fabrik baute an falscher Stelle).
func _ins_fenster(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


func _rad(knopf: MouseButton, pos: Vector2) -> void:
	for gedrueckt in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = knopf
		e.pressed = gedrueckt
		e.position = _ins_fenster(pos)
		e.global_position = e.position
		e.factor = 1.0
		Input.parse_input_event(e)


## Nach dem Tipp-Zeigen den gedrückten Knopf weit draußen „loslassen“ – so löst er beim echten Loslassen
## nicht aus (sonst startete ein langes Drücken auf Start die Welle).
func _knopf_loslassen() -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = Vector2(-10000, -10000)
	e.global_position = e.position
	Input.parse_input_event(e)


func _klick(knopf: MouseButton, pos: Vector2) -> void:
	for gedrueckt in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = knopf
		e.pressed = gedrueckt
		e.position = _ins_fenster(pos)
		e.global_position = e.position
		Input.parse_input_event(e)


func _male_hochkant() -> void:
	var g := _hochkant.size
	_hochkant.draw_rect(Rect2(Vector2.ZERO, g), Color(0.03, 0.04, 0.06, 0.96))
	var m := g / 2.0
	# Handy-Symbol, das sich ins Querformat dreht
	var t := fmod(Time.get_ticks_msec() / 1000.0, 2.4)
	var winkel := clampf((t - 0.6) / 0.6, 0.0, 1.0) * PI / 2.0
	_hochkant.draw_set_transform(m + Vector2(0, -60), -winkel, Vector2.ONE)
	_hochkant.draw_rect(Rect2(-40, -70, 80, 140), Color("7fe0ff"), false, 6.0)
	_hochkant.draw_rect(Rect2(-12, 52, 24, 6), Color("7fe0ff"))
	_hochkant.draw_set_transform(Vector2.ZERO)
	var schrift := ThemeDB.fallback_font
	_hochkant.draw_string(schrift, Vector2(0, m.y + 70), tr("Bitte das Gerät quer halten"), HORIZONTAL_ALIGNMENT_CENTER, g.x, 64, Color("ffe9a8"))
	_hochkant.draw_string(schrift, Vector2(0, m.y + 150), tr("Pauls TD Battler ist fürs Querformat gebaut."), HORIZONTAL_ALIGNMENT_CENTER, g.x, 40, Color("a79fb3"))


## Vollbild. Android und iPad gehen beim ersten Tippen von selbst ins Vollbild (Skript in index.html).
## Das iPhone erlaubt das Webseiten nicht – dort geht es nur als Web-App vom Home-Bildschirm; darauf einmal hinweisen.
func _vollbild_hinweis() -> void:
	if not OS.has_feature("web_ios") or spiel == null or not spiel.has_method("melde"):
		return
	var eigenstaendig = JavaScriptBridge.eval("window.navigator.standalone === true || window.matchMedia('(display-mode: standalone)').matches", true)
	if eigenstaendig:
		return
	spiel.melde(tr("Vollbild am iPhone: im Browser auf „Teilen“ → „Zum Home-Bildschirm“, dann von dort starten."), 9.0)


## Stick an der unteren Kante (aspect expand).
func _stick() -> Vector2:
	return STICK + Vector2(0.0, Bildflaeche.ueberstand().y)
