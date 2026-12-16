extends SceneTree
## Test U1 (headless): Spielzeit wird laufend genau einmal gebucht, Dienstgrad-Grenzen, Beförderung nur beim
## Überschreiten. Läuft mit eigenem Benutzerordner (APPDATA), schreibt dort ins Profil.
## Aufruf: Godot --headless --path . -s werkzeuge/profil_u1test.gd

var _fehler := 0


func _ok(bed: bool, was: String) -> void:
	print(("OK   " if bed else "FEHL ") + was)
	if not bed:
		_fehler += 1


func _initialize() -> void:
	Profil._lade()
	var s0 := Profil.stat("spielzeit")
	# 30-s-Takt: unter dem Takt nichts gebucht, danach die ganzen Sekunden
	Profil.uhr_neu()
	s0 = Profil.stat("spielzeit")
	for i in 59:
		Profil.uhr_tick(0.5)   # 29,5 s
	_ok(Profil.stat("spielzeit") == s0, "unter 30 s: noch nichts gebucht")
	Profil.uhr_tick(0.5)
	_ok(Profil.stat("spielzeit") == s0 + 30, "nach 30 s: 30 s gebucht")
	# Rundenende (main ruft uhr_buchen)
	Profil.uhr_tick(7.4)
	Profil.uhr_buchen()
	_ok(Profil.stat("spielzeit") == s0 + 37, "Rundenende: 7 s dazu (Rest 0,4 bleibt)")
	Profil.uhr_buchen()
	_ok(Profil.stat("spielzeit") == s0 + 37, "zweimal buchen bucht nichts doppelt")
	# Hauptmenü / Neustart: main.gd lädt neu und ruft uhr_neu
	Profil.uhr_tick(5.0)
	Profil.uhr_neu()
	_ok(Profil.stat("spielzeit") == s0 + 42, "uhr_neu (Menü, Neustart) bucht den Rest")
	# Partieende bucht nur den Rest
	Profil.uhr_tick(12.6)
	Profil.partie_ende(false, 3, {})
	var summe := Profil.stat("spielzeit") - s0
	_ok(absi(summe - 55) <= 1, "Summe = gespielte Zeit ±1 s (%d statt 55)" % summe)
	# Dienstgrade
	var grenzen := {0: 0, 1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 9: 3, 10: 4, 19: 4, 20: 5, 39: 5, 40: 6, 99: 6}
	for n: int in grenzen:
		_ok(MenueTafeln.rang(n) == int(grenzen[n]), "Dienstgrad bei %d Siegen = %d" % [n, int(grenzen[n])])
	_ok(MenueTafeln.befoerderung(19, 20) == 5 and MenueTafeln.befoerderung(20, 21) == -1, "Beförderung nur beim Überschreiten")
	# Beförderungszeile: einmal nach dem Sieg, der die Grenze überschreitet
	(Profil._d["stat"] as Dictionary)["siege"] = 19
	Profil.partie_ende(true, 20, {})
	var p := MenueTafeln.befoerderung_punkt()
	_ok(not p.is_empty() and str(p[1]).contains("OBERST"), "Sieg 20: Beförderung zum Oberst")
	_ok(MenueTafeln.befoerderung_punkt().is_empty(), "Beförderung nur einmal gezeigt")
	Profil.partie_ende(true, 20, {})
	_ok(MenueTafeln.befoerderung_punkt().is_empty(), "Sieg 21: keine Beförderung")
	# Steuerung: jede Zeile hat Tasten und Text, je Reiter 5–10 Zeilen
	for r: Dictionary in MenueTafeln.STEUER_REITER:
		for touch in [false, true]:
			var z := MenueTafeln.steuer_zeilen(r, touch)
			_ok(z.size() >= 5 and z.size() <= 10, "Steuerung %s%s: %d Zeilen" % [r["titel"], " (Touch)" if touch else "", z.size()])
	print("TEST PROFIL U1 " + ("OK" if _fehler == 0 else "FEHLER (%d)" % _fehler))
	quit(1 if _fehler > 0 else 0)
