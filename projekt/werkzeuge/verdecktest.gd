extends SceneTree
## Einblendungen bleiben hinter Pausenmenü, Übersicht [I] und Formationen [H] (Prompt AD, Teil 3).
## Löst ein Elite-Banner und die Rundenabrechnung (Budget) aus, dazu ein Funkfenster, öffnet nacheinander Pause,
## Übersicht und Formationen und prüft je:
##   - Banner/Abrechnung und Funkfenster sind unsichtbar (zeichnen nicht vor dem Menü, fangen keine Klicks)
##   - ihre Restzeit steht still
##   - nach dem Schließen sind sie wieder sichtbar, die Restzeit ist nur um die offenen Bilder davor weitergelaufen
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/verdecktest.gd
## Am Ende „TEST VERDECKT OK“ oder die Fehler.

var spiel: Node
var warte := 20
var fehler: Array[String] = []
var schritt := 0
var bilder := 0
var funk: Funkfenster
var _vor := {}


func _initialize() -> void:
	Online.gesperrt = true
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("ohne_spuren", true)
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	current_scene = spiel


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _stand() -> Dictionary:
	var e: Einblendung = spiel._einblendung
	return {"banner": e._banner_t, "karte": e._karte_t, "funk": funk._zeit}


func _menue(was: String, auf: bool) -> void:
	match was:
		"Pause":
			if auf:
				spiel._hud.pause_an()
			else:
				spiel._hud.pause_aus()
		"Übersicht":
			if auf != spiel._lexikon.visible:
				spiel._lexikon.umschalten()
		"Formationen":
			if auf != spiel._nachschlag.visible:
				spiel._nachschlag.umschalten()


const MENUES := ["Pause", "Übersicht", "Formationen"]


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	bilder += 1
	var e: Einblendung = spiel._einblendung
	match schritt:
		0:
			e.banner("ELITE: FELDLAZARETT", "Prüftext", Color("ff8a3a"), 60.0)
			e.abrechnung("RUNDE 1 ÜBERSTANDEN", [["Zinsen", 12], ["Prämie", 30]])
			funk = Funkfenster.zeige(spiel, [{"text": "Prüffunk."}], "TEST")
			schritt = 1
			bilder = 0
		_:
			var m: int = (schritt - 1) / 3
			var teil: int = (schritt - 1) % 3
			if m >= MENUES.size():
				_ende()
				return true
			var name: String = MENUES[m]
			if teil == 0 and bilder >= 20:
				pruefe(e.visible and funk.visible, "%s: vorher sichtbar (Banner, Abrechnung, Funk)" % name)
				# Abrechnung läuft nur KARTE_SEK (5 s): für jeden Durchgang frisch anstoßen
				e.abrechnung("RUNDE 1 ÜBERSTANDEN", [["Zinsen", 12], ["Prämie", 30]])
				_menue(name, true)
				_vor = _stand()
				schritt += 1
				bilder = 0
			elif teil == 1 and bilder >= 90:
				pruefe(spiel.verdeckt(), "%s: main.verdeckt()" % name)
				pruefe(not e.visible, "%s: Banner/Abrechnung ausgeblendet" % name)
				pruefe(not funk.visible, "%s: Funkfenster ausgeblendet" % name)
				var jetzt := _stand()
				for k: String in jetzt:
					pruefe(is_equal_approx(float(jetzt[k]), float(_vor[k])), "%s: Restzeit %s steht (%.3f → %.3f)" % [name, k, float(_vor[k]), float(jetzt[k])])
				_menue(name, false)
				schritt += 1
				bilder = 0
			elif teil == 2 and bilder >= 3:
				pruefe(not spiel.verdeckt(), "%s zu: main.verdeckt() aus" % name)
				pruefe(e.visible, "%s zu: Banner/Abrechnung wieder da" % name)
				pruefe(funk.visible, "%s zu: Funkfenster wieder da" % name)
				pruefe(e._banner_t >= 0.0 and e._karte_t >= 0.0, "%s zu: beide laufen noch" % name)
				schritt += 1
				bilder = 0
	return false


func _ende() -> void:
	print("TEST VERDECKT OK" if fehler.is_empty() else "TEST VERDECKT FEHLER: %d" % fehler.size())
	for f in fehler:
		print("  - ", f)
