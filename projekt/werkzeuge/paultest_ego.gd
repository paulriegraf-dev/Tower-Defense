extends SceneTree
## Paul im Brakk-Modus headless prüfen (EgoPaul, PaulZauber, PaulSilhouette).
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/paultest_ego.gd
##
## Kit lädt mit Third-Person-Sicht, Münzwurf trifft und zählt Jetons (auch für Kills), QQQ Goldregen, XX Glücksbombe
## (im Bogen), VV Bannkreis wirken, R leert die Slots, getrennte Abklingzeiten je Größe, Blink setzt eine Silhouette
## (8 s), Dash markiert, Spielautomat (Zufall: Chancen, Jackpot = Multicast, Kleiner Gewinn), Münzsprung reicht
## auf die Wallkrone, Goldene Munition, Heldwechsel räumt auf.
## Silhouette und Mischzauber: Relais versetzt den Zielpunkt, Echo wirkt mit 60 %, das Band trifft einen Gegner auf der
## Linie, Falschgeld erscheint am Ziel, zieht die Zielwahl auf sich und platzt, Zaubertrick tauscht und hinterlässt ein
## Erdbeben, Schmiergeld hält fest, Inflation springt über die Silhouette, Mitwurf und höchstens drei Silhouetten,
## Münzfächer, Würfelwurf, Doppelgänger, Geldwirbel, Schnellfeuer. Pfändung (Aufschlag, Jetons), Spiegelkabinett
## (drei Silhouetten, Standzeit bis zur großen Bereitschaft), QVX Jackpot mit Ringregen je
## Ring einmal, Zahltag, Kurssturz, Sturmlauf, Echo-Sturm, Kontakt: Dash stößt die Bombe an, Blink
## kopiert sie; Siegbild mit Lieblings-Kombos und Titel.
## Die Ego-Sicht rechnet in Echtzeit – gewartet wird deshalb nach der Uhr. Am Ende „TEST PAUL OK“ oder die Fehler.
## Schreibt wie das Spiel in user:// – mit eigenem APPDATA starten.

var spiel: Node
var ego: EgoModus
var kit: EgoPaul
var karte: Karte
var warte := 10
var schritt := 0
var bilder := 0
var t0 := 0                     # ms seit Schrittbeginn
var fehler: Array[String] = []
var start_zelle := Vector2i.ZERO
var g: Gegner = null
var merk := {}


func _initialize() -> void:
	Werte.setze_anfuehrer("paul")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func taste(was: String, an: bool) -> void:
	ego._aktion(was, an)


func tippe(was: String) -> void:
	ego._aktion(was, true)
	ego._aktion(was, false)


func sek() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0


func weiter() -> void:
	springe(schritt + 1)


func springe(n: int) -> void:
	schritt = n
	bilder = 0
	t0 = Time.get_ticks_msec()
	merk.erase("los")


## Silhouette `felder` rechts von Paul (alte weg).
func _silhouette(felder: float) -> PaulSilhouette:
	_keine_silhouette()
	return kit.silhouette_setzen(ego._zu3d(ego._fuss2d() + Vector2(felder * Werte.ZELLE, 0.0), 0.0), 8.0)


func _keine_silhouette() -> void:
	for s in kit.silhouetten:
		s.weg()
	kit.silhouetten.clear()


func zaehler(was: String) -> int:
	return int(kit.f().zaehler.get(was, 0))


