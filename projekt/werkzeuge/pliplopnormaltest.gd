extends SceneTree
## 8.12. (Paul, Block F2): PliPlop neu im Normalmodus (Irrtürmer).
##   1) Preis 100, je PliPlop das Doppelte, ohne Grenze (9.12., Paul; Kachel und Form-Bau), Erstattung nach dem Preis, den dieser gekostet hat
##   2) je Pfad die Kernwirkung: Kampfgestell (Doppellauf auf zwei Ziele, Rammsporn, Raketen), Karussell (kopiert Truppe,
##      ohne Truppe Grundwerte, zwei Arten), Breitwalze (hält Nahkämpfer, Zahnräder, Kanone, K.o. bis Rundenende)
##   3) Umdeutung alter Schlüssel (Flak, Schockwelle, Nagler) – Upgrade-Protokoll und Laden eines Stands
##   4) Umsetzen per [E]: rollt, schießt unterwegs nicht, meidet den Gegnerweg, blockiert ihn unterwegs nicht
##   5) Gesicht wechselt mit Pfad, Stufe und Zustand
##
## Aufruf: godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/pliplopnormaltest.gd

var fehler := 0
var bot: BotApi
var schritt := "start"
var s: Node
var k: Karte
var tf: Turmfeuer
var _gebaut: Array[Vector2i] = []


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_GRAFIK", "neu")
	Labor.sperren()


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _process(_delta: float) -> bool:
	match schritt:
		"start":
			var skript: GDScript = load("res://scripts/main.gd")
			skript.set("naechster_start", "sandbox")
			OS.set_environment("TD_KARTE_NAME", "paulland")
			Werte.setze_anfuehrer("irrtuermer")
			Werte.herausforderung = ""
			Zufall.gewuenscht = 4242
			var szene: Node = load("res://main.tscn").instantiate()
			root.add_child(szene)
			bot = BotApi.new(szene)
			schritt = "warte"
		"warte":
			if bot.bereit():
				s = bot.spiel
				k = s.karte
				tf = s.turmfeuer
				s.ohne_spuren = true
				Werte.setze_anfuehrer("irrtuermer")
				_alles()
				print("TEST PLIPLOP-NORMAL %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
				quit(0 if fehler == 0 else 1)
				return true
	return false


# ------------------------------------------------------------------ Aufbau

## Freies Feld mit `luft` freien Feldern ringsum, nicht auf dem Gegnerweg, ab Spalte `ab_x`.
func _frei(ab_x: int = 0, luft: int = 2) -> Vector2i:
	var weg := {}
	for z: Vector2i in k.pfad:
		weg[z] = true
	for x in range(maxi(Werte.ZONE_SPALTEN + 2, ab_x), Werte.SPALTEN - luft - 1):
		for y in range(luft + 1, Werte.ZEILEN - luft - 1):
			var gut := true
			for dy in range(-luft, luft + 1):
				for dx in range(-luft, luft + 1):
					var c := Vector2i(x + dx, y + dy)
					gut = gut and k.ist_frei(c) and not weg.has(c) and not k.checkpoints.has(c) and not k.ist_basis(c)
			if gut:
				return Vector2i(x, y)
	return Karte.KEINE


func _pliplop(z: Vector2i, pfad: String, stufe: int) -> void:
	if k.inhalt(z) != Karte.WALL:
		k.setze(z, Karte.WALL)
	k.baue_aus(z, Karte.TURM, "pliplop")
	k.turm_stufe[z] = stufe
	if pfad != "":
		k.turm_faehigkeit[z] = pfad
	tf.pp_leben[z] = tf.pp_leben_max(z)
	_gebaut.append(z)


func _gegner(typ: String, pos: Vector2, leben: float = 1.0e6) -> Gegner:
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, k, typ, 1.0, k.zelle_bei(pos), 0)
	g.position = pos
	g.max_leben = leben
	g.leben = leben
	s.gegner.append(g)
	return g


func _truppe(typ: String, pos: Vector2) -> Einheit:
	var e := Einheit.new()
	s.figuren.add_child(e)
	e.start(s, k, typ, k.zelle_bei(pos), 0)
	e.position = pos
	s.einheiten.append(e)
	return e


func _raeumen() -> void:
	for x: Variant in s.gegner.duplicate():
		s.gegner_entfernt(x)
	for x: Variant in s.einheiten.duplicate():
		if x is Einheit and not x is Kommandant:
			s.einheiten.erase(x)
			(x as Node).queue_free()
	for z: Vector2i in _gebaut:
		if k.inhalt(z) != Karte.FREI:
			k.entferne(z)
	_gebaut.clear()
	tf.abkling.clear()
	tf.pp_rollt.clear()
	tf.pp_runde_ende()


func _laufen(sek: float) -> void:
	var dt := 0.05
	var t := 0.0
	while t < sek:
		tf.pp_takt(dt)
		tf.tick(dt)
		s._kampf_sek += dt
		t += dt


# ------------------------------------------------------------------ Prüfungen

func _alles() -> void:
	_preise()
	_raeumen()
	_kampfgestell()
	_raeumen()
	_karussell()
	_raeumen()
	_breitwalze()
	_raeumen()
	_umdeutung()
	_raeumen()
	_rollen()
	_raeumen()
	_neben()
	_raeumen()
	_kreuz()
	_raeumen()
	_menue()
	_raeumen()
	_gesicht()


