extends SceneTree
## Test Übungshalle und Schießstand im Brakk-Tutorial (brakk_hangar.gd, brakk_schiessstand.gd), headless:
## geschlossene Halle (Wände an der Kartenkante bis unter den Boden, Metallboden als Kartenebene, Kisten über Felsen),
## Theke und Bahnen in die Tiefe, Figuren klappen hoch, fahren seitlich, Treffer klappen um und zeigen Punkte,
## Challenge mit Zeitlimit je Figur, Punkte je Bahn, Rekord; Aufräumen ohne übrige Gegner.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/schiessstandtest.gd [-- brakk schulter]   (eigenen APPDATA setzen)
## Andere Helden (sonde7, irrtuermer, paul) wechselt der Test nach der Landung im Übungsgelände ein.

var spiel: Node
var tut: BrakkTutorial
var schritt := 0
var warte := 0
var t0 := 0
var merk := {}
var fehler: Array[String] = []
var geprueft := 0
var held := "brakk"


func _initialize() -> void:
	BrakkTutorial.erzwingen = true
	BrakkTutorial.ohne_neustart = true
	BrakkTutorial.direkt = true
	Profil.setze_einstellung(BrakkTutorial.MERKER, "")
	var args := OS.get_cmdline_user_args()   # optional: Held (brakk, sonde7, irrtuermer, paul) und „schulter“
	held = args[0] if args.size() > 0 else "brakk"
	Werte.setze_anfuehrer("brakk")   # das Übungsgelände beginnt mit Brakk; die anderen wechseln dort (wie im Hilfe-Fenster)
	if args.has("schulter"):
		for af: String in ["brakk", held]:
			Profil.setze_einstellung("perspektive_" + af, "schulter")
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
	if ego == null or tut == null or ego.landet() or tut._ss == null or tut._hangar == null or tut._ue == null:
		return false
	var ss := tut._ss
	if ego.anfuehrer() != held:
		ego.wechsle_anfuehrer(held)
		warte = 30
		return false
	match schritt:
		0:
			_halle()
			pruefe(ss.bahnen.size() >= 2, "Bahnen in die Tiefe: %d" % ss.bahnen.size())
			var tiefen := {}
			for l: Dictionary in ss.bahnen:
				tiefen[int(l["nr"])] = true
			pruefe(tiefen.size() == ss.bahnen.size(), "jede Bahn liegt in eigener Tiefe")
			pruefe(ss._wurzel != null and ss._wurzel.get_child_count() >= 6, "Theke, Raster und Kugelfang gebaut (%d Teile)" % (ss._wurzel.get_child_count() if ss._wurzel != null else 0))
			_bereiche()
			merk["figuren"] = ss.uebrig()
			weiter(int(BrakkSchiessstand.AUF_SEK * 60.0) + 5)
		1:
			pruefe(ego.ringwerk._am_terminal() and tut._ue.f_ziel().is_empty(), "Blick zur Basis: [F] gehört dem Lichtterminal, keinem Pult")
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
			Profil.setze_einstellung(BrakkTutorial.REKORD, 0)
			weiter(1)
		4:
			# Challenge: am Pult [F] auf START, 3-2-1, dann 30 s
			if not zielen(tut._ue.stand_pult, "start"):
				return false
			pruefe(not ego.ringwerk._am_terminal(), "Blick aufs Pult: das Lichtterminal nimmt [F] nicht")
			var ft: String = tut._ue.f_text()
			var gedrueckt: bool = tut.pult_f()
			pruefe(ft == tut.tr("START") and gedrueckt and tut._zaehlen > 0.0 and tut._challenge <= 0.0,
				"[F] auf START: erst 3-2-1 (%.1f s), noch keine Challenge (Taste „%s“, gedrückt %s, Phase %s)" % [tut._zaehlen, ft, str(gedrueckt), str(spiel.phase)])
			merk["zaehlen"] = 0
			weiter(1)
		5:
			if tut._zaehlen > 0.0:
				merk["zaehlen"] = int(merk["zaehlen"]) + 1
				return false
			pruefe(tut._challenge > 0.0 and absf(float(merk["zaehlen"]) / 60.0 - BrakkTutorial.ZAEHLEN_SEK) < 0.2,
				"nach %.1f s Countdown läuft die Challenge" % (float(merk["zaehlen"]) / 60.0))
			spiel.kommandant.position = spiel.karte.mitte(tut._brakk_zelle() - Vector2i(ss.richtung))
			weiter(int(60.0 * 1.5))
		6:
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
		7:
			pruefe(tut._punkte - int(merk.get("vorher", 0)) == int(merk.get("wert", -1)), "Treffer zählt %d Punkte (Bahn, Schildträger doppelt, Flinke mit Bonus)" % int(merk.get("wert", -1)))
			# ungetroffene Figuren klappen nach STEHT_SEK weg
			var alt: Array = []
			for z: Dictionary in ss.ziele:
				if str(z["phase"]) == "steht":
					alt.append(z)
			merk["alt"] = alt
			weiter(int(60.0 * (BrakkSchiessstand.STEHT_SEK + 0.3)))
		8:
			var weg := true
			for z: Dictionary in merk.get("alt", []):
				weg = weg and str(z["phase"]) == "faellt" or not ss.ziele.has(z)
			pruefe(weg, "ungetroffen: nach %.1f s klappt die Figur weg" % BrakkSchiessstand.STEHT_SEK)
			tut._challenge = 0.001
			merk["punkte"] = tut._punkte
			weiter(2)
		9:
			var pult: BrakkPult = tut._ue.stand_pult
			if not merk.has("tafel"):
				merk["tafel"] = true
				pruefe(tut._challenge <= 0.0 and int(Profil.einstellung(BrakkTutorial.REKORD, 0)) == int(merk["punkte"]), "Challenge vorbei, Rekord %d" % int(merk["punkte"]))
				pruefe(pult.tafel.visible and pult.text_von("start") == tut.tr("NOCHMAL"), "Ergebnistafel am Pult, Taste „Nochmal“")
				Profil.setze_einstellung(BrakkTutorial.REKORD, 0)
				# Schwierigkeit: drei Stufentasten, Schwer schneller, mit Flinken und Geiseln
				var ids: Array = []
				for t: Dictionary in pult.tasten:
					ids.append(str(t["id"]))
				pruefe(ids == ["leicht", "normal", "schwer", "start"], "Pult: drei Stufen und Start (%s)" % str(ids))
			if not merk.has("schwer"):
				if not zielen(pult, "schwer"):
					return false
				pruefe(tut.pult_f() and tut._stufe == "schwer" and tut._challenge <= 0.0 and tut._zaehlen <= 0.0, "[F] auf Schwer wählt nur die Stufe")
				tut._ue.weiter(0.0)
				pruefe(pult.gewaehlt == "schwer" and pult.info.text.contains(tut.tr(BrakkTutorial.STUFEN_SATZ["schwer"])), "gewählte Stufe leuchtet, Rekord und Satz daneben")
				merk["schwer"] = true
			if not zielen(pult, "start"):
				return false
			tut.pult_f()
			tut._hangar_weiter(BrakkTutorial.ZAEHLEN_SEK + 0.1)
			var b := ss.bahnen[0] as Dictionary
			pruefe(ss.wert_von({"bahn": 0, "typ": "geisel"}) < 0 and ss.wert_von({"bahn": 0, "typ": "flink"}) > ss.wert_von({"bahn": 0, "typ": "hund"}),
				"Geisel kostet, Flinke bringen Bonus (Bahn %d)" % int(b["nr"]))
			merk["typen"] = {}
			merk["max"] = 0
			merk["bilder"] = 0
			weiter(2)
		10:
			pruefe(tut._challenge > 0.0 and tut._stufe == "schwer" and ss.stufe == "schwer", "Start am Pult: die schwere Challenge läuft")
			spiel.kommandant.position = spiel.karte.mitte(tut._brakk_zelle() - Vector2i(ss.richtung) * 2)
			weiter(1)
		11:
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
					var schrift := false
					for c: Node in (z["pivot"] as Node3D).get_children():
						schrift = schrift or (c is Label3D and (c as Label3D).text == tut.tr("NICHT SCHIESSEN"))
					pruefe(schrift, "Geisel als Verbündeter markiert („Nicht schießen“)")
					merk["vorher"] = tut._punkte
					spiel.gegner_entfernt(z["g"] as Gegner)
					break
			weiter(1)
		12:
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
		13:
			var ue: BrakkUebung = tut._ue
			if merk.has("parkour"):
				spiel.kommandant.position = spiel.karte.mitte(ue.start + Vector2i(-1, 0))
			weiter(30)
		14:
			var ue: BrakkUebung = tut._ue
			if merk.has("parkour"):
				pruefe(ue.lauf > 0.3 and ue._bogen_parkour.text == tut.tr("LOS!"), "Parkour läuft (%.2f s), Startbogen zeigt „Los!“" % ue.lauf)
				spiel.kommandant.position = spiel.karte.mitte(ue.start + Vector2i(1, 0))   # umgedreht
			weiter(2)
		15:
			var ue: BrakkUebung = tut._ue
			if merk.has("parkour"):
				pruefe(ue.lauf < 0.0 and ue._bogen_parkour.text == tut.tr("PARKOUR"), "umdrehen bricht den Lauf ab")
				spiel.kommandant.position = spiel.karte.mitte(ue.start)
			weiter(2)
		16:
			var ue: BrakkUebung = tut._ue
			if merk.has("parkour"):
				spiel.kommandant.position = spiel.karte.mitte(ue.start + Vector2i(-1, 0))
			weiter(20)
		17:
			var ue: BrakkUebung = tut._ue
			if merk.has("parkour"):
				pruefe(ue.lauf > 0.1, "am Start neu begonnen (%.2f s)" % ue.lauf)
				Profil.setze_einstellung(BrakkUebung.BESTZEIT, 0.0)
				spiel.kommandant.position = spiel.karte.mitte(ue.ziel)
			weiter(2)
		18:
			var ue: BrakkUebung = tut._ue
			if not merk.has("gefecht"):
				if merk.has("parkour"):
					pruefe(ue.lauf < 0.0 and float(Profil.einstellung(BrakkUebung.BESTZEIT, 0.0)) > 0.1, "Parkour: Ziel stoppt, Bestzeit %.2f s" % float(Profil.einstellung(BrakkUebung.BESTZEIT, 0.0)))
					ue.weiter(0.0)
					pruefe(ue._ziel_schild.text.contains(tut.tr("Bestzeit %.2f s") % float(Profil.einstellung(BrakkUebung.BESTZEIT, 0.0))), "Ziel zeigt Zeit und Bestzeit")
					Profil.setze_einstellung(BrakkUebung.BESTZEIT, 0.0)
				pruefe(ue.gefecht_pult != null, "Gefechtspult da")
				merk["gefecht"] = ue.gefecht_pult != null
			if merk["gefecht"]:
				if not zielen(ue.gefecht_pult, "gefecht"):
					return false
				pruefe(tut.pult_f(), "[F] am Gefechtspult")
			weiter(120)
		19:
			var ue: BrakkUebung = tut._ue
			if merk["gefecht"]:
				pruefe(ue.gefecht and spiel.phase != 0, "Gefecht am Pult startet eine Welle")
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
		20:
			var ue: BrakkUebung = tut._ue
			if merk["gefecht"]:
				pruefe(ue.gefecht_punkte > 0, "Abschuss im Gefecht zählt (%d)" % ue.gefecht_punkte)
				for g: Gegner in spiel.gegner.duplicate():
					spiel.gegner_entfernt(g)
				Profil.setze_einstellung(BrakkUebung.GEFECHT_REKORD, 0)
			weiter(2)
		21:
			var rest := 0
			for z: Dictionary in ss.ziele:
				rest += 1 if ss._lebt(z) else 0
			pruefe(rest == 0 and not is_instance_valid(ss._wurzel) or ss._wurzel.is_queued_for_deletion(), "Aufräumen: keine Ziele, Stand weg")
			ende()
	return false


