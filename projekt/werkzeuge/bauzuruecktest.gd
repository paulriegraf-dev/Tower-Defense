extends SceneTree
## [Z] im Normalspiel headless prüfen (BauZurueck).
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/bauzuruecktest.gd
##
## Ein gezogener Erdwall ist ein Schritt; ein Ausbau (Stellung) ist ein eigener Schritt und wird allein zurückgenommen.
## Volle Erstattung, Gratiswall wird wieder frei, Bauprotokoll und Auftragszähler wie vorher (Aufträge zählen das
## Zurücknehmen nicht), kein Zurücknehmen im Kampf und im Phantom-Angriff. Am Ende „TEST BAUZURUECK OK“.

var spiel: Node
var warte := 8
var fehler: Array[String] = []


func _initialize() -> void:
	BrakkTutorial.erzwingen = false
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("brakk")
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _frei_reihe(n: int) -> Array[Vector2i]:
	var k: Karte = spiel.karte
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 4, Werte.SPALTEN - n - 3):
			var ok := true
			for i in n:
				for dy in range(-1, 2):
					if not k.ist_bebaubar(Vector2i(x + i, y + dy)):
						ok = false
			if ok:
				var r: Array[Vector2i] = []
				for i in n:
					r.append(Vector2i(x + i, y))
				return r
	return []


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	var bz: BauZurueck = spiel.bau_zurueck
	var k: Karte = spiel.karte
	spiel.budget = 5000
	spiel.freie_waelle = 0
	spiel.freie_stellungen = 0
	spiel.auftrag = {"zaehler": {}}
	if spiel._protokoll.is_empty():
		spiel._protokoll = {"runden": []}
	spiel.protokoll_an = true
	var reihe := _frei_reihe(3)
	pruefe(reihe.size() == 3, "drei freie Felder gefunden")
	if reihe.size() < 3:
		return _ende()
	var budget0 := int(spiel.budget)
	var log0: int = bz._log().size()
	# Schritt 1: Erdwall gezogen (erst Klick, dann zwei per Ziehen)
	bz.beginne()
	spiel.baue(reihe[0], Karte.WALL)
	spiel.baue(reihe[1], Karte.WALL, true)
	spiel.baue(reihe[2], Karte.WALL, true)
	bz.schliesse()
	var budget1 := int(spiel.budget)
	pruefe(budget1 < budget0 and k.inhalt(reihe[2]) == Karte.WALL, "Wall gezogen (%d → %d)" % [budget0, budget1])
	# Schritt 2: Stellung auf dem mittleren Wall
	bz.beginne()
	spiel.baue(reihe[1], Karte.STELLUNG)
	bz.schliesse()
	pruefe(k.ausbau.get(reihe[1], Karte.FREI) == Karte.STELLUNG, "Stellung gebaut")
	pruefe(bz._log().size() == log0 + 4, "Bauprotokoll hat 4 neue Einträge (%d)" % (bz._log().size() - log0))
	pruefe(bz.anzahl() == 2, "zwei Schritte gemerkt (%d)" % bz.anzahl())
	var bau_gezaehlt := int((spiel.auftrag["zaehler"] as Dictionary).get("bau:wall", 0))
	pruefe(bau_gezaehlt == 3, "Auftrag zählt 3 Erdwälle (%d)" % bau_gezaehlt)
	# [Z]: erst die Stellung, die Wälle bleiben
	pruefe(bz.zurueck(), "[Z] nimmt die Stellung zurück")
	pruefe(not k.ausbau.has(reihe[1]) and k.inhalt(reihe[1]) == Karte.WALL, "Stellung weg, Wall steht")
	pruefe(int(spiel.budget) == budget1, "Stellung voll erstattet (%d = %d)" % [int(spiel.budget), budget1])
	# [Z]: der ganze gezogene Wall in einem Schritt
	pruefe(bz.zurueck(), "[Z] nimmt den gezogenen Wall zurück")
	var leer := true
	for z: Vector2i in reihe:
		leer = leer and k.inhalt(z) == Karte.FREI
	pruefe(leer, "alle drei Wälle weg (ein Schritt)")
	pruefe(int(spiel.budget) == budget0, "voll erstattet (%d = %d)" % [int(spiel.budget), budget0])
	pruefe(bz._log().size() == log0, "Bauprotokoll wie vorher (%d = %d)" % [bz._log().size(), log0])
	var rest := {}
	for key: Variant in spiel.auftrag["zaehler"]:
		if int(spiel.auftrag["zaehler"][key]) != 0:
			rest[key] = spiel.auftrag["zaehler"][key]
	pruefe(rest.is_empty(), "Aufträge zählen weder Bau noch Abriss %s" % [rest])
	pruefe(not bz.zurueck(), "leerer Stapel: nichts zurückzunehmen")
	# Gratiswall wird wieder frei
	spiel.freie_waelle = 1
	bz.beginne()
	spiel.baue(reihe[0], Karte.WALL)
	bz.schliesse()
	pruefe(spiel.freie_waelle == 0, "Gratiswall verbraucht")
	bz.zurueck()
	pruefe(spiel.freie_waelle == 1 and k.inhalt(reihe[0]) == Karte.FREI, "Gratiswall wieder frei")
	spiel.freie_waelle = 0
	# Phantom-Angriff und Kampf: kein Zurücknehmen
	bz.beginne()
	spiel.baue(reihe[0], Karte.WALL)
	bz.schliesse()
	spiel.phantom_modus = "angriff"
	pruefe(not bz.zurueck() and k.inhalt(reihe[0]) == Karte.WALL, "Phantom-Angriff: kein Zurücknehmen")
	spiel.phantom_modus = ""
	spiel.phase = 1
	pruefe(not bz.zurueck() and k.inhalt(reihe[0]) == Karte.WALL, "Kampf: kein Zurücknehmen")
	spiel.phase = 0
	pruefe(bz.zurueck() and k.inhalt(reihe[0]) == Karte.FREI, "Bauphase: wieder möglich")
	return _ende()


func _ende() -> bool:
	print("TEST BAUZURUECK OK" if fehler.is_empty() else "TEST BAUZURUECK FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)
	return true