func ende() -> void:
	print("TEST PAUL OK" if fehler.is_empty() else "TEST PAUL FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func quelle(q: String) -> float:
	return float(kit.f().schaden_quellen.get(q, 0.0))


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null or not (ego.kit is EgoPaul):
			ego = null
			return false
		kit = ego.kit
		karte = spiel.karte
		ego.brakk.fortschritt.stufe = 10
	ego.brakk.leben = ego.brakk.max_leben
	bilder += 1
	_ablauf()
	return false


## Freie Reihe: sieben freie Felder nach rechts (mit Rand).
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
	ego.brakk.posten_zelle = Karte.KEINE
	ego.hoehe = 0.0
	ego.steig = 0.0
	ego._setze_fuss(karte.mitte(start_zelle))
	ego.gier = -PI / 2.0   # Blick nach rechts (+x)
	ego.nick = 0.0


func _gegner_vor(felder: float, typ: String = "hund") -> Gegner:
	var n := Gegner.new()
	spiel.figuren.add_child(n)
	n.start(spiel, karte, typ, 1.0, start_zelle, karte.erstes_ziel())
	spiel.gegner.append(n)
	n.position = ego._fuss2d() + Vector2(felder * Werte.ZELLE, 0.0)
	n.set_process(false)
	n.set_physics_process(false)
	n.max_leben = 1e9
	n.leben = 1e9
	return n


## Blick so, dass das Fadenkreuz auf `p` (Bodenpunkt, Pixel) bzw. die Mitte von `e` zeigt (Kamera hinter Paul).
func _ziele_boden(p: Vector2) -> void:
	var von := ego.hd.kamera.global_position
	var d := ego._zu3d(p, 0.0) - von
	ego.gier = atan2(-d.x, -d.z)
	ego.nick = atan2(d.y, Vector2(d.x, d.z).length())


func _ziele(e: Gegner) -> void:
	var von := ego.hd.kamera.global_position
	var d := ego._ziel_mitte(e) - von
	ego.gier = atan2(-d.x, -d.z)
	ego.nick = atan2(d.y, Vector2(d.x, d.z).length())


func _walzen_ohne_gewinn(elemente: String) -> void:
	var zb := kit.zauber
	var arr := []
	for e in elemente:
		arr.append(e)
	arr.sort()
	var k := "".join(arr)
	var dom := ""
	var n := 0
	for i in range(elemente.length() - 1, -1, -1):
		if elemente.count(elemente[i]) > n:
			n = elemente.count(elemente[i])
			dom = elemente[i]
	var tr_e := PaulZauber.treffer_elemente(k.length(), k, dom)
	for saat in range(1, 5000):
		zb.rng.seed = saat
		var aus := zb.rolle_walzen(tr_e, zb.jackpot_chance(k.length(), k))
		var h := 0
		for e: String in aus:
			h += 1 if tr_e.contains(e) else 0
		if h < 2:
			zb.rng.seed = saat
			return


## Startwert der Zauber-Würfel, bei dem der nächste kleine Zauber `elem` so viele Treffer würfelt, wie `will` verlangt.
func _saat_fuer(will: Callable, elem: String) -> int:
	var zb := kit.zauber
	for saat in range(1, 5000):
		zb.rng.seed = saat
		var aus := zb.rolle_walzen(elem, zb.jackpot_chance(1, elem))
		if will.call(aus.count(elem)):
			return saat
	return 1


func _zaubere(elemente: String, walzen_frei: bool = false) -> void:
	if not walzen_frei:   # Walzen ohne Gewinn, damit Jetons und Schaden der Prüfungen nicht vom Zufall abhängen
		_walzen_ohne_gewinn(elemente)
	kit.zauber.slots.clear()
	for e in elemente:
		tippe(e)
	kit.zauber._ab.fill(0.0)
	_r_zaubern()


## [R] öffnet den Zielmodus, [R] noch einmal zaubert am Fadenkreuz.
func _r_zaubern() -> void:
	tippe("R")
	tippe("R")


func _ablauf() -> void:
	match schritt:
		0:
			if ego.landet():
				return
			if not _bahn():
				pruefe(false, "keine freie Reihe")
				ende()
				return
			pruefe(ego.schulter_an(), "Paul startet von hinten (Third-Person)")
			pruefe(ego.kit is EgoPaul and ego.kit.zauber != null, "Kit EgoPaul geladen")
			var liste: Array = ego.anzeige._leiste_eintraege()
			var arten: Array = liste.map(func(e: Array) -> String: return str(e[0]))
			pruefe(arten == ["muenze", "dash", "elem_q", "elem_x", "elem_v", "zauber", "blink"], "Leiste: %s" % str(arten))
			pruefe(str(liste[0][1]) == "LMB" and str(liste[6][1]) == "Shift", "Leistennamen LMB … Shift")
			spiel.starte_welle(true)
			_stelle()
			g = _gegner_vor(3.0)
			kit.jetons = 0
			merk["leben0"] = spiel.leben
			taste("links", true)
			weiter()
		1:
			# 2 s Münzwurf auf den stehenden Gegner
			_ziele(g)
			if sek() >= 2.0:
				taste("links", false)
				var soll := 2.0 / float(Werte.PAUL_EGO["muenze"]["takt"])
				pruefe(kit._treffer_n >= int(soll * 0.6), "Münzwurf trifft: %d Treffer in 2 s (Takt ≈ %.1f)" % [kit._treffer_n, soll])
				pruefe(quelle("muenze") > 0.0, "Schaden „muenze“ %.0f" % quelle("muenze"))
				var aus_treffern := kit._treffer_n / int(Werte.PAUL_EGO["jetons"]["treffer_je"])   # dazu je Kill der laufenden Welle 2
				var basis_traf: bool = spiel.leben < int(merk.get("leben0", spiel.leben))   # Lebensverlust der Basis kostet Jetons
				pruefe(basis_traf or (kit.jetons >= aus_treffern and (kit.jetons - aus_treffern) % int(Werte.PAUL_EGO["jetons"]["kill"]) == 0), "Jetons je 3 Treffer: %d bei %d Treffern (Verlust %d, Leben %d)" % [kit.jetons, kit._treffer_n, kit._verlust_n, spiel.leben])
				var vorher := kit.jetons
				var opfer := _gegner_vor(5.0)
				opfer.max_leben = 10.0
				opfer.leben = 10.0
				kit.trifft(opfer, 50.0, "muenze")
				pruefe(kit.jetons == vorher + 2, "Kill gibt 2 Jetons (%d → %d)" % [vorher, kit.jetons])
				var h := ego.licht_hand3d()
				pruefe(h.distance_to(ego._fuss3d() + Vector3(0, 0.7, 0) + ego._rechts() * 0.2) < 0.01, "Lichtgesten an Pauls Hand")
				kit.jetons = 10
				weiter()
		2:
			# QQQ Goldregen auf den Gegner
			_ziele_boden(g.position)
			if bilder == 3:
				merk["gewirkt"] = kit.zauber.gewirkt_zahl
				merk["j"] = kit.jetons
				_zaubere("QQQ")
				pruefe(kit.zauber.zaubert(), "R zaubert (QQQ)")
				# gleich beim Wirken prüfen: später kommen Jetons aus Treffern und Kills der laufenden Welle dazu
				pruefe(kit.jetons == int(merk["j"]), "Goldregen kostet keine Jetons (%d → %d)" % [int(merk["j"]), kit.jetons])
			if bilder > 3 and sek() >= 3.6:
				pruefe(kit.zauber.gewirkt_zahl > int(merk["gewirkt"]), "Goldregen gewirkt")
				pruefe(quelle("goldregen") > 0.0, "Schaden „goldregen“ %.0f" % quelle("goldregen"))
				g.position = ego._fuss2d() + Vector2(2.0 * Werte.ZELLE, 0.0)
				weiter()
		3:
			# XX Glücksbombe fliegt im Bogen zum Gegner
			_ziele(g)
			if bilder == 3:
				_keine_silhouette()   # eine Silhouette eines Gratiszaubers würde die Bombe als Relais weiterwerfen
				_zaubere("XX")
				pruefe(kit.zauber._spell == "gluecksbombe" and kit.zauber.slots.is_empty(), "XX: Glücksbombe, Slots danach leer")
			if bilder > 3 and (sek() >= 8.0 or (sek() >= 1.0 and not kit.zauber.zaubert() and kit.zauber.bomben.is_empty() and quelle("gluecksbombe") > 0.0)):
				pruefe(kit.zauber.bomben.is_empty(), "Glücksbombe ist explodiert (%.1f s)" % sek())
				pruefe(quelle("gluecksbombe") > 0.0, "Schaden „gluecksbombe“ %.0f" % quelle("gluecksbombe"))
				weiter()
		4:
			# VV Bannkreis bremst und markiert
			_ziele_boden(g.position)
			if bilder == 3:
				g.gefroren = 0.0
				g.frost_tempo = 1.0
				g.markiert = 0.0
				_zaubere("VV")
			if bilder > 3 and sek() >= 1.2:
				pruefe(not kit.zauber.kreise.is_empty(), "Bannkreis liegt")
				pruefe(g.gefroren > 0.0 and g.frost_tempo <= 0.61, "Bannkreis bremst um 40 %% (tempo %.2f)" % g.frost_tempo)
				pruefe(g.markiert > 0.0, "Bannkreis markiert")
				weiter()
		5:
			# Reihenfolge egal: XQV ist QVX (Jackpot)
			if bilder == 3:
				_zaubere("XQV")
				pruefe(kit.zauber.letzte_kombi == "QVX" and not kit.zauber._halb and kit.zauber._spell == "jackpot", "XQV sortiert zu QVX → Jackpot (%s)" % kit.zauber._spell)
				pruefe(kit.zauber.slots.is_empty(), "Slots nach dem Zaubern leer")
				pruefe(float(kit.zauber.abkling_von(3)[0]) > 0.0 and float(kit.zauber.abkling_von(1)[0]) <= 0.0 and float(kit.zauber.abkling_von(2)[0]) <= 0.0, "nur die große Abklingzeit läuft")
				tippe("Q")
				tippe("Q")
				pruefe(kit.zauber.warum_nicht() == "", "mittlerer Zauber bereit, obwohl der große abklingt")
				kit.zauber.slots.clear()
			if bilder > 3 and sek() >= 1.2:
				weiter()
		6:
			# Blink: 3 Felder, Silhouette 8 s
			if bilder == 3:
				_stelle()
				g.position = ego._fuss2d() + Vector2(0.0, 2.0 * Werte.ZELLE)   # aus dem Weg
				merk["von"] = ego._fuss2d()
				kit._blink_rest = 0.0
				kit._dash = -1.0   # ein noch laufender Dash sperrt den Blink
				tippe("shift")
				var weg := ego._fuss2d().distance_to(merk["von"]) / Werte.ZELLE
				pruefe(weg > 2.5 and weg < 3.2, "Blink %.2f Felder (rest %.2f, dash %.2f, klettern %.2f, gefallen %s, ab %s)" % [weg, kit._blink_rest, kit._dash, ego._klettern, str(spiel.kommandant.gefallen), str(kit.f().stufe)])
				var sil := kit.haupt()
				merk["sil"] = sil
				pruefe(sil != null and sil.sichtbar() and absf(sil.rest_sek - 8.0) < 0.1, "Silhouette steht (8 s)")
				pruefe(sil != null and sil.fuss2d.distance_to(merk["von"]) < 1.0, "Silhouette an der Startstelle")
				pruefe(ego.brakk.unverwundbar > 0.0, "Blink kurz unverwundbar")
				pruefe(int(kit.f().zaehler.get("blink", 0)) == 1, "Blink gezählt")
			if bilder > 3 and sek() >= 8.3:
				var alt: Variant = merk.get("sil")   # ein Gratiszauber des Automaten darf inzwischen eine neue gesetzt haben
				pruefe(alt == null or not is_instance_valid(alt) or not kit.silhouetten.has(alt), "Silhouette nach 8 s weg")
				weiter()
		7:
			# Dash voll geladen durch einen Gegner
			if bilder == 3:
				_stelle()
				g.position = ego._fuss2d() + Vector2(2.0 * Werte.ZELLE, 0.0)
				g.markiert = 0.0
				merk["von"] = ego._fuss2d()
				merk["dash"] = quelle("dash")
				kit._dash_rest = 0.0
				taste("rechts", true)
			if bilder > 3 and not merk.has("los") and sek() >= 0.95:
				merk["los"] = true
				taste("rechts", false)
			if merk.has("los") and sek() >= 1.6:
				var weg := ego._fuss2d().distance_to(merk["von"]) / Werte.ZELLE
				pruefe(weg > 4.5, "Dash voll geladen %.2f Felder" % weg)
				pruefe(g.markiert > 0.0, "Dash markiert")
				pruefe(quelle("dash") > float(merk["dash"]), "Dash-Schaden")
				pruefe(kit._dash_rest > 0.0, "Dash Abklingzeit läuft")
				weiter()
		8:
			# Spielautomat (Zufall): Chancen je Größe, Jackpot = Multicast ×4 (Stufe 10), Wiederholungen
			_ziele_boden(ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0))
			var zb := kit.zauber
			if bilder == 3:
				ego.brakk.fortschritt.stufe = 10
				zb.beenden()
				pruefe(not zb.timing(), "Walzen-Timing stillgelegt")
				var soll: Array = Werte.PAUL_EGO["zauber"]["chance"]
				var faelle := [[1, "Q", "Q", soll[0]], [2, "QX", "Q", soll[1]], [3, "QQX", "Q", soll[2]], [3, "QQQ", "Q", soll[3]]]
				for f: Array in faelle:
					var tr_e := PaulZauber.treffer_elemente(int(f[0]), str(f[1]), str(f[2]))
					var jp := 0
					for k in 4000:
						var aus := zb.rolle_walzen(tr_e, zb.jackpot_chance(int(f[0]), str(f[1])))
						var h := 0
						for e: String in aus:
							h += 1 if tr_e.contains(e) else 0
						jp += 1 if h == 3 else 0
					var q := float(jp) / 4000.0
					pruefe(absf(q - float(f[3])) < 0.025, "Jackpot-Chance %s: %.3f (soll %.2f)" % [f[1], q, float(f[3])])
				pruefe(zb.multi_faktor() == 4, "Stufe 10: Multicast ×4")
				merk["saat"] = _saat_fuer(func(h: int) -> bool: return h == 3, "Q")
				zb.rng.seed = int(merk["saat"])
				merk["multi"] = zb.multi_zahl
				merk["jp"] = zaehler("jackpots")
				_zaubere("Q", true)
				merk["t0"] = sek()
				pruefe(zb.jackpot and zb._mal == 4, "Jackpot gewürfelt, ×4")
			if bilder > 3 and merk.has("t0") and sek() >= float(merk["t0"]) + zb._walzen_dauer + float(Werte.PAUL_EGO["zauber"]["multi_pause"]) * 3.0 + 0.5:
				pruefe(zb.multi_zahl - int(merk["multi"]) == 3, "Multicast: drei Wiederholungen (%d)" % (zb.multi_zahl - int(merk["multi"])))
				pruefe(zaehler("jackpots") == int(merk["jp"]) + 1, "Jackpot gezählt")
				weiter()
		9:
			# Kleiner Gewinn: zwei Treffer – stärker und Jetons
			var zb := kit.zauber
			if bilder == 3:
				zb.beenden()
				zb.rng.seed = _saat_fuer(func(h: int) -> bool: return h == 2, "Q")
				merk["jet"] = kit.jetons
				_zaubere("Q", true)
				merk["t0"] = sek()
				pruefe(zb.kleiner and is_equal_approx(zb._bonus, float(Werte.PAUL_EGO["kleiner_gewinn"]["staerke"])), "Kleiner Gewinn: Zauber stärker")
			if bilder > 3 and merk.has("t0") and sek() >= float(merk["t0"]) + zb._walzen_dauer + 0.3:
				pruefe(kit.jetons >= int(merk["jet"]) + int(Werte.PAUL_EGO["kleiner_gewinn"]["jetons"]), "Kleiner Gewinn: +Jetons")
				zb.beenden()
				springe(20)
		20:
			# Relais: Bannkreis auf die Silhouette springt 4 Felder weiter, kein Echo auf ihr selbst
			if bilder == 3:
				_stelle()
				g.position = ego._fuss2d() + Vector2(0.0, 2.0 * Werte.ZELLE)
				merk["sil"] = _silhouette(3.0)
				merk["relais"] = zaehler("relais")
			if bilder >= 3:
				_ziele_boden((merk["sil"] as PaulSilhouette).fuss2d)
			if bilder > 3 and sek() >= 0.4 and not merk.has("los"):
				merk["los"] = true
				merk["t_los"] = sek()
				pruefe(kit.silhouette_bei(kit.ziel_boden(9.0)) == merk["sil"], "Fadenkreuz auf der Silhouette: Relais-Hinweis (%.0f px daneben)" % kit.ziel_boden(9.0).distance_to((merk["sil"] as PaulSilhouette).fuss2d))
				for k: Dictionary in kit.zauber.kreise:
					if is_instance_valid(k["knoten"]):
						(k["knoten"] as Node).queue_free()
				kit.zauber.kreise.clear()
				_zaubere("VV")
			if merk.has("los") and sek() >= float(merk["t_los"]) + 1.0:
				var sil: PaulSilhouette = merk["sil"]
				var weit := -1.0
				var echo := false
				for k: Dictionary in kit.zauber.kreise:
					if bool(k["echo"]):
						echo = echo or (k["p"] as Vector2).distance_to(sil.fuss2d) < 4.0
					else:
						weit = (k["p"] as Vector2).distance_to(sil.fuss2d) / Werte.ZELLE
				pruefe(weit > 3.5 and weit < 4.5, "Relais: Bannkreis %.2f Felder hinter der Silhouette" % weit)
				pruefe(echo, "Relais: Echo auch auf der Silhouette")
				pruefe(zaehler("relais") == int(merk["relais"]) + 1, "Relais gezählt")
				weiter()
		21:
			# Echo: Goldregen neben der Silhouette wirkt an ihr noch einmal mit 60 %
			var sil: PaulSilhouette = merk["sil"]
			_ziele_boden(ego._fuss2d() + Vector2(2.0 * Werte.ZELLE, 2.0 * Werte.ZELLE))
			if bilder == 3:
				kit.zauber.regen.clear()
				kit.jetons = 20
				sil.setze(sil.position, 8.0)
				_zaubere("QQQ")
			if bilder > 3 and sek() >= 1.0:
				var haupt := 0.0
				var echo := 0.0
				for rg: Dictionary in kit.zauber.regen:
					if bool(rg["echo"]) and (rg["p"] as Vector2).distance_to(sil.fuss2d) < 2.0:
						echo = float(rg["schaden"])
					elif not bool(rg["echo"]):
						haupt = float(rg["schaden"])
				pruefe(haupt > 0.0 and absf(echo / haupt - 0.6) < 0.01, "Echo an der Silhouette: %.1f von %.1f (60 %%)" % [echo, haupt])
				kit.zauber.regen.clear()
				weiter()
		22:
			# Band: Gegner auf der Linie Paul–Silhouette nimmt Schaden und wird markiert
			if bilder == 3:
				_stelle()
				merk["sil"] = _silhouette(4.0)
				g.position = ego._fuss2d() + Vector2(2.0 * Werte.ZELLE, 0.0)
				g.markiert = 0.0
				merk["band"] = quelle("band")
			if bilder > 3 and sek() >= 1.2:
				var sil: PaulSilhouette = merk["sil"]
				pruefe(sil.band_aktiv, "Band aktiv bei 4 Feldern")
				pruefe(quelle("band") >= float(merk["band"]) + 15.0, "Band trifft den Gegner auf der Linie (%.0f)" % (quelle("band") - float(merk["band"])))
				pruefe(g.markiert > 0.0, "Band markiert")
				sil.setze(sil.position, 8.0)
				ego._setze_fuss(sil.fuss2d + Vector2(-10.0 * Werte.ZELLE, 0.0))
				weiter()
		23:
			# Band über 9 Felder: gestrichelt, ohne Wirkung; dann Falschgeld als Köder
			if bilder == 3:
				var sil: PaulSilhouette = merk["sil"]
				pruefe(not sil.band_aktiv, "Band über 9 Felder gestrichelt (aus)")
				_stelle()
				_keine_silhouette()
				g.position = ego._fuss2d() + Vector2(0.0, 2.0 * Werte.ZELLE)
				kit.jetons = 0
				_ziele_boden(ego._fuss2d() + Vector2(4.0 * Werte.ZELLE, 0.0))
				merk["fg_ziel"] = kit.ziel_boden(9.0)
				_zaubere("QV")
				pruefe(kit.zauber._spell == "falschgeld" and kit.zauber.zaubert() and kit.jetons == 0, "QV Falschgeld ohne Jetons wirkbar (%d)" % kit.jetons)
			if bilder > 3 and not merk.has("los") and not PaulKoeder.alle.is_empty():
				merk["los"] = true
				var k: PaulKoeder = PaulKoeder.alle[0]
				var weg := k.position.distance_to(merk["fg_ziel"]) / Werte.ZELLE
				pruefe(weg < 0.3, "Falschgeld erscheint am Ziel (%.2f Felder daneben)" % weg)
				pruefe(spiel.naechste_bodeneinheit(k.position + Vector2(Werte.ZELLE, 0.0), 2.0 * Werte.ZELLE) == k, "Nahkämpfer wählen den Münzhaufen")
				pruefe(spiel.fernziel(k.position + Vector2(3.0 * Werte.ZELLE, 0.0), 4.0 * Werte.ZELLE, 1) == k, "Fernkämpfer schießen auf den Münzhaufen")
				pruefe(spiel.naechste_bodeneinheit(ego._fuss2d(), 0.5 * Werte.ZELLE) != k, "außer Reichweite bleibt die Zielwahl")
				g.position = k.position + Vector2(Werte.ZELLE, 0.0)
				merk["fg"] = quelle("falschgeld")
				k.nimm_fernschaden(float(Werte.PAUL_EGO["falschgeld"]["leben"]) + 1.0)
				pruefe(PaulKoeder.alle.is_empty() and k.fertig, "Münzhaufen platzt nach 400 Schaden")
				pruefe(quelle("falschgeld") > float(merk["fg"]), "Knall trifft (%.0f)" % (quelle("falschgeld") - float(merk["fg"])))
				merk["t_los"] = sek()
			if sek() >= 4.0 and not merk.has("los"):
				pruefe(false, "Falschgeld liegt nicht")
				merk["los"] = true
				merk["t_los"] = sek()
			if merk.has("los") and sek() >= float(merk["t_los"]) + 0.3:
				weiter()
		24:
			# Falschgeld auf die Silhouette: sie wird selbst der Köder; Rundenende räumt auf
			if bilder == 3:
				_stelle()
				merk["sil"] = _silhouette(3.0)
			if bilder >= 3:
				_ziele_boden((merk["sil"] as PaulSilhouette).fuss2d)
			if bilder == 6:
				kit.jetons = 5
				_zaubere("QV")
			if bilder > 6 and sek() >= 1.0:
				var sil: PaulSilhouette = merk["sil"]
				pruefe(PaulKoeder.alle.size() == 1 and (PaulKoeder.alle[0] as PaulKoeder).position.distance_to(sil.fuss2d) < 4.0, "Falschgeld auf der Silhouette: sie ist der Köder")
				kit.zauber.misch.runde_ende()
				pruefe(PaulKoeder.alle.is_empty(), "Rundenende räumt den Köder weg")
				weiter()
		25:
			# Zaubertrick: Paul und Silhouette tauschen, auf der Strecke ein Erdbeben
			if bilder == 3:
				_stelle()
				merk["von"] = ego._fuss2d()
				var sil := _silhouette(4.0)
				merk["sil"] = sil
				merk["ziel"] = sil.fuss2d
				sil.rest_sek = 3.0
				g.position = ego._fuss2d() + Vector2(2.0 * Werte.ZELLE, 0.0)
				merk["eb"] = quelle("erdbeben")
				merk["tausch"] = zaehler("tausche")
				_zaubere("VX")
			if bilder > 3 and sek() >= 1.2:
				var sil: PaulSilhouette = merk["sil"]
				pruefe(ego._fuss2d().distance_to(merk["ziel"]) < 6.0, "Zaubertrick: Paul steht, wo die Silhouette stand")
				pruefe(sil.sichtbar() and sil.fuss2d.distance_to(merk["von"]) < 6.0, "Silhouette steht, wo Paul stand")
				pruefe(sil.rest_sek > 6.0, "Silhouette wieder 8 s (%.1f)" % sil.rest_sek)
				pruefe(zaehler("tausche") == int(merk["tausch"]) + 1, "Tausch gezählt")
				pruefe(quelle("erdbeben") > float(merk["eb"]), "Erdbeben trifft den Gegner auf der Strecke")
				pruefe(float(kit.zauber.abkling_von(2)[0]) > 0.0 and float(kit.zauber.abkling_von(3)[0]) <= 0.0, "Zaubertrick: mittlere Abklingzeit")
				weiter()
		26:
			# Schmiergeld: Gegner im Feld greift nicht an und treibt; Inflation springt über die Silhouette
			if bilder == 3:
				_stelle()
				_keine_silhouette()
				g.position = ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0)
				merk["gp"] = g.position
				g.betaeubt = 0.0
				kit.jetons = 5
			if not merk.has("los"):
				_ziele_boden(g.position)
			if bilder == 6:
				_zaubere("QQV")
			if bilder > 6 and sek() >= 1.5 and not merk.has("los"):
				merk["los"] = true
				pruefe(g.betaeubt > 0.0, "Schmiergeld: Gegner greift nicht an")
				pruefe(g.position.distance_to(merk["gp"]) > 2.0, "Schmiergeld: Gegner treibt (%.1f px)" % g.position.distance_to(merk["gp"]))
				pruefe(kit.jetons == 5, "Schmiergeld kostet keine Jetons (%d)" % kit.jetons)
				kit.zauber.misch.runde_ende()
				g.position = ego._fuss2d() + Vector2(2.0 * Werte.ZELLE, 0.0)
				merk["g2"] = _gegner_vor(5.8)
				_silhouette(4.0)
				kit.jetons = 10
				merk["inf"] = quelle("inflation")
				merk["l2"] = (merk["g2"] as Gegner).leben
			if merk.has("los") and not merk.has("inf_los"):
				_ziele(g)
				if sek() >= 1.9:
					merk["inf_los"] = true
					_zaubere("XXX")
			if merk.has("inf_los") and sek() >= 3.8:   # die Kette springt sichtbar langsam
				var g2: Gegner = merk["g2"]
				pruefe(quelle("inflation") > float(merk["inf"]), "Inflation trifft")
				pruefe(g2.leben < float(merk["l2"]), "Inflation springt über die Silhouette zum zweiten Gegner")
				# Überlauf: drei schwache Gegner in Reihe – der Pool fällt um das Leben jedes Getöteten
				var dd: Dictionary = Werte.PAUL_EGO["inflation"]
				var k := {"punkt": Vector2.ZERO, "getroffen": {}, "genutzt": {}, "pool": 100.0, "boden": 10.0, "staerke": 1.0}
				var schwach := _gegner_vor(7.0)
				schwach.max_leben = 30.0
				schwach.leben = 30.0
				kit.zauber.misch._kette_treffer(schwach, k, ego._zu3d(ego._fuss2d(), 0.8))
				pruefe(schwach._tot and is_equal_approx(float(k["pool"]), 70.0), "Überlauf: Kill verbraucht nur sein Leben (Pool %.0f)" % float(k["pool"]))
				pruefe(float(dd["pool"]) > float(dd["schaden"]) * 3.0, "Pool größer als drei Grundsprünge")
				pruefe(kit.zauber.fx.gespielt >= 3, "Zauber-Effekte gespielt (%d)" % kit.zauber.fx.gespielt)
				g2.position = Vector2(-9999, -9999)
				merk.erase("inf_los")
				weiter()
		27:
			# Mitwurf: zwei Silhouetten werfen je eine Münze (40 %) mit; höchstens drei Silhouetten
			if bilder == 3:
				_stelle()
				_keine_silhouette()
				kit.zauber.beenden()
				for m: Dictionary in kit._muenzen:
					(m["knoten"] as Node).queue_free()
				kit._muenzen.clear()
				g.position = ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 1.0 * Werte.ZELLE)
				kit.silhouette_setzen(ego._zu3d(ego._fuss2d() + Vector2(1.5 * Werte.ZELLE, 2.0 * Werte.ZELLE), 0.0), 8.0)
				kit.silhouette_setzen(ego._zu3d(ego._fuss2d() + Vector2(1.5 * Werte.ZELLE, -2.0 * Werte.ZELLE), 0.0), 8.0)
				_ziele(g)
				kit._wirf()
				var mit := kit._muenzen.filter(func(m: Dictionary) -> bool: return bool(m.get("illusion", false)))
				pruefe(kit._muenzen.size() == 3 and mit.size() == 2, "Mitwurf: 1 + 2 Münzen (%d)" % kit._muenzen.size())
				pruefe(not mit.is_empty() and is_equal_approx(float(mit[0]["faktor"]), float(Werte.PAUL_EGO["zauber"]["mitwurf"])), "Mitwurf mit 40 %")
				var erste: PaulSilhouette = kit.silhouetten[-1]   # die älteste steht hinten
				kit.silhouette_setzen(ego._zu3d(ego._fuss2d() + Vector2(0.0, 3.0 * Werte.ZELLE), 0.0), 8.0)
				kit.silhouette_setzen(ego._zu3d(ego._fuss2d() + Vector2(0.0, -3.0 * Werte.ZELLE), 0.0), 8.0)
				var echte := kit.silhouetten.filter(func(x: PaulSilhouette) -> bool: return x.sichtbar())
				pruefe(echte.size() == 3 and not echte.has(erste), "höchstens drei Silhouetten, die älteste geht (%d)" % echte.size())
				for m: Dictionary in kit._muenzen:
					(m["knoten"] as Node).queue_free()
				kit._muenzen.clear()
				_keine_silhouette()
				weiter()
		28:
			# Q Münzfächer: sieben Münzen im Kegel
			_ziele(g)
			if bilder == 3:
				merk["mf"] = quelle("muenzfaecher")
				_zaubere("Q")
			if bilder > 3 and not merk.has("los") and not kit.zauber.zaubert():
				merk["los"] = true
				var faecher := kit._muenzen.filter(func(m: Dictionary) -> bool: return str(m.get("quelle", "")) == "muenzfaecher")
				pruefe(faecher.size() == int(Werte.PAUL_EGO["muenzfaecher"]["muenzen"]) or quelle("muenzfaecher") > float(merk["mf"]), "Münzfächer: %d Münzen" % faecher.size())
			if merk.has("los") and sek() >= 1.2:
				pruefe(quelle("muenzfaecher") > float(merk["mf"]), "Münzfächer trifft")
				weiter()
		29:
			# X Würfelwurf: Linie, die Augenzahl gilt für jeden getroffenen Gegner
			_ziele(g)
			if bilder == 3:
				g.markiert = 0.0
				g.betaeubt = 0.0
				g.gefroren = 0.0
				merk["ww"] = quelle("wuerfelwurf")
				_zaubere("X")
			if bilder > 3 and sek() >= 1.2:
				var auge: int = kit.zauber.klein.letzte_augen
				pruefe(quelle("wuerfelwurf") > float(merk["ww"]), "Würfelwurf trifft (Augen %d)" % auge)
				var zustand := {1: g.gefroren > 0.0, 2: g.betaeubt > 0.0, 3: g.markiert > 0.0}
				pruefe(bool(zustand.get(auge, true)), "Würfel %d: Zustand am Gegner" % auge)
				springe(50)
		50:
			# V Doppelgänger: Silhouette am Ziel
			var ziel := ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, -1.0 * Werte.ZELLE)
			_ziele_boden(ziel)
			if bilder == 3:
				_keine_silhouette()
			if bilder == 6:
				_zaubere("V")
			if bilder > 6 and sek() >= 0.8:
				var s := kit.haupt()
				pruefe(s != null and s.fuss2d.distance_to(kit.platz_bei(ziel)) < 0.6 * Werte.ZELLE, "Doppelgänger: Silhouette am Ziel")
				_keine_silhouette()
				weiter()
		51:
			# QQ Geldwirbel: lädt 1,2 s, fährt dann, trifft, hebt hoch (betäubt) und schiebt
			_ziele(g)
			if bilder == 3:
				g.betaeubt = 0.0
				g.position = ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0)
				merk["gp"] = g.position
				merk["gw"] = quelle("geldwirbel")
				_zaubere("QQ")
				pruefe(kit.zauber._spell == "geldwirbel", "QQ: Geldwirbel")
			if bilder > 3 and sek() >= 0.6 and not merk.has("los"):
				merk["los"] = true
				pruefe(quelle("geldwirbel") == float(merk["gw"]), "Geldwirbel trifft nicht während des Ladens")
			if merk.has("los") and sek() >= 2.4:
				pruefe(quelle("geldwirbel") > float(merk["gw"]), "Geldwirbel trifft")
				pruefe(g.position.distance_to(merk["gp"]) > 0.5 * Werte.ZELLE, "Geldwirbel schiebt (%.1f Felder)" % (g.position.distance_to(merk["gp"]) / Werte.ZELLE))
				weiter()
		52:
			# QX Schnellfeuer: Wurftakt halbiert
			if bilder == 3:
				merk["takt"] = kit.takt_sek()
				_zaubere("QX")
			if bilder > 3 and sek() >= 0.8:
				pruefe(is_equal_approx(kit.takt_sek(), float(merk["takt"]) / float(Werte.PAUL_EGO["schnellfeuer"]["faktor"])), "Schnellfeuer: Wurftakt ×2")
				kit.zauber.klein.schnell_rest = 0.0
				springe(30)
		30:
			# Pfändung: Siegel liegt, Gegner darin nehmen ×1,3 Schaden (auch fremden), ein Gepfändeter lässt Jetons fallen
			_ziele_boden(ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0))
			var pd: Dictionary = Werte.PAUL_EGO["pfaendung"]
			if bilder == 3:
				_stelle()
				_keine_silhouette()
				kit.zauber.beenden()   # nichts aus den Schritten davor wirkt noch
				g.position = ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.5 * Werte.ZELLE)
				merk["opfer"] = _gegner_vor(3.0)
			if bilder == 8:
				kit.jetons = 10
				merk["gp"] = zaehler("gepfaendet")
				_zaubere("VVQ")
				pruefe(kit.zauber._spell == "pfaendung" and kit.jetons == 10, "VVQ Pfändung kostet keine Jetons (%d)" % kit.jetons)
			if bilder > 8 and sek() >= 1.2 and not merk.has("los"):
				merk["los"] = true
				pruefe(kit.zauber.misch.pfaendungen.size() == 1, "Siegel liegt")
				var o: Gegner = merk["opfer"]
				pruefe(is_equal_approx(o.pfand, float(pd["aufschlag"])), "Gegner im Siegel gepfändet (×%.2f)" % o.pfand)
				o.max_leben = 1000.0
				o.leben = 1000.0
				spiel.schadensquelle = "fabrik:1,1"   # wie ein Turm
				o.pfand = 1.0
				o.nimm_schaden(100.0)
				var ohne := 1000.0 - o.leben
				o.pfand = float(pd["aufschlag"])
				o.nimm_schaden(100.0)
				spiel.schadensquelle = ""
				merk["abzug"] = (1000.0 - o.leben - ohne) / maxf(0.01, ohne)
				kit.jetons = 0
				o.leben = 5.0
				o.nimm_schaden(100.0)
			if merk.has("los") and not merk.has("fertig") and sek() >= 1.7:
				merk["fertig"] = true
				pruefe(absf(float(merk["abzug"]) - float(pd["aufschlag"])) < 0.01, "Pfändung: ×%.2f auch von Türmen" % float(merk["abzug"]))
				pruefe(zaehler("gepfaendet") == int(merk["gp"]) + 1, "Gepfändeter gefallen, gezählt")
				pruefe(kit.jetons >= int(pd["jetons"]), "Gepfändeter: +%d Jetons (%d)" % [int(pd["jetons"]), kit.jetons])
			if merk.has("fertig") and sek() >= 1.2 + float(pd["sek"]) + 0.3:
				pruefe(kit.zauber.misch.pfaendungen.is_empty(), "Siegel nach %s s weg" % str(pd["sek"]))
				pruefe(g.pfand == 1.0, "nach dem Siegel kein Aufschlag mehr")
				springe(32)
		32:
			# Spiegelkabinett: drei Silhouetten; die Spiegel stehen bis zur nächsten großen Bereitschaft + 4 s
			if bilder == 3:
				_stelle()
				g.position = ego._fuss2d() + Vector2(0.0, 3.0 * Werte.ZELLE)
				var sil := _silhouette(4.0)
				merk["sil"] = sil
				_zaubere("VVV")
			if bilder > 3 and sek() >= 1.0 and not merk.has("los"):
				merk["los"] = true
				var sil: PaulSilhouette = merk["sil"]
				var spiegel := kit.silhouetten.filter(func(s: PaulSilhouette) -> bool: return s.spiegel)
				pruefe(kit.silhouetten.size() == 3 and spiegel.size() == 2, "Spiegelkabinett: drei Silhouetten (%d)" % kit.silhouetten.size())
				var abst := 0.0
				for s: PaulSilhouette in spiegel:
					abst += s.fuss2d.distance_to(sil.fuss2d) / Werte.ZELLE / 2.0
				pruefe(absf(abst - 2.0) < 0.3, "Spiegel 2 Felder neben der echten (%.2f)" % abst)
				var soll := float(kit.zauber.abkling_von(3)[0]) + float(Werte.PAUL_EGO["spiegel"]["plus"])
				pruefe(not spiegel.is_empty() and absf((spiegel[0] as PaulSilhouette).rest_sek - soll) < 0.2, "Spiegel stehen bis zur großen Bereitschaft + 4 s (%.1f / %.1f)" % [(spiegel[0] as PaulSilhouette).rest_sek if not spiegel.is_empty() else -1.0, soll])
				for sp: PaulSilhouette in spiegel:
					sp.rest_sek = 0.3
				sil.setze(sil.position, 8.0)
			if merk.has("los") and sek() >= 1.8:
				pruefe(kit.silhouetten.size() == 1 and not kit.silhouetten[0].spiegel, "Spiegel abgelaufen weg, die echte bleibt")
				weiter()
		33:
			# QVX Jackpot: Goldregen, Glücksbombe und Bannkreis klein am Ziel, dazu der Ringregen – jeder Ring einmal
			_ziele_boden(ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0))
			if bilder == 3:
				_keine_silhouette()
				kit.zauber.beenden()
				merk["ringe"] = kit.f().ringe.duplicate()
				kit.f().ringe.assign(["markierung", "durchschuss"])
				g.position = ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0)
				g.markiert = 0.0
				merk["rr"] = kit.zauber.misch.ringregen_n
				merk["jps"] = zaehler("jackpots")
				_zaubere("QVX")
			if bilder > 3 and sek() >= 0.9 and not merk.has("los"):
				merk["los"] = true
				var klein_ok := false
				for rg: Dictionary in kit.zauber.regen:
					if str(rg["quelle"]) == "jackpot" and not bool(rg["echo"]):
						klein_ok = absf(float(rg["r"]) / Werte.ZELLE - float(Werte.PAUL_EGO["jackpot"]["regen_radius"])) < 0.01
				pruefe(klein_ok, "Jackpot: kleiner Goldregen")
				pruefe(not kit.zauber.kreise.is_empty(), "Jackpot: kleiner Bannkreis")
				pruefe(kit.zauber.misch.ringregen_liste.size() == 1, "Ringregen kreist")
				pruefe(zaehler("jackpots") == int(merk["jps"]) + 1, "Jackpot gezählt")
			if merk.has("los") and sek() >= 3.9:
				pruefe(kit.zauber.misch.ringregen_n == int(merk["rr"]) + 2, "Ringregen: jeder der 2 Ringe wirkt einmal (%d)" % (kit.zauber.misch.ringregen_n - int(merk["rr"])))
				pruefe(g.markiert > 0.0, "Markierungsring hat gewirkt")
				kit.f().ringe.assign(merk["ringe"])
				springe(54)
		54:
			# QQX Zahltag: Aura um Paul trifft und bringt Jetons
			if bilder == 3:
				_stelle()
				_keine_silhouette()
				kit.zauber.beenden()
				g.position = ego._fuss2d() + Vector2(1.5 * Werte.ZELLE, 0.0)
				merk["zt"] = quelle("zahltag")
				kit.jetons = 0
				_zaubere("QQX")
				pruefe(kit.zauber._spell == "zahltag", "QQX: Zahltag")
			if bilder > 3 and sek() >= 2.4:
				pruefe(quelle("zahltag") > float(merk["zt"]) and not kit.zauber.gross.auren.is_empty(), "Zahltag: Aura trifft")
				pruefe(kit.jetons >= 1, "Zahltag: Jetons (%d)" % kit.jetons)
				kit.zauber.gross.beenden()
				weiter()
		55:
			# QXX Kurssturz: Linie durch alles, markiert
			if bilder == 3:
				g.position = ego._fuss2d() + Vector2(4.0 * Werte.ZELLE, 0.0)
				g.markiert = 0.0
				merk["ks"] = quelle("kurssturz")
			if bilder >= 3:
				_ziele(g)
			if bilder == 5:
				_zaubere("QXX")
			if bilder > 5 and sek() >= 1.2:
				pruefe(quelle("kurssturz") > float(merk["ks"]), "Kurssturz trifft")
				pruefe(g.markiert > 0.0, "Kurssturz: verwundbar (markiert)")
				weiter()
		56:
			# VXX Sturmlauf: 2 s lang dashen Paul und die Silhouette abwechselnd durch Gegner
			if bilder == 3:
				_stelle()
				g.position = ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0)
				_silhouette(2.0)
				merk["sl"] = quelle("sturmlauf")
				merk["d"] = kit.zauber.gross.sturm_dashs
				merk["von"] = ego._fuss2d()
				_zaubere("VXX")
				pruefe(kit.zauber._spell == "sturmlauf", "VXX: Sturmlauf")
			if bilder > 3 and sek() >= 3.0:
				pruefe(kit.zauber.gross.sturm_dashs - int(merk["d"]) >= 3, "Sturmlauf: mehrere Dashs (%d)" % (kit.zauber.gross.sturm_dashs - int(merk["d"])))
				pruefe(quelle("sturmlauf") > float(merk["sl"]), "Sturmlauf trifft")
				pruefe(ego._fuss2d().distance_to(merk["von"]) > Werte.ZELLE, "Sturmlauf: Paul ist gedasht")
				pruefe(not kit.zauber.gross.sturm_laeuft(), "Sturmlauf nach 2 s vorbei")
				weiter()
		57:
			# VVX Echo-Sturm: jede Silhouette wiederholt den letzten mittleren Zauber (Bannkreis)
			if bilder == 3:
				_stelle()
				_keine_silhouette()
				kit.zauber.beenden()
				kit.silhouette_setzen(ego._zu3d(ego._fuss2d() + Vector2(2.0 * Werte.ZELLE, 2.0 * Werte.ZELLE), 0.0), 8.0)
				kit.silhouette_setzen(ego._zu3d(ego._fuss2d() + Vector2(2.0 * Werte.ZELLE, -2.0 * Werte.ZELLE), 0.0), 8.0)
				kit.zauber.letzt_mittel = "bannkreis"
				merk["ec"] = kit.zauber.gross.echo_zahl
				_ziele_boden(ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0))
				_zaubere("VVX")
			if bilder > 3 and sek() >= 1.2:
				pruefe(kit.zauber.gross.echo_zahl - int(merk["ec"]) == 2, "Echo-Sturm: zwei Silhouetten wiederholen (%d)" % (kit.zauber.gross.echo_zahl - int(merk["ec"])))
				var an_sil := 0
				for k: Dictionary in kit.zauber.kreise:
					for sil: PaulSilhouette in kit.silhouetten:
						if (k["p"] as Vector2).distance_to(sil.fuss2d) < 4.0 and not bool(k["echo"]):
							an_sil += 1
				pruefe(an_sil >= 2, "Echo-Sturm: Bannkreis an jeder Silhouette (%d)" % an_sil)
				_keine_silhouette()
				kit.zauber.beenden()
				springe(35)
		35:
			# Kontakt: Dash durch eine Bombe stößt sie in Dash-Richtung, doppelt so schnell
			if bilder == 3:
				_stelle()
				_keine_silhouette()
				kit.zauber.beenden()
				g.position = ego._fuss2d() + Vector2(0.0, 3.0 * Werte.ZELLE)
				var b := kit.zauber.geschoss("bombe", ego._fuss2d() + Vector2(1.5 * Werte.ZELLE, 0.0), Vector2(0, 1), 0.1, 20.0, 1.0, false, PaulZauber.bild("bombe"), 0.4)
				b["p"] = ego._fuss2d() + Vector2(1.5 * Werte.ZELLE, 0.0)
				merk["bombe"] = b
				merk["kontakte"] = zaehler("kontakte")
				kit._dash_rest = 0.0
				taste("rechts", true)
			if bilder > 3 and not merk.has("los") and sek() >= 0.95:
				merk["los"] = true
				taste("rechts", false)
			if merk.has("los") and sek() >= 1.5:
				var b: Dictionary = merk["bombe"]
				pruefe((b["r"] as Vector2).dot(Vector2(1, 0)) > 0.95, "Kontakt: Bombe fliegt in Dash-Richtung %s" % str(b["r"]))
				pruefe(absf(float(b["tempo"]) - 0.2) < 0.001, "Kontakt: doppelt so schnell (%.2f)" % float(b["tempo"]))
				pruefe(zaehler("kontakte") == int(merk["kontakte"]) + 1, "Kontakt gezählt")
				weiter()
		36:
			# Kontakt: Blink durch eine Bombe legt eine Kopie (70 %) an die neue Silhouette
			if bilder == 3:
				_stelle()
				_keine_silhouette()
				kit.zauber.beenden()
				var b := kit.zauber.geschoss("bombe", ego._fuss2d(), Vector2(0, 1), 0.1, 20.0, 1.0, false, PaulZauber.bild("bombe"), 0.4)
				b["p"] = ego._fuss2d() + Vector2(1.5 * Werte.ZELLE, 0.0)
				kit._blink_rest = 0.0
				ego._lauf = Vector2.ZERO
				tippe("shift")
				var sil := kit.haupt()
				var kopie: Dictionary = {}
				for x: Dictionary in kit.zauber.bomben:
					if bool(x.get("kopie", false)) and x != b:
						kopie = x
				pruefe(kit.zauber.bomben.size() == 2 and not kopie.is_empty(), "Blink durch die Bombe: Kopie (%d Bomben)" % kit.zauber.bomben.size())
				pruefe(not kopie.is_empty() and sil != null and (kopie["p"] as Vector2).distance_to(sil.fuss2d) < 4.0, "Kopie an der neuen Silhouette")
				pruefe(not kopie.is_empty() and absf(float(kopie["staerke"]) - 0.7) < 0.01, "Kopie mit 70 %")
			if bilder > 3 and sek() >= 0.3:
				var bericht: Dictionary = kit.f().sieg_bericht(spiel, 100.0)
				pruefe((bericht.get("kombis", []) as Array).size() == 3, "Siegbild: drei Lieblings-Kombos %s" % str(bericht.get("kombis", [])))
				pruefe(zaehler("jetons_gesamt") > 0, "Jetons gesamt gezählt (%d)" % zaehler("jetons_gesamt"))
				kit.f().zaehler["jetons_gesamt"] = 150
				var t := str(kit.f().sieg_bericht(spiel, 100.0)["titel"])
				pruefe(t in ["Illusionist", "Hochstapler", "Zocker", "Taschendieb"], "Spielstil-Titel %s" % t)
				kit.zauber.beenden()
				springe(10)
		10:
			# Münzsprung: höchster Punkt knapp über der Wallkrone
			if bilder == 3:
				_stelle()
				merk["max"] = 0.0
				tippe("leertaste")
			if bilder > 3 and not merk.has("sprung2") and sek() >= 0.2:
				merk["sprung2"] = true
				tippe("leertaste")
				pruefe(ego._doppelt_genutzt, "Münzsprung ausgelöst")
			if bilder > 3:
				merk["max"] = maxf(float(merk["max"]), ego.hoehe)
			if merk.has("sprung2") and sek() >= 1.6:
				var hoch := float(merk["max"])
				pruefe(hoch > EgoModus.WAND_HOCH and hoch < EgoModus.WAND_HOCH + 0.25, "Münzsprung bis %.2f (Wallkrone %.1f)" % [hoch, EgoModus.WAND_HOCH])
				weiter()
		11:
			# Goldene Munition und Heldwechsel
			spiel.budget = 500
			pruefe(is_equal_approx(kit.gold_vorschau(), 1.0 + 10.0 * Werte.PAUL_GOLD_JE), "Goldene Munition aus 500 Gold: %.2f" % kit.gold_vorschau())
			kit.neue_runde()
			var s0 := kit.muenz_schaden()
			pruefe(is_equal_approx(s0, float(Werte.PAUL_EGO["muenze"]["schaden"]) * kit.f().schaden_faktor() * float(kit.ring_wert(kit.ring(), "schaden", 1.0)) * kit.gold_faktor), "Münzschaden mit Goldener Munition %.1f" % s0)
			var wz: Dictionary = kit.werte_zeilen()
			pruefe((wz["zusatz"] as Array).size() == 4, "Werte-Fenster: Münze, Zauber, Jetons, Goldene Munition")
			ego.wechsle_anfuehrer("sonde7")
			pruefe(ego.kit is EgoSonde and not ego.schulter_an(), "Wechsel zu Sonde 7: Ego-Sicht")
			ego.wechsle_anfuehrer("paul")
			pruefe(ego.kit is EgoPaul and ego.schulter_an(), "Zurück zu Paul: Third-Person")
			_uebungsgelaende_pruefen()
			kit = ego.kit
			springe(40)
		40, 41, 42, 43, 44, 45, 46, 47:
			_gacha_schritt()
		12, 13:
			# Zielvorschau und Zaubername – 12 von hinten, 13 in der Ego-Sicht
			_vorschau_schritt(schritt == 13)


