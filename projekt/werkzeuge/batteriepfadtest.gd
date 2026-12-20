extends SceneTree
## 10.12. (Paul): Batterie-Pfade wie beim PliPlop – Kaliber, Feuerfolge, Bodenpersonal (Werte.BATTERIE_PFADE).
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/batteriepfadtest.gd
## Prüft: Grundwerte und Preis, Hauptpfad wählen (ohne Wahl: Kaliber) bis Stufe 3, Nebenpfad bis 2, dritter Pfad zu,
## Werte je Stufe, Erstattung, Speichern und Laden, Phantom-Protokoll, Umdeutung alter Stände, Pilotenzahl, Befehl-24-Ausbau
## (Funktion), dann eine Welle mit drei Batterien: Feuerwalze (Nachschläge, Furche bremst), Funker markiert, Schwerstes
## Kaliber betäubt, Spähdrohne fliegt los.

var bot: BotApi
var s: Node
var k: Karte
var tf: Turmfeuer
var fehler := 0
var schritt := 0
var bilder := 0
var orte: Array[Vector2i] = [Vector2i(14, 8), Vector2i(14, 12), Vector2i(14, 4)]
var gesehen := {"furche": false, "mark": false, "betaeubt": false, "drohne": 0.0, "nach": false}


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_GRAFIK", "neu")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Labor.sperren()
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "sandbox")
	Werte.setze_anfuehrer("brakk")
	Zufall.gewuenscht = 4242
	s = load("res://main.tscn").instantiate()
	root.add_child(s)
	bot = BotApi.new(s)


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _nah(a: float, b: float) -> bool:
	return absf(a - b) < 0.01


