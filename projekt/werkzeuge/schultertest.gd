extends SceneTree
## Brakk in der Schulterperspektive headless prüfen (HeldSchulter).
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/schultertest.gd
##
## Brakk startet in der Ego-Sicht (Vorgabe), Mündung und Schuss wie bisher von der Kamera. [F9] schaltet auf die
## Schulter und speichert; Brakks Bildsatz (brakk_tp) ist geladen. Der Schuss startet an der rechten Hand, trifft den
## Gegner unter dem Fadenkreuz und spielt „schuss“; der Ladestrahl hält „lade“ und trifft; die Treppe startet an der
## linken Hand („geste“); Tumble spielt „rolle“. Zurück auf Ego: gespeichert, Mündung wieder vor der Kamera. Helden
## ohne Bildsatz: keine Schulter. Dauerfeuer: 10 Schüsse in Folge starten den Streifen höchstens zweimal. Danach Sonde 7
## und Irrtürmer: Ego unverändert, [F9] auf die Schulter, Schuss von der Hand trifft, MP als ruhige Schleife, Schrot
## einmal ganz, eine Salve des Irrtürmers = ein Animationsstart, Überladen spielt „ueberladen“. Am Ende „TEST SCHULTER OK“ oder die Fehler. Mit eigenem APPDATA starten.

var spiel: Node
var ego: EgoModus
var karte: Karte
var warte := 10
var schritt := 0
var t0 := 0
var fehler: Array[String] = []
var start_zelle := Vector2i.ZERO
var g: Gegner = null
var merk := {}
var bild0 := 0


func _initialize() -> void:
	Werte.setze_anfuehrer("brakk")
	Profil.setze_einstellung("perspektive_brakk", "ego")   # Vorgabe herstellen (der Test speichert selbst um)
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func ende() -> void:
	print("TEST SCHULTER OK" if fehler.is_empty() else "TEST SCHULTER FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func sek() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0


func weiter() -> void:
	schritt += 1
	t0 = Time.get_ticks_msec()
	bild0 = Engine.get_process_frames()
	merk.clear()


## Bilder seit dem Schritt: Zielen braucht Bilder, nicht nur Zeit (beim ersten Lauf nach dem Import sind die Bilder
## lang, die Kamera ist nach 0,4 s noch nicht hinter der Figur eingeschwungen und der Schuss ging daneben).
func bilder() -> int:
	return Engine.get_process_frames() - bild0


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null:
			return false
		karte = spiel.karte
		ego.brakk.fortschritt.stufe = 10
	ego.brakk.leben = ego.brakk.max_leben
	_ablauf()
	return false


func _bahn() -> bool:
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 8):
			var ok := true
			for dx in 8:
				for dy in [-1, 0, 1]:
					var z := Vector2i(x + dx, y + dy)
					if not karte.ist_frei(z) or karte.ist_basis(z) or karte.checkpoints.has(z):
						ok = false
			if ok:
				start_zelle = Vector2i(x, y)
				return true
	return false


func _stelle() -> void:
	ego.brakk.oben = false
	ego.hoehe = 0.0
	ego.steig = 0.0
	ego._setze_fuss(karte.mitte(start_zelle))
	ego.gier = -PI / 2.0
	ego.nick = 0.0


func _gegner_vor(felder: float) -> Gegner:
	var n := Gegner.new()
	spiel.figuren.add_child(n)
	n.start(spiel, karte, "hund", 1.0, start_zelle, karte.erstes_ziel())
	spiel.gegner.append(n)
	n.position = ego._fuss2d() + Vector2(felder * Werte.ZELLE, 0.0)
	n.set_process(false)
	n.set_physics_process(false)
	n.max_leben = 1e9
	n.leben = 1e9
	return n


## Fadenkreuz auf die Mitte von `e` (die Kamera folgt im nächsten Bild – deshalb ein paar Bilder lang aufrufen).
func _ziele(e: Gegner) -> void:
	var von := ego.hd.kamera.global_position
	var d := ego._ziel_mitte(e) - von
	ego.gier = atan2(-d.x, -d.z)
	ego.nick = atan2(d.y, Vector2(d.x, d.z).length())


