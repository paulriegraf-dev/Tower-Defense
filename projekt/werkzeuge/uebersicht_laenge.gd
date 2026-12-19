extends SceneTree
## Wie viel Text steht je Karte der Übersicht [I]? Nennt je Reiter die Karten (bei Stufenknoten den längsten Knoten) nach Zeichen.
## Start: godot --headless --path . -s werkzeuge/uebersicht_laenge.gd

func _initialize() -> void:
	Profil.loese_code("allesfrei")
	var lex: GDScript = load("res://scripts/lexikon.gd")
	var l: Control = lex.new()
	root.add_child(l)
	await process_frame
	if l._daten.is_empty():
		l._baue_daten()
	for r in l._daten.size():
		var zeilen: Array = []
		for e: Dictionary in l._daten[r]:
			var n := _zeichen(e.get("abschnitte", []))
			for k: Dictionary in e.get("pfad", []):
				n = maxi(n, _zeichen(k["abschnitte"]))
			zeilen.append([n, str(e["name"]), (e.get("abschnitte", []) as Array).map(func(a: Array) -> String: return "%s %d" % [a[0], _zeichen([a])])])
		zeilen.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("== ", lex.REITER[r], " ", zeilen.size(), " Karten, Summe ", zeilen.reduce(func(s: int, z: Array) -> int: return s + int(z[0]), 0))
		for z: Array in zeilen.slice(0, 9):
			print("  ", z[0], "  ", z[1], "  ", z[2])
	quit()


func _zeichen(abschnitte: Array) -> int:
	var n := 0
	for a: Array in abschnitte:
		if a.size() > 4:   # Symbolreihe: sichtbar ist nur die längste gewählte Zeile
			n += (a[2] as Array).map(func(t: String) -> int: return t.length()).max()
			continue
		for t: String in a[2]:
			n += t.length()
	return n
