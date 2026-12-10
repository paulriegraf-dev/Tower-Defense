extends SceneTree
## 9.12. (Paul: Szenario-Bauer B1–B4): Härte-Stufen (Normalspiel und Befehl 24), Schwierigkeits-Schätzung, Wellenstile
## (Trupps und Anzeige passen zusammen), „Testen ab Runde X“ im echten Spiel und die Medaille am Ende.
##   TD_OFFLINE=1 godot --headless --path . -s werkzeuge/szenariobauertest.gd
var fehler := 0
var spiel: Node
var t := 0


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _initialize() -> void:
	# Härte im Normalspiel
	var ed := SzenarioEditor.new()
	SzenarioEditor.entwurf = SzenarioEditor.neuer_entwurf()
	_pruefe(SzenarioEditor.haerte_von(SzenarioEditor.entwurf) == "normal", "neuer Entwurf: Härte normal")
	_pruefe(int(SzenarioEditor.schaetze(SzenarioEditor.entwurf)[0]) == 3, "neuer Entwurf: 3 Sterne (%d)" % int(SzenarioEditor.schaetze(SzenarioEditor.entwurf)[0]))
	for stufe: String in ["leicht", "hart", "albtraum", "normal"]:
		ed._setze_haerte(stufe)
		_pruefe(SzenarioEditor.haerte_von(SzenarioEditor.entwurf) == stufe, "Härte %s erkannt" % stufe)
	ed._setze_haerte("albtraum")
	var s_alb := int(SzenarioEditor.schaetze(SzenarioEditor.entwurf)[0])
	ed._setze_haerte("leicht")
	var s_lei := int(SzenarioEditor.schaetze(SzenarioEditor.entwurf)[0])
	_pruefe(s_alb >= 4 and s_lei <= 2, "Sterne: leicht %d, albtraum %d" % [s_lei, s_alb])
	var r: Dictionary = SzenarioEditor.entwurf["regeln"]
	r["mods"]["truppen_schaden"] = 150.0
	_pruefe(SzenarioEditor.haerte_von(SzenarioEditor.entwurf) == "leicht", "Truppen-Mods ändern die Härte nicht")
	r["mods"]["gegner_leben"] = 95.0
	_pruefe(SzenarioEditor.haerte_von(SzenarioEditor.entwurf) == "eigene", "verstellter Gegnerwert = eigene")
	# Befehl 24
	SzenarioEditor.entwurf = Werte.karten_daten("szenario_order24")
	var h0 := SzenarioEditor.haerte_von(SzenarioEditor.entwurf)
	ed._setze_haerte("albtraum")
	var o: Dictionary = SzenarioEditor.entwurf["regeln"]["order24"]
	_pruefe(SzenarioEditor.haerte_von(SzenarioEditor.entwurf) == "albtraum", "Befehl 24: Albtraum erkannt (vorher %s)" % h0)
	_pruefe(int(o["jagd_start"]) < int(Order24.STANDARD["jagd_start"]), "Befehl 24 Albtraum: Jagd früher (%s < %s)" % [o["jagd_start"], Order24.STANDARD["jagd_start"]])
	ed._setze_haerte("normal")
	_pruefe(SzenarioEditor.haerte_von(SzenarioEditor.entwurf) == "normal" and not o.has("jagd_start"), "Befehl 24: Normal entfernt die Werte")
	_pruefe(int(SzenarioEditor.schaetze(SzenarioEditor.entwurf)[0]) == 3, "Befehl 24 normal: 3 Sterne")
	ed.free()
	# Wellenstile
	for st: Array in Werte.WELLENSTILE:
		Werte.KARTE_REGELN = {"wellenstil": st[0]}
		for nr: int in [1, 4, 5, 12]:
			var w := Werte.welle_aus_plan(Werte.wellen_plan(nr), nr)
			var n0 := 0
			for tr_: Array in w["trupps"]:
				n0 += tr_.size()
			var w2 := Werte.wellenstil_anwenden(w, nr)
			var n1 := 0
			for tr_: Array in w2["trupps"]:
				n1 += tr_.size()
			for tr_: Array in w2.get("wurf", []):
				n1 += tr_.size()
			for tr_: Array in w.get("wurf", []):
				n0 += tr_.size()
			var g := 0
			for gr: Dictionary in w2["gruppen"]:
				g += int(gr["anzahl"])
			var gleich_lang: bool = (w2["trupps"] as Array).size() == (w["trupps"] as Array).size() and (w2["pausen"] as Array).size() == (w["pausen"] as Array).size()
			var ok: bool = g == n1 and gleich_lang and (st[0] != "" or n1 == n0)
			if st[0] == "schwaerme":
				ok = ok and n1 > n0 and float(w2["leben_faktor"]) < float(w["leben_faktor"])
			_pruefe(ok, "Wellenstil „%s“ Runde %d: %d → %d Gegner, Anzeige %d, Leben ×%.2f → ×%.2f" % [st[1], nr, n0, n1, g, float(w["leben_faktor"]), float(w2["leben_faktor"])])
	Werte.KARTE_REGELN = {}
	# Testen ab Runde X im echten Spiel
	SzenarioEditor.testet = true
	SzenarioEditor.test_runde = 6
	Werte.karte_name = "szenario_zange"
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	Werte.setze_anfuehrer("brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func _process(_d: float) -> bool:
	t += 1
	if t == 30:
		_pruefe(int(spiel.welle) == 6, "Test ab Runde 6: Runde %d" % int(spiel.welle))
		_pruefe(int(spiel.budget) > Werte.START_BUDGET, "Test ab Runde 6: Geld der Runden davor (%d > %d)" % [int(spiel.budget), Werte.START_BUDGET])
		# Testergebnis und Medaille
		spiel.leben = Werte.START_LEBEN
		spiel._szenario_ergebnis(true)
		_pruefe(bool(SzenarioEditor.letzter_test.get("sieg", false)) and int(SzenarioEditor.letzter_test["runde"]) == 6, "Testergebnis für den Editor")
		_pruefe(int(Profil.einstellung("medaille:szenario_zange", 0)) == 0, "im Test keine Medaille")
		SzenarioEditor.testet = false
		spiel._protokoll.erase("sandbox_sprung")
		spiel.leben = int(ceil(Werte.START_LEBEN * 0.7))
		spiel._szenario_ergebnis(true)
		_pruefe(int(Profil.einstellung("medaille:szenario_zange", 0)) == 2, "Silber bei 70 %% Leben (%d)" % int(Profil.einstellung("medaille:szenario_zange", 0)))
		spiel.leben = Werte.START_LEBEN
		spiel._szenario_ergebnis(true)
		_pruefe(int(Profil.einstellung("medaille:szenario_zange", 0)) == 3, "Gold ohne Leck")
		spiel.leben = 1
		spiel._szenario_ergebnis(true)
		_pruefe(int(Profil.einstellung("medaille:szenario_zange", 0)) == 3, "Bestleistung bleibt")
		Profil.setze_einstellung("medaille:szenario_zange", 0)
		print("TEST SZENARIOBAUER %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLER", fehler])
		quit(1 if fehler > 0 else 0)
	return false
