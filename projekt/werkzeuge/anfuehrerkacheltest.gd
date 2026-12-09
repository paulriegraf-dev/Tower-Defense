extends SceneTree
## 9.12. (Paul: „Perks von Irrtürmer, aber Sonde 7 als Held“): Die Bauleiste entsteht vor der Wahl im Startmenü. Nach
## der Wahl muss Figur [8] (Name) zum gewählten Anführer passen – und die gestellte Figur auch.
##   godot --headless --path . -s werkzeuge/anfuehrerkacheltest.gd
var spiel: Node
var warte := 15
var fehler: Array[String] = []

func _initialize() -> void:
	Werte.anfuehrer = "sonde7"   # wie aus der vorigen Partie
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false

func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	for af: String in ["irrtuermer", "brakk", "sonde7"]:
		Werte.setze_anfuehrer(af)   # Wahl im Startmenü
		spiel._normales_spiel()
		var k = spiel._hud.kacheln.get(Karte.KOMMANDANT)
		var name := str(k.name_text) if k != null else "(keine Kachel)"
		var soll := str(Werte.FIGUREN[af]["name"]) if Werte.FIGUREN.has(af) else "Brakk"
		print("%s %s: Kachel [8] = %s (soll %s)" % ["OK  " if name == soll else "FEHL", af, name, soll])
		if name != soll:
			fehler.append(af)
	print("TEST AFKACHEL OK" if fehler.is_empty() else "TEST AFKACHEL FEHLER")
	quit(0 if fehler.is_empty() else 1)
	return true