func _preise() -> void:
	s.budget = 10000
	s.phase = s.Phase.BAU
	var reihe: Array[int] = [100, 200, 400, 800]   # 9.12. (Paul): verdoppelt sich, ohne Deckel
	_pruefe(Werte.pliplop_preis(0) == 100 and Werte.pliplop_preis(1) == 200 and Werte.pliplop_preis(3) == 800 and Werte.pliplop_preis(9) == 51200, "Preis 100, dann je PliPlop ×2, ohne Deckel")
	var gebaut: Array[Vector2i] = []
	var ab := Werte.ZONE_SPALTEN + 3
	for i in 4:
		var z := _frei(ab, 2)
		ab = z.x + 4
		var vorher: int = s.budget
		var wall: int = s.kosten_bei(z, Karte.WALL)
		var ok: bool = bot.wunschturm(z, "pliplop")["ok"]
		_pruefe(ok and FigurIrrtuermer.ist_pliplop_auf(k, z), "PliPlop %d gebaut" % (i + 1))
		_pruefe(vorher - s.budget == wall + reihe[i], "PliPlop %d kostet %d (+ Erdwall %d), bezahlt %d" % [i + 1, reihe[i], wall, vorher - s.budget])
		_pruefe(int(k.pp_preis.get(z, -1)) == reihe[i], "Preis gemerkt: %d" % int(k.pp_preis.get(z, -1)))
		gebaut.append(z)
		_gebaut.append(z)
	var z4 := _frei(ab, 2)
	s.turm_wunsch = "pliplop"
	_pruefe(s.wunsch_hindernis(z4) == "", "Fünfter ist erlaubt (ohne Deckel): „%s“" % s.wunsch_hindernis(z4))
	s.turm_wunsch = ""
	k.setze(z4, Karte.WALL)
	_gebaut.append(z4)
	_pruefe(k.turm_form(z4) == "pliplop" and s.bau_hindernis(z4, Karte.TURM) == "", "Form-Bau: auch ohne Deckel")
	# Erstattung: nach der Bauphase (nicht mehr „frisch“) zählt der Preis dieses PliPlop
	s._bezahlt.clear()
	var mitte: Vector2i = gebaut[1]
	var erwartet := roundi((reihe[1] + s.kosten_bei(mitte, Karte.WALL)) * Werte.erstattung())
	_pruefe(s.erstattung(mitte) == erwartet, "Erstattung des zweiten (nach der Bauphase): %d (erwartet %d)" % [s.erstattung(mitte), erwartet])
	s.turm_wunsch = ""


func _kampfgestell() -> void:
	var z := _frei(Werte.ZONE_SPALTEN + 3, 3)
	_pliplop(z, "kampfgestell", 2)
	var g1 := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.0, 0))
	var g2 := _gegner("hund", k.mitte(z) + Vector2(-Werte.ZELLE * 2.0, 0))
	_laufen(0.06)
	_pruefe(g1.leben < 1.0e6 and g2.leben < 1.0e6, "Kampfgestell: Doppellauf trifft zwei Ziele (%.0f / %.0f)" % [1.0e6 - g1.leben, 1.0e6 - g2.leben])
	_raeumen()
	_pliplop(z, "kampfgestell", 3)
	var nah := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 0.9, 0))
	var vorher := nah.position
	tf._pp_nebenwirkung(z, "kampfgestell", tf.pp_werte(z), k.mitte(z), Werte.ZELLE * 3.0, 0.01)
	_pruefe(1.0e6 - nah.leben >= 30.0 and nah.position.distance_to(k.mitte(z)) > vorher.distance_to(k.mitte(z)), "Rammsporn: 30 Schaden und Stoß zurück")
	_raeumen()
	_pliplop(z, "kampfgestell", 4)
	var ziele: Array[Gegner] = []
	for i in 4:
		ziele.append(_gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.5, 0).rotated(TAU * i / 4.0 + 0.3)))
	tf._pp_nebenwirkung(z, "kampfgestell", tf.pp_werte(z), k.mitte(z), Werte.ZELLE * 3.0, 0.01)
	var getroffen := ziele.filter(func(g: Gegner) -> bool: return g.leben <= 1.0e6 - 20.0).size()
	_pruefe(getroffen == 4, "Raketenkapsel: vier verschiedene Ziele (%d)" % getroffen)


## Erdwall mit Stellung auf `st`; mit `typ` sitzt dort gleich eine Truppe.
func _stellung(st: Vector2i, typ: String = "", karte_name: String = "") -> Einheit:
	k.setze(st, Karte.WALL)
	k.ausbau[st] = Karte.STELLUNG
	_gebaut.append(st)
	return null if typ == "" else _setze_rein(st, typ, karte_name)


func _setze_rein(st: Vector2i, typ: String, karte_name: String = "") -> Einheit:
	var e := _truppe(typ, k.mitte(st))
	e.posten_zelle = st
	e.zustand = Einheit.Zustand.AUF_POSTEN
	e.wahl2 = karte_name
	k.posten[st] = e
	return e


func _faellt(e: Einheit) -> void:
	k.posten.erase(e.posten_zelle)
	s.einheiten.erase(e)
	e.free()


