extends SceneTree
## Test Übungshalle und Schießstand im Brakk-Tutorial (brakk_hangar.gd, brakk_schiessstand.gd), headless:
## geschlossene Halle (Wände an der Kartenkante bis unter den Boden, Metallboden als Kartenebene, Kisten über Felsen),
## Theke und Bahnen in die Tiefe, Figuren klappen hoch, fahren seitlich, Treffer klappen um und zeigen Punkte,
## Challenge mit Zeitlimit je Figur, Punkte je Bahn, Rekord; Aufräumen ohne übrige Gegner.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/schiessstandtest.gd [-- brakk schulter]   (eigenen APPDATA setzen)

var spiel: Node
var tut: BrakkTutorial
var schritt := 0
var warte := 0
var t0 := 0
var merk := {}
var fehler: Array[String] = []
var geprueft := 0


func _initialize() -> void:
	BrakkTutorial.erzwingen = true
	BrakkTutorial.ohne_neustart = true
	BrakkTutorial.direkt = true
	Profil.setze_einstellung(BrakkTutorial.MERKER, "")
	var args := OS.get_cmdline_user_args()   # optional: Held (brakk, sonde7, irrtuermer, paul) und „schulter“
	Werte.setze_anfuehrer(args[0] if args.size() > 0 else "brakk")
	if args.has("schulter"):
		Profil.setze_einstellung("perspektive_" + (args[0] if args.size() > 0 else "brakk"), "schulter")
	if Werte.karte_name != "paulland" or not Werte.karte_gross:
		Werte.karte_name = "paulland"
		Werte.setze_karte(true)
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	t0 = Time.get_ticks_msec()