func _ablauf() -> void:
	match schritt:
		0:
			if ego.landet():
				return
			if not _bahn():
				pruefe(false, "keine freie Reihe")
				ende()
				return
			pruefe(not ego.schulter_an(), "Brakk startet in der Ego-Sicht (Vorgabe)")
			pruefe(HeldSchulter.moeglich("sonde7") and HeldSchulter.moeglich("irrtuermer") and not HeldSchulter.moeglich("nemo"), "Sonde 7 und Irrtürmer mit Rückansicht, Unbekannte ohne")
			spiel.starte_welle(true)
			_stelle()
			weiter()
		1:
			if sek() < 0.2:
				return
			var kam := ego.hd.kamera.global_position
			var vr := ego._schuss_strahl(1, EgoModus.SCHUSS_WEITE, 0.34)
			pruefe((vr[0] as Vector3).distance_to(kam) < 0.001, "Ego: Schuss beginnt an der Kamera")
			var sonst := kam + Vector3(0.1, 0.2, 0.3)
			var m := ego._muendung_welt(1, sonst)
			pruefe(m.distance_to(ego.hd.kamera.global_position) < 1.0, "Ego: Mündung vor der Kamera wie vorher")
			ego.schulter.umschalten()
			pruefe(ego.schulter_an(), "[F9]: Schulter an")
			pruefe(str(Profil.einstellung("perspektive_brakk", "")) == "schulter", "Perspektive gespeichert (schulter)")
			var st: Dictionary = ego.schulter._streifen
			pruefe(ego.schulter._held == "brakk" and st.has("schuss_n") and st.has("lade_ne") and st.has("rolle_nw"), "Brakks Bildsatz geladen (%d Streifen)" % st.size())
			if st.has("schuss_n"):
				pruefe((st["schuss_n"] as Texture2D).get_height() == 84, "Zelle 84 aus der Bildhöhe")
			g = _gegner_vor(4.0)
			weiter()
		2:
			_ziele(g)
			if sek() < 0.4 or bilder() < 20:
				return
			var hand := ego.schulter.hand3d(1)
			var vr := ego._schuss_strahl(1, EgoModus.SCHUSS_WEITE, 0.34)
			pruefe((vr[0] as Vector3).distance_to(hand) < 0.001, "Schulter: Schuss startet an der rechten Hand")
			pruefe(ego._muendung_welt(1, Vector3.ZERO).distance_to(hand) < 0.001, "Schulter: Mündung = rechte Hand")
			var vorher := g.leben
			ego._takt = 0.0
			ego._gesperrt = [0.0, 0.0]
			ego._links_dran = true   # nächster Schuss rechts
			ego._schiess()
			pruefe(g.leben < vorher, "Schuss trifft den Gegner unter dem Fadenkreuz")
			pruefe(ego.schulter.feuert("schuss") and ego.schulter._aktion == "", "Schuss nimmt die Zielhaltung ein")
			weiter()
		3:
			if Touch.ohne_maus() and int(merk.get("schuesse", 0)) >= 10 and not merk.has("senken"):
				ego.nick = 1.2   # Handy: Fadenkreuz auf einem Gegner feuert von selbst – zum Senken in den Himmel sehen
			else:
				_ziele(g)
			if not merk.has("ziel"):
				if sek() < 0.3:
					return
				merk["ziel"] = true
				pruefe(ego.schulter.zielt() and ego.schulter._bild.frame == HeldSchulter.ZIEL_OBEN, "Zielhaltung: Waffen oben (Bild %d)" % ego.schulter._bild.frame)
				ego._takt = 0.0
				ego._schiess()
				pruefe(ego.schulter.zielt() and ego.schulter._rueck > 0.0 and ego.schulter._bild.frame == HeldSchulter.ZIEL_OBEN, "weiterer Schuss: nur Rückstoß in der Zielhaltung")
				merk["n0"] = ego.schulter.neustarts
				merk["schuesse"] = 0
				return
			if int(merk.get("schuesse", 10)) < 10:
				ego._takt = 0.0
				ego._gesperrt = [0.0, 0.0]
				ego._hitze = [0.0, 0.0]
				ego._schiess()
				merk["schuesse"] = int(merk["schuesse"]) + 1
				if int(merk["schuesse"]) == 10:
					var n := ego.schulter.neustarts - int(merk["n0"])
					pruefe(n <= 2 and ego.schulter.zielt(), "10 Schüsse in Folge: %d Neustarts des Streifens (höchstens 2)" % n)
					t0 = Time.get_ticks_msec()
				return
			if not merk.has("senken"):
				if sek() < 2.0:
					return
				merk["senken"] = true
				pruefe(not ego.schulter.zielt() and not str(ego.schulter._anim).begins_with("schuss"), "ohne Schuss sinken die Arme (%s)" % ego.schulter._anim)
				t0 = Time.get_ticks_msec()
			if not merk.has("lade"):
				merk["lade"] = true
				ego._lanze_rest = 0.0
				ego._gesperrt = [0.0, 0.0]
				ego._aktion("rechts", true)
				return
			if sek() < 1.0:
				return
			pruefe(ego.schulter.zeigt("lade") and ego.schulter._bild.frame == 5, "Ladestrahl hält „lade“ auf Bild 5 (Bild %d)" % ego.schulter._bild.frame)
			var vorher := g.leben
			ego._aktion("rechts", false)
			pruefe(g.leben < vorher, "Ladestrahl trifft")
			pruefe(ego.schulter._aktion == "lade" and ego.schulter._aktion_von == 6, "Feuern spielt Bild 6–8")
			weiter()
		4:
			if sek() < 0.4:
				return
			pruefe(ego.licht_hand3d().distance_to(ego.schulter.hand3d(0)) < 0.001, "Lichtgesten starten an der linken Hand")
			ego._treppe_rest = 0.0
			ego._aktion("E", true)
			ego._aktion("E", false)
			pruefe(ego.schulter._aktion == "geste", "Treppe spielt „geste“")
			weiter()
		5:
			if sek() < 0.8:
				return
			ego._tumble_rest = 0.0
			ego._aktion("shift", true)
			ego._aktion("shift", false)
			pruefe(ego.schulter._aktion == "rolle", "Tumble spielt „rolle“")
			weiter()
		6:
			if sek() < 0.1:
				return
			pruefe(str(ego.schulter._anim).begins_with("rolle"), "Figur zeigt die Rolle (%s)" % ego.schulter._anim)
			weiter()
		7:
			if sek() < 0.6:
				return
			ego.schulter.umschalten()
			pruefe(not ego.schulter_an() and str(Profil.einstellung("perspektive_brakk", "")) == "ego", "[F9]: zurück auf Ego, gespeichert")
			Profil.setze_einstellung("perspektive_brakk", "schulter")
			ego.schulter.waehle()
			pruefe(ego.schulter_an(), "gespeicherte Perspektive wird gesetzt")
			Profil.setze_einstellung("perspektive_brakk", "ego")
			ego.schulter.waehle()
			var hud: Variant = spiel.get("_hud")
			hud._einstellungsseite()
			var namen: Array = (hud._pause_knoepfe as Array).map(func(k: Variant) -> String: return str(k.beschriftung))
			pruefe(namen.has("Perspektive") and not namen.has("Zielvorschau"), "Pausenmenü: Perspektive, keine Zielvorschau bei Brakk (%s)" % str(namen))
			hud._hauptseite()
			weiter()
		8:
			if sek() < 0.2:
				return
			var kam := ego.hd.kamera.global_position
			pruefe(((ego._schuss_strahl(1, EgoModus.SCHUSS_WEITE, 0.34))[0] as Vector3).distance_to(kam) < 0.001, "Ego danach: Schuss wieder von der Kamera")
			Profil.setze_einstellung("perspektive_sonde7", "ego")
			ego.wechsle_anfuehrer("sonde7")
			_stelle()
			weiter()
		9:
			_ziele(g)
			if sek() < 0.3 or bilder() < 10:
				return
			var k := ego.kit as EgoSonde
			pruefe(k != null and not ego.schulter_an(), "Sonde 7 startet in der Ego-Sicht (Vorgabe)")
			if k == null:
				ende()
				return
			pruefe(k._muendung3d().distance_to(ego.hd.kamera.global_position) < 1.0, "Sonde 7 Ego: Mündung vor der Kamera wie vorher")
			ego.schulter.umschalten()
			var st: Dictionary = ego.schulter._streifen
			pruefe(ego.schulter_an() and str(Profil.einstellung("perspektive_sonde7", "")) == "schulter", "Sonde 7: [F9] Schulter, gespeichert")
			pruefe(st.has("mp_n") and st.has("schweben_nw") and st.has("schild_ne") and st.has("schub_n") and (st["mp_n"] as Texture2D).get_height() == 64, "Sonde 7: Bildsatz geladen (%d Streifen, Zelle 64)" % st.size())
			weiter()
		10:
			_ziele(g)
			var k := ego.kit as EgoSonde
			if not merk.has("n0"):
				if sek() < 0.4 or bilder() < 20:
					return
				pruefe(k._muendung3d().distance_to(ego.schulter.hand3d(1)) < 0.001 and k._hand3d(true).distance_to(ego.schulter.hand3d(0)) < 0.001, "Sonde 7 Schulter: MP aus der rechten, Laser aus der linken Hand")
				var sv := ego._schuss_strahl(1, 9.0, 0.36)
				var e := k._erster(9.0)
				pruefe((sv[0] as Vector3).distance_to(ego.schulter.hand3d(1)) < 0.001 and e[0] == g, "Sonde 7 Schulter: Linie von der Hand trifft den Gegner unter dem Fadenkreuz")
				merk["n0"] = ego.schulter.neustarts
				merk["leben"] = g.leben
				merk["schuesse"] = 0
				return
			if int(merk["schuesse"]) < 10:
				k.mp_kugeln = 30
				k._mp()
				merk["schuesse"] = int(merk["schuesse"]) + 1
				return
			var n := ego.schulter.neustarts - int(merk["n0"])
			pruefe(g.leben < float(merk["leben"]), "Sonde 7: MP trifft")
			pruefe(n <= 2 and ego.schulter.feuert("mp"), "Sonde 7: MP-Dauerfeuer als ruhige Schleife (%d Neustarts)" % n)
			k._schrot(4)
			pruefe(ego.schulter.zeigt("schrot"), "Sonde 7: Schrot spielt „schrot“ einmal")
			weiter()
		11:
			if sek() < 0.8:
				return
			var k := ego.kit as EgoSonde
			pruefe(not ego.schulter.zeigt("schrot"), "Sonde 7: Schrot ist durchgelaufen")
			ego.schulter.umschalten()
			pruefe(not ego.schulter_an() and k._muendung3d().distance_to(ego.hd.kamera.global_position) < 1.0, "Sonde 7: zurück auf Ego, Mündung wieder vor der Kamera")
			Profil.setze_einstellung("perspektive_sonde7", "ego")
			Profil.setze_einstellung("perspektive_irrtuermer", "ego")
			ego.wechsle_anfuehrer("irrtuermer")
			_stelle()
			weiter()
		12:
			_ziele(g)
			if sek() < 0.3 or bilder() < 10:
				return
			var k := ego.kit as EgoIrrtuermer
			pruefe(k != null and not ego.schulter_an(), "Irrtürmer startet in der Ego-Sicht (Vorgabe)")
			if k == null:
				ende()
				return
			pruefe(k._finger3d().distance_to(ego.hd.kamera.global_position) < 1.0, "Irrtürmer Ego: Finger vor der Kamera wie vorher")
			ego.schulter.umschalten()
			var st: Dictionary = ego.schulter._streifen
			pruefe(ego.schulter_an() and st.has("hack_n") and st.has("ueberladen_ne") and st.has("geste_nw") and (st["schuss_n"] as Texture2D).get_height() == 88, "Irrtürmer: [F9] Schulter, Bildsatz geladen (Zelle 88)")
			weiter()
		13:
			_ziele(g)
			var k := ego.kit as EgoIrrtuermer
			if not merk.has("n0"):
				if sek() < 0.4 or bilder() < 20:
					return
				pruefe(k._finger3d().distance_to(ego.schulter.hand3d(1)) < 0.001 and k.licht_hand3d(Vector3.ZERO).distance_to(ego.schulter.hand3d(0)) < 0.001, "Irrtürmer Schulter: Bolzen aus der rechten, Licht aus der linken Hand")
				merk["n0"] = ego.schulter.neustarts
				merk["leben"] = g.leben
				merk["schuesse"] = 0
				return
			if int(merk["schuesse"]) < 3:
				k.schuss()
				merk["schuesse"] = int(merk["schuesse"]) + 1
				if int(merk["schuesse"]) == 3:
					var n := ego.schulter.neustarts - int(merk["n0"])
					pruefe(n == 1 and ego.schulter.feuert("schuss"), "Irrtürmer: eine Salve = ein Animationsstart (%d)" % n)
					t0 = Time.get_ticks_msec()
				return
			if sek() < 1.2:
				return
			pruefe(g.leben < float(merk["leben"]), "Irrtürmer: Prellbolzen von der Hand trifft")
			k._ueberladen_rest = 0.0
			k._ueberladen()
			pruefe(ego.schulter.zeigt("ueberladen"), "Überladen spielt „ueberladen“")
			weiter()
		14:
			if sek() < 0.3:
				return
			var k := ego.kit as EgoIrrtuermer
			ego.schulter.umschalten()
			pruefe(not ego.schulter_an() and k._finger3d().distance_to(ego.hd.kamera.global_position) < 1.0, "Irrtürmer: zurück auf Ego, Finger wieder vor der Kamera")
			Profil.setze_einstellung("perspektive_irrtuermer", "ego")
			ende()