func _karussell() -> void:
	s.phase = s.Phase.KAMPF
	var z := _frei(Werte.ZONE_SPALTEN + 3, 3)
	var mal := Werte.mod_faktor("turm_schaden")
	var ost := k.mitte(z) + Vector2(Werte.ZELLE * 2.0, 0)
	var kar := tf.karussell
	_pliplop(z, "karussell", 2)
	_pruefe(is_equal_approx(float(k.turm_wert(z, "schaden")), 14.0 * mal) and is_equal_approx(float(k.turm_wert(z, "abklingzeit")), 0.6), "Karussell: Grundwerte 14 Schaden, 0,6 s")
	# Vorbeilaufende Truppe bindet nicht
	_truppe("scharfschuetze", k.mitte(z) + Vector2(0, Werte.ZELLE))
	var g := _gegner("hund", ost)
	_laufen(0.4)
	_pruefe(kar.gebunden(z).is_empty() and absf((1.0e6 - g.leben) - 14.0 * mal) < 0.1, "Truppe am Boden bindet nicht, Grundschuss (%.1f)" % (1.0e6 - g.leben))
	_raeumen()
	# Bauphase: Vorschau auf die nächste Stellung, auch leer
	_pliplop(z, "karussell", 2)
	var nah := z + Vector2i(0, 2)
	var fern := z + Vector2i(0, -3)
	_stellung(nah)
	_stellung(fern)
	_stellung(z + Vector2i(3, 3))   # 4,2 Felder: zu weit
	s.phase = s.Phase.BAU
	_laufen(0.4)
	_pruefe(kar.plaetze[z].size() == 1 and kar.plaetze[z][0]["st"] == nah and kar.gebunden(z).is_empty(), "Bauphase: zeigt die nächste Stellung, noch leer")
	k.auswahl = z
	_pruefe(kar._ziele(z).size() == 1, "Bauphase: Holo-Linie beim angeklickten PliPlop")
	k.auswahl = Karte.KEINE
	_pruefe(kar._ziele(z).is_empty(), "Bauphase: ohne Klick keine Linie")
	# Welle: wer dort Platz nimmt, wird gebunden; Nachrücker übernimmt; nach 8 s sucht er neu
	s.phase = s.Phase.KAMPF
	var weit := _setze_rein(fern, "technogunner")
	_laufen(0.4)
	_pruefe(kar.gebunden(z).is_empty(), "Reiter wartet auf die vorhergesagte Stellung")
	var e := _setze_rein(nah, "scharfschuetze")
	_laufen(0.4)
	_pruefe(kar.gebunden(z) == [e] and kar._ziele(z).size() == 1, "Truppe in der Stellung bindet, Holo-Linie steht")
	_faellt(e)
	_laufen(3.0)
	_pruefe(kar.gebunden(z).is_empty(), "Truppe gefallen: der Reiter wartet (3 s)")
	e = _setze_rein(nah, "plasmawerfer")
	_laufen(0.4)
	_pruefe(kar.gebunden(z) == [e], "Nachrücker in derselben Stellung übernimmt")
	_faellt(e)
	_laufen(9.0)
	_pruefe(kar.gebunden(z) == [weit], "8 s leer: der Reiter sucht sich die nächste besetzte Stellung")
	weit.klon = true
	_laufen(0.4)
	_pruefe(kar.gebunden(z).is_empty(), "Klone zählen nicht")
	_raeumen()
	_eigenarten(z, nah, fern)
	s.phase = s.Phase.BAU


