extends SceneTree
## Pauls Aufträge erst nach dem Kampf abrechnen und zeigen (Auftraege.pruefe, PaulNachlauf), headless:
## Während der Welle kein Stempel, kein Münzflug, kein Lohn; nach dem Ende die Reihe Abrechnungskarte → Pause → Stempel
## nacheinander (ab vier enger) → Beförderung → Koffer, ohne Beförderung gleich der Koffer, alles zügig. Leertaste überspringt eine Stufe und startet
## keine Welle. Lohn einmal gebucht, ein Spielstand mitten in der Reihe trägt ihn schon. Runde 20: einmal abgerechnet.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/nachlauftest.gd
## Am Ende „TEST NACHLAUF OK“ oder die Fehler.

var spiel: Node
var warte := 8
var schritt := 0
var fehler: Array[String] = []
var bilder := 0
var merk := {}
var protokoll: Array = []   # je Bild: [Stufe, Stempel sichtbar, Tafel-Modus]


func _initialize() -> void:
	BrakkTutorial.erzwingen = false
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("paul")
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func ende() -> void:
	print("TEST NACHLAUF OK" if fehler.is_empty() else "TEST NACHLAUF FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func p() -> PaulModus:
	return spiel.paul


## `n` erfüllte Bau-Aufträge in die laufende Runde legen (Leicht: Mauerbau 1 Erdwall), dazu einen Kill-Auftrag.
func _auftraege(n: int) -> Dictionary:
	var a := Auftraege.paket(spiel)
	a.erase("bestand")
	var liste: Array = []
	for i in n:
		liste.append({"id": "mauerbau", "ziele": [1.0], "budget": 40 + i, "welle_ok": false, "fertig": ""})
	liste.append({"id": "turmschuetzen", "ziele": [3.0], "budget": 50, "welle_ok": false, "fertig": ""})
	a["liste"] = liste
	a["zaehler"] = {"bau:wall": 5}
	return a


func _taste(k: Key) -> void:
	for an: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = an
		Input.parse_input_event(e)


func _welle_ohne_gegner() -> void:
	spiel.starte_welle(true)
	(spiel.get("_schlange") as Array).clear()
	for g: Variant in spiel.gegner.duplicate():
		spiel.gegner_entfernt(g)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if spiel.get("paul") == null:
		while int(spiel.welle) < 2:
			spiel._naechste_bauphase()   # Pauls Teil kommt mit den Aufträgen ab Runde 2
		if spiel.get("paul") == null:
			pruefe(false, "kein Paul-Teil")
			ende()
		return false
	var nl: PaulNachlauf = p().tafel.nachlauf
	match schritt:
		0:
			# Runde mit 5 Aufträgen: während der Welle nichts
			p().tafel.zu()
			p().angebot = []
			spiel.welle = 6
			_welle_ohne_gegner()
			spiel.auftrag = _auftraege(5)
			spiel.runde_stats = {"turm:geschuetz": {"schaden": 80.0, "kills": 4}}
			spiel._auftrag_pruefen("welle")
			spiel._auftrag_pruefen("sofort")
			merk["budget"] = int(spiel.budget)
			merk["marken"] = p().marken + p().stufe * 1000
			pruefe(p().tafel._stempel.is_empty() and not nl.laeuft(), "während der Welle: kein Stempel")
			pruefe(int(spiel.budget) == int(merk["budget"]), "während der Welle: kein Lohn (auch nicht für erreichte Kills)")
			var zl: Array = Auftraege.zeilen(spiel, spiel.auftrag)
			pruefe(str(zl[0]["zustand"]) == "ja" and str(zl[-1]["zustand"]) == "ja", "Liste hakt still ab: %s / %s" % [zl[0]["zustand"], zl[-1]["zustand"]])
			p().perk_offen = 1   # damit nach den Stempeln eine Beförderung kommt
			p().perk_angebot = ["trinkgeld", "zinseszins", "abrissprofi"]
			schritt = 1
		1:
			# Welle läuft ohne Gegner aus: Rundenende
			if int(spiel.phase) != 0:
				return false
			pruefe(nl.laeuft() and nl.stufe == "karte", "Rundenende: die Reihe beginnt mit der Abrechnungskarte (%s)" % nl.stufe)
			pruefe(int(spiel.budget) > int(merk["budget"]), "Lohn gebucht (+%d)" % (int(spiel.budget) - int(merk["budget"])))
			merk["gebucht"] = int(spiel.budget)
			pruefe(p().tafel.modus == "", "Koffer und Beförderung warten")
			# Spielstand mitten in der Reihe
			var d := p().speichern()
			merk["stand_marken"] = int(d.get("marken", -1))
			merk["stand_stufe"] = int(d.get("stufe", -1))
			pruefe(int(d.get("marken", -1)) == p().marken and int(d.get("perk_offen", -1)) == p().perk_offen, "Spielstand mitten in der Reihe: Marken %d, Beförderung offen %d" % [int(d.get("marken", -1)), int(d.get("perk_offen", -1))])
			bilder = 0
			schritt = 2
		2:
			bilder += 1
			Ton._stimmen.clear()   # der Test läuft schneller als echte Zeit, sonst wären alle Stimmen belegt
			for st: Array in p().tafel._stempel:
				if not (merk.get_or_add("serie", []) as Array).has(int(st[7])):
					merk["serie"].append(int(st[7]))
			protokoll.append([nl.stufe, p().tafel._stempel.size(), p().tafel.modus, bilder])
			if nl.laeuft():
				if bilder > 60 * 30:
					pruefe(false, "Reihe endet nicht (%s)" % nl.stufe)
					ende()
				return false
			_auswerten()
			schritt = 3
		3:
			# zweite Runde: Leertaste überspringt, startet aber keine Welle
			p().tafel.zu()
			p().angebot = []
			spiel.welle = 7
			_welle_ohne_gegner()
			spiel.auftrag = _auftraege(2)
			spiel._auftrag_pruefen("welle")
			schritt = 4
		4:
			if int(spiel.phase) != 0:
				return false
			if not merk.has("welle"):
				merk["welle"] = int(spiel.welle)
				merk["stufen"] = []
			# je Bild höchstens ein Druck (Eingaben kommen im nächsten Bild an)
			if nl.laeuft() and (merk["stufen"] as Array).size() < 10:
				if (merk["stufen"] as Array).is_empty() or str(merk["stufen"][-1]) != nl.stufe:
					(merk["stufen"] as Array).append(nl.stufe)
					_taste(KEY_SPACE)
				return false
			bilder = 0
			schritt = 5
		5:
			bilder += 1
			if bilder < 30:
				return false
			pruefe(int(spiel.phase) == 0 and int(spiel.welle) == int(merk["welle"]), "Leertaste in der Reihe startet keine Welle (Phase %d)" % int(spiel.phase))
			pruefe(not nl.laeuft(), "Leertaste überspringt Stufe um Stufe: %s" % str(merk["stufen"]))
			# dritte Runde mit zwei Aufträgen und ohne Beförderung: gleich danach fliegt der Koffer
			p().tafel.zu()
			p().angebot = []
			p().perk_offen = 0
			p().perk_angebot = []
			p().marken = 0
			p().richtung_zahl = {}   # sonst käme die Gabelung dazwischen (gabelungstest.gd)
			p().gabel_offen = []
			spiel.welle = 8
			_welle_ohne_gegner()
			spiel.auftrag = _auftraege(1)
			spiel._auftrag_pruefen("welle")
			bilder = 0
			schritt = 51
		51:
			if int(spiel.phase) != 0:
				return false
			bilder += 1
			var wirft: bool = p().tafel.modus == "koffer" and p().tafel._t >= 0.0
			if not wirft and bilder < 60 * 20:
				return false
			pruefe(wirft and not nl.laeuft(), "ohne Beförderung kommt direkt der Koffer (%s)" % p().tafel.modus)
			pruefe(bilder / 60.0 <= 5.0, "2 Aufträge: Koffer fliegt %.1f s nach dem Rundenende (höchstens 5)" % (bilder / 60.0))
			schritt = 6
		6:
			# Runde 20: vor dem Gegenangriff einmal abrechnen, nicht doppelt
			p().tafel.zu()
			spiel.welle = Werte.LETZTE_RUNDE
			_welle_ohne_gegner()
			spiel.auftrag = _auftraege(1)
			spiel._auftrag_pruefen("welle")
			merk["b20"] = int(spiel.budget)
			bilder = 0
			schritt = 7
		7:
			bilder += 1
			if not bool(spiel.endkampf) and bilder < 600:
				(spiel.get("_schlange") as Array).clear()   # Runde 20 bringt Nachzügler (Elite, Würfe): weg damit
				for g: Variant in spiel.gegner.duplicate():
					spiel.gegner_entfernt(g)
				return false
			if Werte.ziel() == "gegenangriff":
				pruefe(bool(spiel.endkampf), "Runde 20: Gegenangriff beginnt")
				pruefe((spiel.auftrag as Dictionary).is_empty() and int(spiel.budget) > int(merk["b20"]), "Runde 20: Aufträge vor dem Gegenangriff abgerechnet (+%d)" % (int(spiel.budget) - int(merk["b20"])))
				merk["b20b"] = int(spiel.budget)
				spiel._auftrag_pruefen("ende")
				pruefe(int(spiel.budget) == int(merk["b20b"]), "Runde 20: kein zweites Mal")
			ende()
	return false


func _auswerten() -> void:
	var erste_stempel := -1
	var letzte_stempel := -1
	var karte_bis := 0
	var hoechstens := 0
	var koffer_waehrend := false
	for e: Array in protokoll:
		if str(e[0]) == "karte":
			karte_bis = int(e[3])
		if int(e[1]) > 0:
			if erste_stempel < 0:
				erste_stempel = int(e[3])
			letzte_stempel = int(e[3])
		hoechstens = maxi(hoechstens, int(e[1]))
		if str(e[0]) != "" and str(e[2]) != "":
			koffer_waehrend = true
	var f := Werte.SPIELTEMPO / 60.0   # Bilder → Zeit der Tafel (PaulTafel._process: Spieltempo, unabhängig von Taste F)
	var vor := (erste_stempel - karte_bis) * f
	pruefe(karte_bis * f >= PaulNachlauf.KARTE_SEK - 0.05, "Abrechnungskarte allein %.1f s" % (karte_bis * f))
	pruefe(absf(vor - PaulNachlauf.PAUSE_VOR) < 0.1, "Pause vor dem ersten Stempel %.2f s" % vor)
	var stempel_sek := (letzte_stempel - erste_stempel) * f
	pruefe(stempel_sek <= PaulNachlauf.STEMPEL_TEIL_MAX + 0.05, "6 Stempel in %.2f s (höchstens %.1f)" % [stempel_sek, PaulNachlauf.STEMPEL_TEIL_MAX])
	var bis_perk := int((protokoll[-1] as Array)[3]) / 60.0
	pruefe(bis_perk <= 6.0, "6 Aufträge: Beförderung %.1f s nach dem Rundenende (höchstens 6)" % bis_perk)
	pruefe(hoechstens <= 2, "Stempel nacheinander: höchstens %d zugleich (der nächste kommt, wenn der vorige wegfliegt)" % hoechstens)
	pruefe(merk["serie"] == [1, 2, 3, 4, 5, 6], "Serie zählt die erledigten Aufträge: %s" % str(merk["serie"]))
	pruefe(Ton._laeuft.has("paul_serie") and Ton._laeuft.has("paul_serie_ende"), "Glocke und Abschluss klingen")
	pruefe(not koffer_waehrend, "Beförderung und Koffer erst nach der Reihe")
	pruefe(p().tafel.modus == "perks", "danach die Beförderung (%s), Koffer folgt: %s" % [p().tafel.modus, p().tafel.koffer_danach])
	pruefe(int(spiel.budget) == int(merk["gebucht"]), "die Reihe zeigt nur: kein zweites Mal gebucht")
