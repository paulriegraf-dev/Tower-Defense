extends SceneTree
## Block D (Handy): Normalspiel mit dem Finger, headless.
##   TD_TOUCH=1 godot --headless --path . --fixed-fps 60 -s werkzeuge/handy_normaltest.gd
## Mauerlinie ziehen (Vorschau, erst der Haken baut, das Kreuz verwirft), Zurück-Knopf [Z] nimmt die ganze Linie
## zurück, Knöpfe der Oberfläche bei 915×412 mindestens 44 Bildpunkte. Am Ende „TEST HANDY NORMAL OK“.
## Touch.noetig() ist am PC falsch – der Test hängt den Touch-Knoten selbst an. Mit eigenem APPDATA starten.

var spiel: Node
var touch: Touch
var fehler: Array[String] = []


func _initialize() -> void:
	if not Touch.ohne_maus():
		print("TEST HANDY NORMAL: nur mit TD_TOUCH=1")
		quit(1)
		return
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("brakk")
	Werte.herausforderung = ""
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	_ablauf.call_deferred()


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _bilder(n: int) -> void:
	for i in n:
		await process_frame


## Eine Reihe von fünf freien Feldern nebeneinander (von unten rechts gesucht, abseits der Basis).
func _freie_reihe() -> Vector2i:
	var k = spiel.karte
	for y in range(4, 20):
		for x in range(4, 20):
			var ok := true
			for i in 7:
				ok = ok and k.inhalt(Vector2i(x + i - 1, y)) == Karte.FREI and k.inhalt(Vector2i(x + i - 1, y + 1)) == Karte.FREI and k.inhalt(Vector2i(x + i - 1, y - 1)) == Karte.FREI
			if ok:
				return Vector2i(x, y)
	return Karte.KEINE


func _ablauf() -> void:
	await _bilder(20)
	touch = Touch.new()
	spiel.add_child(touch)
	await _bilder(5)
	var hud = spiel._hud
	# Knöpfe der Oberfläche: Seite × 2 (UI-Raster) × 412/720 Bildpunkte
	var k := 2.0 * 412.0 / 720.0
	for paar: Array in [["Start", hud.start], ["Tempo", hud.tempo], ["Menü", hud.menue], ["Zurück", hud._zurueck]] + \
			(hud._oben_rechts as Array).map(func(b: Control) -> Array: return [str(b.get_meta("titel", "")), b]):
		var c: Control = paar[1]
		pruefe(c != null and minf(c.size.x, c.size.y) * k >= 44.0, "%s: %d px bei 915×412" % [paar[0], roundi(minf(c.size.x, c.size.y) * k) if c != null else 0])
	pruefe(not hud._zurueck.visible, "Zurück-Knopf erst nach einem Bau")

	spiel.budget = 5000
	spiel.werkzeug = Karte.WALL
	var a := _freie_reihe()
	pruefe(a != Karte.KEINE, "freie Reihe für die Mauerlinie bei %s" % str(a))
	var vorher := 0
	for i in 5:
		vorher += 1 if spiel.karte.inhalt(a + Vector2i(i, 0)) == Karte.WALL else 0
	# Feld vormerken, dann davon aus ziehen (wie touch._unhandled_input) und loslassen
	touch._vormerk_werkzeug = Karte.WALL
	touch._vormerk = a
	touch._linie_zieht = true
	touch._linie_bis(a + Vector2i(4, 0))
	pruefe(touch._linie.size() == 5, "Linie über %d Felder geplant" % touch._linie.size())
	touch._linie_zieht = false
	touch._linie_fragt = true
	await _bilder(2)
	pruefe(spiel.karte.inhalt(a) != Karte.WALL, "vor dem Haken ist nichts gebaut")
	# Kreuz verwirft
	var kn: Array = touch._linie_knoepfe()
	touch._linie_antwort(_tipp(kn[1]))
	pruefe(touch._linie.is_empty() and spiel.karte.inhalt(a) != Karte.WALL, "Kreuz verwirft die Linie")
	# noch einmal, jetzt Haken
	touch._vormerk = a
	touch._linie_bis(a + Vector2i(4, 0))
	touch._linie_fragt = true
	var geld: int = spiel.budget
	kn = touch._linie_knoepfe()
	pruefe(kn[0].distance_to(kn[1]) - 2.0 * Touch.LINIE_KNOPF_R >= 12.0 / k * 2.0, "Haken und Kreuz mit Abstand")
	touch._linie_antwort(_tipp(kn[0]))
	await _bilder(2)
	var gebaut := 0
	for i in 5:
		gebaut += 1 if spiel.karte.inhalt(a + Vector2i(i, 0)) == Karte.WALL else 0
	pruefe(gebaut == 5, "Haken baut die Linie (%d von 5 Mauern)" % gebaut)
	pruefe(spiel.budget <= geld, "Budget nicht gestiegen (%d → %d, Mauern am Anfang teils gratis)" % [geld, spiel.budget])
	await _bilder(2)
	pruefe(hud._zurueck.visible, "Zurück-Knopf sichtbar nach dem Bau")
	hud._zurueck.pressed.emit()
	await _bilder(2)
	gebaut = 0
	for i in 5:
		gebaut += 1 if spiel.karte.inhalt(a + Vector2i(i, 0)) == Karte.WALL else 0
	pruefe(gebaut == vorher and spiel.budget == geld, "Zurück nimmt die ganze Linie zurück (%d Mauern, Budget %d)" % [gebaut, spiel.budget])
	await _bilder(2)
	pruefe(not hud._zurueck.visible, "Zurück-Knopf wieder weg")

	print("TEST HANDY NORMAL %s" % ("OK" if fehler.is_empty() else "FEHLER: " + ", ".join(fehler)))
	quit(0 if fehler.is_empty() else 1)


func _tipp(p: Vector2) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = p
	e.device = InputEvent.DEVICE_ID_EMULATION
	return e