const VORSCHAU_RADIUS := {"goldregen": ["goldregen", "radius"], "bannkreis": ["bannkreis", "radius"],
	"schmiergeld": ["schmiergeld", "radius"], "pfaendung": ["pfaendung", "radius"], "jackpot": ["jackpot", "kreis_radius"],
	"falschgeld": ["falschgeld", "knall_radius"], "inflation": ["", ""], "zaubertrick": ["", ""], "spiegel": ["", ""],
	"muenzfaecher": ["muenzfaecher", "weite"], "wuerfelwurf": ["wuerfelwurf", "breite"], "geldwirbel": ["geldwirbel", "breite"],
	"doppelgaenger": ["", ""], "schnellfeuer": ["", ""], "gluecksbombe": ["", ""], "zahltag": ["zahltag", "radius"],
	"kurssturz": ["kurssturz", "breite"], "sturmlauf": ["sturmlauf", "weite"], "echosturm": ["", ""]}


func _slots(k: String) -> void:
	kit.zauber.slots.clear()
	for e in k:
		kit.zauber.slots.append(e)
	kit.zauber._ab.fill(0.0)


func _vorschau_schritt(ego_sicht: bool) -> void:
	var v := kit.vorschau
	var art := "Ego" if ego_sicht else "Schulter"
	var teil := int(merk.get("teil", 0))
	if merk.has("ziel"):
		if merk["ziel"] is Vector2:
			_ziele_boden(merk["ziel"])
		else:
			ego.gier = -PI / 2.0
			ego.nick = 0.6   # in den Himmel
	if teil > 0 and sek() < 0.4:
		return   # die Kamera folgt dem Blick (von hinten weich)
	match teil:
		0:
			ego.schulter.setze(not ego_sicht)
			_keine_silhouette()
			kit.zauber.beenden()
			_stelle()
			pruefe(ego.schulter_an() != ego_sicht, "%s: Perspektive gesetzt" % art)
			for k: String in PaulZauber.KOMBI:
				_slots(k)
				var spell: String = PaulZauber.KOMBI[k]
				var d := v.daten()
				var soll := 0.0
				if spell == "gluecksbombe":
					soll = float((Werte.PAUL_EGO["gluecksbombe"]["stufen"] as Array)[1][3])
				elif str(VORSCHAU_RADIUS[spell][0]) != "":
					soll = float(Werte.PAUL_EGO[VORSCHAU_RADIUS[spell][0]][VORSCHAU_RADIUS[spell][1]])
				elif spell == "inflation":
					soll = PaulVorschau.KETTE_ZIEL
				elif spell == "schnellfeuer" or spell == "echosturm":
					soll = 0.7
				pruefe(not d.is_empty() and absf(float(d["radius"]) - soll * Werte.ZELLE) < 0.01, "%s: Vorschau %s Radius %.1f = %.1f Felder" % [art, k, float(d.get("radius", -1.0)) / Werte.ZELLE, soll])
				pruefe(v.name_text() == "%s · %s" % [k, tr(str(PaulZauber.SPELL_NAME[spell]))], "%s: Name %s" % [art, v.name_text()])
			_slots("VVV")
			pruefe((v.daten()["umrisse"] as Array).size() == 2, "%s: Spiegelkabinett zeigt zwei Umrisse" % art)
			_slots("XX")
			pruefe((v.daten()["bahn"] as Array).size() >= 2, "%s: Glücksbombe zeigt eine Flugbahn" % art)
			pruefe(str(kit.leiste_info("zauber")[1]) == tr("Glücksbombe"), "%s: Name über [R] in der Leiste" % art)
			merk["ziel"] = "himmel"
			_teil(1)
		1:
			_slots("QQQ")
			pruefe(bool(v.daten()["weit"]), "%s: außer Reichweite rot" % art)
			merk["ziel"] = ego._fuss2d() + Vector2(4.0 * Werte.ZELLE, 0.0)
			_teil(2)
		2:
			merk["mitte"] = v.daten()["mitte"]
			pruefe(v.bereit() and not bool(v.daten()["weit"]), "%s: bereit, in Reichweite" % art)
			_zielmodus_pruefen(art)
			merk["regen"] = kit.zauber.regen.size()
			tippe("R")
			pruefe(kit.zielt and v.boden_an(), "%s: [R] öffnet den Zielmodus, Vorschau am Boden" % art)
			pruefe(str(kit.leiste_info("zauber")[1]) == tr("zielen") and bool(kit.leiste_info("zauber")[2]), "%s: R-Feld zeigt „zielen“" % art)
			tippe("links")
			pruefe(not kit.zielt and kit.zauber.zaubert() and kit._muenzen.is_empty() and not kit._links, "%s: Linksklick zaubert (keine Münze)" % art)
			merk["ziel"] = ego._fuss2d() + Vector2(0.0, 3.0 * Werte.ZELLE)   # wegschauen: der Zauber bleibt am bestätigten Ort
			_teil(3)
		3:
			pruefe(not v.bereit() and v.gross_an(), "%s: beim Zaubern keine Vorschau, großer Name" % art)
			if ego_sicht:
				var gr := ego._bild.get_viewport_rect().size
				pruefe(kit.zauber.walzen_anker(gr).y < gr.y * 0.35, "Ego: Walzen oben mittig")
				var oben := kit.zauber._cast < PaulHaende.KOFFER_OBEN_SEK - PaulHaende.HEBEN or not Werte.HL_ZAUBERPOSEN   # Zauberposen: nach 0,4 s wieder unten
				pruefe(kit.haende.koffer_auf() > 0.5 if oben else kit.haende.koffer_auf() < 0.5, "Ego: Koffer hebt sich ins Bild, höchstens 0,4 s (%.2f bei %.2f s)" % [kit.haende.koffer_auf(), kit.zauber._cast])
			_teil(4)
		4:
			if kit.zauber.regen.size() > int(merk["regen"]):
				var p: Vector2 = kit.zauber.regen[-1]["p"]
				pruefe(p.distance_to(merk["mitte"]) < 0.15 * Werte.ZELLE, "%s: Goldregen landet am bestätigten Ort, nicht am neuen Blick (%.1f px daneben)" % [art, p.distance_to(merk["mitte"])])
				var sil := _silhouette(3.0)
				kit.zauber.beenden()
				merk["ziel"] = sil.fuss2d
				_teil(5)
			elif sek() > 3.0:
				pruefe(false, "%s: Goldregen wirkt nicht" % art)
				ende()
		5:
			_slots("QQQ")
			var d := v.daten()
			var sil := kit.haupt()
			merk["mitte"] = d["mitte"]
			pruefe((d["relais"] as Vector2).x != INF and (d["mitte"] as Vector2).distance_to(sil.fuss2d) > 2.0 * Werte.ZELLE, "%s: Relais versetzt den Wirkort (%.1f Felder)" % [art, (d["mitte"] as Vector2).distance_to(sil.fuss2d) / Werte.ZELLE])
			merk["regen"] = kit.zauber.regen.size()
			_r_zaubern()
			_teil(6)
		6:
			if kit.zauber.regen.size() <= int(merk["regen"]) and not v.daten().is_empty():
				merk["mitte"] = v.daten()["mitte"]
			if kit.zauber.regen.size() > int(merk["regen"]):
				var p: Vector2 = kit.zauber.regen[int(merk["regen"])]["p"]
				pruefe(p.distance_to(merk["mitte"]) < 0.15 * Werte.ZELLE, "%s: Relais-Goldregen landet in der Vorschau" % art)
				_keine_silhouette()
				kit.zauber.beenden()
				kit._takt = 0.0
				kit._muenzen.clear()
				merk["ziel"] = ego._fuss2d() + Vector2(4.0 * Werte.ZELLE, 0.0)
				taste("links", true)
				_teil(7)
			elif sek() > 3.0:
				pruefe(false, "%s: Relais-Goldregen wirkt nicht" % art)
				ende()
		7:
			if not kit._muenzen.is_empty():
				taste("links", false)
				var von: Vector3 = kit._muenzen[0]["spur"]
				var kam := ego.hd.kamera
				if ego_sicht:
					var s := kam.unproject_position(von)
					var gr := ego._bild.get_viewport_rect().size
					pruefe(von.distance_to(kam.global_position) < 1.0 and s.x > gr.x * 0.5 and s.y > gr.y * 0.5, "Ego: Münze startet an der Hand rechts unten (%.0f, %.0f)" % [s.x, s.y])
				else:
					pruefe(von.distance_to(ego._fuss3d()) < 1.5, "Schulter: Münze startet an Pauls Hand")
				for m: Dictionary in kit._muenzen:
					(m["knoten"] as Node).queue_free()
				kit._muenzen.clear()
				if ego_sicht:
					ego.schulter.setze(true)
					ende()
				else:
					for k: String in ["teil", "koffer", "ziel"]:
						merk.erase(k)
					weiter()
			elif sek() > 3.0:
				pruefe(false, "%s: keine Münze (takt %.2f, links %s, zaubert %s, frei %s)" % [art, kit._takt, kit._links, kit.zauber.zaubert(), ego._frei()])
				ende()