func _eigenarten(z: Vector2i, nah: Vector2i, fern: Vector2i) -> void:
	var kar := tf.karussell
	var mal := Werte.mod_faktor("turm_schaden")
	var schuss := 14.0 * mal
	# Schicht A (Pfadstufe 1: ohne Karte)
	_pliplop(z, "karussell", 2)
	_stellung(nah, "technogunner", "sperrfeuer")
	_laufen(0.4)
	var m := kar.mod(z, tf.pp_werte(z))
	_pruefe(is_equal_approx(float(m["pause"]), 1.0 / 1.2) and (m["es"] as Array).is_empty(), "Technogunner: 20 % schneller, ohne Projektor-Ring keine Karte")
	_raeumen()
	_pliplop(z, "karussell", 2)
	_stellung(nah, "scharfschuetze")
	_laufen(0.4)
	var g := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 3.8, 0))
	tf.abkling.clear()
	_laufen(0.06)
	_pruefe(absf((1.0e6 - g.leben) - schuss) < 0.1, "Scharfschütze: +1 Reichweite (trifft auf 3,8 Felder)")
	_raeumen()
	_pliplop(z, "karussell", 2)
	_stellung(nah, "plasmawerfer")
	_laufen(0.4)
	var a := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.0, 0))
	var b := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.6, 0))
	tf.abkling.clear()
	_laufen(0.06)
	var summe := 2.0e6 - a.leben - b.leben
	_pruefe(absf(summe - schuss * 1.5) < 0.1 and a.leben < 1.0e6 and b.leben < 1.0e6, "Plasmawerfer: Treffer streift den Nachbarn mit 50 %% (%.1f)" % summe)
	_raeumen()
	# Schicht B (Projektor-Ring)
	_pliplop(z, "karussell", 3)
	_stellung(nah, "scharfschuetze", "kaliber")
	_laufen(0.4)
	g = _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.0, 0))
	var vorher := g.position
	tf.abkling.clear()
	_laufen(0.06)
	_pruefe(absf((1.0e6 - g.leben) - schuss * 1.4) < 0.1 and g.position != vorher, "Projektor-Ring: Kaliber +40 %% und Rückstoß (%.1f)" % (1.0e6 - g.leben))
	_raeumen()
	_pliplop(z, "karussell", 3)
	_stellung(nah, "technogunner", "feuerleitung")
	_laufen(0.4)
	_pruefe(is_equal_approx(float(kar.mod(z, tf.pp_werte(z))["pause"]), 1.0 / 1.2 / Werte.FEUERLEITUNG_TAKT) and s.stufenwerk.leit_takt(nah) < 1.0, "Projektor-Ring: Feuerleitung wirkt auch auf die Stellung daneben")
	_raeumen()
	_pliplop(z, "karussell", 3)
	_stellung(nah, "plasmawerfer", "plasmaleitung")
	g = _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.0, 0))
	s.stufenwerk.pfuetzen.clear()
	_laufen(0.7)
	_pruefe(not s.stufenwerk.pfuetzen.is_empty() and is_equal_approx(float(s.stufenwerk.pfuetzen[0]["radius"]), Werte.BESATZUNG_PFUETZE_RADIUS), "Projektor-Ring: Plasmaleitung legt große Pfützen")
	s.stufenwerk.pfuetzen.clear()
	_raeumen()
	# Doppelsattel
	_pliplop(z, "karussell", 4)
	_stellung(nah, "technogunner", "sperrfeuer")
	var zwei := _stellung(fern, "scharfschuetze", "panzerknacker")
	_laufen(0.4)
	m = kar.mod(z, tf.pp_werte(z))
	_pruefe((m["es"] as Array).size() == 2 and is_equal_approx(float(m["pause"]), 1.0 / 1.2) and is_equal_approx(float(m["reichweite"]), 1.0), "Doppelsattel: zwei Arten, beide Eigenarten, beide Karten")
	g = _gegner("koloss" if Werte.GEGNER.has("koloss") else "belagerung", k.mitte(z) + Vector2(Werte.ZELLE * 2.0, 0))
	tf.abkling.clear()
	_laufen(1.1)
	_pruefe(int(kar._sperrfeuer[z][1]) >= 2 and int(zwei.sf_n) == 0, "… beide Karten wirken im selben Schuss, der Zähler der Truppe bleibt ihrer")
	_raeumen()
	_pliplop(z, "karussell", 4)
	_stellung(nah, "technogunner", "sperrfeuer")
	_stellung(fern, "technogunner", "panzerknacker")
	_laufen(0.4)
	m = kar.mod(z, tf.pp_werte(z))
	_pruefe((m["es"] as Array).size() == 2 and is_equal_approx(float(m["pause"]), 1.0 / 1.2), "Doppelsattel, zweimal dieselbe Art: Eigenart einmal, beide Karten")
	_raeumen()
	_pliplop(z, "karussell", 4)
	_stellung(nah, "scharfschuetze", "kaliber")
	_stellung(fern, "scharfschuetze", "kaliber")
	_laufen(0.4)
	m = kar.mod(z, tf.pp_werte(z))
	_pruefe((m["es"] as Array).size() == 1 and is_equal_approx(float(m["schaden"]), 1.4), "Zwei gleiche Karten zählen einmal")
	_raeumen()
	# Schaden je Sekunde gegen den alten Wert (70 % der Truppe; ohne Truppe 8 Schaden alle 0,8 s)
	for typ: String in ["", "technogunner", "scharfschuetze", "plasmawerfer"]:
		for gruppe: bool in [false, true]:
			_pliplop(z, "karussell", 2)
			var t: Einheit = _stellung(nah, typ) if typ != "" else null
			var gg: Array[Gegner] = [_gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.0, 0))]
			if gruppe:
				gg.append(_gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.4, Werte.ZELLE * 0.3)))
				gg.append(_gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.4, -Werte.ZELLE * 0.3)))
			_laufen(0.4)
			for x in gg:
				x.leben = 1.0e6
			_laufen(30.0)
			var neu := 0.0
			for x in gg:
				neu += (1.0e6 - x.leben) / 30.0
			var alt := (float(t.daten["schaden"]) * 0.7 / float(t.daten["abklingzeit"]) if t != null else 10.0) * mal
			print("TABELLE %-15s %-11s alt %5.1f/s  neu %5.1f/s" % [typ if typ != "" else "ohne", "3 Gegner" if gruppe else "1 Gegner", alt, neu])
			_raeumen()


