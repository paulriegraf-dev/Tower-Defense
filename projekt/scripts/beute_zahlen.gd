class_name BeuteZahlen
extends Node2D
## 29.11. B2: das kleine, verblassende „+n“ über besiegten Gegnern, wenn Prämien erst am Rundenende gezahlt werden.
## Gezeichnet in Bildschirmkoordinaten über der Welt (main.welt_zu_bild) – in allen Grafikmodi gleich.

const DAUER := 0.9       # Sekunden, unabhängig vom Spieltempo
const STEIGT := 18.0     # Bildpunkte, um die die Zahl dabei aufsteigt
const HOECHSTENS := 60   # mehr gleichzeitig braucht niemand zu lesen

var spiel: Node
var zahlen: Array = []   # {"ort": Weltpunkt, "text": String, "t": Sekunden}


func richte_ein(s: Node) -> void:
	spiel = s
	var ebene := CanvasLayer.new()
	ebene.layer = 0   # über der Welt, unter HUD und Menüs
	s.add_child(ebene)
	ebene.add_child(self)


const ZEIGEN := false   # 02.12. (Paul): die Summe im HUD reicht – keine Zahlen mehr über besiegten Gegnern

func zeige(ort: Vector2, betrag: int) -> void:
	if not ZEIGEN:
		return
	zahlen.append({"ort": ort, "text": "+%d" % betrag, "t": 0.0})
	if zahlen.size() > HOECHSTENS:
		zahlen.pop_front()


func _process(delta: float) -> void:
	if zahlen.is_empty():
		return
	for z: Dictionary in zahlen:
		z["t"] = float(z["t"]) + delta / maxf(Engine.time_scale, 0.01)
	zahlen = zahlen.filter(func(z: Dictionary) -> bool: return float(z["t"]) < DAUER)
	visible = spiel.ego == null
	queue_redraw()


func _draw() -> void:
	var f := ThemeDB.fallback_font
	for z: Dictionary in zahlen:
		var anteil := clampf(float(z["t"]) / DAUER, 0.0, 1.0)
		var a := 1.0 - anteil * anteil
		var w := f.get_string_size(z["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var p: Vector2 = (spiel.welt_zu_bild(z["ort"]) - Vector2(w / 2.0, 22.0 + STEIGT * anteil)).round()
		draw_string_outline(f, p, z["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.8 * a))
		draw_string(f, p, z["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.83, 0.3, a))
