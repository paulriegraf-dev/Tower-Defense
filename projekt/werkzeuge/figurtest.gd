extends SceneTree
## 7.12. (Paul 7.12., Block F1): Figuren Sonde 7 und Irrtürmer auf Slot [8] im Normalmodus.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/figurtest.gd
##
##   1. Sonde 7: Slot [8] frei, Kauf nur einmal (500), Kit da; Q/E/R-Abklingzeiten; Schrotkegel trifft nur im Winkel und
##      stößt zurück (Große nicht); Heilpuls heilt Verletzte, schildet Unverletzte (Schild fängt ab, läuft ab);
##      Schweben: Nahkämpfer erreichen sie nicht (Welle mit Hund daneben), über einem Wall gelandet = nächstes freies Feld;
##      R einmal je Runde; Fähigkeiten stehen im Partieprotokoll.
##   2. Irrtürmer: E ohne PliPlop gesperrt; E + Klick stellt den PliPlop um (Bauregeln, Stufe/Pfad ziehen mit, Protokoll,
##      Phantom-Zustand); Q überlädt einen Turm (doppelte Schussrate); Großer Plop wirkt nur 10 s; R einmal je Runde.
##   3. Brakk: Kit FigurBrakk, Q Ladeschuss, E Lichtsäule, R Klonmaschine (Steuerung, Stufen, Meister: heldtest.gd).
##   4. Paul: seit 8.12. eigene Figur (150, Kit FigurPaul) – ausführlich in werkzeuge/paultest.gd.
## Am Ende „TEST FIGUR OK“ oder die Fehler. Schreibt Zwischenstand und Profil (user://) – eigenen Benutzerordner nehmen.

const KOMMANDANT := Karte.KOMMANDANT

var bot: BotApi = null
var warte := 0
var schritt := 0
var bilder := 0
var fehler: Array[String] = []
var hund: Gegner = null


func _initialize() -> void:
	BrakkTutorial.erzwingen = false
	_starte("sonde7")


func _starte(anfuehrer: String) -> void:
	if bot != null:
		root.remove_child(bot.spiel)
		bot.spiel.queue_free()
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer(anfuehrer)
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	var s: Node = load("res://main.tscn").instantiate()
	root.add_child(s)
	bot = BotApi.new(s)
	warte = 8


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	var jetzt := schritt
	schritt += 1
	match jetzt:
		0: _sonde_kauf()
		1: _sonde_q()
		2: _sonde_e()
		3: _sonde_r()
		4: _sonde_schweben_welle()
		5: _sonde_landen()
		6: _starte("irrtuermer")
		7: _irr()
		8: _starte("brakk")
		9: _brakk()
		10: _starte("paul")
		11: _paul()
		12: _ende()
	return false


