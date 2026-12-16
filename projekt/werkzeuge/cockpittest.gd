extends SceneTree
## 7.12. (Block B3): Cockpit des Irrtürmers im Brakk-Mode headless prüfen.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/cockpittest.gd
##
## Prüft: Belegung R = Cockpit ab Stufe 7, alte Schlüssel „aufsatz“ werden beim Laden zu „cockpit“; R erzeugt einen Turm
## (erst Geschütz, dann nach dem häufigsten Turm), einmal je Runde; 12 s Dauer, Ablauf und vorzeitiges Aussteigen,
## danach ist der Turm weg (Außenbild entfernt, Trümmer verschwinden); 50 % Schutz; Schaden × schaden_faktor;
## je Waffe die Kernwirkung: Geschütz-Salve 6 Treffer, Lanzen-Strahl trifft beim Schwenk (je Gegner einmal),
## Lanzen-Durchschlag durch einen Wall, Frostscheibe durchschlägt 3 und bremst, Mörser trifft über einen Wall.
## Am Ende „TEST COCKPIT OK“ oder die Fehler. Schreibt wie das Spiel in user:// – eigenes APPDATA setzen.

var spiel: Node
var ego: EgoModus
var kit: EgoIrrtuermer
var cp: EgoCockpit
var karte: Karte
var warte := 10
var schritt := 0
var t0 := 0
var fehler: Array[String] = []
var start_zelle := Vector2i.ZERO
var ziele: Array = []
var vorher: Array = []
var merk := 0
var merk_f := 0.0


func _initialize() -> void:
	Werte.anfuehrer = "irrtuermer"
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func ms() -> int:
	return Time.get_ticks_msec() - t0


func weiter() -> void:
	schritt += 1
	t0 = Time.get_ticks_msec()


