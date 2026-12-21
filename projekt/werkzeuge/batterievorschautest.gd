extends SceneTree
## 21.12. Paul: Die Wegvorschau beim Platzieren der Batterie rechnet alle drei Felder ein (Batterie, zweites Feld,
## Pilotenfabrik) und rechnet neu, wenn nur die Ausrichtung wechselt. Der gebaute Weg muss der Vorschau entsprechen.
##   godot --headless --path . -s werkzeuge/batterievorschautest.gd
## Am Ende „TEST BATTERIEVORSCHAU OK“ oder die Fehler.

var s: Node
var k: Karte
var n := 0
var fehler: Array[String] = []


func _initialize() -> void:
	OS.set_environment("TD_KARTE_NAME", "paulland")
	BrakkTutorial.erzwingen = false
	Zufall.gewuenscht = 4242
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	current_scene = s
	s.protokoll_an = false


func _vorschau(z: Vector2i) -> void:
	k.vorschau_partner = s.partner_feld(z)
	k.vorschau_teil = s.teil_feld(z)
	k.setze_vorschau(z, Karte.BATTERIE, s.bau_hindernis(z, Karte.BATTERIE) == "")


func _process(_d: float) -> bool:
	n += 1
	if n < 30:
		return false
	k = s.karte
	s.budget = 90000
	s.welle = 8
	s.werkzeug = Karte.BATTERIE
	var getestet := 0
	var gebaut := false
	var gedreht := false
	for z: Vector2i in k.pfad.duplicate():
		for r: int in int(s.PAAR_RICHTUNGEN.size()):
			s._paar_richtung = r
			if s.bau_hindernis(z, Karte.BATTERIE) != "":
				continue
			_vorschau(z)
			var felder := [z, s.partner_feld(z), s.teil_feld(z)]
			var direkt: Array[Vector2i] = k.gegner_weg_mit("hund", z, Karte.BATTERIE)   # alte Rechnung, nur Hauptfeld
			var bricht := k.weg_bricht_durch(k.vorschau_pfad, z, k.vorschau_weitere)
			for f in felder:
				if f != Karte.KEINE and k.vorschau_pfad.has(f) and not bricht:
					fehler.append("%s r%d: Vorschau läuft durch Batteriefeld %s ohne Warnung" % [z, r, f])
			getestet += 1
			# Drehen auf demselben Feld: neue Rechnung
			var vorher: Array[Vector2i] = k.vorschau_pfad.duplicate()
			var r2: int = (r + 1) % int(s.PAAR_RICHTUNGEN.size())
			s._paar_richtung = r2
			if s.bau_hindernis(z, Karte.BATTERIE) == "":
				_vorschau(z)
				var soll: Array[Vector2i] = k.gegner_weg_mit("hund", z, Karte.BATTERIE, _weitere(z))
				if k.vorschau_pfad != soll:
					fehler.append("%s: nach dem Drehen nicht neu gerechnet" % z)
				elif k.vorschau_pfad != vorher:
					gedreht = true
			s._paar_richtung = r
			if not gebaut and not bricht and direkt != k.vorschau_pfad:
				# genau der Fall, den die alte Vorschau falsch zeigte: bauen und echten Weg vergleichen
				_vorschau(z)
				var erwartet: Array[Vector2i] = k.vorschau_pfad.duplicate()
				s.baue(z, Karte.BATTERIE, true)
				if k.pfad != erwartet:
					fehler.append("%s r%d: gebauter Weg (%d) weicht von der Vorschau (%d) ab" % [z, r, k.pfad.size(), erwartet.size()])
				else:
					print("OK   gebaut bei %s: Weg wie Vorschau (%d Felder), alte Vorschau hätte %d gezeigt" % [z, erwartet.size(), direkt.size()])
				gebaut = true
				break
		if gebaut:
			break
	print("OK   %d Batterie-Vorschauen auf dem Gegnerweg geprüft" % getestet)
	if not gebaut:
		fehler.append("keinen Fall gefunden, in dem die Zusatzfelder den Weg ändern")
	print("OK   Drehen ändert die Vorschau" if gedreht else "HINWEIS kein Drehfall mit anderem Weg gefunden")
	print("TEST BATTERIEVORSCHAU OK" if fehler.is_empty() else "FEHLER:\n" + "\n".join(fehler))
	quit(0 if fehler.is_empty() else 1)
	return true


func _weitere(z: Vector2i) -> Dictionary:
	var d := {}
	if s.teil_feld(z) != Karte.KEINE:
		d[s.teil_feld(z)] = Karte.BATTERIE_TEIL
	d[s.partner_feld(z)] = Karte.FABRIK
	return d