## Zielmodus: Gründe ohne Zielen, Rechtsklick und Esc brechen ohne Abklingzeit ab, Slots im Zielmodus ändern,
## Symbol über [R] folgt den Slots. Danach liegen wieder QQQ, Zielmodus zu.
func _zielmodus_pruefen(art: String) -> void:
	var v := kit.vorschau
	pruefe(not kit.zielt and not v.boden_an(), "%s: ohne Zielmodus keine Vorschau am Boden" % art)
	pruefe(v.name_text() != "", "%s: Name über dem Fadenkreuz" % art)
	pruefe(kit.leiste_symbol("zauber") == "goldregen" and PaulSymbole.hat("goldregen"), "%s: Symbol über [R] Goldregen" % art)
	kit.zauber.slots.clear()
	tippe("R")
	pruefe(not kit.zielt and kit.zauber.warum_nicht() == tr("Erst ein Element wählen ([Q], [X], [V]).") and kit.leiste_symbol("zauber") == "koffer" and PaulSymbole.hat("koffer"), "%s: keine Slots – kein Zielmodus, Koffer über [R]" % art)
	_slots("QQQ")
	kit.zauber.abkling = 2.4
	tippe("R")
	pruefe(not kit.zielt and kit.zauber.warum_nicht() == tr("Abklingzeit %d s") % 3, "%s: Abklingzeit – kein Zielmodus" % art)
	kit.zauber.abkling = 0.0
	tippe("R")
	pruefe(kit.zielt, "%s: [R] öffnet den Zielmodus" % art)
	tippe("rechts")
	pruefe(not kit.zielt and kit.zauber.abkling <= 0.0 and not kit.zauber.zaubert() and kit._dash_laden < 0.0, "%s: Rechtsklick bricht ab – keine Abklingzeit, kein Dash" % art)
	tippe("R")
	pruefe(kit.esc() and not kit.zielt and kit.zauber.abkling <= 0.0, "%s: Esc bricht ab" % art)
	_slots("QQ")
	tippe("R")
	kit.jetons = 0
	tippe("V")
	pruefe(kit.zielt and kit.zauber.kombi() == "QQV" and v.name_text().ends_with(tr("Schmiergeld")) and kit.leiste_symbol("zauber") == "schmiergeld", "%s: V im Zielmodus – Name und Symbol folgen (%s)" % [art, v.name_text()])
	pruefe(kit.zielt and kit.zauber.warum_nicht() == "", "%s: Schmiergeld ohne Jetons wirkbar – kein Grund" % art)
	kit.ziel_abbrechen()
	_slots("QQQ")


