class_name TafelKlick
extends Node
## Klicks und Tipps auf Tafeln, an einer Stelle:
##  - beim_loslassen(): Tafeln handeln erst beim Loslassen (wie ein Knopf) – sonst träfe der Rest des Tipps das, was
##    unter der geschlossenen Tafel liegt.
##  - zu() / gesperrt(): Klickschutz. Jede Tafel meldet ihr Schließen; HUD-Embleme und Kacheln nehmen danach kurz nichts an.
##  - Der Knoten (erstes Kind von main, bekommt Eingaben also als Letzter) verschluckt das Touch-Ereignis des Fingers, aus
##    dem Godot schon einen Mausklick gemacht hat: Knöpfe reagieren sonst auf beides, und geht beim Mausdruck eine Tafel
##    auf oder zu, trifft das Touch-Ereignis einen anderen Knopf. Weitere Finger bleiben unberührt.

const SCHUTZ_MS := 200
const WEIT := 24.0   # so weit darf der Zeiger zwischen Drücken und Loslassen wandern (Einheiten der Tafel)

static var _druck := {}        # Maustaste -> Ereignis beim Drücken
static var _zu_ms := -100000

var _maus_finger := -1         # aus diesem Finger macht Godot die Maus
var _doppelt := false


static func einrichten(main: Node) -> void:
	var k := TafelKlick.new()
	k.name = "TafelKlick"
	k.process_mode = Node.PROCESS_MODE_ALWAYS
	main.add_child(k)
	main.move_child(k, 0)


## Linke und rechte Maustaste: beim Drücken null, beim Loslassen das Ereignis vom Drücken (Ort des Drückens), null wenn der
## Zeiger weggezogen wurde. Alles andere (Bewegung, Mausrad) kommt unverändert zurück.
static func beim_loslassen(event: InputEvent) -> InputEvent:
	if not (event is InputEventMouseButton):
		return event
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
		return event
	if mb.pressed:
		_druck[mb.button_index] = mb.duplicate()
		return null
	var d := _druck.get(mb.button_index) as InputEventMouseButton
	_druck.erase(mb.button_index)
	return d if d != null and d.position.distance_to(mb.position) <= WEIT else null


## Eine Tafel ist gerade zugegangen.
static func zu() -> void:
	_zu_ms = Time.get_ticks_msec()


static func gesperrt() -> bool:
	return Time.get_ticks_msec() - _zu_ms < SCHUTZ_MS


func _enter_tree() -> void:
	get_window().window_input.connect(_gesehen)


func _exit_tree() -> void:
	get_window().window_input.disconnect(_gesehen)


## Sieht jedes Ereignis, bevor es verteilt wird.
func _gesehen(event: InputEvent) -> void:
	Touch.merke(event)
	_doppelt = false
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _maus_finger < 0:
			_maus_finger = t.index
		_doppelt = t.index == _maus_finger
		if not t.pressed and _doppelt:
			_maus_finger = -1


func _input(event: InputEvent) -> void:
	if _doppelt and event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
