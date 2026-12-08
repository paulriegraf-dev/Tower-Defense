extends SceneTree
## 8.12.: Brakk-Modus – Turmwahl statt „die Form entscheidet“ headless prüfen: [4] nimmt die gewählte Art, nochmal [4]
## legt weg, das Mausrad wechselt die Art, gebaut wird nur sie (Geschützform + Wahl Lanze = nein, Wahl Geschütz = ja),
## der Schildgenerator nur auf freien Feldern; Gratis-Erdwälle je Runde = BrakkFortschritt.FREIE_WAELLE (3).
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/brakkturmtest.gd
##
## Am Ende „TEST BRAKKTURM OK“ oder die Fehler.

var spiel: Node
var warte := 20
var fehler: Array[String] = []


func _initialize() -> void:
	Werte.anfuehrer = "brakk"
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if spiel.ego == null:
		return false
	var k: Karte = spiel.karte
	spiel.budget = 5000
	pruefe(BrakkFortschritt.FREIE_WAELLE == 3, "Gratis-Erdwälle je Runde: %d" % BrakkFortschritt.FREIE_WAELLE)
	pruefe(spiel.brakk_turmwahl_an(), "Turmwahl im Brakk-Modus an")
	# freie 3×3-Fläche suchen, Geschützform: Turm-Wall mit drei Nachbarwällen
	var mitte := Karte.KEINE
	for y in range(3, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN + 2, Werte.SPALTEN - 3):
			var ok := true
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var z := Vector2i(x + dx, y + dy)
					if not k.ist_frei(z) or k.ist_basis(z) or k.checkpoints.has(z):
						ok = false
			if ok and mitte == Karte.KEINE:
				mitte = Vector2i(x, y)
	if mitte == Karte.KEINE:
		pruefe(false, "keine freie Fläche")
		_ende()
		return true
	for z: Vector2i in [mitte, mitte + Vector2i(-1, 0), mitte + Vector2i(1, 0), mitte + Vector2i(0, -1)]:
		k.setze(z, Karte.WALL)
	spiel.waehle(Karte.TURM)
	pruefe(spiel.werkzeug == Karte.TURM and spiel.turm_wunsch == "geschuetz", "[4]: Turm-Werkzeug mit gewählter Art (%s)" % spiel.turm_wunsch)
	spiel.brakk_turm_wahl = "funk"
	spiel.brakk_turm_wechseln(1)   # funk → frost
	spiel.brakk_turm_wechseln(1)   # frost → lanze
	pruefe(spiel.brakk_turm_wahl == "lanze" and spiel.turm_wunsch == "lanze", "Mausrad wechselt die Art (%s)" % spiel.brakk_turm_wahl)
	var grund: String = spiel.bau_hindernis(mitte, Karte.TURM)
	pruefe(grund != "", "Geschützform, aber Lanze gewählt: kein Bau („%s“)" % grund)
	spiel.brakk_turm_wahl = "geschuetz"
	spiel._brakk_turm_setzen()
	grund = spiel.bau_hindernis(mitte, Karte.TURM)
	pruefe(grund == "", "Geschütz gewählt: Bau erlaubt (%s)" % grund)
	var gebaut: bool = spiel.baue(mitte, Karte.TURM)
	pruefe(gebaut and str(k.turm_art.get(mitte, "")) == "geschuetz", "gebaut: %s" % str(k.turm_art.get(mitte, "")))
	pruefe(spiel.werkzeug == Karte.TURM and spiel.turm_wunsch == "geschuetz", "Wahl bleibt nach dem Bau (%s)" % spiel.turm_wunsch)
	spiel.brakk_turm_wahl = "generator"
	spiel._brakk_turm_setzen()
	pruefe(spiel.turm_wunsch == "" and spiel.bau_hindernis(mitte + Vector2i(-1, 0), Karte.TURM) != "", "Generator nicht auf einem Erdwall")
	spiel.waehle(Karte.TURM)
	pruefe(spiel.werkzeug == Karte.FREI, "nochmal [4]: weggelegt")
	_ende()
	return true


func _ende() -> void:
	print("TEST BRAKKTURM OK" if fehler.is_empty() else "TEST BRAKKTURM FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)