func _breitwalze() -> void:
	var z := _frei(Werte.ZONE_SPALTEN + 3, 3)
	_pliplop(z, "breitwalze", 2)
	s.phase = s.Phase.KAMPF
	var g := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 1.0, 0))
	tf.pp_takt(0.02)
	var vorher := g.position
	var leben_vorher := float(tf.pp_leben[z])
	for i in 120:
		g._physics_process(0.0)
	_pruefe(g.position.distance_to(vorher) < 2.0, "Breitwalze hält den Nahkämpfer fest")
	_pruefe(float(tf.pp_leben[z]) < leben_vorher, "… und er schlägt auf sie (%.0f → %.0f)" % [leben_vorher, float(tf.pp_leben[z])])
	tf.pp_treffer(z, 1.0e6)
	_pruefe(k.pp_ko.has(z) and tf.walze_bei(k.mitte(z), 1.0) == Karte.KEINE, "Fällt sie, ist sie K.o. und hält nicht mehr")
	tf.abkling.clear()
	_laufen(1.0)
	tf.pp_runde_ende()
	_pruefe(not k.pp_ko.has(z) and is_equal_approx(float(tf.pp_leben[z]), tf.pp_leben_max(z)), "Rundenende: wieder auf, Leben voll")
	s.phase = s.Phase.BAU
	_raeumen()
	_pliplop(z, "breitwalze", 3)
	var nah := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 0.9, 0))
	tf._pp_nebenwirkung(z, "breitwalze", tf.pp_werte(z), k.mitte(z), Werte.ZELLE * 2.0, 1.0)
	_pruefe(absf((1.0e6 - nah.leben) - 15.0) < 0.5, "Zahnräder: 15 Schaden je Sekunde (%.1f)" % (1.0e6 - nah.leben))
	_raeumen()
	_pliplop(z, "breitwalze", 4)
	var a := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.0, 0))
	var b := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.0, Werte.ZELLE * 0.3))
	tf.tick(0.01)
	_pruefe(a.leben <= 1.0e6 - 59.0 and b.leben <= 1.0e6 - 59.0, "Kanone: 60 Schaden auf Fläche (beide getroffen)")


func _umdeutung() -> void:
	_pruefe(Werte.pp_pfad("flak") == "kampfgestell" and Werte.pp_pfad("schockwelle") == "breitwalze" and Werte.pp_pfad("nagler") == "kampfgestell", "Alte Schlüssel umgedeutet")
	var z := _frei(Werte.ZONE_SPALTEN + 3, 2)
	_pliplop(z, "", 1)
	s.budget = 5000
	s.phase = s.Phase.BAU
	_pruefe(tf.werte_pliplop_auf(z, "nagler") and str(k.turm_faehigkeit.get(z, "")) == "kampfgestell", "Upgrade mit altem Namen (Protokoll) → Kampfgestell")
	# Stand laden (Zwischenstand/Phantom): Feld 7 = Pfad
	var stand := {"waelle": [[z.x, z.y, "turm", false, [], 3, "schockwelle", "pliplop"]], "fabriken": [], "batterien": []}
	s._setze_stand(stand)
	_pruefe(str(k.turm_art.get(z, "")) == "pliplop" and str(k.turm_faehigkeit.get(z, "")) == "breitwalze", "Stand mit „Schockwelle“ geladen → Breitwalze (%s)" % str(k.turm_faehigkeit.get(z, "")))
	tf.pp_takt(0.01)
	_pruefe(tf.pp_leben_max(z) > 0.0 and tf.walze_bei(k.mitte(z) + Vector2(Werte.ZELLE, 0), 1.0) == z, "… und hält als Walze (Leben aus dem Pfad)")


func _rollen() -> void:
	var alt := _frei(Werte.ZONE_SPALTEN + 3, 2)
	_pliplop(alt, "kampfgestell", 2)
	# Ziel auf der anderen Seite des Gegnerwegs: er darf ihn nur kreuzen, wenn es nicht anders geht
	var neu := _frei(alt.x + 5, 2)
	_pruefe(tf.pp_rolle_los(alt, neu), "Rollen gestartet %s → %s" % [str(alt), str(neu)])
	_pruefe(FigurIrrtuermer.ist_pliplop_auf(k, alt) and k.inhalt(neu) == Karte.FREI, "Unterwegs: noch nicht umgezogen, Ziel noch frei (blockiert nicht)")
	var g := _gegner("hund", k.mitte(alt) + Vector2(Werte.ZELLE * 1.5, 0))
	tf.tick(0.05)
	_pruefe(is_equal_approx(g.leben, 1.0e6), "Unterwegs schießt er nicht")
	var weg: Array[Vector2i] = tf._pp_rollweg(alt, neu)
	var auf_weg := 0
	for c in weg:
		if k.pfad.has(c):
			auf_weg += 1
	_pruefe(weg.size() >= 2 and weg[0] == alt and weg[-1] == neu, "Rollweg von alt nach neu (%d Felder, %d auf dem Gegnerweg)" % [weg.size(), auf_weg])
	var n := 0
	while tf.pp_rollt.has(alt) and n < 2000:
		tf.pp_takt(0.02)
		n += 1
	_pruefe(FigurIrrtuermer.ist_pliplop_auf(k, neu) and not FigurIrrtuermer.ist_pliplop_auf(k, alt), "Angekommen nach %.1f s" % (n * 0.02))
	_pruefe(str(k.turm_faehigkeit.get(neu, "")) == "kampfgestell" and int(k.turm_stufe.get(neu, 1)) == 2, "Pfad und Stufe ziehen mit")
	_gebaut.append(neu)
	# Über den Gegnerweg: nur kreuzen, nicht entlangrollen
	var weg_set := {}
	for c: Vector2i in k.pfad:
		weg_set[c] = true
	var start := Karte.KEINE
	var ziel := Karte.KEINE
	for c: Vector2i in k.pfad:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var a := c - d * 3
			var b := c + d * 3
			if start == Karte.KEINE and k.ist_frei(a) and k.ist_frei(b) and not weg_set.has(a) and not weg_set.has(b) and a.x > Werte.ZONE_SPALTEN + 1 and b.x > Werte.ZONE_SPALTEN + 1:
				start = a
				ziel = b
	if start == Karte.KEINE:
		_pruefe(true, "(kein Feldpaar über den Gegnerweg gefunden)")
		return
	var kreuz: Array[Vector2i] = tf._pp_rollweg(start, ziel)
	var drauf := kreuz.filter(func(c: Vector2i) -> bool: return weg_set.has(c)).size()
	_pruefe(kreuz.size() >= 2 and kreuz[-1] == ziel and drauf <= 3, "Über den Gegnerweg %s → %s: %d Felder, davon %d auf dem Weg" % [str(start), str(ziel), kreuz.size(), drauf])