## Übungsgelände: Paul-Knopf (vierter Held, passt in die Tafel) wechselt den Helden, Paul hat eigene Kapitel.
func _uebungsgelaende_pruefen() -> void:
	pruefe(BrakkHilfe.HELDEN == ["brakk", "sonde7", "irrtuermer", "paul"] and 178.0 + 66.0 * BrakkHilfe.HELDEN.size() - 4.0 <= BrakkHilfe.GROESSE.x - 14.0, "Übungsgelände: vier Held-Knöpfe passen in die Tafel")
	BrakkHilfe.oeffne(spiel)
	var h: BrakkHilfe = ego.hilfe
	h._held("sonde7")
	pruefe(ego.kit is EgoSonde, "Übungsgelände: Knopf Sonde 7")
	h._held("paul")
	pruefe(ego.kit is EgoPaul and ego.schulter_an(), "Übungsgelände: Knopf Paul – Paul, gespeicherte Perspektive (Schulter)")
	var namen: Array = h._liste.map(func(k: Dictionary) -> String: return str(k["name"]))
	for n: String in ["Steuerung", "Zaubern", "Spielautomat", "Jetons", "Silhouette", "Dash"]:
		pruefe(namen.has(tr(n)), "Übungsgelände: Paul-Kapitel %s" % n)
	pruefe(not namen.has(tr("Befehl 24")) and not namen.has(tr("Bewegung")), "Übungsgelände: keine Brakk-Kapitel bei Paul")
	var touch: Array = BrakkHilfe.kapitel_liste(false, true, "paul")
	pruefe(str(touch[0]["text"]).begins_with("Paul wirft"), "Übungsgelände: Paul-Kapitel am Handy")
	h.schliessen()