## Brakk vor das Pult stellen und die Taste anschauen; true, sobald die Kamera gefolgt ist und [F] diese Taste träfe.
func zielen(p: BrakkPult, id: String) -> bool:
	var ego: EgoModus = spiel.get("ego")
	var n := int(merk.get("zielen", 0)) + 1
	merk["zielen"] = n
	var i := 0
	for j in p.tasten.size():
		if str(p.tasten[j]["id"]) == id:
			i = j
	var vor := p.to_global(Vector3(0, 0, 1.1))
	spiel.kommandant.position = spiel.karte.position + Vector2(vor.x, vor.z) * float(Werte.ZELLE)
	var kam: Camera3D = spiel.hd.get("kamera")
	var zu := p.ort_von(i) - kam.global_position
	ego.gier = atan2(-zu.x, -zu.z)
	ego.nick = atan2(zu.y, Vector2(zu.x, zu.z).length())
	var z := tut._ue.f_ziel()
	if n < 4 or (n < 90 and (z.is_empty() or z[0] != p or str(z[1]) != id or tut._ue.f_text() != p.text_von(id))):
		return false   # die Kamera mancher Helden folgt weich; die Anzeige (f_text) folgt ein Bild später
	merk.erase("zielen")
	return true


## Bereiche: Lücken zwischen Schießstand, Parkour und Gefecht, Torbögen vom Start aus im Bild, Pulte gebaut;
## danach der Blick zur Basis (für die Prüfung „[F] gehört dem Lichtterminal“ im nächsten Schritt).
func _bereiche() -> void:
	var ego: EgoModus = spiel.get("ego")
	var plan := tut._plan
	var ue := tut._ue
	for paar: Array in [["stand", "parkour"], ["stand", "gefecht"], ["parkour", "gefecht"]]:
		var l := plan.luecke(paar[0], paar[1])
		# das Gefecht sucht sich eine Ecke; ist keine mit voller Lücke frei, reichen dort 2 Felder
		var soll := BrakkUebungsplan.LUECKE - (1 if paar[1] == "gefecht" else 0)
		pruefe(l >= soll, "Lücke %s–%s: %d freie Felder" % [paar[0], paar[1], l])
	var kam: Camera3D = spiel.hd.get("kamera")
	for n: String in ["stand", "parkour"]:
		var schild: Label3D = ue.boegen[n][1] if ue.boegen.has(n) else null
		if plan.alles_im_blick:
			pruefe(schild != null and kam.is_position_in_frustum(schild.global_position), "Torbogen %s vom Start aus im Bild" % n)
		else:
			print("HINWEIS Torbogen %s: auf dieser Karte geht die volle Lücke vor, der Bogen liegt nicht im Startblick" % n)
	pruefe(ue.boegen.has("gefecht") and ue.stand_pult != null and ue.gefecht_pult != null, "Gefecht mit Torbogen, beide Pulte gebaut")
	var m: Vector2 = (spiel.karte.mitte(spiel.karte.basis) - spiel.karte.position) / float(Werte.ZELLE)
	var zu := Vector3(m.x, 0, m.y) - kam.global_position
	ego.gier = atan2(-zu.x, -zu.z)
	ego.nick = -0.05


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