func _statisch() -> void:
	var z := orte[0]
	_pruefe(Werte.KOSTEN_BATTERIE == 250 and s.batterie_preis(0) == 250, "Grundpreis 250 (%d)" % s.batterie_preis(0))
	_pruefe(bot.baue(z, "batterie", "rechts")["ok"], "Batterie gebaut")
	var pz: Vector2i = k.paar[z]
	_pruefe(_nah(tf.batterie_schaden(z), 40.0) and _nah(tf.batterie_takt(z), 5.0) and _nah(tf.batterie_radius(z) / Werte.ZELLE, 0.8),
		"Grundwerte 40 / 5 s / 0,8 (%.1f / %.2f / %.2f)" % [tf.batterie_schaden(z), tf.batterie_takt(z), tf.batterie_radius(z) / Werte.ZELLE])
	s.budget = 100000
	_pruefe(not s.werte_auf(pz, "neben:feuerfolge"), "Kein Nebenpfad ohne Hauptpfad")
	_pruefe(s.werte_auf(pz, "") and s.batterie_pfad(z) == "kaliber" and s.batterie_stufe(z) == 1, "Ohne Wahl: Kaliber 1")
	_pruefe(_nah(tf.batterie_schaden(z), 56.0) and _nah(tf.batterie_radius(z) / Werte.ZELLE, 1.05), "Schwere Ladung: 56 Schaden, Fläche 1,05")
	_pruefe(s.werte_auf(pz, "feuerfolge") and s.batterie_pfad(z) == "kaliber" and s.batterie_stufe(z) == 2, "Hauptpfad bleibt (Wahl wird ignoriert): Kaliber 2")
	_pruefe(s.werte_auf(pz, "neben:feuerfolge") and s.batterie_neben(z) == "feuerfolge" and s.batterie_neben_stufe(z) == 1, "Nebenpfad Feuerfolge 1")
	_pruefe(not s.werte_auf(pz, "neben:bodenpersonal"), "Der dritte Pfad bleibt zu")
	_pruefe(not s.werte_auf(pz, "neben:kaliber"), "Hauptpfad nicht als Nebenpfad")
	_pruefe(s.werte_auf(pz, "neben:feuerfolge") and s.batterie_neben_stufe(z) == 2, "Nebenpfad Feuerfolge 2")
	_pruefe(not s.werte_auf(pz, "neben:feuerfolge"), "Nebenpfad endet bei Stufe 2")
	_pruefe(_nah(tf.batterie_takt(z), 5.0 * 0.75 * 0.9), "Takt mit Feuerfolge 2: %.3f s" % tf.batterie_takt(z))
	_pruefe(s.werte_auf(pz) and s.batterie_stufe(z) == 3 and not s.werte_auf(pz), "Kaliber 3, danach Schluss")
	_pruefe(_nah(tf.batterie_schaden(z), 40.0 * 1.4 * 1.8), "Schwerstes Kaliber: %.1f Schaden" % tf.batterie_schaden(z))
	_pruefe(s.batterie_bild(z) == "bat_k3" and k.fabrik_stufe.get(pz, 0) == 3, "Bild bat_k3, Fabrikstufe 3")
	_pruefe(s.truppen_limit(pz) == int(Werte.BATTERIE["plaetze"]), "Ohne Bodenpersonal kein Reservepilot")
	var soll: int = 250 + 100 + 200 + 450 + 120 + 240
	_pruefe(s.erstattung(z) == soll, "Erstattung in derselben Bauphase voll: %d (soll %d)" % [s.erstattung(z), soll])
	# Speichern und Laden über den Zwischenstand
	var stand: Dictionary = Phantom._stand(s._zellen_jetzt(), s._schilde_jetzt())
	s.reisse_ab(z)
	s._setze_stand(stand)
	var fz: Dictionary = s.fabriken.get(pz, {})
	_pruefe(str(fz.get("faehigkeit", "")) == "kaliber" and int(fz.get("stufe", 0)) == 3 and str(fz.get("wahl2", "")) == "feuerfolge:2",
		"Speichern/Laden: %s %d, Neben %s" % [fz.get("faehigkeit", ""), int(fz.get("stufe", 0)), fz.get("wahl2", "")])
	s.reisse_ab(z)
	_menue(z)
	# Phantom-Protokoll: Bau und Ausbau wie aufgezeichnet
	var zellen := {}
	Phantom._wende_an(zellen, {}, {"a": "bau", "typ": "batterie", "x": z.x, "y": z.y, "px": pz.x, "py": pz.y, "tx": z.x - 1, "ty": z.y})
	Phantom._wende_an(zellen, {}, {"a": "upgrade", "x": pz.x, "y": pz.y, "stufe": 1, "faehigkeit": "bodenpersonal", "wahl": "bodenpersonal", "wahl2": ""})
	Phantom._wende_an(zellen, {}, {"a": "upgrade", "x": pz.x, "y": pz.y, "stufe": 1, "faehigkeit": "bodenpersonal", "wahl": "neben:kaliber", "wahl2": "kaliber:1"})
	s._setze_stand(Phantom._stand(zellen, {}))
	_pruefe(s.batterie_pfad(z) == "bodenpersonal" and s.batterie_im(z, "kaliber") == 1, "Phantom: Bodenpersonal 1 mit Kaliber 1 (%s %d / %s)" % [s.batterie_pfad(z), s.batterie_stufe(z), s.batterie_neben(z)])
	_pruefe(s.truppen_limit(pz) == int(Werte.BATTERIE["plaetze"]) + 1, "Funker: ein Reservepilot dazu")
	s.reisse_ab(z)
	# Alte Stände (feste Stufen 1–3)
	for alt: Array in [[1, "bodenpersonal", 1, ""], [2, "kaliber", 1, "bodenpersonal:1"], [3, "bodenpersonal", 3, "kaliber:1"]]:
		var f := {"typ": "pilot", "stufe": alt[0]}
		Werte.batterie_umdeuten(f)
		_pruefe(str(f.get("faehigkeit", "")) == alt[1] and int(f["stufe"]) == alt[2] and str(f.get("wahl2", "")) == alt[3],
			"Alter Stand Stufe %d → %s %d %s" % [alt[0], f.get("faehigkeit", ""), int(f["stufe"]), f.get("wahl2", "")])
	var b := {"typ": "pilot", "stufe": 2, "faehigkeit": "feuerfolge"}
	Werte.batterie_umdeuten(b)
	_pruefe(int(b["stufe"]) == 2 and str(b["faehigkeit"]) == "feuerfolge", "Neue Stände bleiben unangetastet")