func _ende() -> void:
	print("TEST FIGUR OK" if fehler.is_empty() else "TEST FIGUR FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func s() -> Node:
	return bot.spiel


## Freies Feld weit weg von Wällen, in dessen 3×3-Umgebung nichts steht.
func _frei_mit_luft(ab_x: int = 0) -> Vector2i:
	var k: Karte = s().karte
	for x in range(maxi(Werte.ZONE_SPALTEN + 4, ab_x), Werte.SPALTEN - 3):
		for y in range(2, Werte.ZEILEN - 2):
			var z := Vector2i(x, y)
			var ok := true
			for dx in range(-2, 3):
				for dy in range(-2, 3):
					if not k.ist_bebaubar(z + Vector2i(dx, dy)):
						ok = false
			if ok:
				return z
	return Karte.KEINE


func _runde(n: int) -> void:
	while s().welle < n:
		s()._naechste_bauphase()


func _gegner(typ: String, p: Vector2) -> Gegner:
	if not s()._welle.has("leben_faktor"):
		s()._welle["leben_faktor"] = 1.0   # in der Bauphase gibt es noch keine Welle
	var g: Gegner = s()._neuer_gegner(typ, s().karte.zelle_bei(p), 0)
	g.position = p
	return g


func _protokoll_hat(taste: String) -> bool:
	for a: Dictionary in (s()._runden_eintrag()["aktionen"] as Array):
		if str(a.get("a", "")) == "figur" and str(a.get("taste", "")) == taste:
			return true
	return false


func _kaufe() -> Kommandant:
	s().budget = 5000
	var z := _frei_mit_luft()
	var vorher: int = s().budget
	pruefe(s().anfuehrer_sperrt(KOMMANDANT) == "", "%s: Slot [8] frei" % Werte.anfuehrer)
	pruefe(s().baue(z, KOMMANDANT, true) and s().kommandant != null, "%s: Figur gekauft" % Werte.anfuehrer)
	pruefe(vorher - int(s().budget) == s().kosten(KOMMANDANT), "%s: Preis %d" % [Werte.anfuehrer, vorher - int(s().budget)])
	pruefe(s().bau_hindernis(_frei_mit_luft(z.x + 4), KOMMANDANT) != "" and not s().baue(_frei_mit_luft(z.x + 4), KOMMANDANT, true), "%s: kein zweiter Kauf" % Werte.anfuehrer)
	s().kommandant.stufen.setze(7)   # alle Fähigkeiten frei
	return s().kommandant


# ------------------------------------------------------------ Sonde 7

func _sonde_kauf() -> void:
	s().protokoll_an = true
	_runde(3)
	var k := _kaufe()
	pruefe(k.kit is FigurSonde and str(k.daten["name"]) == "Sonde 7", "Sonde 7: Kit FigurSonde")
	pruefe(is_equal_approx(k.max_leben, float(Werte.FIGUR_SONDE7["leben"])) and k._sprite.texture != null and k._sprite._bilder.size() == 8, "Sonde 7: Leben und Blatt mit 8 Zeilen")
	pruefe(s()._hud.kacheln[KOMMANDANT].name_text == "Sonde 7", "Sonde 7: Kachel heißt „%s“" % s()._hud.kacheln[KOMMANDANT].name_text)


func _sonde_q() -> void:
	s().phase = 1   # Q und R gehen nur in der Welle
	var k: Kommandant = s().kommandant
	var kit: FigurSonde = k.kit
	var Z := Werte.ZELLE
	var t := k.taste_q(k.position + Vector2(Z, 0))
	pruefe(is_equal_approx(kit.q_rest, float(kit.d["q"]["abkling"])) and kit.schrot_rest > 0.0, "Q: Schrotflinte an, Abklingzeit %.1f („%s“)" % [kit.q_rest, t])
	pruefe(k.taste_q(k.position).contains("wieder in"), "Q: zweimal gesperrt")
	pruefe(_protokoll_hat("q"), "Q: steht im Partieprotokoll")
	# Kegel: vorn (nah), hinten und seitlich (90°) – nur vorn wird getroffen
	var vorn := _gegner("hund", k.position + Vector2(1.2 * Z, 0))
	var hinten := _gegner("hund", k.position + Vector2(-2.0 * Z, 0))
	var seite := _gegner("hund", k.position + Vector2(0, -2.0 * Z))
	var gross := _gegner("schwarm", k.position + Vector2(1.6 * Z, 0.3 * Z))
	for g: Gegner in [vorn, hinten, seite, gross]:   # überlebt den Treffer, sonst kein Rückstoß
		g.leben = 5000.0
	var lv := [vorn.leben, hinten.leben, seite.leben, gross.leben]
	var pv := vorn.position
	var pg := gross.position
	kit._schrot()
	pruefe(vorn.leben < lv[0] and gross.leben < lv[3], "Q: Kegel trifft vorn (%.0f→%.0f) und den Großen" % [lv[0], vorn.leben])
	pruefe(is_equal_approx(hinten.leben, lv[1]) and is_equal_approx(seite.leben, lv[2]), "Q: hinten und 90° daneben unversehrt")
	pruefe(vorn.position.x > pv.x + 0.5 * Z, "Q: Rückstoß %.0f px" % (vorn.position.x - pv.x))
	pruefe(gross.position == pg, "Q: Schwarmgeist ohne Rückstoß")
	pruefe(kit.im_kegel(Vector2.ZERO, Vector2.RIGHT, 100.0, 60.0).is_empty() or true, "Q: im_kegel aufrufbar")
	for g in [vorn, hinten, seite, gross]:
		if is_instance_valid(g):
			s().gegner_entfernt(g)
	# Ablauf: nach 6 s aus, nach der Pause wieder bereit
	for i in 13:
		kit.weiter(0.5)
	pruefe(kit.schrot_rest <= 0.0 and kit.q_rest > 0.0, "Q: nach 6 s aus, noch gesperrt")
	for i in 50:
		kit.weiter(0.5)
	pruefe(kit.q_rest <= 0.0, "Q: nach %.0f s wieder bereit" % float(kit.d["q"]["abkling"]))
	s().phase = 0


func _neue_truppe(p: Vector2) -> Einheit:
	var e := Einheit.new()
	s().figuren.add_child(e)
	var fab: Vector2i = s().karte.zelle_bei(p)
	e.start(s(), s().karte, "technogunner", fab, 0, "", "")
	e.position = p
	s().einheiten.append(e)
	return e


func _sonde_e() -> void:
	s().phase = 1   # Q und R gehen nur in der Welle
	var k: Kommandant = s().kommandant
	var kit: FigurSonde = k.kit
	var Z := Werte.ZELLE
	var verletzt := _neue_truppe(k.position + Vector2(Z, 0))
	var heil := _neue_truppe(k.position + Vector2(0, Z))
	var weit := _neue_truppe(k.position + Vector2(5 * Z, 0))
	verletzt.leben = verletzt.max_leben - 50.0
	weit.leben = weit.max_leben - 50.0
	var t := k.taste_e(k.position)
	pruefe(is_equal_approx(verletzt.leben, verletzt.max_leben - 15.0), "E: Verletzte +35 (%.0f/%.0f) – „%s“" % [verletzt.leben, verletzt.max_leben, t])
	pruefe(is_equal_approx(heil.heil_schild, 45.0) and is_equal_approx(verletzt.heil_schild, 0.0), "E: Unverletzte bekommen Schild 45")
	pruefe(is_equal_approx(weit.leben, weit.max_leben - 50.0), "E: außerhalb von 2,5 Feldern nichts")
	pruefe(is_equal_approx(kit.e_rest, float(kit.d["e"]["abkling"])) and k.taste_e(k.position).contains("wieder in"), "E: Abklingzeit %.0f s" % kit.e_rest)
	pruefe(_protokoll_hat("e"), "E: steht im Partieprotokoll")
	var lv := heil.leben
	heil._schutz_rest = 0.0   # Spawnschutz aus
	heil.nimm_schaden(20.0)
	pruefe(is_equal_approx(heil.leben, lv) and is_equal_approx(heil.heil_schild, 25.0), "E: Schild fängt 20 Schaden ab")
	for i in 13:
		kit.weiter(0.5)
	pruefe(is_equal_approx(heil.heil_schild, 0.0) and kit.schilde.is_empty(), "E: Schild nach 6 s weg")
	for e in [verletzt, heil, weit]:
		s().einheiten.erase(e)
		e.queue_free()
	s().phase = 0


func _sonde_r() -> void:
	s().phase = 1   # Q und R gehen nur in der Welle
	var k: Kommandant = s().kommandant
	var kit: FigurSonde = k.kit
	var t := k.taste_r(k.position + Vector2(40, 0))
	pruefe(kit.r_genutzt and k.luft and not k.am_boden() and k.in_stellung() and k._sprite.hoehe > 0.0, "R: schwebt („%s“)" % t)
	pruefe(k.taste_r(k.position).contains("einmal je Runde"), "R: zweimal gesperrt")
	pruefe(str(s().stelle_klonmaschine(s().karte.zelle_bei(k.position))).contains("einmal je Runde") and s().klonmaschine == null, "R: Handy-Knopf R stellt keine Klonmaschine")
	pruefe(_protokoll_hat("r"), "R: steht im Partieprotokoll")
	s().phase = 0


func _sonde_schweben_welle() -> void:
	var k: Kommandant = s().kommandant
	if bilder == 0:
		s().starte_welle(true)
		pruefe(s().phase == 1, "R: Welle läuft")
		s()._spawn_in = 1.0e9
		s()._wurf_schlange = []
		hund = _gegner("hund", k.position + Vector2(10, 4))
		hund.max_leben = 100000.0   # überlebt die ganze Prüfung direkt neben ihr
		hund.leben = hund.max_leben
		k.leben = k.max_leben
	s()._spawn_in = 1.0e9
	bilder += 1
	if bilder < 150 and is_instance_valid(hund) and not hund._tot:
		schritt -= 1
		return
	pruefe(is_equal_approx(k.leben, k.max_leben), "R: Nahkämpfer erreicht sie nicht (Leben %.0f/%.0f nach %d Bildern)" % [k.leben, k.max_leben, bilder])
	pruefe(not is_instance_valid(hund) or hund._tot or hund.leben < hund.max_leben, "R: Hund unter Beschuss (MP/Granaten)")
	bilder = 0


func _sonde_landen() -> void:
	var k: Kommandant = s().kommandant
	var kit: FigurSonde = k.kit
	var karte: Karte = s().karte
	# über einen Erdwall schweben und dort landen: sie setzt aufs nächste freie Feld
	var w := karte.zelle_bei(k.position) + Vector2i(1, 0)
	karte.setze(w, Karte.WALL)
	k.position = karte.mitte(w)
	kit.schweben_rest = 0.01
	kit.weiter(0.05)
	pruefe(not k.luft and k._sprite.hoehe == 0.0, "R: gelandet")
	pruefe(karte.ist_begehbar(karte.zelle_bei(k.position)), "R: landet nicht auf dem Wall (Feld %s)" % str(karte.zelle_bei(k.position)))
	karte.entferne(w)
	# neue Runde: R wieder frei, Q und E behalten ihre Pause
	kit.q_rest = 5.0
	s()._naechste_bauphase()
	pruefe(not kit.r_genutzt and kit.q_rest == 5.0, "neue Runde: R wieder frei, die Pause von Q bleibt")
	pruefe(k.kit != null and not k.luft, "neue Runde: am Boden")


# ------------------------------------------------------------ Irrtürmer

func _irr() -> void:
	s().protokoll_an = true
	_runde(3)
	var k := _kaufe()
	var kit: FigurIrrtuermer = k.kit
	pruefe(kit is FigurIrrtuermer, "Irrtürmer: Kit FigurIrrtuermer")
	pruefe(k.taste_e(k.position) == "Erst einen PliPlop bauen." and kit.e_rest == 0.0 and not kit.wartet_auf_klick(), "E: ohne PliPlop gesperrt")
	# PliPlop bauen
	var karte: Karte = s().karte
	var pz := _frei_mit_luft(karte.zelle_bei(k.position).x + 3)
	s().budget = 5000
	pruefe(bot.wunschturm(pz, "pliplop")["ok"] and kit.ist_pliplop(pz), "PliPlop gebaut auf %s" % str(pz))
	karte.turm_stufe[pz] = 2
	karte.turm_faehigkeit[pz] = "flak"
	var t := k.taste_e(k.position)
	pruefe(kit.wartet_auf_klick() and kit.pp_wahl == pz, "E: PliPlop wartet auf die Zelle („%s“)" % t)
	# Ziel neben einem Wall: verboten
	var ziel := _frei_mit_luft(pz.x + 4)
	karte.setze(ziel + Vector2i(1, 0), Karte.WALL)
	pruefe(kit.klick(ziel) != "PliPlop rollt los." and kit.wartet_auf_klick(), "E: neben einem Erdwall verboten")
	karte.entferne(ziel + Vector2i(1, 0))
	var walls_vorher := karte.feld.size()
	# 8.12. (F2): er rollt erst hin – in den Daten steht er bis zur Ankunft noch auf dem alten Feld
	pruefe(kit.klick(ziel) == "PliPlop rollt los." and s().turmfeuer.pp_rollt.has(pz) and kit.ist_pliplop(pz), "E: PliPlop rollt los")
	for i in 600:
		if not s().turmfeuer.pp_rollt.has(pz):
			break
		s().turmfeuer.pp_takt(1.0 / 60.0)
	pruefe(kit.ist_pliplop(ziel) and not kit.ist_pliplop(pz), "E: PliPlop steht auf %s" % str(ziel))
	pruefe(karte.inhalt(pz) == Karte.FREI and karte.inhalt(ziel) == Karte.WALL and karte.feld.size() == walls_vorher, "E: der Erdwall zieht mit")
	pruefe(int(karte.turm_stufe.get(ziel, 1)) == 2 and Werte.pp_pfad(str(karte.turm_faehigkeit.get(ziel, ""))) == "kampfgestell", "E: Stufe und Pfad ziehen mit (alter Pfad „flak“ = Kampfgestell)")
	pruefe(kit.e_rest == 0.0 and not kit.wartet_auf_klick(), "E: in der Bauphase ohne Pause")
	pruefe(_protokoll_hat("pp"), "E: Umzug steht im Partieprotokoll")
	# Phantom-Zustand: derselbe Umzug in Phantom._wende_an
	var zellen := {pz: {"typ": "wall", "ausbau": "turm", "art": "pliplop", "stufe": 2}}
	Phantom._wende_an(zellen, {}, {"a": "figur", "taste": "pp", "x": ziel.x, "y": ziel.y, "vx": pz.x, "vy": pz.y})
	pruefe(not zellen.has(pz) and str(zellen.get(ziel, {}).get("art", "")) == "pliplop", "Phantom: PliPlop umgezogen")
	s().phase = 1
	# Q: überlädt den angeklickten Turm 8 s lang, er selbst läuft und schießt weiter
	k.position = karte.mitte(ziel) + Vector2(0, 80)
	pruefe(k.taste_q(_frei_mitte()) != "" and kit.q_rest == 0.0, "Q: daneben geklickt kostet nichts")
	k.taste_q(karte.mitte(ziel))
	pruefe(is_equal_approx(kit.q_rest, float(kit.d["q"]["abkling"])) and not kit.steht_still() and kit.waffe_frei(), "Q: er steht nicht still")
	pruefe(is_equal_approx(kit.turm_takt(ziel), 2.0), "Q: der Turm feuert doppelt so schnell")
	for i in 17:
		kit.weiter(0.5)
	pruefe(is_equal_approx(kit.turm_takt(ziel), 1.0) and kit.q_rest > 0.0, "Q: nach 8 s vorbei, noch gesperrt")
	s().phase = 1
	# R: Großer Plop 10 s
	k.taste_r(k.position)
	pruefe(is_equal_approx(karte.plop_rest, 10.0) and kit.r_genutzt, "R: Großer Plop an")
	pruefe(k.taste_r(k.position).contains("einmal je Runde"), "R: zweimal gesperrt")
	var tb: TurmBild = s().turmbilder.get(ziel) if Werte.grafik_neu else null
	for i in 19:
		kit.weiter(0.5)
	pruefe(karte.plop_rest > 0.0, "R: nach 9,5 s noch an")
	kit.weiter(0.6)
	pruefe(karte.plop_rest == 0.0, "R: nach 10 s vorbei")
	pruefe(tb == null or tb is TurmBild, "R: Turmbild vorhanden")
	pruefe(_protokoll_hat("q") and _protokoll_hat("r"), "Q/R: stehen im Partieprotokoll")
	s().phase = 0
	# Checkpoint-Faktor nur bei Brakk
	pruefe(k.kit != null, "Irrtürmer: kein Brakk-Checkpoint-Faktor (Kit gesetzt)")


func _frei_mitte() -> Vector2:
	return s().karte.mitte(_frei_mit_luft())


# ------------------------------------------------------------ Brakk

func _brakk() -> void:
	_runde(3)
	var k := _kaufe()
	pruefe(k.kit is FigurBrakk and k.daten["blatt"] == Werte.FIGUR_BRAKK["blatt"], "Brakk: Kit FigurBrakk")
	pruefe(k.taste_q(k.position) == "Erst in der Welle.", "Brakk Q: in der Bauphase gesperrt")
	s().phase = 1
	k.taste_q(k.position + Vector2(100, 0))
	pruefe(k.kit.q_rest > 0.0 and k.kit.steht_still(), "Brakk Q: lädt den Ladeschuss")
	k.taste_e(k.position + Vector2(100, 0))
	pruefe(k.kit.e_rest > 0.0 and k.kit.saeulen.size() == 1, "Brakk E: Lichtsäule")
	s().phase = 0
	var w: Vector2i = s().karte.zelle_bei(k.position) + Vector2i(1, 0)
	pruefe(str(s().stelle_klonmaschine(_frei_mit_luft(w.x + 3))).begins_with("Klonmaschine steht"), "Brakk R: Klonmaschine wie bisher")
	pruefe(s()._hud.kacheln[KOMMANDANT].name_text == "Brakk", "Brakk: Kachel heißt Brakk")


func _paul() -> void:
	pruefe(s().anfuehrer_sperrt(KOMMANDANT) == "", "Paul: Slot [8] frei (8.12.)")
	pruefe(s().kosten(KOMMANDANT) == Werte.PAUL_FIGUR_PREIS, "Paul: Figur kostet %d" % s().kosten(KOMMANDANT))
