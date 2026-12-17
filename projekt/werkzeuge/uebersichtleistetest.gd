extends SceneTree
## Übersicht [I]: der Rollbalken rechts am Kartenraster (Seiten mit Abschnitten, z. B. Brakk-Modus → Paul) lässt sich
## mit der Maus ziehen, ein Klick in den Balken springt dorthin, ein Finger zieht das Raster.
##   godot --headless --path . -s werkzeuge/uebersichtleistetest.gd

var fehler := 0
var n := 0


func pruefe(ok: bool, was: String) -> void:
	n += 1
	if not ok:
		fehler += 1
		print("FEHLER: ", was)


func _klick(l: Lexikon, p: Vector2, an: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = an
	e.position = p
	l._gui_input(e)


func _zieh(l: Lexikon, p: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = p
	e.relative = rel
	l._gui_input(e)


var lx: Lexikon
var bild := 0


func _initialize() -> void:
	Profil.loese_code("allesfrei")
	lx = Lexikon.new()
	root.add_child(lx)


func _process(_dt: float) -> bool:
	bild += 1
	if bild < 3:
		return false
	lx._modus = 1
	lx._reiter = 9   # Paul
	pruefe(lx._mit_teilen(), "Paul-Seite hat Abschnitte")
	var hoehe := float(lx._lage()["hoehe"])
	var luft := hoehe - Lexikon.GITTER.size.y
	pruefe(luft > 0.0, "Paul-Seite ist höher als das Raster (%d)" % hoehe)
	var b := lx._gitter_balken()
	pruefe(b.has_area(), "Rollbalken greifbar")
	_klick(lx, Vector2(b.get_center().x, b.end.y - 1.0), true)
	pruefe(is_equal_approx(lx._gitter_y, roundf(luft)), "Klick unten in den Balken springt ans Ende (%s von %s)" % [lx._gitter_y, luft])
	_zieh(lx, Vector2(b.get_center().x, b.position.y), Vector2(0, -200))
	pruefe(lx._gitter_y == 0.0, "Ziehen nach oben rollt an den Anfang (%s)" % lx._gitter_y)
	_zieh(lx, Vector2(b.get_center().x, b.get_center().y), Vector2(0, 50))
	var mitte := lx._gitter_y
	pruefe(mitte > luft * 0.3 and mitte < luft * 0.7, "Ziehen zur Mitte: Mitte (%s von %s)" % [mitte, luft])
	_klick(lx, b.get_center(), false)
	pruefe(not lx._gitter_zieht, "Loslassen beendet das Ziehen")
	# Finger im Raster
	_zieh(lx, Lexikon.GITTER.get_center(), Vector2(0, -30))
	pruefe(is_equal_approx(lx._gitter_y, minf(luft, mitte + 30.0)), "Finger zieht das Raster (%s)" % lx._gitter_y)
	# Seite ohne Abschnitte: kein Balken
	lx._modus = 0
	lx._reiter = 0
	pruefe(not lx._gitter_balken().has_area(), "Gegner-Seite ohne Rollbalken")
	print("TEST UEBERSICHTLEISTE %s (%d Prüfungen)" % ["OK" if fehler == 0 else "FEHLER", n])
	quit(1 if fehler else 0)
	return true