## Ausbaumenü: drei Pfadzeilen, eine Zeile kauft ihre nächste Stufe, gesperrte und fertige Zeilen kaufen nichts.
func _menue(z: Vector2i) -> void:
	_pruefe(bot.baue(z, "batterie", "rechts")["ok"], "Batterie für das Menü gebaut")
	s.budget = 100000
	var m: Fabrikmenue = s._fabrikmenue
	m.oeffne(k.paar[z])
	_pruefe(m._tipps.keys() == Werte.BATTERIE_PFADE.keys() and m._truppen_knoepfe.size() == 3, "Menü: drei Pfadzeilen")
	m.taste(KEY_Q)
	m._baue()
	_pruefe(s.batterie_pfad(z) == "kaliber" and s.batterie_stufe(z) == 1, "Menü: [Q] wählt Kaliber als Hauptpfad")
	m.taste(KEY_U)
	m._baue()
	_pruefe(s.batterie_stufe(z) == 2, "Menü: [U] baut den Hauptpfad aus")
	for i in 3:   # der dritte Druck trifft die fertige Zeile
		(m._tipps["feuerfolge"]["feld"] as Button).pressed.emit()
		m._baue()
	_pruefe(s.batterie_neben(z) == "feuerfolge" and s.batterie_neben_stufe(z) == 2, "Menü: Zeile Feuerfolge kauft den Nebenpfad bis Stufe 2")
	var vorher: int = s.budget
	(m._tipps["bodenpersonal"]["feld"] as Button).pressed.emit()
	_pruefe(s.budget == vorher and s.batterie_im(z, "bodenpersonal") == 0, "Menü: gesperrter Pfad kauft nichts")
	s.budget = 10
	m._baue()
	(m._tipps["kaliber"]["feld"] as Button).pressed.emit()
	_pruefe(s.batterie_stufe(z) == 2 and s.budget == 10, "Menü: zu teuer kauft nichts")
	m.schliesse()
	s.budget = 100000
	s.reisse_ab(z)


func _welle_aufbauen() -> void:
	# 1: Feuerfolge 3 + Kaliber 2 · 2: Bodenpersonal 2 + Kaliber 1 · 3: Kaliber 3 + Bodenpersonal 1
	var plan: Array = [["feuerfolge", 3, "kaliber", 2], ["bodenpersonal", 2, "kaliber", 1], ["kaliber", 3, "bodenpersonal", 1]]
	s.budget = 100000
	for i in orte.size():
		var z: Vector2i = orte[i]
		var r := bot.baue(z, "batterie", "rechts")
		_pruefe(r["ok"], "Batterie %d gebaut bei %s" % [i + 1, z])
		if not r["ok"]:
			continue
		var pz: Vector2i = k.paar[z]
		for n in int(plan[i][1]):
			s.werte_auf(pz, str(plan[i][0]))
		for n in int(plan[i][3]):
			s.werte_auf(pz, "neben:" + str(plan[i][2]))
		_pruefe(s.batterie_im(z, plan[i][0]) == plan[i][1] and s.batterie_im(z, plan[i][2]) == plan[i][3], "Batterie %d: %s %d + %s %d" % [i + 1, plan[i][0], plan[i][1], plan[i][2], plan[i][3]])


