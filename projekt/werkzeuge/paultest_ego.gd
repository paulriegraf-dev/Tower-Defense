extends SceneTree
## Paul im Brakk-Modus headless prüfen (EgoPaul, PaulZauber, PaulSilhouette).
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/paultest_ego.gd
##
## Kit lädt mit Third-Person-Sicht, Münzwurf trifft und zählt Jetons (auch für Kills), QQQ Goldregen, XXX Glücksbombe,
## VVV Bannkreis wirken, Mischkombination mit halber Kraft, Blink setzt eine Silhouette (8 s), Dash markiert,
## erzwungener Jackpot (Startwert) wirkt den Zauber erneut (Stufe 5 ×2, Stufe 7 ×4), Münzsprung reicht auf die
## Wallkrone, Goldene Munition, Heldwechsel räumt auf.
## Silhouette und Mischzauber: Relais versetzt den Zielpunkt, Echo wirkt mit 60 %, das Band trifft einen Gegner auf der
## Linie, Falschgeld zieht die Zielwahl auf sich und platzt, Zaubertrick tauscht und hinterlässt ein Erdbeben,
## Multicast ×3 wirkt an der Silhouette, Kleiner Gewinn, Schmiergeld hält fest, Inflation springt über die Silhouette.
## Einsatz gewonnen und verloren, Spiegelkabinett (drei Silhouetten, räumt auf), QVX-Minizauber, Ringregen je Ring
## einmal, Kontakt: Dash stößt die Bombe an, Blink kopiert sie; Siegbild mit Lieblings-Kombos und Titel.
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