func _gesicht() -> void:
	_pruefe(PliplopBild.ausdruck("", 1) == "freundlich", "Gesicht: Grundform freundlich")
	_pruefe(PliplopBild.ausdruck("kampfgestell", 2) == "entschlossen" and PliplopBild.ausdruck("kampfgestell", 4) == "wuetend", "Gesicht: Kampfgestell entschlossen → wütend")
	_pruefe(PliplopBild.ausdruck("karussell", 2) == "zwinkern" and PliplopBild.ausdruck("karussell", 3) == "gross" and PliplopBild.ausdruck("karussell", 4) == "hoch", "Gesicht: Karussell zwinkernd → große Augen → ^ ^")
	_pruefe(PliplopBild.ausdruck("breitwalze", 2) == "stoisch" and PliplopBild.ausdruck("breitwalze", 4) == "grimmig", "Gesicht: Breitwalze stoisch → grimmig")
	_pruefe(PliplopBild.gesicht("ko", 0) != null and PliplopBild.gesicht("ko", 2) == null, "Gesicht nur in Richtungen mit Display")
	_pruefe(PliplopBild.aufsatz("kampfgestell", 4) != null and PliplopBild.aufsatz("", 1) == null, "Aufsätze je Pfad und Stufe")
	# 9.12. (Paul): eigene PixelLab-Blätter je Pfad und Stufe (8 Richtungen × 7 Bilder)
	var fehlt: Array[String] = []
	for p in ["kampfgestell", "karussell", "breitwalze"]:
		for st in [2, 3, 4]:
			for art in ["rollen", "schuss", "stuetzen"]:
				var pfad := Platzhalter.pp_blatt(art, p, st)
				var tex: Texture2D = load(Werte.NEU + pfad) if ResourceLoader.exists(Werte.NEU + pfad) else null
				if not Platzhalter.pp_eigenes_blatt(p, st, art) or tex == null or tex.get_size() != Vector2(448, 512):
					fehlt.append("%s%d_%s" % [p, st - 1, art])
	_pruefe(fehlt.is_empty(), "Pfadblätter: alle 27 da (448×512), fehlen: %s" % [fehlt])
	_pruefe(Platzhalter.pp_blatt("stuetzen", "", 1) == "tuerme/pliplop/pliplop_stuetzen.png" and Platzhalter.pp_blatt("rollen", "karussell", 1) == "tuerme/pliplop/pliplop_rollen.png", "Pfadblätter: Grundform behält das alte Blatt")
	# 9.12. (Paul): Gesicht auch auf den Pfadblättern (Display je Bild eingemessen); PliPlop steht auf dem Boden
	var mit := 0
	var ohne_sw := 0
	for p in ["kampfgestell", "karussell", "breitwalze"]:
		for st in [1, 2, 3]:
			for art in ["rollen", "schuss", "stuetzen"]:
				var blatt := "pliplop_%s%d_%s" % [p, st, art]
				for sp in 7:
					if PliplopBild.gesicht_blatt(blatt, 0, sp, "wuetend") != null:
						mit += 1
					if PliplopBild.gesicht_blatt(blatt, 7, sp, "ko") == null:
						ohne_sw += 1
	_pruefe(mit >= 160 and ohne_sw <= 30, "Pfadblätter: Gesicht in Blickrichtung S (%d/189 Bilder), SW ohne Display: %d" % [mit, ohne_sw])
	_pruefe(PliplopBild.gesicht_blatt("pliplop_kampfgestell1_stuetzen", 2, 6, "wuetend") == null, "Pfadblätter: kein Gesicht von der Seite")
	var zf := _frei()
	_pliplop(zf, "breitwalze", 3)
	_pruefe(k.pp_flach(zf) and k.inhalt(zf) == Karte.WALL, "PliPlop auf dem Boden gezeigt, Feld bleibt Hindernis")