func pruefe(ok: bool, text: String) -> void:
	geprueft += 1
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func ende() -> void:
	print("TEST SCHIESSSTAND OK (%d Prüfungen)" % geprueft if fehler.is_empty() else "TEST SCHIESSSTAND FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func weiter(bilder: int = 3) -> void:
	schritt += 1
	warte = bilder


func _process(_dt: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if Time.get_ticks_msec() - t0 > 120000:
		pruefe(false, "Schritt %d hängt" % schritt)
		ende()
		return true
	var ego: EgoModus = spiel.get("ego")
	tut = spiel.get("tutorial") as BrakkTutorial
	if ego == null or tut == null or ego.landet() or tut._ss == null or tut._hangar == null or tut._stand_schild == null:
		return false
	var ss := tut._ss
	match schritt:
		0:
			_halle()
			pruefe(ss.bahnen.size() >= 2, "Bahnen in die Tiefe: %d" % ss.bahnen.size())
			var tiefen := {}
			for l: Dictionary in ss.bahnen:
				tiefen[int(l["nr"])] = true
			pruefe(tiefen.size() == ss.bahnen.size(), "jede Bahn liegt in eigener Tiefe")
			pruefe(ss._wurzel != null and ss._wurzel.get_child_count() >= 6, "Theke, Raster und Kugelfang gebaut (%d Teile)" % (ss._wurzel.get_child_count() if ss._wurzel != null else 0))
			pruefe(tut._start_feld != Karte.KEINE and tut._start_feld == tut._brakk_zelle() + Vector2i(ss.richtung), "Challenge-Feld direkt vor Brakk, vor der Theke")
			merk["figuren"] = ss.uebrig()
			weiter(int(BrakkSchiessstand.AUF_SEK * 60.0) + 5)
		1:
			pruefe(ss.uebrig() >= 3, "frei: %d Figuren stehen" % ss.uebrig())
			var auf := 0
			var bewegt: Dictionary = {}
			for z: Dictionary in ss.ziele:
				auf += 1 if str(z["phase"]) == "steht" else 0
				if float(z["v"]) != 0.0:
					bewegt = z
			pruefe(auf == ss.uebrig(), "Figuren sind hochgeklappt")
			pruefe(not bewegt.is_empty(), "mindestens eine Figur fährt seitlich")
			if not bewegt.is_empty():
				merk["z"] = bewegt
				merk["s"] = float(bewegt["s"])
				merk["gx"] = (bewegt["g"] as Gegner).position
			weiter(30)
		2:
			var z: Dictionary = merk.get("z", {})
			if not z.is_empty():
				pruefe(absf(float(z["s"]) - float(merk["s"])) > 0.1, "die Figur ist gefahren (%.2f → %.2f)" % [float(merk["s"]), float(z["s"])])
				pruefe((z["g"] as Gegner).position.distance_to(merk["gx"]) > 4.0, "das Trefferziel fährt mit")
				var g: Gegner = z["g"]
				pruefe(g.has_meta("treffer_hoehe") and not g.visible, "Trefferziel unsichtbar, mit Trefferhöhe")
				spiel.gegner_entfernt(g)   # wie ein tödlicher Treffer
				merk["schilder"] = ss._schilder.size()
			weiter(2)
		3:
			var z: Dictionary = merk.get("z", {})
			pruefe(str(z.get("phase", "")) == "faellt", "getroffen: die Figur klappt um")
			pruefe(ss._schilder.size() > int(merk.get("schilder", 0)), "Punkte steigen über dem Ziel auf")
			pruefe(tut._punkte == 0, "frei zählt keine Punkte")
			# Challenge: aufs Feld
			Profil.setze_einstellung(BrakkTutorial.REKORD, 0)
			spiel.kommandant.position = spiel.karte.mitte(tut._start_feld)
			tut._start_frei = true
			weiter(2)
		4:
			pruefe(tut._challenge > 0.0, "Leuchtfeld startet die Challenge")
			spiel.kommandant.position = spiel.karte.mitte(tut._brakk_zelle() - Vector2i(ss.richtung))
			weiter(int(60.0 * 1.5))
		5:
			pruefe(ss.uebrig() >= 1 and ss.uebrig() <= BrakkSchiessstand.GLEICHZEITIG, "Challenge: %d Figuren (höchstens %d)" % [ss.uebrig(), BrakkSchiessstand.GLEICHZEITIG])
			var ziel: Dictionary = {}
			for z: Dictionary in ss.ziele:
				if str(z["phase"]) != "faellt" and ss._lebt(z) and str(z["typ"]) != "geisel":
					ziel = z
			var wert := 0
			if not ziel.is_empty():
				wert = ss.wert_von(ziel)
				merk["vorher"] = tut._punkte
				merk["wert"] = wert
				spiel.gegner_entfernt(ziel["g"] as Gegner)
			weiter(1)
		6:
			pruefe(tut._punkte - int(merk.get("vorher", 0)) == int(merk.get("wert", -1)), "Treffer zählt %d Punkte (Bahn, Schildträger doppelt, Flinke mit Bonus)" % int(merk.get("wert", -1)))
			# ungetroffene Figuren klappen nach STEHT_SEK weg
			var alt: Array = []
			for z: Dictionary in ss.ziele:
				if str(z["phase"]) == "steht":
					alt.append(z)
			merk["alt"] = alt
			weiter(int(60.0 * (BrakkSchiessstand.STEHT_SEK + 0.3)))
		7:
			var weg := true
			for z: Dictionary in merk.get("alt", []):
				weg = weg and str(z["phase"]) == "faellt" or not ss.ziele.has(z)
			pruefe(weg, "ungetroffen: nach %.1f s klappt die Figur weg" % BrakkSchiessstand.STEHT_SEK)
			tut._challenge = 0.001
			merk["punkte"] = tut._punkte
			weiter(2)
		8:
			pruefe(tut._challenge <= 0.0 and int(Profil.einstellung(BrakkTutorial.REKORD, 0)) == int(merk["punkte"]), "Challenge vorbei, Rekord %d" % int(merk["punkte"]))
			Profil.setze_einstellung(BrakkTutorial.REKORD, 0)
			# Schwierigkeit: drei Startfelder, Schwer schneller, mit Flinken und Geiseln
			var stufen: Array = tut._stufen_felder.values()
			pruefe(stufen.has("leicht") and stufen.has("normal") and stufen.has("schwer"), "drei Startfelder: %s" % str(stufen))
			var b := ss.bahnen[0] as Dictionary
			pruefe(ss.wert_von({"bahn": 0, "typ": "geisel"}) < 0 and ss.wert_von({"bahn": 0, "typ": "flink"}) > ss.wert_von({"bahn": 0, "typ": "hund"}),
				"Geisel kostet, Flinke bringen Bonus (Bahn %d)" % int(b["nr"]))
			for z: Vector2i in tut._stufen_felder:
				if tut._stufen_felder[z] == "schwer":
					spiel.kommandant.position = spiel.karte.mitte(z)
			tut._start_frei = true
			merk["typen"] = {}
			merk["max"] = 0
			merk["bilder"] = 0
			weiter(2)
		9:
			pruefe(tut._challenge > 0.0 and tut._stufe == "schwer" and ss.stufe == "schwer", "Schwer-Feld startet die schwere Challenge")
			spiel.kommandant.position = spiel.karte.mitte(tut._brakk_zelle() - Vector2i(ss.richtung) * 2)
			weiter(1)
		10:
			for z: Dictionary in ss.ziele:
				(merk["typen"] as Dictionary)[str(z["typ"])] = true
			merk["max"] = maxi(int(merk["max"]), ss.uebrig())
			merk["bilder"] = int(merk["bilder"]) + 1
			if int(merk["bilder"]) < 60 * 12:
				return false
			pruefe(int(merk["max"]) > BrakkSchiessstand.GLEICHZEITIG and int(merk["max"]) <= int(BrakkSchiessstand.STUFEN["schwer"]["zugleich"]), "Schwer: bis %d Figuren zugleich" % int(merk["max"]))
			var typen: Dictionary = merk["typen"]
			pruefe(typen.has("flink") and typen.has("geisel"), "Schwer: Flinke und Geiseln kommen (%s)" % str(typen.keys()))
			for z: Dictionary in ss.ziele:
				if str(z["typ"]) == "geisel" and ss._lebt(z):
					merk["vorher"] = tut._punkte
					spiel.gegner_entfernt(z["g"] as Gegner)
					break
			weiter(1)
		11:
			if merk.has("vorher"):
				pruefe(tut._punkte == maxi(0, int(merk["vorher"]) - BrakkSchiessstand.GEISEL_STRAFE), "Geisel getroffen: −%d" % BrakkSchiessstand.GEISEL_STRAFE)
			tut._challenge = 0.0
			for st: String in ["leicht", "schwer"]:
				Profil.setze_einstellung(tut._rekord_name(st), 0)
			# Attrappen, Serie, Ducken, Übungs-Extras
			pruefe(ss.wert_von({"bahn": 0, "typ": "sphaere"}) > ss.wert_von({"bahn": 0, "typ": "sprenger"})
				and ss.wert_von({"bahn": 0, "typ": "sprenger"}) > ss.wert_von({"bahn": 0, "typ": "hund"}), "Battlesphäre und Sprenger zählen mehr")
			for typ: String in BrakkSchiessstand.BILDER:
				pruefe(ResourceLoader.exists(str(BrakkSchiessstand.BILDER[typ])), "Bild da: " + typ)
			ss.serie = 0
			var summe := 0
			for i in 7:
				summe += ss._serie_wert(1)
			pruefe(ss.faktor() == 3 and summe == 1 + 1 + 1 + 2 + 2 + 2 + 3, "Serie: ×%d nach 7 Treffern (%d Punkte)" % [ss.faktor(), summe])
			ss._serie_wert(-5)
			pruefe(ss.faktor() == 1, "Geisel setzt die Serie zurück")
			var ue: BrakkUebung = tut._ue
			pruefe(ue != null and ue.anzeige != null, "Übungsanzeige da")
			pruefe(ue != null and (ue.start == Karte.KEINE or ue.ziel != Karte.KEINE), "Parkour: Start und Ziel")
			pruefe(BrakkUebung._vorgewaermt() > 0.99, "Vorwärmen fertig (%.2f)" % BrakkUebung._vorgewaermt())
			if ue != null and ue.ziel != Karte.KEINE:
				spiel.kommandant.position = spiel.karte.mitte(ue.start)
				merk["parkour"] = 1
			tut._scheiben_weg()
			weiter(2)
		12:
			var ue: BrakkUebung = tut._ue
			if merk.has("parkour"):
				spiel.kommandant.position = spiel.karte.mitte(ue.start + Vector2i(-1, 0))
			weiter(30)
		13:
			var ue: BrakkUebung = tut._ue
			if merk.has("parkour"):
				pruefe(ue.lauf > 0.3, "Parkour läuft (%.2f s)" % ue.lauf)
				Profil.setze_einstellung(BrakkUebung.BESTZEIT, 0.0)
				spiel.kommandant.position = spiel.karte.mitte(ue.ziel)
			weiter(2)
		14:
			var ue: BrakkUebung = tut._ue
			if merk.has("parkour"):
				pruefe(ue.lauf < 0.0 and float(Profil.einstellung(BrakkUebung.BESTZEIT, 0.0)) > 0.3, "Parkour: Ziel stoppt, Bestzeit %.2f s" % float(Profil.einstellung(BrakkUebung.BESTZEIT, 0.0)))
				Profil.setze_einstellung(BrakkUebung.BESTZEIT, 0.0)
			pruefe(ue.gefecht_feld != Karte.KEINE, "Gefechtsfeld da")
			if ue.gefecht_feld != Karte.KEINE:
				spiel.kommandant.position = spiel.karte.mitte(ue.gefecht_feld - Vector2i(ss.richtung))
				merk["gefecht"] = true
			weiter(2)
		15:
			if merk.has("gefecht"):
				spiel.kommandant.position = spiel.karte.mitte(tut._ue.gefecht_feld)
			weiter(120)
		16:
			var ue: BrakkUebung = tut._ue
			if merk.has("gefecht"):
				pruefe(ue.gefecht and spiel.phase != 0, "Gefecht am Stand startet eine Welle")
				var opfer: Gegner = null
				for g: Gegner in spiel.gegner:
					if ue._beobachtet.has(g):
						opfer = g
						break
				pruefe(opfer != null, "Gefecht beobachtet die Gegner")
				if opfer != null:
					opfer.leben = 0.0
					ue._beobachtet[opfer][0] = 0.0
					spiel.gegner_entfernt(opfer)
			weiter(2)
		17:
			var ue: BrakkUebung = tut._ue
			if merk.has("gefecht"):
				pruefe(ue.gefecht_punkte > 0, "Abschuss im Gefecht zählt (%d)" % ue.gefecht_punkte)
				for g: Gegner in spiel.gegner.duplicate():
					spiel.gegner_entfernt(g)
				Profil.setze_einstellung(BrakkUebung.GEFECHT_REKORD, 0)
			weiter(2)
		18:
			var rest := 0
			for z: Dictionary in ss.ziele:
				rest += 1 if ss._lebt(z) else 0
			pruefe(rest == 0 and not is_instance_valid(ss._wurzel) or ss._wurzel.is_queued_for_deletion(), "Aufräumen: keine Ziele, Stand weg")
			ende()
	return false


func _halle() -> void:
	var h := tut._hangar
	var unten := 0.0
	for k: Node in h.get_children():
		if k is MeshInstance3D and (k as MeshInstance3D).mesh is QuadMesh:
			var q := (k as MeshInstance3D).mesh as QuadMesh
			unten = minf(unten, (k as Node3D).position.y - q.size.y / 2.0)
	pruefe(BrakkHangar.RAND <= 0.1, "Wände an der Kartenkante (vor den Randfelsen)")
	pruefe(unten <= -2.5, "Wände reichen unter den Boden (%.1f)" % unten)
	var k: Karte = spiel.karte
	pruefe(is_instance_valid(h._boden2d) and h._boden2d.get_parent() == k and h._boden2d.get_index() == 1, "Metallboden als Kartenebene unter den Wegen")
	pruefe(h._boden2d.visible == (spiel.ego != null), "Metallboden nur in der Ego-Sicht")
	var felsen := 0
	for z: Vector2i in k.gelaende:
		felsen += 1 if str(k.gelaende[z]) == "fels" else 0
	var kisten := 0
	for m: Node in h.get_children():
		if m is MeshInstance3D and ((m as MeshInstance3D).material_override as StandardMaterial3D) != null \
				and ((m as MeshInstance3D).material_override as StandardMaterial3D).uv1_triplanar:
			kisten += 1
	pruefe(kisten >= felsen, "Kisten über allen Felsen (%d Kisten, %d Felsen)" % [kisten, felsen])