func _teil(n: int) -> void:
	merk["teil"] = n
	t0 = Time.get_ticks_msec()


# ------------------------------------------------------------------ Jetons, Gacha-Automat, Tränke

## 40 Jetons ohne Limit, Verlust bei Tod und Lebensverlust · 41 Automat (Bauphase, Nähe, Stufen, Ziehen, Gewichte) ·
## 42 Wirkung der sechs einfachen Tränke · 43 Ablauf nach der nächsten Welle · 44 Glückstrunk · 45/46 Granatwerfer ·
## 47 Runen, Gegenstände und Leihwaffen.
func _gacha_schritt() -> void:
	var tr_ := kit.traenke
	var ga := kit.gacha
	match schritt:
		40:
			kit.jetons = 0
			kit.jeton(100)
			pruefe(kit.jetons == 100, "Jetons ohne Limit (%d)" % kit.jetons)
			pruefe(str((kit.werte_zeilen()["zusatz"] as Array)[2][0]) == tr("Jetons %d") % 100, "Werte-Fenster: „Jetons 100“ ohne Obergrenze")
			kit.jetons = 50
			kit.gefallen()
			pruefe(kit.jetons == 35, "Tod: −30 %% (50 → %d)" % kit.jetons)
			kit.jetons = 2
			kit.gefallen()
			pruefe(kit.jetons == 1, "Tod: mindestens 1 Jeton weg (2 → %d)" % kit.jetons)
			kit.jetons = 0
			kit.gefallen()
			pruefe(kit.jetons == 0, "Tod ohne Jetons: bleibt 0")
			kit.jetons = 50
			var leben_vor: int = spiel.leben
			spiel.leben = 20
			var opfer := _gegner_vor(4.0)
			spiel.gegner_am_ziel(opfer)
			pruefe(spiel.leben == 19 and kit.jetons == 45, "Lebensverlust: −10 %% Jetons (50 → %d, Leben %d)" % [kit.jetons, spiel.leben])
			pruefe(Time.get_ticks_msec() - kit._verlust_ms < 500 and kit._verlust_n == 5, "Einblendung „−5 Jetons“ am Zähler")
			spiel.leben = leben_vor
			weiter()
		41:
			if bilder == 2:
				spiel.phase = 0
			if bilder < 5:
				return
			pruefe(ga.da(), "Gacha-Automat steht an der Basis")
			if not ga.da():
				springe(42)
				return
			var basis: Vector2 = karte.mitte(karte.basis)
			var abst := ga.ort.distance_to(basis) / Werte.ZELLE
			pruefe(abst > 1.2 and abst < 1.8 and not karte.pfad.has(karte.zelle_bei(ga.ort)), "Automat %.1f Felder neben dem Terminal, nicht auf dem Weg" % abst)
			pruefe(ga.knoten.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y and ga.knoten.texture != null, "Automat als aufrechtes Bild")
			ego._setze_fuss(ga.ort + Vector2(4.0 * Werte.ZELLE, 0.0))
			pruefe(not ga.nah(), "Automat: weit weg – nicht bedienbar")
			ego._setze_fuss(ga.ort + (ga.ort - basis).normalized() * 0.6 * Werte.ZELLE)
			pruefe(ga.nah() and ga.vor_terminal() and ego.ringwerk._am_terminal(), "Automat: nah und näher als das Terminal")
			pruefe(kit.hinweis().contains(tr("Gacha-Automat")), "Hinweis „[F] Gacha-Automat“ (%s)" % kit.hinweis())
			spiel.phase = 1
			pruefe(not ga.nah(), "Automat: in der Welle nicht bedienbar")
			spiel.phase = 0
			ego.ringwerk.am_terminal_f()
			pruefe(ga.offen and ego._terminal != null and ego._terminal.visible, "[F] öffnet die Gacha-Tafel")
			ego.ringwerk._terminal_zu()
			pruefe(not ga.offen and not ego._terminal.visible, "Gacha-Tafel schließt")
			var st: Array = [ga.stufe_fuer(4), ga.stufe_fuer(5), ga.stufe_fuer(14), ga.stufe_fuer(15), ga.stufe_fuer(30), ga.stufe_fuer(59), ga.stufe_fuer(60), ga.stufe_fuer(500)]
			pruefe(st == [0, 1, 1, 2, 3, 3, 4, 4], "Stufen I ab 5, II ab 15, III ab 30, IV ab 60: %s" % str(st))
			tr_.aktiv.clear()
			kit.jetons = 20
			ga.einsatz = 5
			ga.mehr()
			ga.mehr()
			pruefe(ga.einsatz == 15, "Einsatz +5 +5 = 15")
			pruefe(ga.ziehen() and kit.jetons == 5 and int(ga.ergebnis["stufe"]) == 2 and (tr_.stufe(str(ga.ergebnis["id"])) == 2 or str(tr_.beute.beutel[-1]["id"]) == str(ga.ergebnis["id"])), "Ziehen: 15 Jetons, Stufe II, %s" % str(ga.ergebnis))
			ga._zug = -1.0
			pruefe(ga.ziehen() and kit.jetons == 0 and tr_.aktiv.size() + tr_.beute.beutel.size() >= 1, "zweiter Zug in derselben Bauphase")
			tr_.beute.beutel.clear()
			ga._zug = -1.0
			pruefe(not ga.ziehen(), "ohne 5 Jetons kein Zug")
			kit.jetons = 47
			ga.alles()
			pruefe(ga.einsatz == 47 and ga.stufe_fuer(ga.einsatz) == 3, "„Alles“: 47 Jetons, Stufe III")
			tr_.rng.seed = 7
			var n1 := 0
			var n3 := 0
			var selten: Array = tr_.w()["selten"]
			var bereiche := {}
			for i in 4000:
				var id1 := tr_.ziehe(1)
				n1 += 1 if id1 in selten else 0
				n3 += 1 if tr_.ziehe(3) in selten else 0
				var b := str(tr_.w()["bereich"][(tr_.w()["reihe"] as Array).find(id1)])
				bereiche[b] = int(bereiche.get(b, 0)) + 1
			pruefe(absf(n1 / 4000.0 - 0.15) < 0.03 and absf(n3 / 4000.0 - 0.25) < 0.03, "Gewichte: selten %.1f %% (I), %.1f %% (III)" % [n1 / 40.0, n3 / 40.0])
			var alle_da := bereiche.size() == 6
			for b: String in bereiche:
				alle_da = alle_da and absf(int(bereiche[b]) / 4000.0 - 1.0 / 6.0) < 0.04
			pruefe(alle_da, "jeder Bereich etwa ein Sechstel: %s" % str(bereiche))
			var gw := 0.0
			for x: Variant in tr_.w()["gewicht"]:
				gw += float(x)
			pruefe(is_equal_approx(gw, 100.0) and (tr_.w()["art"] as Array).size() == (tr_.w()["reihe"] as Array).size(), "Gewichte ergeben 100 %%, jede Beute hat eine Art")
			tr_.aktiv.clear()
			_stelle()
			weiter()
		42:
			tr_.aktiv.clear()
			var t0_ := kit.takt_sek()
			var s0 := kit.muenz_schaden()
			var v0 := kit.tempo_faktor()
			_slots("QQQ")
			var r0 := float(kit.vorschau.daten()["radius"])
			tr_.gib("tempo", 4)
			tr_.gib("kraft", 3)
			tr_.gib("sprint", 2)
			tr_.gib("weite", 2)
			tr_.gib("kuehl", 4)
			pruefe(is_equal_approx(kit.takt_sek(), t0_ / 1.5), "Tempotrank IV: Wurftakt /1,5")
			pruefe(is_equal_approx(kit.muenz_schaden(), s0 * 1.4), "Krafttrank III: Münzschaden ×1,4")
			pruefe(is_equal_approx(kit.tempo_faktor(), v0 * 1.15), "Sprinttrank II: Lauftempo ×1,15")
			pruefe(is_equal_approx(float(kit.vorschau.daten()["radius"]), r0 * 1.25), "Weitentrank II: Vorschau-Kreis ×1,25")
			var st0 := kit.zauber._staerke(false)
			pruefe(is_equal_approx(st0, kit.f().schaden_faktor() * kit.gold_faktor * 1.4), "Krafttrank: Zauberstärke ×1,4")
			kit._blink_rest = 0.0
			kit.blink()
			pruefe(is_equal_approx(kit._blink_rest, float(Werte.PAUL_EGO["blink"]["abkling"]) * 0.65), "Kühltrank IV: Blink-Abklingzeit −35 %% (%.2f)" % kit._blink_rest)
			kit._blink_rest = 0.0
			tr_.gib("kasino", 4)
			kit.zauber.weiter(0.0)
			var jp4 := 0
			for k in 4000:
				var aus4 := kit.zauber.rolle_walzen("Q", kit.zauber.jackpot_chance(1, "Q"))
				jp4 += 1 if aus4.count("Q") == 3 else 0
			var soll4 := minf(float(Werte.PAUL_EGO["traenke"]["jackpot_max"]), float(Werte.PAUL_EGO["zauber"]["chance"][0]) * 2.0)
			pruefe(absf(float(jp4) / 4000.0 - soll4) < 0.03, "Kasinotrank IV: Jackpot-Chance ×2 (%.3f)" % (float(jp4) / 4000.0))
			kit.jetons = 10
			kit.gefallen()
			pruefe(tr_.aktiv.size() == 6, "Tod: Tränke bleiben")
			weiter()
		43:
			# Ablauf: in der Bauphase gezogen, wirkt die nächste Welle, endet mit ihr; gleicher Trank → höhere Stufe, neu
			if bilder == 2:
				tr_.aktiv.clear()
				tr_.gib("tempo", 3)
				tr_.gib("tempo", 1)
				pruefe(tr_.stufe("tempo") == 3, "gleicher Trank: höhere Stufe gilt")
				spiel.phase = 1
			if bilder == 6:
				pruefe(tr_.stufe("tempo") == 3 and bool(tr_.aktiv["tempo"]["lief"]), "Trank wirkt in der Welle")
				spiel.phase = 0
			if bilder == 10:
				pruefe(tr_.aktiv.is_empty(), "Wellenende: Tränke aufgebraucht (%s)" % str(tr_.aktiv.keys()))
				tr_.gib("kraft", 1)
				spiel.phase = 1
			if bilder == 14:
				tr_.gib("kraft", 2)
				pruefe(tr_.stufe("kraft") == 2 and not bool(tr_.aktiv["kraft"]["lief"]), "gleicher Trank in der Welle: Dauer neu")
				spiel.phase = 0
			if bilder == 18:
				pruefe(tr_.stufe("kraft") == 2, "neu gezogener Trank hält bis zum Ende der nächsten Welle")
				tr_.aktiv.clear()
				weiter()
		44:
			# Glückstrunk IV: drei Wiederholungen am fernen Gegner, nicht am Zielpunkt
			if bilder == 3:
				_stelle()
				_keine_silhouette()
				kit.zauber.beenden()
				for e: Gegner in spiel.gegner.duplicate():
					if is_instance_valid(e):
						e.queue_free()
				spiel.gegner.clear()
				merk["fern"] = _gegner_vor(0.0)
				(merk["fern"] as Gegner).position = ego._fuss2d() + Vector2(0.0, 5.0 * Werte.ZELLE)
				tr_.gib("glueck", 4)
				merk["gz"] = tr_.glueck_zahl
				tr_.glueck_orte.clear()
				merk["ziel"] = ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0)
			if bilder >= 3 and bilder < 6:
				_ziele_boden(merk["ziel"])
			if bilder == 6:
				_zaubere("QQQ")
			if bilder > 6 and sek() >= 3.5:
				var fern: Gegner = merk["fern"]
				pruefe(tr_.glueck_zahl - int(merk["gz"]) == 3, "Glückstrunk IV: 3 Wiederholungen (%d)" % (tr_.glueck_zahl - int(merk["gz"])))
				var ok := not tr_.glueck_orte.is_empty()
				for o: Vector2 in tr_.glueck_orte:
					ok = ok and o.distance_to(fern.position) < 1.0 and o.distance_to(merk["ziel"]) > 2.0 * Werte.ZELLE
				pruefe(ok, "Glückstreffer am fernen Gegner, nicht am Zielpunkt")
				pruefe(kit.zauber.regen.size() >= 1 or quelle("goldregen") > 0.0, "Glückstreffer wirkt (Goldregen)")
				tr_.aktiv.clear()
				kit.zauber.beenden()
				weiter()
		45:
			# Granatwerfer I: Linksklick wirft Granaten, Magazin 6, danach wieder Münzen
			if bilder == 3:
				_stelle()
				g = _gegner_vor(3.0)
				tr_.gib("granate", 1)
				pruefe(tr_.granatwerfer() and tr_.magazin == 6, "Granatwerfer I: Magazin 6")
				merk["m"] = kit._treffer_n
				kit._muenzen.clear()
				taste("links", true)
			if bilder > 3:
				_ziele(g)
				if not merk.has("wurf") and ego.schulter.zeigt("wurf"):
					merk["wurf"] = true
				if tr_.granatwerfer():
					if not kit._muenzen.is_empty():
						merk["muenze_bei_werfer"] = true
				elif not merk.has("leer"):
					merk["leer"] = sek()
			if merk.has("leer") and sek() >= float(merk["leer"]) + 1.0:
				taste("links", false)
				pruefe(not merk.has("muenze_bei_werfer"), "Granatwerfer ersetzt den Münzwurf")
				pruefe(merk.has("wurf"), "Schulter: Wurfanimation beim Granatwurf")
				pruefe(g.leben < 1e9 - 100.0, "Granaten treffen (%.0f Schaden)" % (1e9 - g.leben))
				pruefe(tr_.magazin == 0 and not tr_.granatwerfer(), "Magazin leer – Granatwerfer aus")
				pruefe(kit._treffer_n > int(merk["m"]) or not kit._muenzen.is_empty(), "danach wieder Münzen")
				weiter()
			elif sek() > 6.0:
				taste("links", false)
				pruefe(false, "Granatwerfer: Magazin wird nicht leer (%d)" % tr_.magazin)
				weiter()
		46:
			# Ego-Sicht: Sondes Granatwerfer-Bild statt der Münzhand; neue Welle lädt nach
			tr_.gib("granate", 4)
			pruefe(tr_.magazin == 12, "Granatwerfer IV: Magazin 12")
			tr_.magazin = 0
			kit.neue_runde()
			pruefe(tr_.magazin == 12, "Wellenstart lädt das Magazin")
			ego.schulter.setze(false)
			pruefe(HeldWaffenbild.da("luftschlag"), "Ego: Granatwerfer-Bild der Sonde 7 vorhanden")
			ego.schulter.setze(true)
			tr_.aktiv.clear()
			tr_.magazin = 0
			springe(47)
		47:
			_beute_pruefen()
			_uebersicht_pruefen()
			springe(12)