func _process(_d: float) -> bool:
	bilder += 1
	match schritt:
		0:
			if bilder < 10 or not bot.bereit():
				return false
			k = s.karte
			tf = s.turmfeuer
			s.sandbox_springe(12)
			_statisch()
			_welle_aufbauen()
			_kreuz()
			_pruefe(bot.welle_starten()["ok"], "Welle gestartet")
			bilder = 0
			schritt = 1
		1:
			for g: Gegner in s.gegner:
				gesehen["furche"] = gesehen["furche"] or g.furche > 0.0
				gesehen["mark"] = gesehen["mark"] or (g.markiert > 0.0 and _nah(g.markier_faktor, float(Werte.PFAD_KREUZ["batterie"]["kaliber+bodenpersonal"]["mark"])))
				gesehen["betaeubt"] = gesehen["betaeubt"] or g.betaeubt > 0.0
			for b: Vector2i in tf.bat_drohne:
				gesehen["drohne"] = maxf(float(gesehen["drohne"]), (tf.bat_drohne[b] as Vector2).distance_to(k.mitte(b)) / Werte.ZELLE)
			for bz: Array in s.effekte._bolzen:
				gesehen["nach"] = gesehen["nach"] or (bz.size() > 4 and str(bz[4]) == "nach")
			var alles: bool = gesehen["furche"] and gesehen["mark"] and gesehen["betaeubt"] and gesehen["nach"] and float(gesehen["drohne"]) > 2.0
			if alles or bilder > 60 * 150 or s.phase != 1:
				_pruefe(gesehen["nach"], "Feuerwalze: Nachschläge fallen")
				_pruefe(gesehen["furche"], "Feuerwalze: Furche bremst Gegner")
				_pruefe(gesehen["mark"], "Funker mit Kaliber: Einschläge markieren (+25 %)")
				_pruefe(gesehen["betaeubt"], "Schwerstes Kaliber: betäubt")
				_pruefe(float(gesehen["drohne"]) > 2.0, "Spähdrohne fliegt los (%.1f Felder)" % float(gesehen["drohne"]))
				print("TEST BATTERIEPFADE %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
				quit(0 if fehler == 0 else 1)
				return true
	return false


## Haupt- und Nebenpfad übers Kreuz (Werte.PFAD_KREUZ)
func _kreuz() -> void:
	var phase: int = s.phase
	s.phase = s.Phase.KAMPF
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, k, "hund", 1.0, k.zelle_bei(k.mitte(orte[0])), 0)
	g.leben = 1.0e6
	g.max_leben = 1.0e6
	s.gegner.append(g)
	var schlag := func(z: Vector2i, ort: Vector2) -> float:
		g.position = ort
		var vorher := g.leben
		tf._batterie_einschlag(z, ort, ort, 30.0, 100.0)
		return vorher - g.leben
	# Feuerfolge + Kaliber: eingeschossen
	var ort := k.mitte(orte[0]) + Vector2(0, 2.0 * Werte.ZELLE)
	var folge: Array = []
	for i in 5:
		folge.append(roundi(schlag.call(orte[0], ort)))
	var eins := float(folge[0])
	_pruefe(_nah(folge[1] / eins, 1.15) and _nah(folge[3] / eins, 1.45) and _nah(folge[4] / eins, 1.45), "Kaliber + Feuerfolge: eingeschossen +15 %% je Schuss, höchstens +45 %% (%s)" % [folge])
	_pruefe(roundi(schlag.call(orte[0], ort + Vector2(3.0 * Werte.ZELLE, 0))) == folge[0], "… neue Stelle beginnt von vorn")
	# Kaliber + Bodenpersonal: stärkere Markierung
	g.markiert = 0.0
	schlag.call(orte[2], ort)
	_pruefe(_nah(g.markier_faktor, 1.25) and g.markiert > 0.0, "Kaliber + Bodenpersonal: markiert mit +25 %")
	# Feuerfolge + Bodenpersonal: Treffer auf Markierte laden nach
	var f: Dictionary = s.fabriken[k.paar[orte[0]]]
	var wahl: String = f["wahl2"]
	f["wahl2"] = "bodenpersonal:1"
	g.markiert = 0.0
	tf.abkling[orte[0]] = 3.0
	schlag.call(orte[0], ort)
	var ohne := float(tf.abkling[orte[0]])
	schlag.call(orte[0], ort)
	_pruefe(_nah(ohne, 3.0) and _nah(3.0 - float(tf.abkling[orte[0]]), tf.batterie_takt(orte[0]) * 0.2), "Feuerfolge + Bodenpersonal: Treffer auf Markierte kürzen den Takt um 20 %% (%.2f s)" % (3.0 - float(tf.abkling[orte[0]])))
	f["wahl2"] = wahl
	tf.abkling.clear()
	tf._bat_ein.clear()
	s.gegner_entfernt(g)
	s.phase = phase
