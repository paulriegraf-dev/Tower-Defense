class_name VorwaermenHelden
extends Node
## Bilder der Helden, die sonst erst beim ersten Einsatz aus Code gebaut oder per get_image() zurückgelesen werden
## (im Browser teuer, ein Hänger mitten im Kampf): hier gleich nach dem Einstieg, je Bild höchstens eine Aufgabe,
## damit kein einzelnes Bild lange steht. Hängt als Kind an der Ego-Sicht (ego_modus.starten).
##  - HeldWaffenbild: alle Waffen-/Handbilder (Bilder mit Ärmel, Energiezelle).
##  - Schulter-Sicht: welche Bilder eines Streifens einen Mündungsblitz zeigen (liest jedes Bild zurück) – sobald die
##    Streifen geladen sind (Wechsel in die Schulter-Sicht), vorab statt beim ersten Schuss.
##  - Paul: die Effektbilder der Zauber.

var ego: Node
var _aufgaben: Array[Callable] = []


func _init(p_ego: Node) -> void:
	ego = p_ego
	name = "VorwaermenHelden"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in HeldWaffenbild.BILDER:
		_aufgaben.append(HeldWaffenbild.bilder.bind(n))
	if Werte.anfuehrer == "paul":
		var d := DirAccess.open(PaulZauber.FX)
		if d != null:
			for f: String in d.get_files():
				f = f.trim_suffix(".import").trim_suffix(".remap")
				if f.ends_with(".png"):
					_aufgaben.append(PaulZauber.bild.bind(f.get_basename()))


func _process(_d: float) -> void:
	if not _aufgaben.is_empty():
		_aufgaben.pop_front().call()
		return
	_schulter_muendung()


## Schulter-Sicht: je Bild einen noch nicht ausgewerteten Streifen auswerten.
func _schulter_muendung() -> void:
	var s: Object = ego.get("schulter")
	if s == null or not s.has_method("_muendungs_bilder"):
		return
	var streifen: Variant = s.get("_streifen")
	var fertig: Variant = s.get("_muendung")
	if not (streifen is Dictionary and fertig is Dictionary):
		return
	for name: String in streifen:
		if not (fertig as Dictionary).has(name):
			s.call("_muendungs_bilder", name)
			return
