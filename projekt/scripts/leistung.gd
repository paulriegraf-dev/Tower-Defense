class_name Leistung
extends CanvasLayer
## kleine Leistungs-Anzeige oben links – nur mit dem Entwicklercode „leistung“ (Einstellungen → Code;
## noch einmal eingeben schaltet sie ab). Hängt an der Wurzel und überlebt den Szenenwechsel.
## Bilder/s und Bildzeiten sind selbst gemessen (Godots TIME_PROCESS ist nur der schlechteste Wert der letzten Sekunde).
## Aktualisiert wird der Text viermal je Sekunde; dazwischen zählt sie nur die Bildzeiten.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const CODE := "leistung"
const TAKT := 0.25
const FENSTER_SEK := 5.0

static var _da: Leistung = null
var _feld: Control
var _zeilen: Array = []
var _rest := 0.0
var _letzte := 0
var _bilder := PackedFloat32Array()      # Bildzeiten (ms) der letzten FENSTER_SEK Sekunden


## Nach dem Start und nach jedem Code: Anzeige passend zum Profil an- oder abschalten.
static func pruefe(baum: SceneTree) -> void:
	var an := Profil.hat_code(CODE)
	if an and not is_instance_valid(_da):
		_da = Leistung.new()
		baum.root.add_child.call_deferred(_da)
	elif not an and is_instance_valid(_da):
		_da.queue_free()
		_da = null


func _ready() -> void:
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS
	_feld = Control.new()
	_feld.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feld.scale = Vector2(Stil.UI_SKALA, Stil.UI_SKALA)
	_feld.draw.connect(_male)
	add_child(_feld)


func _process(_delta: float) -> void:
	var jetzt := Time.get_ticks_usec()
	if _letzte > 0:
		var ms := (jetzt - _letzte) / 1000.0
		_bilder.append(ms)
		_rest -= ms / 1000.0
	_letzte = jetzt
	if _rest > 0.0:
		return
	_rest = TAKT
	_werte()
	_feld.queue_redraw()


func _werte() -> void:
	var summe := 0.0
	var laengstes := 0.0
	var ab := _bilder.size()
	while ab > 0 and summe < FENSTER_SEK * 1000.0:
		ab -= 1
		summe += _bilder[ab]
		laengstes = maxf(laengstes, _bilder[ab])
	if ab > 0:
		_bilder = _bilder.slice(ab)
	# Bilder/s aus der letzten Sekunde
	var n := 0
	var t := 0.0
	for i in range(_bilder.size() - 1, -1, -1):
		t += _bilder[i]
		n += 1
		if t >= 1000.0:
			break
	var s := get_tree().current_scene
	var gegner := _zahl(s, "gegner")
	var truppen := _zahl(s, "einheiten")
	var schuesse := 0
	if s != null and s.get("brakk_geschosse") != null:
		schuesse = _zahl(s.get("brakk_geschosse"), "schuesse")
	_zeilen = [
		["BILDER/S", "%d" % roundi(n * 1000.0 / maxf(t, 0.001))],   # sprache: fest (Entwickleranzeige)
		["LÄNGSTES BILD 5 S", "%.0f ms" % laengstes],   # sprache: fest (Entwickleranzeige)
		["PROZESS", "%.1f ms" % (Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)],   # sprache: fest (Entwickleranzeige)
		["PHYSIK", "%.1f ms" % (Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)],   # sprache: fest (Entwickleranzeige)
		["ZEICHENAUFRUFE", "%d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)],   # sprache: fest (Entwickleranzeige)
		["OBJEKTE", "%d" % Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)],   # sprache: fest (Entwickleranzeige)
		["KNOTEN", "%d" % Performance.get_monitor(Performance.OBJECT_NODE_COUNT)],   # sprache: fest (Entwickleranzeige)
		["GEGNER/TRUPPEN/SCHÜSSE", "%d/%d/%d" % [gegner, truppen, schuesse]],   # sprache: fest (Entwickleranzeige)
	]


static func _zahl(o: Object, name: String) -> int:
	var v: Variant = o.get(name) if o != null else null
	return (v as Array).size() if v is Array else 0


func _male() -> void:
	if _zeilen.is_empty():
		return
	var r := Rect2(4.0, 4.0, 134.0, 8.0 + _zeilen.size() * 9.0)
	_feld.draw_colored_polygon(Stil.holo_umriss(r, 6.0), Color(0.04, 0.02, 0.1, 0.82))
	var u := Stil.holo_umriss(r, 6.0)
	u.append(u[0])
	_feld.draw_polyline(u, Color(Stil.HOLO_HELL, 0.7), 1.0)
	for i in _zeilen.size():
		var y := r.position.y + 8.0 + i * 9.0
		Stil.schreibe(_feld, Vector2(r.position.x + 6.0, y), _zeilen[i][0], Stil.KLEIN, Color(Stil.HOLO_TEXT, 0.7))
		Stil.schreibe(_feld, Vector2(r.end.x - 6.0 - Stil.breite(_zeilen[i][1], Stil.KLEIN), y), _zeilen[i][1], Stil.KLEIN, Color.WHITE)
