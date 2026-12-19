extends SceneTree
## 3.12. (Normalmodus-Chat, Wellen v2): Jede Runde 1–19 spawnt headless ohne Verteidigung. Geprüft wird je Runde: Anzahl je
## Gegnertyp = Plan, Prämiensumme (Budget) = Plan, die Welle endet, kein Gegner bleibt in der Zone stehen. Dazu in Runde 3
## die Zange: die beiden Trupps kommen aus zwei verschiedenen Zonenausgängen und verlassen die Zone fast gleichzeitig.
## In den Elite-Runden (Werte.ELITE_RUNDEN) kommen die Eliten des Plans mit ihrer Fähigkeit.
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/wellentest.gd

var spiel: Node
var warte := 20
var runde := 0
var bilder := 0
var fehler: Array[String] = []
var gezaehlt := {}
var praemie := 0
var eliten := 0
var spawn_zellen := {}
var austritt := {}        # Gegner-ID -> Sekunde, in der er die Zone verlassen hat (nur Runde 3)
var sani_vorn := 0        # Runde 14: Bilder, in denen ein Sanitäter vor seinem Trupp lief
var sani_gemessen := 0
var zu_lang := 60 * 400


func _initialize() -> void:
	BrakkTutorial.erzwingen = false
	Zufall.gewuenscht = 4711
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("ohne_spuren", true)
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _starte(nr: int) -> void:
	runde = nr
	bilder = 0
	gezaehlt = {}
	praemie = 0
	eliten = 0
	spawn_zellen = {}
	austritt = {}
	sani_vorn = 0
	sani_gemessen = 0
	for b in spiel.zonenbauten:
		if b.art == "wurf":
			b._abkling = 0.0
	spiel._setze_runde(nr)
	spiel.starte_welle(true)
	pruefe(spiel.phase == 1, "R%d startet (%s)" % [nr, str(spiel._welle.get("name", ""))])


func _plan_zahlen(w: Dictionary) -> Dictionary:
	var z := {}
	for g: Dictionary in w["gruppen"]:
		z[str(g["typ"])] = int(g["anzahl"])
	return z


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if runde == 0:
		_starte(int(OS.get_environment("TD_TEST_AB")) if OS.get_environment("TD_TEST_AB") != "" else 1)
		return false
	if runde > 19:
		return false
	bilder += 1
	var sek := bilder / 60.0
	for g in spiel.gegner.duplicate():
		if not is_instance_valid(g) or g._tot:
			continue
		var id: int = g.get_instance_id()
		if not gezaehlt.has(id):
			gezaehlt[id] = g.typ
			if g.typ != "enterer":
				praemie += int(g.daten["praemie"])
			if g.elite:
				eliten += 1
				pruefe(g.faehigkeit != "" and g.faehigkeit == str(Werte.ELITE_FAEHIGKEIT.get(g.typ, "")), "R%d: Elite %s mit Fähigkeit „%s“" % [runde, g.typ, g.faehigkeit])
			var z: Vector2i = spiel.karte.zelle_bei(g.position)
			spawn_zellen[z] = int(spawn_zellen.get(z, 0)) + 1
		if runde == 14 and sek < 30.0:
			if g.rolle == "sani" and g.warte_noch <= 0.0 and spiel.karte.zelle_bei(g.position).x >= Werte.ZONE_SPALTEN:
				var vorn := 1 << 30
				var lebend := 0
				for m in g.trupp:
					if m != g and is_instance_valid(m) and not m._tot and m.rolle != "sani" and not m._auf_wall:
						vorn = mini(vorn, m.rest_weg())
						lebend += 1
				if lebend >= 2:
					sani_gemessen += 1
					if g.rest_weg() < vorn:
						sani_vorn += 1
			continue   # Runde 14: die Trupps erst laufen lassen (Sanitäter-Bremse messen)
		if runde == 3 and g.typ == "hund":
			if not austritt.has(id) and spiel.karte.zelle_bei(g.position).x >= Werte.ZONE_SPALTEN:
				austritt[id] = sek
			if sek < 20.0:
				continue   # Runde 3: die Hunde erst laufen lassen (Zange messen), dann entfernen
		elif g.wartet or g.warte_noch > 0.0 or spiel.karte.zelle_bei(g.position).x < Werte.ZONE_SPALTEN:
			if sek < 6.0 or g.rolle == "belagerung":
				continue   # noch in der Zone: kurz warten, sonst zählt das Wellenende die Trupp-Wartezeit mit
		spiel.gegner_entfernt(g)
	if spiel.phase != 1:
		var w: Dictionary = spiel._welle
		var plan := _plan_zahlen(w)
		var ist := {}
		for id in gezaehlt:
			var t: String = gezaehlt[id]
			if t != "enterer":
				ist[t] = int(ist.get(t, 0)) + 1
		var gleich := true
		for t in plan:
			if int(plan[t]) != int(ist.get(t, 0)):
				gleich = false
		for t in ist:
			if not plan.has(t):
				gleich = false
		pruefe(gleich, "R%d: Gegner wie geplant %s (gespawnt %s), Ende nach %.0f s" % [runde, plan, ist, sek])
		var budget := 0
		for t in plan:
			budget += int(plan[t]) * int(Werte.gegner_daten(t)["praemie"])
		pruefe(praemie == budget, "R%d: Prämiensumme %d = Plan %d" % [runde, praemie, budget])
		var soll := (w["eliten"] as Array).filter(func(e: String) -> bool: return e != "").size() if Werte.plan_runde(runde) in Werte.ELITE_RUNDEN else 0
		pruefe(eliten == soll, "R%d: %d Eliten wie im Plan (%d)" % [runde, eliten, soll])
		if runde == 3:
			var zellen: Array = spawn_zellen.keys()
			var oben := Werte.AUSGAENGE["oben"] as Vector2i
			var unten := Werte.AUSGAENGE["unten"] as Vector2i
			pruefe(spawn_zellen.has(oben) and spawn_zellen.has(unten) and int(spawn_zellen[oben]) == 5 and int(spawn_zellen[unten]) == 5, "R3 Zange: 5 Hunde oben %s, 5 unten %s (Spawnfelder %s)" % [oben, unten, zellen])
			var zeiten: Array = austritt.values()
			zeiten.sort()
			if zeiten.size() >= 10:
				var spanne: float = float(zeiten[9]) - float(zeiten[0])
				pruefe(spanne <= 3.5, "R3 Zange: die zehn Hunde verlassen die Zone innerhalb von %.1f s (erster %.1f s, zehnter %.1f s)" % [spanne, zeiten[0], zeiten[9]])
			else:
				pruefe(false, "R3 Zange: nur %d Hunde haben die Zone verlassen" % zeiten.size())
		if runde == 14:
			pruefe(sani_gemessen > 200 and sani_vorn <= sani_gemessen / 10, "R14 Sanitäter: in %d von %d gemessenen Bildern vor seinem Trupp (erlaubt ≤ 10 %%)" % [sani_vorn, sani_gemessen])
		if runde < 19:
			warte = 10
			_starte(runde + 1)
		else:
			_ende()
	elif bilder > zu_lang:
		pruefe(false, "R%d: Welle hängt nach %.0f s – noch %d, Schlange %d, Wurf %d, Gegner %d" % [runde, sek, spiel._noch_offen(), spiel._schlange.size(), spiel._wurf_schlange.size(), spiel.gegner.size()])
		_ende()
	return false


func _ende() -> void:
	runde = 99
	print("TEST WELLEN %s (%d Fehler)" % ["OK" if fehler.is_empty() else "FEHL", fehler.size()])
	quit(1 if not fehler.is_empty() else 0)
