extends RefCounted
## Station B2: Übersicht [I] – jede Karte jedes Reiters (Normalmodus und Brakk-Modus) und jeder Knoten jedes
## Ausbaupfads. Drei Durchgänge: wie im Startmenü (Stufen v2), in einer Partie mit Gelände (Karte „Gelände“) und mit
## gesperrten Anführern. Klicks gehen wie beim Spieler über _gui_input, damit die Station vor und nach dem Anschließen
## gleich läuft.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	# 1) wie im Startmenü: alle Reiter beider Modi, alle Karten, alle Knoten
	var szene := _szene(tour, "var _menue = 1")
	var lx := await _oeffnen(tour)
	await _alle(tour, lx, "menue", [0, 1, 2, 3, 4, 5, 6, 7, 8])
	await _schliessen(tour, lx, szene)
	# 2) in einer Partie mit Gelände: Truppen (Ausbaupfad nach dem laufenden Stand) und Regeln (mit „Gelände“)
	szene = _szene(tour, "var szenario_editor = 1")
	lx = await _oeffnen(tour)
	await _alle(tour, lx, "partie", [1, 3])
	await _schliessen(tour, lx, szene)
	# 3) gesperrte Anführer: Anführer-Reiter und die Helden im Brakk-Modus
	var codes: Array = Profil._d["codes"]
	Profil._d["codes"] = []
	szene = _szene(tour, "var _menue = 1")
	lx = await _oeffnen(tour)
	await _alle(tour, lx, "gesperrt", [4, 6, 7])
	await _schliessen(tour, lx, szene)
	Profil._d["codes"] = codes


## Stellt eine Szene als current_scene, die die Übersicht befragt (Startmenü bzw. Szenario-Editor).
func _szene(tour: Tour, zeile: String) -> Node:
	var g := GDScript.new()
	g.source_code = "extends Node\nvar brakk_modus = false\n" + zeile + "\n"
	g.reload()
	var n := Node.new()
	n.set_script(g)
	tour.root.add_child(n)
	tour.current_scene = n
	return n


func _oeffnen(tour: Tour) -> Lexikon:
	var lx := Lexikon.new()
	tour.root.add_child(lx)
	lx.visible = true
	await tour.warte(0.3)
	return lx


func _schliessen(tour: Tour, lx: Lexikon, szene: Node) -> void:
	lx.visible = false
	lx.queue_free()
	tour.current_scene = null
	szene.queue_free()
	tour.paused = false
	await tour.warte(0.1)


func _klick(lx: Lexikon, p: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = p
	lx._gui_input(e)


func _alle(tour: Tour, lx: Lexikon, teil: String, reiter: Array) -> void:
	for i: int in reiter:
		var m := 0 if i in Lexikon.MODI[0] else 1
		_klick(lx, (Lexikon.MODUS_R[m] as Rect2).get_center())
		_klick(lx, lx._reiter_recht(i).get_center())
		var n := (lx._daten[i] as Array).size()
		for k in n:
			_klick(lx, lx._karten_recht(k).get_center())
			await tour.aufnehmen("%s_r%d_k%02d" % [teil, i, k])
			var e: Dictionary = lx._daten[i][k]
			if not e.has("pfad"):
				continue
			var rechtecke: Array = lx._baum(e)["rechtecke"]
			for j in range(1, rechtecke.size()):
				_klick(lx, (rechtecke[j] as Rect2).get_center())
				await tour.aufnehmen("%s_r%d_k%02d_p%02d" % [teil, i, k, j])
			_klick(lx, (rechtecke[0] as Rect2).get_center())
