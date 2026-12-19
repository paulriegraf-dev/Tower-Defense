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
var fertig := false


func _initialize() -> void:
	Profil.loese_code("allesfrei")
	lx = Lexikon.new()
	root.add_child(lx)


func _process(_dt: float) -> bool:
	if fertig:
		return false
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
	_falten()
	return false


## Lange Karten sind gefaltet, ein Klick öffnet einen anderen Abschnitt; die Symbolreihe zeigt die Zeile des gewählten Symbols.
func _falten() -> void:
	fertig = true
	lx.visible = true
	lx._modus = 0
	lx._reiter = 4
	lx._wahl[4] = 1   # Anführer Irrtürmer
	await _neu()
	var ab: Array = lx._daten[4][1]["abschnitte"]
	var koepfe := lx._textknoepfe.filter(func(k: Array) -> bool: return k[1] == lx._auf)
	pruefe(koepfe.size() == ab.size(), "Gefaltet: %d Überschriften für %d Abschnitte" % [koepfe.size(), ab.size()])
	var ziel := -1
	for i in ab.size():
		if ab[i].size() > 4:
			ziel = i
	_klick(lx, lx._textfeld.position + (koepfe[ziel][0] as Rect2).get_center(), true)
	await _neu()
	pruefe(lx._auf.values() == [{0: true, ziel: true}], "Klick öffnet den Abschnitt, der erste bleibt offen (%s)" % [lx._auf])
	_klick(lx, lx._textfeld.position + (koepfe[0][0] as Rect2).get_center(), true)
	await _neu()
	pruefe(lx._auf.values() == [{ziel: true}], "Zweiter Klick schließt nur den ersten (%s)" % [lx._auf])
	var voll := 0.0   # ohne Fenster misst die Schrift anders, darum nur der Vergleich
	for a: Array in ab:
		voll += 16.0 + lx._male_abschnitt(lx._textfeld, a, 0.0, lx._textfeld.size.x - 2.0, false)
	pruefe(lx._text_hoehe < voll * 0.6, "Gefaltet ist der Text viel kürzer (%d statt %d)" % [lx._text_hoehe, voll])
	var symbole := lx._textknoepfe.filter(func(k: Array) -> bool: return k[1] == lx._bildwahl)
	pruefe(symbole.size() == ab[ziel][3].size(), "Symbolreihe: %d Symbole" % symbole.size())
	_klick(lx, lx._textfeld.position + (symbole[2][0] as Rect2).get_center(), true)
	pruefe(lx._bildwahl.values() == [2], "Klick wählt das dritte Symbol (%s)" % [lx._bildwahl])
	for d: Array in lx._daten:   # je Symbol genau eine Zeile, dahinter höchstens zwei Hinweise
		for e: Dictionary in d:
			for a: Array in e.get("abschnitte", []):
				if a.size() > 4:
					pruefe(a[3].size() <= a[2].size() and a[2].size() <= a[3].size() + 2, "%s: %d Zeilen zu %d Symbolen" % [e["name"], a[2].size(), a[3].size()])
	print("TEST UEBERSICHTLEISTE %s (%d Prüfungen)" % ["OK" if fehler == 0 else "FEHLER", n])
	quit(1 if fehler else 0)


func _neu() -> void:
	lx.queue_redraw()
	lx._textfeld.queue_redraw()
	for i in 3:
		await process_frame