## Runen (Faktoren, Schild, Regeneration, Illusion), Gegenstände (Beutel, [T], Ägis, Midas, Rauch) und Leihwaffen.
func _beute_pruefen() -> void:
	var tr_ := kit.traenke
	var be := tr_.beute
	_stelle()
	tr_.aktiv.clear()
	be.beutel.clear()
	var s0 := kit.muenz_schaden()
	var t0_ := kit.takt_sek()
	var st0 := kit.zauber._staerke(false)
	tr_.gib("doppel", 4)
	tr_.gib("kraft", 1)
	pruefe(is_equal_approx(kit.muenz_schaden(), s0 * 2.0 * 1.15), "Rune Doppelschaden IV mal Krafttrank I: ×2,3")
	tr_.gib("hast", 4)
	tr_.gib("tempo", 1)
	pruefe(is_equal_approx(kit.takt_sek(), t0_ / 1.45), "Rune Hast IV + Tempotrank I: Wurftakt /1,45")
	tr_.gib("arkan", 4)
	pruefe(is_equal_approx(kit.zauber._staerke(false), st0 * 2.0 * 1.15 * 1.25), "Rune Arkan IV: Zauber ×1,25")
	pruefe(is_equal_approx(tr_.faktor("kuehl"), 0.75), "Rune Arkan IV: Abklingzeiten −25 %%")
	tr_.aktiv.clear()
	# Gegenstände
	tr_.gib("aegis", 1)
	tr_.gib("auffrischer", 1)
	tr_.gib("midas", 2)
	tr_.gib("rauch", 1)
	pruefe(be.beutel.size() == 3 and str(be.beutel[0]["id"]) == "auffrischer" and tr_.aktiv.is_empty(), "Beutel: höchstens 3, der älteste fällt heraus")
	be.beutel.push_front({"id": "aegis", "stufe": 1})
	kit.zauber._ab.fill(9.0)
	kit._blink_rest = 5.0
	pruefe(be.benutze() and kit.zauber._ab[2] == 0.0 and kit._blink_rest == 0.0, "[T] Auffrischer (die Ägis wird übersprungen): Abklingzeiten zurück")
	var g0 := _gegner_vor(3.0)
	g0.max_leben = 5.0
	g0.leben = 5.0
	var b00: int = spiel.budget
	kit.trifft(g0, 50.0, "muenze")
	var kopf: int = spiel.budget - b00   # Kopfgeld ohne Midas
	var b0: int = spiel.budget
	pruefe(be.benutze() and be.midas > 0.0, "[T] Midas")
	var g := _gegner_vor(3.0)
	g.max_leben = 5.0
	g.leben = 5.0
	kit.trifft(g, 50.0, "muenze")
	pruefe(spiel.budget - b0 == kopf + 3, "Midas II: Kill gibt 3 Gold mehr (%d)" % (spiel.budget - b0 - kopf))
	pruefe(be.benutze() and be.rauch >= 8.0 and spiel.brakk_geschosse._ziel().is_empty(), "[T] Rauch: Gegner haben kein Ziel")
	be.rauch = 0.0
	kit.jetons = 50
	var ae := be.aegis_n
	kit.gefallen()
	pruefe(kit.jetons == 50 and be.aegis_n == ae + 1 and be.beutel.is_empty(), "Ägis: Fallen ohne Jeton-Verlust, dann verbraucht")
	kit.gefallen()
	pruefe(kit.jetons == 35, "ohne Ägis wieder −30 %%")
	# Schildrune und Regeneration
	var k: Kommandant = spiel.kommandant
	var max_alt := k.max_leben
	k.max_leben = 1000.0   # genug Leben, damit Paul bei den Probetreffern nicht fällt
	tr_.gib("schild", 1)
	tr_.gib("regen", 4)
	tr_.runde_start()
	k.leben = k.max_leben - 50.0
	var l0 := k.leben
	k.leben -= 40.0
	kit.nach_treffer(k, 40.0)
	pruefe(is_equal_approx(k.leben, l0) and is_equal_approx(be.schild, 20.0), "Schildrune I: fängt 40 ab, 20 bleiben")
	spiel.phase = 1
	be.weiter(1.0, false, false)
	pruefe(is_equal_approx(k.leben, l0 + 6.0), "Regenerationsrune IV: +6 Leben je s")
	spiel.phase = 0
	# Illusion: Silhouetten für die ganze Welle
	_keine_silhouette()
	tr_.gib("illusion", 2)
	tr_.runde_start()
	pruefe(be.illusionen.size() == 2 and kit.silhouetten.size() == 2 and kit.silhouetten[0].rest_sek > 100.0, "Rune Illusion II: zwei Silhouetten für die Welle")
	tr_.runde_ende()
	pruefe(be.illusionen.is_empty() and kit.silhouetten.is_empty(), "Wellenende: Illusionen weg")
	tr_.aktiv.clear()
	# Leihwaffen
	var g2 := _gegner_vor(4.0)
	var bl := ego._blick()   # die Kamera folgt erst im nächsten Bild: Gegner in die jetzige Blickrichtung
	g2.position = ego._fuss2d() + Vector2(bl.x, bl.z).normalized() * 4.0 * Werte.ZELLE
	tr_.gib("ladestrahl", 1)
	var q0 := quelle("ladestrahl")
	be.weiter(1.2, true, true)
	pruefe(be.laden > 1.0 and kit.traenke.beute.ladestrahl_an(), "Ladestrahl lädt (Linksklick gehalten)")
	be.weiter(0.016, true, false)
	pruefe(be.strahl_n == 1 and quelle("ladestrahl") > q0, "Ladestrahl schießt beim Loslassen und trifft (%d, %.0f, Ziel %s)" % [be.strahl_n, quelle("ladestrahl") - q0, str(g2.position - ego._fuss2d())])
	tr_.gib("sondeschild", 1)
	tr_.runde_start()
	k.leben = k.max_leben - 200.0
	var l1 := k.leben
	var qs := quelle("leihschild")
	g2.position = ego._fuss2d() + Vector2(1.0 * Werte.ZELLE, 0.0)
	k.leben -= 150.0
	kit.nach_treffer(k, 150.0)
	pruefe(is_equal_approx(k.leben, l1 - 50.0) and be.sonde_schild <= 0.0 and quelle("leihschild") > qs, "Sondes Schild: fängt 100 ab, bricht mit Blitz")
	spiel.phase = 1
	be.weiter(12.5, false, false)
	pruefe(is_equal_approx(be.sonde_schild, 100.0), "Sondes Schild lädt nach 12 s nach")
	tr_.gib("pliplop", 1)
	be.runde_start()
	var n0 := be.begleiter_n
	for i in 30:
		be.weiter(0.05, false, false)
	pruefe(be.begleiter != null and be.begleiter_n > n0, "PliPlop-Begleiter folgt und schießt (%d)" % (be.begleiter_n - n0))
	spiel.phase = 0
	tr_.runde_ende()
	tr_.aktiv.clear()
	tr_.beenden()
	pruefe(be.begleiter == null, "Begleiter weg")
	k.max_leben = max_alt
	k.leben = k.max_leben
	spiel.gegner.erase(g2)
	g2.queue_free()


