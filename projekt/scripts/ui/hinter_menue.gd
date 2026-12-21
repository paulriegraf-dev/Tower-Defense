class_name HinterMenue
extends Node
## Hält eine Einblendungs-Ebene (CanvasLayer) hinter Pausenmenü, Übersicht [I] und Formationen [H]: Solange eines
## davon offen ist (main.verdeckt()), ist die Ebene unsichtbar und fängt damit auch keine Klicks; danach ist sie wieder
## wie vorher. Läuft auch bei angehaltenem Spiel, denn Pause und Übersicht halten den Szenenbaum an.
## Anschluss: `HinterMenue.an(self)` im _ready der Ebene. Zeitlich begrenzte Anzeigen fragen zusätzlich
## `HinterMenue.verdeckt(self)` und zählen dann ihre Restzeit nicht herunter.

var ausnahme := Callable()   # true: trotz offenem Menü sichtbar lassen
var _verdeckt := false
var _vorher := true


static func an(ebene: CanvasLayer, p_ausnahme := Callable()) -> HinterMenue:
	var h := HinterMenue.new()
	h.ausnahme = p_ausnahme
	ebene.add_child(h)
	return h


## Ist gerade Pausenmenü, Übersicht oder Formationen offen? (main.verdeckt; außerhalb einer Partie nie)
static func verdeckt(n: Node) -> bool:
	if n == null or not n.is_inside_tree():
		return false
	var s := n.get_tree().current_scene
	return s != null and s.has_method("verdeckt") and bool(s.call("verdeckt"))


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	var ebene := get_parent() as CanvasLayer
	if ebene == null:
		return
	var v := verdeckt(self) and not (ausnahme.is_valid() and bool(ausnahme.call()))
	if v and not _verdeckt:
		_vorher = ebene.visible
	elif not v and _verdeckt:
		ebene.visible = _vorher
	_verdeckt = v
	if v:
		ebene.visible = false   # jedes Bild: auch wenn die Ebene sich selbst wieder einblenden will