## 8.12. (Paul): übergreifende Upgrades – Hauptpfad bis 3, ein Nebenpfad bis 2.
func _neben() -> void:
	s.phase = s.Phase.BAU
	s.budget = 10000
	var z := _frei(Werte.ZONE_SPALTEN + 3, 3)
	_pliplop(z, "", 1)
	_pruefe(not tf.werte_pliplop_auf(z, "neben:breitwalze"), "Nebenpfad erst nach dem Hauptpfad")
	_pruefe(tf.werte_pliplop_auf(z, "kampfgestell"), "Hauptpfad Kampfgestell")
	_pruefe(not tf.werte_pliplop_auf(z, "neben:kampfgestell"), "Nebenpfad nicht gleich dem Hauptpfad")
	var vorher: int = s.budget
	_pruefe(tf.werte_pliplop_auf(z, "neben:breitwalze") and vorher - s.budget == Werte.kosten_pliplop_neben()[0], "Nebenpfad Breitwalze 1 (%d)" % (vorher - s.budget))
	_pruefe(not tf.werte_pliplop_auf(z, "neben:karussell"), "Dritter Pfad bleibt zu")
	_pruefe(tf.werte_pliplop_auf(z, "neben:breitwalze") and tf.pp_neben_stufe(z) == 2, "Nebenpfad Breitwalze 2")
	_pruefe(not tf.werte_pliplop_auf(z, "neben:breitwalze"), "Nebenpfad höchstens Stufe 2")
	_pruefe(tf.werte_pliplop_auf(z, "kampfgestell") and tf.werte_pliplop_auf(z, "kampfgestell") and int(k.turm_stufe[z]) == 4, "Hauptpfad weiter bis Stufe 4")
	var w := tf.pp_werte(z)
	_pruefe(int(w.get("schuesse", 0)) == 2 and w.has("raketen_takt") and bool(w.get("halten", false)) and float(w.get("zahn_dps", 0)) == 15.0 and float(w.get("leben", 0)) == 400.0,
		"Kampfgestell 3 + Breitwalze 2: Doppellauf, Raketen, Halten, Zahnräder, 400 Leben")
	_pruefe(absf(float(k.turm_wert(z, "schaden")) - 12.0 * Werte.mod_faktor("turm_schaden")) < 0.01, "Grundwerte bleiben die des Hauptpfads")
	tf.pp_takt(0.01)
	_pruefe(tf.walze_bei(k.mitte(z) + Vector2(Werte.ZELLE, 0), 1.0) == z, "… und hält Nahkämpfer")
	# Erstattung nach der Bauphase: drei Stufen und zwei Nebenstufen (Irrtürmer: Stufenpreise × 0,75)
	s._bezahlt.clear()
	var st: Array[int] = Werte.kosten_pliplop_stufen()
	var nb: Array[int] = Werte.kosten_pliplop_neben()
	var soll := roundi((Werte.KOSTEN_PLIPLOP + s.kosten_bei(z, Karte.WALL) + st[0] + st[1] + st[2] + nb[0] + nb[1]) * Werte.erstattung())
	_pruefe(absi(s.erstattung(z) - soll) <= 1, "Erstattung mit Nebenpfad: %d (erwartet %d)" % [s.erstattung(z), soll])
	# Speichern und Laden (Zwischenstand-Format) behält Nebenpfad und Preis
	k.pp_preis[z] = 500
	var stand: Dictionary = Phantom._stand(s._zellen_jetzt(), {})
	s._setze_stand(stand)
	_pruefe(tf.pp_neben_pfad(z) == "breitwalze" and tf.pp_neben_stufe(z) == 2 and int(k.pp_preis.get(z, 0)) == 500, "Zwischenstand: Nebenpfad und Preis bleiben (%s)" % str(k.pp_neben.get(z, {})))
	_gebaut.append(z)
	_raeumen()
	# Breitwalze 4 + Kampfgestell neben: Kanone bleibt ein Schuss (Fläche), Rammsporn ab Neben 2
	_pliplop(z, "breitwalze", 4)
	k.pp_neben[z] = {"pfad": "kampfgestell", "stufe": 2}
	w = tf.pp_werte(z)
	_pruefe(w.has("flaeche") and w.has("sporn_takt") and float(w["leben"]) == 500.0, "Breitwalze 3 + Kampfgestell 2: Kanone, Rammsporn, 500 Leben")
	_raeumen()
	# Kampfgestell + Karussell neben: der Doppellauf schießt beide Male mit der übernommenen Eigenart
	s.phase = s.Phase.KAMPF
	_pliplop(z, "kampfgestell", 2)
	k.pp_neben[z] = {"pfad": "karussell", "stufe": 1}
	_stellung(z + Vector2i(0, 2), "plasmawerfer", "ueberladung")
	_laufen(0.4)
	tf.abkling.clear()
	var g1 := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.0, 0))
	var g3 := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.5, 0))
	_laufen(0.06)
	var grund := float(k.turm_wert(z, "schaden"))
	var summe := 2.0e6 - g1.leben - g3.leben
	_pruefe(absf(summe - grund * 2.0 * 1.5) < 0.1, "Kampfgestell + Reiter: zwei Schüsse, jeder streift (%.1f, erwartet %.1f)" % [summe, grund * 3.0])
	k.pp_neben[z] = {"pfad": "karussell", "stufe": 2}
	_pruefe(is_equal_approx(float(tf.karussell.mod(z, tf.pp_werte(z))["schaden"]), Werte.UEBERLADUNG_SCHADEN), "Nebenpfad Stufe 2: auch die Karte (Überladung)")
	_raeumen()
	# Karussell + Kampfgestell neben: jeder Schuss doppelt
	_pliplop(z, "karussell", 2)
	k.pp_neben[z] = {"pfad": "kampfgestell", "stufe": 1}
	var a := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE * 2.0, 0))
	var b := _gegner("hund", k.mitte(z) + Vector2(-Werte.ZELLE * 2.0, 0))
	_laufen(0.06)
	_pruefe(a.leben < 1.0e6 and b.leben < 1.0e6, "Karussell + Doppellauf: trifft zwei Ziele")
	s.phase = s.Phase.BAU
	_pruefe(PliplopBild.aufsatz("kampfgestell", 2) != null, "Aufsatz des Nebenpfads")