## Übersicht [I], Reiter Paul: Abschnitte in fester Reihenfolge, jeder am Stück, alle Karten gleich groß; das Mausrad
## rollt das Raster abschnittsweise.
func _uebersicht_pruefen() -> void:
	var lx = spiel._lexikon
	var frei_vorher := Profil.hat_code("allesfrei")
	if not frei_vorher:   # nur im Speicher freischalten, nichts speichern
		Profil._d["codes"] = (Profil._d.get("codes", []) as Array) + ["allesfrei"]
	lx._baue_daten()
	if not frei_vorher:
		(Profil._d["codes"] as Array).erase("allesfrei")
	lx._reiter = 9
	lx._gitter_y = 0.0
	var liste: Array = lx._daten[9]
	var soll: Array = [tr("Grundlagen"), tr("Elemente"), tr("Zauber klein"), tr("Zauber mittel"), tr("Zauber groß"), tr("Silhouette"),
		tr("Spielautomat"), tr("Jetons & Gacha"), tr("Tränke & Gegenstände")]
	var folge: Array = []
	for e: Dictionary in liste:
		var t := str(e.get("teil", "?"))
		if folge.is_empty() or folge[-1] != t:
			folge.append(t)
	pruefe(folge == soll, "Übersicht Paul: Abschnitte %s" % str(folge))
	var groesse: Vector2 = lx._karten_recht(0).size
	var gleich := true
	for i in liste.size():
		gleich = gleich and (lx._karten_recht(i) as Rect2).size == groesse
	pruefe(gleich and groesse.y > 60.0, "Übersicht Paul: alle %d Karten gleich groß (%s)" % [liste.size(), str(groesse)])
	pruefe(lx._mit_teilen() and int(lx._lage()["titel"].size()) == 9, "Übersicht Paul: neun Überschriften")
	lx._gitter_rolle(1)
	var y1: float = lx._gitter_y
	for i in 200:
		lx._gitter_rolle(1)
	var unten: float = lx._gitter_y
	pruefe(y1 > 0.0 and is_equal_approx(unten, float(lx._lage()["hoehe"]) - lx.GITTER.size.y) and lx._karte_sichtbar(liste.size() - 1), "Mausrad rollt bis zur letzten Karte")
	lx._reiter = 0
	pruefe(not lx._mit_teilen(), "andere Reiter ohne Abschnitte")
	lx._gitter_y = 0.0
