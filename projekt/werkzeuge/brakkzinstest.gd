extends SceneTree
## Brakk-Modus Classic: Zinsen wie im Normalmodus (Staffel, Leck-Sperre, Checkpoint-Anteil aus Werte.STANDARD_MODELL),
## nach experimente_aus() wieder die alten Werte; Truppenschaden ×BRAKK_TRUPPEN_SCHADEN nur im Brakk-Modus.
##
##   godot --headless --path . -s werkzeuge/brakkzinstest.gd
##
## Am Ende „TEST BRAKKZINS OK“ oder die Fehler.

var fehler: Array[String] = []


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	Werte.experimente_aus()
	var alt_staffel: Array = Werte.ZINS_STAFFEL.duplicate()
	var alt_zins := Werte.zinsen(300, 5)
	Werte.brakk_zins_ein()
	pruefe(not Werte.ZINS_STAFFEL.is_empty() and Werte.ZINS_LECK_SPERRE and Werte.ZINS_CP_FAKTOR, "Staffel, Leck-Sperre, Checkpoint-Anteil an")
	pruefe(Werte.modell_name == "", "kein ganzes Modell geladen (Brakk-Regeln bleiben)")
	var gelesen: Dictionary = Werte._lies_modell(Werte.STANDARD_MODELL)
	pruefe(Werte.ZINS_STAFFEL == gelesen["werte"]["ZINS_STAFFEL"], "Staffel wie im Normalmodus: %s" % str(Werte.ZINS_STAFFEL))
	pruefe(Werte.zins_ende(300, 5, true, 2, 2) == 0, "Leck kostet die Zinsen")
	pruefe(Werte.zins_ende(300, 5, false, 2, 2) == Werte.zinsen(300, 5) and Werte.zinsen(300, 5) != alt_zins, "Zinsen nach Staffel: %d (alt %d)" % [Werte.zinsen(300, 5), alt_zins])
	Werte.experimente_aus()
	pruefe(Werte.ZINS_STAFFEL == alt_staffel and not Werte.ZINS_LECK_SPERRE and not Werte.ZINS_CP_FAKTOR, "nach experimente_aus wieder die alten Werte")
	pruefe(Werte.zinsen(300, 5) == alt_zins, "alte Zinsen zurück")
	# Normalmodus unberührt: experimente_ein lädt B2 wie bisher, brakk_zins_ein greift dann nicht
	Werte.experimente_ein()
	Werte.brakk_zins_ein()
	pruefe(not Werte._brakk_zins and Werte.modell_name == Werte.STANDARD_MODELL, "mit geladenem Modell kein Brakk-Zins")
	Werte.experimente_aus()
	pruefe(Werte.BRAKK_TRUPPEN_SCHADEN > 1.0, "Truppenschaden-Faktor im Brakk-Modus %.2f" % Werte.BRAKK_TRUPPEN_SCHADEN)
	print("TEST BRAKKZINS " + ("OK" if fehler.is_empty() else "FEHLER: " + ", ".join(fehler)))
	quit(0 if fehler.is_empty() else 1)