## Ausbaumenü: drei Pfadzeilen wie bei der Batterie.
func _menue() -> void:
	for name: String in Werte.PLIPLOP_TURM:
		for haupt: bool in [true, false]:
			for st: Array in Lexikon.pliplop_stufen(name, haupt):
				_pruefe(st.size() == 2 and str(st[0]) != "" and str(st[1]) != "", "Stufe mit Name und Text: %s" % str(st[0]))
	s.phase = s.Phase.BAU
	s.budget = 10000
	var z := _frei(Werte.ZONE_SPALTEN + 3, 3)
	_pliplop(z, "", 1)
	var m: Fabrikmenue = s._fabrikmenue
	m.oeffne(z)
	_pruefe(m._tipps.keys() == Werte.PLIPLOP_TURM.keys() and m._truppen_knoepfe.size() == 3, "Menü: drei Pfadzeilen")
	m.taste(KEY_W)
	m._baue()
	_pruefe(tf.pp_pfad(z) == "karussell" and int(k.turm_stufe[z]) == 2, "Menü: [W] wählt Karussell als Hauptpfad")
	m.taste(KEY_U)
	m._baue()
	_pruefe(int(k.turm_stufe[z]) == 3, "Menü: [U] baut den Hauptpfad aus")
	for i in 3:   # der dritte Druck trifft die fertige Zeile
		(m._tipps["breitwalze"]["feld"] as Button).pressed.emit()
		m._baue()
	_pruefe(tf.pp_neben_pfad(z) == "breitwalze" and tf.pp_neben_stufe(z) == 2, "Menü: Zeile Breitwalze kauft den Nebenpfad bis Stufe 2")
	_pruefe(float(tf.pp_leben[z]) == tf.pp_leben_max(z) and tf.pp_leben_max(z) == 400.0, "Nebenpfad Breitwalze kommt mit vollem Leben (%.0f)" % float(tf.pp_leben[z]))
	var vorher: int = s.budget
	(m._tipps["kampfgestell"]["feld"] as Button).pressed.emit()
	_pruefe(s.budget == vorher and tf.pp_neben_pfad(z) == "breitwalze", "Menü: gesperrter Pfad kauft nichts")
	m.schliesse()
	_raeumen()


## Haupt- und Nebenpfad übers Kreuz (Werte.PFAD_KREUZ)
func _kreuz() -> void:
	s.phase = s.Phase.KAMPF
	var z := _frei(Werte.ZONE_SPALTEN + 3, 3)
	# Doppellauf × Karussell: ein Reiter mehr
	_pliplop(z, "karussell", 2)
	_pruefe(int(tf.pp_werte(z)["reiter"]) == 1, "Karussell 1 allein: ein Reiter")
	k.pp_neben[z] = {"pfad": "kampfgestell", "stufe": 1}
	_pruefe(int(tf.pp_werte(z)["reiter"]) == 2, "Karussell + Doppellauf: je Lauf ein Reiter")
	_stellung(z + Vector2i(0, 2), "technogunner")
	_stellung(z + Vector2i(0, -2), "plasmawerfer")
	_laufen(0.4)
	_pruefe(tf.karussell.gebunden(z).size() == 2, "… und beide Truppen sind übernommen")
	s.brakk_modus = true
	_pruefe(int(tf.pp_werte(z)["reiter"]) == 1, "Brakk-Mode: keine Kreuz-Wirkung")
	s.brakk_modus = false
	_raeumen()
	# Breitwalze × Karussell: Reiter schirmen die Walze
	_pliplop(z, "breitwalze", 2)
	k.pp_neben[z] = {"pfad": "karussell", "stufe": 1}
	_stellung(z + Vector2i(0, 2), "technogunner")
	_laufen(0.4)
	tf.pp_leben[z] = 300.0
	tf.pp_treffer(z, 40.0)
	_pruefe(is_equal_approx(float(tf.pp_leben[z]), 270.0), "Breitwalze + Karussell: 40 Schaden zählen mit einem Reiter als 30 (%.0f)" % float(tf.pp_leben[z]))
	_raeumen()
	# Breitwalze × Rammsporn: doppelt, ohne Stoß
	_pliplop(z, "breitwalze", 2)
	k.pp_neben[z] = {"pfad": "kampfgestell", "stufe": 2}
	var g := _gegner("hund", k.mitte(z) + Vector2(Werte.ZELLE, 0))
	var ort := g.position
	tf._pp_nebenwirkung(z, "breitwalze", tf.pp_werte(z), k.mitte(z), 2.0 * Werte.ZELLE, 0.05)
	_pruefe(is_equal_approx(1.0e6 - g.leben, 60.0) and g.position == ort, "Breitwalze + Rammsporn: 60 Schaden, kein Stoß (%.0f)" % (1.0e6 - g.leben))
	s.phase = s.Phase.BAU
