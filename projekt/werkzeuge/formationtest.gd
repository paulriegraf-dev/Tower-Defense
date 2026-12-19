extends SceneTree
## Aufstellungen der Trupps (scripts/formation.gd) und die Wellen des Normalmodus (Werte.WELLEN_NORMAL).
##   A Plätze: Schildfront nach Rolle, Keil 1-2-3, Doppelkolonne zu zweit · B jede Elite und jede Aufstellung zuerst allein,
##   Grundtabelle (Brakk-Modus, Phantom-Budget) unverändert · C im Spiel: Schilde vorn, Reihen halten den Abstand bis zum
##   ersten Treffer, danach löst sich die Aufstellung.

var fehler := 0
var spiel: Node
var warte := 3


func pruefe(gut: bool, text: String) -> void:
	if not gut:
		fehler += 1
	print(("ok   " if gut else "FEHL ") + text)


func _initialize() -> void:
	OS.set_environment("TD_STUMM", "1")
	var p := Formation.plaetze([0, 0, 2, 2, 2, 2, 4, 4, 5], "front")
	pruefe(p.map(func(e: Array) -> int: return e[0]) == [0, 0, 1, 1, 1, 2, 3, 3, 4], "Schildfront: Reihen nach Rolle %s" % [p])
	p = Formation.plaetze([0, 0, 0, 0, 0, 0, 0], "keil")
	pruefe(p.map(func(e: Array) -> int: return e[0]) == [0, 1, 1, 2, 2, 2, 3], "Keil: 1-2-3 nebeneinander")
	p = Formation.plaetze([0, 0, 0, 0, 0], "kolonne")
	pruefe(p.map(func(e: Array) -> int: return e[0]) == [0, 0, 1, 1, 2], "Doppelkolonne: zu zweit")
	var elite_da := {}
	var form_da := {}
	for nr in range(1, 20):
		var neu := 0
		for typ in Werte.elite_typen(nr):
			if not elite_da.has(typ):
				elite_da[typ] = nr
				neu += 1
				pruefe(Werte.elite_typen(nr).size() == 1, "R%d: %s kommt zuerst allein" % [nr, typ])
		for f in Formation.namen(Werte.wellen_plan(nr)):
			if not form_da.has(f):
				form_da[f] = nr
				neu += 1
		pruefe(neu <= 2, "R%d: höchstens zwei neue Dinge (%d)" % [nr, neu])
		if nr <= 4:
			pruefe(Werte.wellen_plan(nr) == Werte.WELLEN[nr], "R%d bleibt ruhig" % nr)
		pruefe(Werte.wellen_plan(nr, true) == Werte.WELLEN[nr], "R%d: Grundtabelle unverändert" % nr)
	pruefe(elite_da.size() == 4 and form_da.size() == 3, "alle Eliten %s und Aufstellungen %s kommen vor" % [elite_da, form_da])
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func _process(_d: float) -> bool:
	warte -= 1
	if warte > 0:
		return false
	if spiel.phase == 0:
		spiel.welle = 6
		spiel.budget = 5000
		spiel.naechste_welle()
		spiel.starte_welle()
		return false
	var front: Array = spiel.gegner.filter(func(g: Gegner) -> bool: return is_instance_valid(g) and g.form_tempo > 0.0)
	if front.size() < 7 or front.any(func(g: Gegner) -> bool: return g.warte_noch > 0.0 or g.wartet or spiel.karte.zelle_bei(g.position).x < Werte.ZONE_SPALTEN):
		if spiel._kampf_sek > 60.0:
			pruefe(false, "Schildfront verlässt die Zone nicht (%d)" % front.size())
			return _ende()
		return false
	var schild: Gegner = front.filter(func(g: Gegner) -> bool: return g.rolle == "schild")[0]
	pruefe(front.all(func(g: Gegner) -> bool: return g == schild or g.rest_weg() >= schild.rest_weg()), "Schildträger führt")
	var hunde := front.filter(func(g: Gegner) -> bool: return g.typ == "hund")
	var sph := front.filter(func(g: Gegner) -> bool: return g.typ == "sphaere")
	pruefe(sph.all(func(s: Gegner) -> bool: return hunde.all(func(h: Gegner) -> bool: return s.rest_weg() >= h.rest_weg())), "Sphären hinter dem Nahkampf")
	var t := schild.tempo()
	pruefe(front.all(func(g: Gegner) -> bool: return is_equal_approx(g.tempo(), t)), "alle im gleichen Tempo %.2f" % t)
	schild.nimm_schaden(1.0)
	pruefe(front.all(func(g: Gegner) -> bool: return g.form_tempo == 0.0), "erster Treffer löst die Aufstellung")
	return _ende()


func _ende() -> bool:
	print("TEST FORMATION %s" % ("OK" if fehler == 0 else "%d FEHLER" % fehler))
	quit(1 if fehler > 0 else 0)
	return true