func _zaubere(elemente: String) -> void:
	kit.zauber.slots.clear()
	for e in elemente:
		tippe(e)
	kit.zauber.abkling = 0.0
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
				pruefe(kit.jetons >= aus_treffern and (kit.jetons - aus_treffern) % int(Werte.PAUL_EGO["jetons"]["kill"]) == 0, "Jetons je 3 Treffer: %d bei %d Treffern" % [kit.jetons, kit._treffer_n])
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
			# XXX Glücksbombe rollt zum Gegner
			_ziele(g)
			if bilder == 3:
				_zaubere("XXX")
			if bilder > 3 and (sek() >= 8.0 or (sek() >= 1.0 and not kit.zauber.zaubert() and kit.zauber.bomben.is_empty() and quelle("gluecksbombe") > 0.0)):
				pruefe(kit.zauber.bomben.is_empty(), "Glücksbombe ist explodiert (%.1f s)" % sek())
				pruefe(quelle("gluecksbombe") > 0.0, "Schaden „gluecksbombe“ %.0f" % quelle("gluecksbombe"))
				weiter()
		4:
			# VVV Bannkreis bremst und markiert
			_ziele_boden(g.position)
			if bilder == 3:
				g.gefroren = 0.0
				g.frost_tempo = 1.0
				g.markiert = 0.0
				_zaubere("VVV")
			if bilder > 3 and sek() >= 1.2:
				pruefe(not kit.zauber.kreise.is_empty(), "Bannkreis liegt")
				pruefe(g.gefroren > 0.0 and g.frost_tempo <= 0.61, "Bannkreis bremst um 40 %% (tempo %.2f)" % g.frost_tempo)
				pruefe(g.markiert > 0.0, "Bannkreis markiert")
				weiter()
		5:
			# Reihenfolge egal: XQV ist QVX (Jackpot)
			if bilder == 3:
				_zaubere("XQV")
				pruefe(kit.zauber.kombi() == "QVX" and not kit.zauber._halb and kit.zauber._spell == "jackpot", "XQV sortiert zu QVX → Jackpot (%s)" % kit.zauber._spell)
				pruefe(kit.zauber.slots.size() == 3, "Slots bleiben nach dem Zaubern")
			if bilder > 3 and sek() >= 1.2:
				weiter()
		6:
			# Blink: 3 Felder, Silhouette 8 s
			if bilder == 3:
				_stelle()
				g.position = ego._fuss2d() + Vector2(0.0, 2.0 * Werte.ZELLE)   # aus dem Weg
				merk["von"] = ego._fuss2d()
				kit._blink_rest = 0.0
				tippe("shift")
				var weg := ego._fuss2d().distance_to(merk["von"]) / Werte.ZELLE
				pruefe(weg > 2.5 and weg < 3.2, "Blink %.2f Felder" % weg)
				var sil := kit.haupt()
				pruefe(sil != null and sil.sichtbar() and absf(sil.rest_sek - 8.0) < 0.1, "Silhouette steht (8 s)")
				pruefe(sil != null and sil.fuss2d.distance_to(merk["von"]) < 1.0, "Silhouette an der Startstelle")
				pruefe(ego.brakk.unverwundbar > 0.0, "Blink kurz unverwundbar")
				pruefe(int(kit.f().zaehler.get("blink", 0)) == 1, "Blink gezählt")
			if bilder > 3 and sek() >= 8.3:
				pruefe(kit.haupt() == null and kit.silhouetten.is_empty(), "Silhouette nach 8 s weg")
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
			# erzwungener Jackpot – Stufe 5: Zauber noch einmal
			_ziele_boden(ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0))
			if bilder == 3:
				ego.brakk.fortschritt.stufe = 5
				merk["seed"] = _jackpot_saat()
				pruefe(int(merk["seed"]) >= 0, "Startwert für einen Jackpot gefunden (%d)" % int(merk["seed"]))
				kit.zauber.rng.seed = int(merk["seed"])
				merk["gewirkt"] = kit.zauber.gewirkt_zahl
				merk["jp"] = int(kit.f().zaehler.get("jackpots", 0))
				kit.jetons = 30
				_zaubere("QQQ")
				pruefe(kit.zauber.jackpot, "Walzen: Jackpot")
			if bilder > 3 and sek() >= 2.0:
				pruefe(kit.zauber.gewirkt_zahl - int(merk["gewirkt"]) == 2, "Jackpot auf Stufe 5: Zauber 2× (%d)" % (kit.zauber.gewirkt_zahl - int(merk["gewirkt"])))
				pruefe(int(kit.f().zaehler.get("jackpots", 0)) == int(merk["jp"]) + 1, "Jackpot gezählt")
				weiter()
		9:
			# Jackpot ab Stufe 7 (Multicast ×4)
			if bilder == 3:
				ego.brakk.fortschritt.stufe = 10
				kit.zauber.rng.seed = int(merk["seed"])
				merk["gewirkt"] = kit.zauber.gewirkt_zahl
				_zaubere("QQQ")
			if bilder > 3 and sek() >= 3.0:
				pruefe(kit.zauber.gewirkt_zahl - int(merk["gewirkt"]) == 4, "Jackpot mit Multicast ×4 (%d)" % (kit.zauber.gewirkt_zahl - int(merk["gewirkt"])))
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
				_zaubere("VVV")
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
				_zaubere("QQX")
				pruefe(kit.zauber._spell == "falschgeld" and kit.zauber.zaubert() and kit.jetons == 0, "QQX Falschgeld ohne Jetons wirkbar (%d)" % kit.jetons)
			if bilder > 3 and not merk.has("los") and not PaulKoeder.alle.is_empty():
				merk["los"] = true
				var k: PaulKoeder = PaulKoeder.alle[0]
				var weg := k.position.distance_to(ego._fuss2d()) / Werte.ZELLE
				pruefe(weg > 3.0, "Falschgeld rollt %.1f Felder und bleibt liegen" % weg)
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
				_zaubere("QQX")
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
				kit.zauber.rng.seed = _ohne_jackpot_saat("X")   # ein Jackpot tauschte zurück (Multicast)
				_zaubere("VXX")
			if bilder > 3 and sek() >= 1.2:
				var sil: PaulSilhouette = merk["sil"]
				pruefe(ego._fuss2d().distance_to(merk["ziel"]) < 6.0, "Zaubertrick: Paul steht, wo die Silhouette stand")
				pruefe(sil.sichtbar() and sil.fuss2d.distance_to(merk["von"]) < 6.0, "Silhouette steht, wo Paul stand")
				pruefe(sil.rest_sek > 6.0, "Silhouette wieder 8 s (%.1f)" % sil.rest_sek)
				pruefe(zaehler("tausche") == int(merk["tausch"]) + 1, "Tausch gezählt")
				pruefe(quelle("erdbeben") > float(merk["eb"]), "Erdbeben trifft den Gegner auf der Strecke")
				pruefe(kit.zauber.abkling_voll <= float(Werte.PAUL_EGO["zaubertrick"]["abkling"]) + 0.01, "Zaubertrick: 3 s Abklingzeit")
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
				pruefe(kit.jetons == 5 or (kit.zauber.klein and kit.jetons == 7), "Schmiergeld kostet keine Jetons (%d)" % kit.jetons)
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
					_zaubere("QXX")
			if merk.has("inf_los") and sek() >= 3.0:
				var g2: Gegner = merk["g2"]
				pruefe(quelle("inflation") > float(merk["inf"]), "Inflation trifft")
				pruefe(g2.leben < float(merk["l2"]), "Inflation springt über die Silhouette zum zweiten Gegner")
				g2.position = Vector2(-9999, -9999)
				merk.erase("inf_los")
				weiter()
		27:
			# Multicast ×3 (Stufe 6): Wiederholungen an der Silhouette
			_ziele_boden(ego._fuss2d() + Vector2(2.0 * Werte.ZELLE, -2.0 * Werte.ZELLE))
			if bilder == 3:
				_stelle()
				merk["sil"] = _silhouette(4.0)
				ego.brakk.fortschritt.stufe = 6
				kit.zauber.rng.seed = int(merk["seed"])
				kit.zauber.regen.clear()
				merk["gewirkt"] = kit.zauber.gewirkt_zahl
				kit.jetons = 10
				_zaubere("QQQ")
				merk["j"] = kit.jetons
			if bilder > 3 and sek() >= 2.1:
				var sil: PaulSilhouette = merk["sil"]
				var dort := 0
				for rg: Dictionary in kit.zauber.regen:
					if not bool(rg["echo"]) and (rg["p"] as Vector2).distance_to(sil.fuss2d) < 4.0:
						dort += 1
				pruefe(kit.zauber.gewirkt_zahl - int(merk["gewirkt"]) == 3, "Multicast ×3 auf Stufe 6 (%d)" % (kit.zauber.gewirkt_zahl - int(merk["gewirkt"])))
				pruefe(dort == 2, "Wiederholungen wirken an der Silhouette (%d)" % dort)
				pruefe(kit.jetons >= int(merk["j"]), "Jackpot-Wiederholungen kosten nichts (%d → %d)" % [int(merk["j"]), kit.jetons])
				ego.brakk.fortschritt.stufe = 10
				weiter()
		28:
			# Kleiner Gewinn: zwei Walzen zeigen das Element → +2 Jetons, Zauber stärker
			if bilder == 3:
				_keine_silhouette()
				var saat := _klein_saat()
				pruefe(saat >= 0, "Startwert für einen Kleinen Gewinn (%d)" % saat)
				kit.zauber.rng.seed = saat
				kit.jetons = 10
				kit.zauber.regen.clear()
				_zaubere("QQQ")
				pruefe(kit.zauber.klein and is_equal_approx(kit.zauber._bonus, 1.25), "Walzen: Kleiner Gewinn, Zauber ×1,25")
				merk["j"] = kit.jetons
			if bilder > 3 and sek() >= 1.5:
				pruefe(kit.jetons >= int(merk["j"]) + 2, "Kleiner Gewinn: +2 Jetons (%d → %d)" % [int(merk["j"]), kit.jetons])
				springe(30)
		30:
			# Einsatz gewonnen: 4 Gegner sterben im Feld → 12 Jetons zurück und ein Knall
			_ziele_boden(ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0))
			if bilder == 3:
				_stelle()
				_keine_silhouette()
				kit.zauber.beenden()   # nichts aus den Schritten davor wirkt noch
				g.position = ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.5 * Werte.ZELLE)
				merk["opfer"] = []
				for i in 4:
					merk["opfer"].append(_gegner_vor(3.0 + (i - 1.5) * 0.4))
			if bilder == 8:
				kit.jetons = 10
				merk["gew"] = zaehler("einsaetze_gewonnen")
				merk["es"] = quelle("einsatz")
				_zaubere("VVQ")
				pruefe(kit.zauber._spell == "einsatz" and (kit.jetons == 10 or (kit.zauber.klein and kit.jetons == 12)), "VVQ Einsatz setzt keine Jetons (%d)" % kit.jetons)
			if bilder > 8 and sek() >= 1.2 and not merk.has("los"):
				merk["los"] = true
				pruefe(kit.zauber.misch.einsaetze.size() == 1, "Einsatzfeld liegt")
				kit.jetons = 0
				for o: Variant in merk["opfer"]:
					if is_instance_valid(o):
						(o as Gegner).leben = 5.0
						(o as Gegner).nimm_schaden(100.0)
			if merk.has("los") and sek() >= 1.7:
				pruefe(zaehler("einsaetze_gewonnen") == int(merk["gew"]) + 1, "Einsatz gewonnen")
				pruefe(int(Werte.PAUL_EGO["einsatz"]["lohn"]) == 8 and kit.jetons >= 8, "Einsatz gewonnen: +8 Jetons (%d)" % kit.jetons)
				pruefe(quelle("einsatz") > float(merk["es"]), "Gewinn-Knall trifft")
				weiter()
		31:
			# Einsatz verloren: nach 6 s ohne Kills der Stempel
			_ziele_boden(ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0))
			if bilder == 3:
				kit.jetons = 10
				merk["verl"] = zaehler("einsaetze_verloren")
				_zaubere("VVQ")
			if bilder > 3 and kit.zauber.misch.einsaetze.is_empty() and not merk.has("los") and sek() >= 2.0:
				merk["los"] = true
				pruefe(zaehler("einsaetze_verloren") == int(merk["verl"]) + 1, "Einsatz verloren (%.1f s)" % sek())
				pruefe(not kit.zauber.misch.stempel.is_empty(), "Stempel VERFEHLT")
				pruefe(sek() >= float(Werte.PAUL_EGO["einsatz"]["sek"]), "erst nach %s s" % str(Werte.PAUL_EGO["einsatz"]["sek"]))
				weiter()
			if sek() >= 9.0 and not merk.has("los"):
				pruefe(false, "Einsatz endet nicht")
				weiter()
		32:
			# Spiegelkabinett: drei Silhouetten, die Spiegel verschwinden nach 6 s
			if bilder == 3:
				_stelle()
				g.position = ego._fuss2d() + Vector2(0.0, 3.0 * Werte.ZELLE)
				var sil := _silhouette(4.0)
				merk["sil"] = sil
				_zaubere("VVX")
			if bilder > 3 and sek() >= 1.0 and not merk.has("los"):
				merk["los"] = true
				var sil: PaulSilhouette = merk["sil"]
				var spiegel := kit.silhouetten.filter(func(s: PaulSilhouette) -> bool: return s.spiegel)
				pruefe(kit.silhouetten.size() == 3 and spiegel.size() == 2, "Spiegelkabinett: drei Silhouetten (%d)" % kit.silhouetten.size())
				var abst := 0.0
				for s: PaulSilhouette in spiegel:
					abst += s.fuss2d.distance_to(sil.fuss2d) / Werte.ZELLE / 2.0
				pruefe(absf(abst - 2.0) < 0.3, "Spiegel 2 Felder neben der echten (%.2f)" % abst)
				sil.setze(sil.position, 8.0)
			if merk.has("los") and sek() >= 6.8:
				pruefe(kit.silhouetten.size() == 1 and not kit.silhouetten[0].spiegel, "Spiegel nach 6 s weg, die echte bleibt")
				weiter()
		33:
			# QVX Jackpot ohne drei gleiche: drei Minizauber nacheinander
			_ziele_boden(ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0))
			if bilder == 3:
				_keine_silhouette()
				var saat := _qvx_saat(false)
				pruefe(saat >= 0, "Startwert QVX ohne Jackpot (%d)" % saat)
				kit.zauber.rng.seed = saat
				kit.zauber.regen.clear()
				merk["jp"] = quelle("jackpot")
				merk["minis"] = kit.zauber.minis
				_zaubere("QVX")
				pruefe(kit.zauber._spell == "jackpot" and not kit.zauber.jackpot, "QVX: eigene Walzen %s" % str(kit.zauber._walzen))
			if bilder > 3 and sek() >= 1.8:
				pruefe(kit.zauber.minis == int(merk["minis"]) + 3, "drei Minizauber (%d)" % (kit.zauber.minis - int(merk["minis"])))
				var klein_ok := true
				for rg: Dictionary in kit.zauber.regen:
					if str(rg["quelle"]) == "jackpot" and not bool(rg["echo"]):
						klein_ok = klein_ok and absf(float(rg["r"]) / Werte.ZELLE - 1.2) < 0.01
				pruefe(klein_ok, "Mini-Goldregen hat Radius 1,2")
				weiter()
		34:
			# QVX drei gleiche: voller Zauber und Ringregen – jeder gekaufte Ring wirkt einmal
			_ziele_boden(ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0))
			if bilder == 3:
				merk["ringe"] = kit.f().ringe.duplicate()
				kit.f().ringe.assign(["markierung", "durchschuss"])
				g.position = ego._fuss2d() + Vector2(3.0 * Werte.ZELLE, 0.0)
				g.markiert = 0.0
				var saat := _qvx_saat(true)
				pruefe(saat >= 0, "Startwert QVX mit Jackpot (%d)" % saat)
				kit.zauber.rng.seed = saat
				merk["rr"] = kit.zauber.misch.ringregen_n
				merk["jps"] = zaehler("jackpots")
				_zaubere("QVX")
				pruefe(kit.zauber.jackpot, "QVX: drei gleiche %s" % str(kit.zauber._walzen))
			if bilder > 3 and sek() >= kit.zauber._walzen_dauer + 0.2 and not merk.has("los"):
				merk["los"] = true
				pruefe(kit.zauber.misch.ringregen_liste.size() == 1, "Ringregen kreist")
				pruefe(zaehler("jackpots") == int(merk["jps"]) + 1, "QVX-Jackpot gezählt")
			if merk.has("los") and sek() >= 3.8:
				pruefe(kit.zauber.misch.ringregen_n == int(merk["rr"]) + 2, "Ringregen: jeder der 2 Ringe wirkt einmal (%d)" % (kit.zauber.misch.ringregen_n - int(merk["rr"])))
				pruefe(g.markiert > 0.0, "Markierungsring hat gewirkt")
				kit.f().ringe.assign(merk["ringe"])
				weiter()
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
		40, 41, 42, 43, 44, 45, 46:
			_gacha_schritt()
		12, 13:
			# Zielvorschau und Zaubername – 12 von hinten, 13 in der Ego-Sicht
			_vorschau_schritt(schritt == 13)


