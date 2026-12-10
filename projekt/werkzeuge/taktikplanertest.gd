extends SceneTree
## 10.12. (Paul: Taktikplaner): prüft ohne Bild, dass
##   1. der erste Trupp zu Fuß auf seiner geplanten Sekunde ("start") erscheint – nicht mehr fest in Sekunde 1,
##   2. Vorlage, Verschieben (auch des ersten Trupps), Pfeiltasten-Schritt und Formation den Plan richtig umrechnen,
##   3. die geschätzte Ankunft am ersten Ziel ungefähr stimmt und der Überholer markiert wird.
##   HOME=<leer> godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/taktikplanertest.gd

var spiel: Node
var warte := 3
var schritt := 0
var lb: Laufband
var plan: Array = []
var soll_start := 6.0
var erster_gegner := -1.0
var trupps: Array = []          # Reihenfolge, in der die Trupps (Arrays) zuerst gesehen wurden
var ankunft := {}               # Trupp-Index -> Spielsekunde der Spitze am ersten Ziel
var geschaetzt: Array = []
var fehler := 0


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _initialize() -> void:
	Online.gesperrt = true
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func _planer_pruefen() -> void:
	lb = spiel._laufband
	lb.ohne_budget = true
	lb.visible = true
	# 1. Vorlage: erster Trupp bekommt "start" = 1, Pausen bleiben gültig
	var p: Array = []
	lb.zeige(p)
	lb._vorlage()
	var erster: Dictionary = {}
	for t: Dictionary in lb.plan:
		if t["weg"] == "l":
			erster = t
			break
	pruefe(not lb.plan.is_empty() and is_equal_approx(float(erster.get("start", -1.0)), 1.0), "Vorlage: erster Trupp mit start 1 s (%s)" % str(erster.get("start", "–")))
	# 2. ersten Trupp nach hinten schieben: die anderen bleiben, wo sie sind (soweit Platz)
	var vorher: Array = lb._startzeiten()
	var i1 := lb.plan.find(erster)
	lb.gewaehlt = i1
	lb._schritt(2.0)   # +2 s Echtzeit
	var nachher: Array = lb._startzeiten()
	var tf := lb._tf()
	pruefe(absf(float(lb.plan[0].get("start", 0.0)) - (1.0 + 2.0 * tf)) < 0.3, "Schritt +2 s (×%d) verschiebt den ersten auf %.2f Spiel-s" % [int(lb.tempo()), float(lb.plan[0].get("start", 0.0))])
	var gleich := true
	for k in range(1, mini(vorher.size(), nachher.size())):
		if lb.plan[k]["weg"] == "l" and float(nachher[k]) + 0.05 < float(vorher[k]):
			gleich = false
	pruefe(gleich, "die übrigen Trupps kommen nicht früher als vorher")
	# 3. Formation dicht verkürzt den Abmarsch
	var lang := float(lb._los[0][1]) - float(lb._zeiten[0][0]) - float(lb._zeiten[0][1])
	lb.gewaehlt = 0
	lb._setze_formation("dicht")
	var kurz := float(lb._los[0][1]) - float(lb._zeiten[0][0]) - float(lb._zeiten[0][1])
	pruefe(bool(lb.plan[0].get("dicht", false)) and kurz <= lang, "Formation dicht: Abmarsch %.1f → %.1f s" % [lang, kurz])
	lb._setze_formation("")
	pruefe(not lb.plan[0].has("dicht") and not lb.plan[0].has("locker"), "Formation zurück auf Kolonne")
	# 4. Testplan: langsamer Turm zuerst, schnelle Hunde danach – die Hunde überholen
	plan = [{"weg": "l", "typen": ["belagerung", "schild"], "pause": 0.0, "start": soll_start},
		{"weg": "l", "typen": ["hund", "hund", "hund"], "pause": -1.0}]
	lb.zeige(plan)
	pruefe(int(lb._ueberholt[1]) == 1, "Hunde (Trupp 2) überholen den Turm (Trupp 1) – markiert")
	pruefe(lb.weg_laenge() > 3.0, "Weglänge bis %s: %.1f Felder" % [lb.ziel_name(), lb.weg_laenge()])
	for k in plan.size():
		geschaetzt.append(float(lb._ank[k][0]))
	print("     geschätzt an %s: Trupp 1 %.1f s, Trupp 2 %.1f s (Spiel-s)" % [lb.ziel_name(), geschaetzt[0], geschaetzt[1]])
	# 5. Laufzeit: Welle aus dem Plan trägt "start"
	var w := Werte.welle_aus_plan({"name": "t", "trupps": plan}, 1)
	pruefe(is_equal_approx(float(w.get("start", 0.0)), soll_start), "welle_aus_plan: start %.1f" % float(w.get("start", 0.0)))
	var alt := Werte.welle_aus_plan({"name": "t", "trupps": [{"weg": "l", "typen": ["hund"], "pause": 2.0}]}, 1)
	pruefe(is_equal_approx(float(alt.get("start", 0.0)), 1.0), "alte Pläne ohne start: Sekunde 1")
	lb.visible = false
	Werte.KARTE_WELLEN[1] = plan.duplicate(true)


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	match schritt:
		0:
			_planer_pruefen()
			spiel.starte_welle(true)
			schritt = 1
		1:
			var ziel: Vector2 = spiel.karte.mitte(spiel.karte.ziel_zelle(spiel.karte.erstes_ziel()))
			for g in spiel.gegner:
				if not is_instance_valid(g):
					continue
				if erster_gegner < 0.0:
					erster_gegner = spiel._kampf_sek
				var tr: Array = g.trupp
				var nr := -1
				for k in trupps.size():
					if is_same(trupps[k], tr):
						nr = k
				if nr < 0:
					trupps.append(tr)
					nr = trupps.size() - 1
				if not ankunft.has(nr) and g.position.distance_to(ziel) < Werte.ZELLE * 1.0:
					ankunft[nr] = spiel._kampf_sek
			if ankunft.size() >= 2 or spiel._kampf_sek > 120.0 or spiel.phase != 1:
				pruefe(absf(erster_gegner - soll_start) < 0.25, "erster Gegner erscheint bei %.2f s (geplant %.1f)" % [erster_gegner, soll_start])
				for k in 2:
					if ankunft.has(k):
						var abw := absf(float(ankunft[k]) - float(geschaetzt[k])) / maxf(1.0, float(geschaetzt[k]))
						pruefe(abw < 0.25, "Trupp %d an %s: %.1f s, geschätzt %.1f s (%d %%)" % [k + 1, lb.ziel_name(), ankunft[k], geschaetzt[k], roundi(abw * 100.0)])
					else:
						pruefe(false, "Trupp %d kam nicht an" % (k + 1))
				if ankunft.has(0) and ankunft.has(1):
					pruefe(float(ankunft[1]) < float(ankunft[0]), "wie angezeigt: die Hunde sind zuerst da")
				print("ERGEBNIS ", "alles gut" if fehler == 0 else "%d Fehler" % fehler)
				quit(fehler)
	return false