func ende() -> void:
	for g in ziele:   # 7.12. (Zusammenführung M1): untypisiert – ein schon freigegebenes Ziel brach hier ab (Test hing)
		if is_instance_valid(g):
			g.queue_free()
	print("TEST COCKPIT OK" if fehler.is_empty() else "TEST COCKPIT FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null or not (ego.kit is EgoIrrtuermer) or ego.landet():
			ego = null
			return false
		kit = ego.kit
		cp = kit.cockpit
		karte = spiel.karte
		ego.brakk.fortschritt.stufe = 10
		spiel.starte_welle(true)
		t0 = Time.get_ticks_msec()
	ego.brakk.leben = ego.brakk.max_leben
	ego.brakk.unverwundbar = 0.0
	kit.pp.leer_bis = Time.get_ticks_msec() + 60000   # PliPlop schießt draußen weiter – beim Messen stumm
	_schritt()
	return false


## Freie Reihe: 12 Felder nach rechts frei (Basis, Checkpoints ausgenommen).
func _bahn() -> bool:
	for y in range(3, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 13):
			var ok := true
			for dx in 12:
				for dy in [-2, -1, 0, 1, 2]:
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


## Gegner `dx` Felder rechts und `dy` Felder quer vom Irrtürmer; steht still und hält viel aus.
func _gegner(dx: float, dy: float = 0.0, typ: String = "hund") -> Gegner:
	var n := Gegner.new()
	spiel.figuren.add_child(n)
	n.start(spiel, karte, typ, 1.0, start_zelle, karte.erstes_ziel())
	spiel.gegner.append(n)
	n.position = ego._fuss2d() + Vector2(dx, dy) * Werte.ZELLE
	n.set_process(false)
	n.set_physics_process(false)   # 7.12. (Zusammenführung M1): sonst läuft er je nach Zufallskarte los und verschwindet
	n.max_leben = 1.0e7
	n.leben = 1.0e7
	ziele.append(n)
	return n


func _weg_mit_zielen() -> void:
	for g: Gegner in ziele:
		if is_instance_valid(g):
			spiel.gegner.erase(g)
			g.queue_free()
	ziele.clear()


func _verlust(g: Gegner) -> float:
	return 1.0e7 - g.leben if is_instance_valid(g) else 0.0


## Blick auf die Mitte des Gegners.
func _ziele(g: Gegner) -> void:
	var von := ego.hd.kamera.global_position
	var c := cp._mitte3d(g)
	var d := c - von
	ego.gier = atan2(-d.x, -d.z)
	ego.nick = atan2(d.y, Vector2(d.x, d.z).length())


## In ein Cockpit mit fester Turmart steigen (Zufall abgeschaltet).
func _rein(art: String) -> void:
	cp.welle = -1
	cp.letzte = ""
	kit.aktion("cockpit", true)
	cp.art = art
	cp.takt = 0.0
	cp.abkling = 0.0


func _raus() -> void:
	if cp.an():
		kit.aktion("cockpit", true)


func _schritt() -> void:
	match schritt:
		0:
			var bel: Dictionary = Werte.ANFUEHRER_EGO["irrtuermer"]
			pruefe(str(bel["tasten"]["R"]) == "cockpit" and int(bel["ab"]["cockpit"]) == 7 and not bel["ab"].has("aufsatz"), "Belegung: R = Cockpit ab Stufe 7")
			pruefe(Werte.EGO_AKTIONEN.has("cockpit") and not Werte.EGO_AKTIONEN.has("aufsatz"), "Aktion „cockpit“ statt „aufsatz“")
			pruefe(Werte.IRRTUERMER.has("cockpit") and not Werte.IRRTUERMER.has("aufsatz"), "Werte.IRRTUERMER[\"cockpit\"]")
			pruefe(Werte.RING_SPELLS["irrtuermer"].has("cockpit") and not Werte.RING_SPELLS["irrtuermer"].has("aufsatz"), "Ring-Wirkungen am Cockpit")
			var q := BrakkFortschritt.umbenannt({"aufsatz": 120.0, "hand": 5.0})
			var z := BrakkFortschritt.umbenannt({"aufsatz": 4}, BrakkFortschritt.ZAEHLER_ALT)
			pruefe(is_equal_approx(float(q.get("cockpit", 0.0)), 120.0) and not q.has("aufsatz") and int(z.get("cockpit", 0)) == 4, "alter Schlüssel „aufsatz“ wird zu „cockpit“: %s %s" % [str(q), str(z)])
			if not _bahn():
				pruefe(false, "keine freie Reihe")
				ende()
				return
			_stelle()
			weiter()
		1:
			# Turmwahl: erstes Cockpit Geschütz, danach nach dem häufigsten Turm (Funk/Heil/keiner → Mörser)
			var W := EgoCockpit
			pruefe(W.waehle_art("", ["frost", "frost"]) == "geschuetz", "erstes Cockpit: Geschütz")
			pruefe(W.waehle_art("geschuetz", ["frost", "frost", "geschuetz"]) == "frost", "Frost am häufigsten → Frost")
			pruefe(W.waehle_art("frost", ["lanze", "lanze", "geschuetz"]) == "lanze", "Lanze am häufigsten → Lanze (Laser)")
			pruefe(W.waehle_art("frost", ["funk", "heil", "heil"]) == "moerser", "nur Funk/Heil → Mörser")
			pruefe(W.waehle_art("frost", []) == "moerser", "kein Turm → Mörser")
			pruefe(W.waehle_art("lanze", ["geschuetz", "lanze"]) == "geschuetz", "Gleichstand → Geschütz")
			var arten: Array = []
			var aussen_ok := true
			for i in 4:
				cp.welle = -1
				kit.aktion("cockpit", true)
				if not cp.an():
					break
				arten.append(cp.art)
				aussen_ok = aussen_ok and cp._aussen != null and is_instance_valid(cp._aussen) and cp._aussen.get_parent() == ego.brakk
				kit.aktion("cockpit", true)
			pruefe(arten.size() == 4 and arten.all(func(a: String) -> bool: return a in EgoCockpit.ARTEN), "R erzeugt je einen Turm: %s" % str(arten))
			pruefe(aussen_ok, "von außen steht das Turmbild an Irrtürmers Platz")
			# einmal je Runde
			cp.welle = -1
			kit.aktion("cockpit", true)
			var dauer := cp.bis - cp.start_ms
			pruefe(cp.an() and dauer == 12000, "Dauer %d ms (12 s)" % dauer)
			pruefe(is_zero_approx(kit.tempo_faktor()), "im Cockpit steht er still")
			pruefe(kit.pp.einsatzbereit() and kit.pp.visible and not kit.pp.angedockt, "PliPlop bleibt draußen und kämpft weiter")
			pruefe(kit.kamera().x > 0.0, "Blickhöhe über der Ego-Höhe (+%.2f)" % kit.kamera().x)
			kit.aktion("cockpit", true)
			pruefe(not cp.an() and cp._aussen == null, "vorzeitig ausgestiegen: Turm weg")
			pruefe(cp._truemmer.size() > 0, "Zerfall: %d Trümmer fallen" % cp._truemmer.size())
			kit.aktion("cockpit", true)
			pruefe(not cp.an(), "einmal je Runde: zweites R in derselben Runde ohne Wirkung")
			# Ablauf nach der Dauer (hier verkürzt)
			cp.welle = -1
			kit.aktion("cockpit", true)
			cp.bis = Time.get_ticks_msec() + 200
			weiter()
		2:
			if ms() < 500:
				return
			pruefe(not cp.an() and cp._aussen == null, "nach Ablauf ausgestiegen, Turm weg")
			weiter()
		3:
			if ms() < 3000:
				return
			pruefe(cp._truemmer.is_empty(), "Trümmer nach dem Zerfall verschwunden")
			# 50 % Schutz
			var k: Kommandant = ego.brakk
			k.leben = k.max_leben
			k.nimm_schaden(100.0)
			var draussen := k.max_leben - k.leben
			_rein("geschuetz")
			k.leben = k.max_leben
			var riss := cp.riss_ms
			k.nimm_schaden(100.0)
			var drinnen := k.max_leben - k.leben
			pruefe(draussen > 0.0 and is_equal_approx(drinnen, draussen * 0.5), "im Cockpit halber Schaden (%.1f statt %.1f)" % [drinnen, draussen])
			pruefe(cp.riss_ms != riss, "Treffer im Cockpit: Risse in der Scheibe")
			# Schaden × schaden_faktor: ein schwerer Geschütz-Schuss auf Stufe 1 und Stufe 10
			_stelle()
			var g := _gegner(3.0)
			ego.brakk.fortschritt.stufe = 1
			_ziele(g)
			ego._kamera()
			cp._geschuetz(true)
			var s1 := _verlust(g)
			ego.brakk.fortschritt.stufe = 10
			g.leben = 1.0e7
			cp._geschuetz(true)
			var s10 := _verlust(g)
			var soll := ego.brakk.fortschritt.schaden_faktor()
			ego.brakk.fortschritt.stufe = 1
			var soll1 := ego.brakk.fortschritt.schaden_faktor()
			ego.brakk.fortschritt.stufe = 10
			pruefe(s1 > 0.0 and is_equal_approx(s10 / s1, soll / soll1), "Schaden wächst mit der Stufe (St.1 %.0f, St.10 %.0f, Faktor %.2f)" % [s1, s10, soll / soll1])
			var grund := float(Werte.IRRTUERMER["cockpit"]["geschuetz"]["salve_schaden"])
			pruefe(absf(s10 - grund * soll) <= grund * soll * 0.05, "schwerer Schuss = %.0f × schaden_faktor (%.0f, soll %.0f)" % [grund, s10, grund * soll])
			# Geschütz-Salve: 6 Treffer
			g.leben = 1.0e7
			merk = cp.getroffen
			cp._rechts()
			weiter()
		4:
			var g: Gegner = ziele[0]
			_ziele(g)
			if ms() < 1000:
				return
			var n := cp.getroffen - merk
			pruefe(n == int(Werte.IRRTUERMER["cockpit"]["geschuetz"]["salve"]), "Geschütz-Salve: %d Treffer" % n)
			pruefe(cp.abkling > 0.0, "Salve hat Abklingzeit (%.1f s)" % cp.abkling)
			merk = cp.getroffen
			cp._rechts()
			pruefe(cp._salve.is_empty(), "Salve in der Abklingzeit nicht auslösbar")
			_raus()
			_weg_mit_zielen()
			# Lanze: zwei Gegner ±8° neben der Mitte – erst der Schwenk trifft, je Gegner einmal
			_stelle()
			_rein("lanze")
			ego._kamera()
			var hoch := ego.hd.kamera.global_position.y
			var a := _gegner(6.0, -6.0 * tan(deg_to_rad(8.0)))
			var b := _gegner(6.0, 6.0 * tan(deg_to_rad(8.0)))
			ego.gier = -PI / 2.0
			ego.nick = atan2(0.42 - hoch, 6.0)
			ego._kamera()
			cp._lanze()
			pruefe(_verlust(a) == 0.0 and _verlust(b) == 0.0, "Lanze: beim Abschuss (Mitte) noch kein Treffer neben der Linie")
			merk = cp.getroffen
			weiter()
		5:
			ego.gier = -PI / 2.0
			if ms() < 1100:
				return
			var a: Gegner = ziele[0]
			var b: Gegner = ziele[1]
			var je := float(Werte.IRRTUERMER["cockpit"]["lanze"]["schaden"]) * ego.brakk.fortschritt.schaden_faktor()
			pruefe(cp._strahl.is_empty(), "Strahl nach %.1f s erloschen" % float(Werte.IRRTUERMER["cockpit"]["lanze"]["stehen"]))
			pruefe(cp.getroffen - merk == 2 and absf(_verlust(a) - je) < je * 0.05 and absf(_verlust(b) - je) < je * 0.05, "Lanzen-Strahl trifft beim Schwenk beide, je einmal (%.0f / %.0f, soll %.0f)" % [_verlust(a), _verlust(b), je])
			_weg_mit_zielen()
			# Durchschlag (Rechtsklick) durch einen Wall
			var wand := start_zelle + Vector2i(3, 0)
			karte.setze(wand, Karte.WALL)
			karte.aktualisiere_pfad()
			var g := _gegner(6.0)
			ego.gier = -PI / 2.0
			ego.nick = atan2(0.42 - ego.hd.kamera.global_position.y, 6.0)
			ego._kamera()
			var e := cp._erster(ego.hd.kamera.global_position, ego._schuss_blick(), 14.0)
			pruefe(e[0] == null, "der Wall hält einen normalen Schuss auf (Weite %.1f)" % float(e[1]))
			cp.abkling = 0.0
			cp._rechts()
			pruefe(cp._laden >= 0.0, "Durchschlag lädt")
			merk_f = _verlust(g)
			weiter()
		6:
			ego.gier = -PI / 2.0
			ego.nick = atan2(0.42 - ego.hd.kamera.global_position.y, 6.0)
			if ms() < 1600:
				return
			var g: Gegner = ziele[0]
			pruefe(_verlust(g) > merk_f, "Lanzen-Durchschlag trifft durch den Wall (%.0f)" % _verlust(g))
			_raus()
			_weg_mit_zielen()
			# Frostscheibe: vier Gegner hintereinander, drei werden getroffen und gebremst
			_rein("frost")
			for i in 4:
				_gegner(4.0 + 1.0 * i)
			# Wall bei +3 steht im Weg: Gegner liegen dahinter → Gegner davor stellen
			for i in 4:
				(ziele[i] as Gegner).position = ego._fuss2d() + Vector2(0.0, -2.0 - 1.0 * i) * Werte.ZELLE
			ego.gier = 0.0   # Blick nach -z (oben auf der Karte)
			ego.nick = atan2(0.42 - ego.hd.kamera.global_position.y, 3.0)
			ego._kamera()
			cp._frost(false)
			weiter()
		7:
			ego.gier = 0.0
			if ms() < 1500:
				return
			var n := 0
			var bremst := 0
			for g: Gegner in ziele:
				if _verlust(g) > 0.0:
					n += 1
					if g.gefroren > 0.0 and is_equal_approx(g.frost_tempo, float(Werte.IRRTUERMER["cockpit"]["frost"]["bremse"])):
						bremst += 1
			pruefe(n == int(Werte.IRRTUERMER["cockpit"]["frost"]["durch"]) and _verlust(ziele[3]) == 0.0, "Frostscheibe schlägt durch %d Gegner (der vierte bleibt heil)" % n)
			pruefe(bremst == n, "die getroffenen sind gebremst (%d)" % bremst)
			_weg_mit_zielen()
			# Platzende Scheibe: Umkreis wird eingefroren, ein Boss nur gebremst
			var a := _gegner(0.0, -3.0)
			var b := _gegner(0.6, -3.2)
			b.elite = true
			ego.gier = 0.0
			ego.nick = atan2(0.42 - ego.hd.kamera.global_position.y, 3.0)
			ego._kamera()
			cp._frost(true)
			weiter()
		8:
			ego.gier = 0.0
			if ms() < 1000:
				return
			var a: Gegner = ziele[0]
			var b: Gegner = ziele[1]
			pruefe(_verlust(a) > 0.0 and _verlust(b) > 0.0, "Frost-Rechtsklick: Scheibe platzt, beide im Umkreis getroffen")
			pruefe(a.eingefroren > 0.0 and b.eingefroren <= 0.0 and b.gefroren > 0.0, "Elite nur gebremst (eingefroren %.2f, gebremst %.2f)" % [b.eingefroren, b.gefroren])
			_raus()
			_weg_mit_zielen()
			# Mörser über den Wall (bei +3): Gegner bei +5, Zielkreis dort
			_rein("moerser")
			var g := _gegner(5.0)
			ego.gier = -PI / 2.0
			ego.nick = atan2(-ego.hd.kamera.global_position.y, 5.0)
			ego._kamera()
			var zp := cp._ziel_punkt()
			pruefe(ego._zu2d(zp).distance_to(g.position) < Werte.ZELLE, "Zielkreis am Gegner hinter dem Wall (%.1f Felder daneben)" % (ego._zu2d(zp).distance_to(g.position) / Werte.ZELLE))
			cp._granate(zp, false)
			pruefe(_verlust(g) == 0.0, "Granate fliegt (noch kein Schaden)")
			weiter()
		9:
			ego.gier = -PI / 2.0
			if ms() < 1500:
				return
			var g: Gegner = ziele[0]
			var je := float(Werte.IRRTUERMER["cockpit"]["moerser"]["schaden"]) * ego.brakk.fortschritt.schaden_faktor()
			pruefe(absf(_verlust(g) - je) < je * 0.05, "Mörser trifft über den Wall (%.0f, soll %.0f)" % [_verlust(g), je])
			# Dreifachsalve
			g.leben = 1.0e7
			cp.abkling = 0.0
			merk = cp.getroffen
			cp._rechts()
			weiter()
		10:
			ego.gier = -PI / 2.0
			if ms() < 2000:
				return
			pruefe(cp.getroffen - merk >= 1 and cp._geschosse.is_empty(), "Mörser-Dreifachsalve: %d Treffer am Zielkreis" % (cp.getroffen - merk))
			_raus()
			pruefe(not cp.an(), "ausgestiegen")
			# Fallen beendet das Cockpit
			_rein("frost")
			kit.gefallen()
			pruefe(not cp.an(), "Fallen: Cockpit endet, Turm zerfällt")
			ende()
