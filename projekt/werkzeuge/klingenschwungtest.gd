extends SceneTree
## Test Brakk-Klinge mit Armschwung: Ego-Kurve (Ausholen → Schwung → Nachschwung, stetig, endet in der Haltung),
## Schulter-Streifen (9 Bilder, Klinge sichtbar außerhalb der Figur im Schwung).
##   godot --headless --path . -s werkzeuge/klingenschwungtest.gd

var fehler: Array[String] = []
var n := 0


func _pruefe(ok: bool, was: String) -> void:
	n += 1
	if not ok:
		fehler.append(was)


func _initialize() -> void:
	var schlag := BrakkRinge.KLINGE_SCHLAG_SEK
	var ende := schlag + BrakkWaffenbild.KLINGE_NACH_SEK
	var aus := schlag * BrakkWaffenbild.KLINGE_AUSHOLEN
	_pruefe(BrakkWaffenbild._schwung(0.0).length() < 0.01, "Schwung beginnt nicht in der Haltung")
	_pruefe(BrakkWaffenbild._schwung(aus).x < -0.8, "kein Ausholen (Winkel bei Ende Ausholen %.2f)" % BrakkWaffenbild._schwung(aus).x)
	_pruefe(BrakkWaffenbild._schwung(schlag).x > 0.95, "Schwung zu kurz (%.2f)" % BrakkWaffenbild._schwung(schlag).x)
	_pruefe(BrakkWaffenbild._schwung(schlag).x - BrakkWaffenbild._schwung(aus).x > 1.8, "Bogen nicht weit genug")
	var spitze := 0.0
	for i in 21:
		spitze = maxf(spitze, BrakkWaffenbild._schwung(schlag + BrakkWaffenbild.KLINGE_NACH_SEK * float(i) / 20.0).x)
	_pruefe(spitze > BrakkWaffenbild._schwung(schlag).x, "kein Nachschwung über das Ziel hinaus")
	_pruefe(BrakkWaffenbild._schwung(ende).length() < 0.02, "endet nicht in der Haltung")
	var sprung := 0.0
	var vorher := BrakkWaffenbild._schwung(0.0)
	var t := 0.0
	while t < ende:
		t += 0.002
		var jetzt := BrakkWaffenbild._schwung(minf(t, ende))
		sprung = maxf(sprung, (jetzt - vorher).length())
		vorher = jetzt
	_pruefe(sprung < 0.12, "Kurve springt (%.3f je 2 ms)" % sprung)   # der Schwung selbst ist schnell (≈ 40 rad/s)
	for grenze: float in [aus, schlag]:   # an den Phasengrenzen stetig
		var d := (BrakkWaffenbild._schwung(grenze + 0.0001) - BrakkWaffenbild._schwung(grenze - 0.0001)).length()
		_pruefe(d < 0.01, "Sprung an der Phasengrenze %.3f s (%.3f)" % [grenze, d])
	# Schulter-Streifen: 9 quadratische Bilder, im Schwung Klinge (Cyan) außerhalb des Ruhebilds
	for r in ["n", "ne", "nw"]:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/neu/ego/brakk_tp/brakk_klinge_%s.png" % r))
		_pruefe(img != null and img.get_width() == img.get_height() * 9, "brakk_klinge_%s: nicht 9 Bilder" % r)
		if img == null:
			continue
		var h := img.get_height()
		var beste := 0
		for b in range(3, 7):
			var neu := 0
			for y in h:
				for x in h:
					var c := img.get_pixel(b * h + x, y)
					var ruhe := img.get_pixel(x, y)
					if c.a > 0.5 and ruhe.a < 0.1 and c.b > 0.6 and c.b > c.r + 0.2:
						neu += 1
			beste = maxi(beste, neu)
		_pruefe(beste >= 40, "brakk_klinge_%s: im Schwung kaum Klinge außerhalb der Figur (%d px)" % [r, beste])
	if fehler.is_empty():
		print("TEST KLINGENSCHWUNG OK (%d Prüfungen)" % n)
		quit(0)
	else:
		for f in fehler:
			print("FEHLER: ", f)
		print("TEST KLINGENSCHWUNG FEHLER (%d von %d)" % [fehler.size(), n])
		quit(1)