const VORSCHAU_RADIUS := {"goldregen": ["goldregen", "radius"], "bannkreis": ["bannkreis", "radius"],
	"schmiergeld": ["schmiergeld", "radius"], "einsatz": ["einsatz", "radius"], "jackpot": ["jackpot", "kreis_radius"],
	"falschgeld": ["falschgeld", "knall_radius"], "inflation": ["", ""], "zaubertrick": ["", ""], "spiegel": ["", ""]}


func _slots(k: String) -> void:
	kit.zauber.slots.clear()
	for e in k:
		kit.zauber.slots.append(e)
	kit.zauber.abkling = 0.0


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
				pruefe(not d.is_empty() and absf(float(d["radius"]) - soll * Werte.ZELLE) < 0.01, "%s: Vorschau %s Radius %.1f = %.1f Felder" % [art, k, float(d.get("radius", -1.0)) / Werte.ZELLE, soll])
				pruefe(v.name_text() == "%s · %s" % [k, tr(str(PaulZauber.SPELL_NAME[spell]))], "%s: Name %s" % [art, v.name_text()])
			_slots("VVX")
			pruefe((v.daten()["umrisse"] as Array).size() == 2, "%s: Spiegelkabinett zeigt zwei Umrisse" % art)
			_slots("XXX")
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
				pruefe(kit.haende.koffer_auf() > 0.5, "Ego: Koffer hebt sich ins Bild")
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
			if kit.zauber.regen.size() <= int(merk["regen"]):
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
	pruefe(v.name_text() != "", "%s: Name über dem Fadenkreuz mit drei Slots" % art)
	pruefe(kit.leiste_symbol("zauber") == "goldregen" and PaulSymbole.hat("goldregen"), "%s: Symbol über [R] Goldregen" % art)
	kit.zauber.slots.pop_back()
	tippe("R")
	pruefe(not kit.zielt and kit.zauber.warum_nicht() == tr("Noch ein Element.") and kit.leiste_symbol("zauber") == "koffer" and PaulSymbole.hat("koffer"), "%s: zwei Slots – kein Zielmodus, „Noch ein Element.“, Koffer über [R]" % art)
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
	tippe("R")
	kit.jetons = 0
	tippe("X")
	pruefe(kit.zielt and kit.zauber.kombi() == "QQX" and v.name_text().ends_with(tr("Falschgeld")) and kit.leiste_symbol("zauber") == "falschgeld", "%s: X im Zielmodus – Name und Symbol folgen (%s)" % [art, v.name_text()])
	pruefe(kit.zielt and kit.zauber.warum_nicht() == "", "%s: Falschgeld ohne Jetons wirkbar – kein Grund" % art)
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
	for n: String in ["Steuerung", "Zaubern", "Walzen", "Jetons", "Silhouette", "Dash"]:
		pruefe(namen.has(tr(n)), "Übungsgelände: Paul-Kapitel %s" % n)
	pruefe(not namen.has(tr("Befehl 24")) and not namen.has(tr("Bewegung")), "Übungsgelände: keine Brakk-Kapitel bei Paul")
	var touch: Array = BrakkHilfe.kapitel_liste(false, true, "paul")
	pruefe(str(touch[0]["text"]).begins_with("Paul wirft"), "Übungsgelände: Paul-Kapitel am Handy")
	h.schliessen()


