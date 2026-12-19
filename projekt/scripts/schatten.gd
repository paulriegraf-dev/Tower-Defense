class_name Schatten
extends Node2D
## Neue Grafik (16.11.): weiche Schatten unter Truppen, Gegnern und Türmen – auf den Boden gezeichnet (Kind der Karte),
## damit sie in HD-2D auf dem Gelände liegen und die Figuren „stehen“. Gerastert wie Pixelkunst, leicht nach rechts unten versetzt
## (Licht von links oben wie das Richtungslicht der HD-Ansicht).

var spiel: Node
const FARBE := Color(0.0, 0.03, 0.02, 0.3)
## Lesbarkeit (16.11.): der Schatten trägt einen Hauch Teamfarbe – Gegner warm (kupfern-rot), eigene Truppen kühl (blau)
const FARBE_GEGNER := Color(0.22, 0.04, 0.0, 0.34)
const FARBE_TRUPPE := Color(0.0, 0.05, 0.22, 0.34)
const VERSATZ := Vector2(4, 2)


var _tuerme := -1
var _netz := 0.0

func _process(delta: float) -> void:
	visible = Werte.grafik_neu
	if not visible or get_viewport().disable_3d:
		return
	# ohne Truppen und Gegner steht alles – dann nur bei neuem Turm und viermal je Sekunde
	_netz -= delta / maxf(Engine.time_scale, 0.01)
	if spiel.einheiten.is_empty() and spiel.gegner.is_empty() and spiel.turmbilder.size() == _tuerme and _netz > 0.0:
		return
	_netz = 0.25
	_tuerme = spiel.turmbilder.size()
	queue_redraw()


func _draw() -> void:
	var oben: Vector2 = (get_parent() as Node2D).position   # die Karte liegt unter der oberen Leiste
	for e in spiel.einheiten:
		if not is_instance_valid(e) or not e.visible or not e.am_boden():
			continue
		_fleck((e as Node2D).position - oben, 13.0, FARBE_TRUPPE)
	for g in spiel.gegner:
		if not is_instance_valid(g) or not g.visible:
			continue
		var gr := 22.0 if g.typ == "belagerung" else (16.0 if g.typ == "sphaere" else 12.0)
		_fleck((g as Node2D).position - oben, gr * (1.0 - 0.4 * g.sprung_hoch), FARBE_GEGNER)   # im Sprung schrumpft der Schatten am Boden
	for t in spiel.turmbilder.values():
		if is_instance_valid(t):
			_fleck((t as Node2D).position - oben + Vector2(0, -4), 24.0, FARBE)


## Ein weißer Kreis als Bild: draw_circle legt je Kreis und Bild eigene Grafikpuffer an (im Browser bei 50 Truppen über
## 100 Stück in jedem Bild), Bildflächen mit derselben Textur gehen in einem Zug hinaus.
static var _kreis: ImageTexture

static func kreis() -> ImageTexture:
	if _kreis == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				if Vector2(x - 31.5, y - 31.5).length() <= 32.0:
					img.set_pixel(x, y, Color.WHITE)
				else:
					img.set_pixel(x, y, Color(1, 1, 1, 0))
		_kreis = ImageTexture.create_from_image(img)
	return _kreis


## flache Ellipse aus zwei Stufen (Kern dunkler), Breite 2·r, Höhe r
func _fleck(p: Vector2, r: float, farbe: Color) -> void:
	var m := p + VERSATZ
	for g: float in [r, r * 0.62]:
		var halb := Vector2(g, g * 0.45)
		draw_texture_rect(kreis(), Rect2(m - halb, halb * 2.0), false, farbe)
