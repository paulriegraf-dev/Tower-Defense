extends SceneTree
## Pauls Zauberposen headless prüfen (PaulPosen, Werte.HL_ZAUBERPOSEN).
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/zauberposentest.gd
##
## Paul in der Schulter: jeder Zauber der Tabelle zeigt seine Pose (Streifen da, Aktion läuft, Figur in Elementfarbe
## getönt), Sturmlauf nur den Oberkörper; Geldwirbel kurz. In der Ego-Sicht ist der Koffer nach 0,4 s wieder unten.
## Am Ende „TEST ZAUBERPOSEN OK“. Mit eigenem APPDATA starten.

var spiel: Node
var ego: EgoModus
var kit: EgoPaul
var warte := 10
var schritt := 0
var fehler: Array[String] = []


func _initialize() -> void:
	Werte.setze_anfuehrer("paul")
	Profil.setze_einstellung("perspektive_paul", "schulter")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if ego == null:
		ego = spiel.ego
		if ego == null:
			return false
	if ego.landet() or not ego.schulter_an():
		if not ego.schulter_an() and not ego.landet():
			ego.schulter.umschalten()
		return false
	kit = ego.kit as EgoPaul
	var z := kit.zauber
	for p: String in ["wurf", "aufstellen", "himmel", "stoss", "selbst", "automat"]:
		pruefe(ego.schulter.hat("pose_" + p), "Streifen pose_%s da" % p)
		pruefe(ResourceLoader.exists("res://assets/ton/pose_%s.wav" % p), "Klang pose_%s da" % p)
	var kombis := {}
	for k: String in PaulZauber.KOMBI:
		kombis[PaulZauber.KOMBI[k]] = k
	for spell: String in PaulPosen.POSE:
		pruefe(kombis.has(spell), "%s ist ein Zauber" % spell)
		ego.schulter.aktion("", 0.0)
		ego.schulter._ton_t = 0.0
		var ok := PaulPosen.zeige(ego, spell, PaulZauber.element_von(spell), 0.7)
		var soll := "geste" if spell == "sturmlauf" else "pose_" + str(PaulPosen.POSE[spell])
		pruefe(ok and ego.schulter._aktion == soll and ego.schulter._ton_t > 0.0, "%s: %s, getönt" % [spell, soll])
		if spell == "geldwirbel":
			pruefe(is_equal_approx(ego.schulter._aktion_dauer, PaulPosen.SOFORT_DAUER), "Geldwirbel: kurze Pose")
	# echter Zauber über die Slots: Würfelwurf (X) zeigt die Wurfpose
	z.slots.clear()
	z.slots.append("X")
	z._ab.fill(0.0)
	z.abkling = 0.0
	ego.schulter.aktion("", 0.0)
	pruefe(z.zaubern(), "Zaubern [X] geht")
	pruefe(ego.schulter._aktion == "pose_wurf", "Würfelwurf zeigt pose_wurf (%s)" % ego.schulter._aktion)
	# Koffer in der Ego-Sicht: nach 0,4 s wieder unten
	z._cast = 0.45
	z._cast_dauer = 0.9
	pruefe(kit.haende.koffer_auf() == 0.0, "Ego: Koffer nach 0,4 s wieder unten")
	z._cast = 0.1
	pruefe(kit.haende.koffer_auf() > 0.0, "Ego: Koffer beim Zaubern oben")
	z._cast = -1.0
	print("TEST ZAUBERPOSEN OK" if fehler.is_empty() else "TEST ZAUBERPOSEN FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)
	return true