func _teil(n: int) -> void:
	merk["teil"] = n
	t0 = Time.get_ticks_msec()


## Startwert, bei dem die QVX-Walzen drei gleiche zeigen (`drei`) oder nicht.
func _qvx_saat(drei: bool) -> int:
	for s in range(1, 2000):
		kit.zauber.rng.seed = s
		kit.zauber.rolle_walzen("V", false)   # wie zaubern(): erst die gewöhnliche Rolle, dann die eigenen Walzen
		var w: Array[String] = []
		for i in 3:
			w.append(["Q", "X", "V"][kit.zauber.rng.randi_range(0, 2)])
		if (w.count(w[0]) == 3) == drei:
			return s
	return -1


## Startwert, bei dem zwei der drei Walzen das Element zeigen (reine Kombination).
func _klein_saat() -> int:
	for s in range(1, 2000):
		kit.zauber.rng.seed = s
		if kit.zauber.rolle_walzen("Q", true).count("Q") == 2:
			return s
	return -1


## Startwert, bei dem die Walzen einer Mischkombination (Element `e`) keinen Jackpot zeigen.
func _ohne_jackpot_saat(e: String) -> int:
	for s in range(1, 2000):
		kit.zauber.rng.seed = s
		if kit.zauber.rolle_walzen(e, false).count(e) < 3:
			kit.zauber.rng.seed = s
			return s
	return -1


## Startwert, bei dem die Walzen für eine reine Kombination einen Jackpot zeigen.
func _jackpot_saat() -> int:
	for s in range(1, 2000):
		kit.zauber.rng.seed = s
		if kit.zauber.rolle_walzen("Q", true).count("Q") == 3:
			return s
	return -1


# ------------------------------------------------------------------ Jetons, Gacha-Automat, Tränke

## 40 Jetons ohne Limit, Verlust bei Tod und Lebensverlust · 41 Automat (Bauphase, Nähe, Stufen, Ziehen, Gewichte) ·
## 42 Wirkung der sechs einfachen Tränke · 43 Ablauf nach der nächsten Welle · 44 Glückstrunk · 45/46 Granatwerfer.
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
			pruefe(ga.ziehen() and kit.jetons == 5 and int(ga.ergebnis["stufe"]) == 2 and tr_.stufe(str(ga.ergebnis["id"])) == 2, "Ziehen: 15 Jetons, Stufe II, %s" % str(ga.ergebnis))
			ga._zug = -1.0
			pruefe(ga.ziehen() and kit.jetons == 0 and tr_.aktiv.size() >= 1, "zweiter Zug in derselben Bauphase")
			ga._zug = -1.0
			pruefe(not ga.ziehen(), "ohne 5 Jetons kein Zug")
			kit.jetons = 47
			ga.alles()
			pruefe(ga.einsatz == 47 and ga.stufe_fuer(ga.einsatz) == 3, "„Alles“: 47 Jetons, Stufe III")
			tr_.rng.seed = 7
			var n1 := 0
			var n3 := 0
			for i in 4000:
				n1 += 1 if tr_.ziehe(1) in ["glueck", "granate"] else 0
				n3 += 1 if tr_.ziehe(3) in ["glueck", "granate"] else 0
			pruefe(absf(n1 / 4000.0 - 0.10) < 0.025 and absf(n3 / 4000.0 - 0.16) < 0.03, "Gewichte: selten %.1f %% (I), %.1f %% (III)" % [n1 / 40.0, n3 / 40.0])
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
			kit.zauber.rng.seed = 3
			var jp0 := 0
			for i in 3000:
				jp0 += 1 if kit.zauber.rolle_walzen("Q", false).count("Q") == 3 else 0
			tr_.gib("kasino", 4)
			var jp := 0
			var kl := 0
			for i in 3000:
				var wz := kit.zauber.rolle_walzen("Q", false).count("Q")
				jp += 1 if wz == 3 else 0
				kl += 1 if wz == 2 else 0
			pruefe(jp > jp0 * 2 and absf(jp / 3000.0 - 3.0 / 27.0) < 0.025, "Kasinotrank IV: Jackpot %.1f %% statt %.1f %%" % [jp / 30.0, jp0 / 30.0])
			pruefe(absf(kl / 3000.0 - minf(1.0 - 3.0 / 27.0, 3.0 * (1.0 / 9.0) * (2.0 / 3.0) * 3.0)) < 0.03, "Kasinotrank IV: Kleiner Gewinn %.1f %%" % (kl / 30.0))
			var jpr := 0
			for i in 2000:
				jpr += 1 if kit.zauber.rolle_walzen("Q", true).count("Q") == 3 else 0
			pruefe(absf(jpr / 2000.0 - 0.333) < 0.04, "Kasinotrank: reine Kombination Jackpot %.1f %% (höchstens 50 %%)" % (jpr / 20.0))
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
			springe(12)
