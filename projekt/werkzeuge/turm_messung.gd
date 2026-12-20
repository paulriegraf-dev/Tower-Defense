extends "res://werkzeuge/stufe4test.gd"
## Misst jeden Formturm je Stufe-2- × Stufe-3-Wahl und je Stufe-4-Form gegen das alte feste Paket (ohne Stufe-2-Wahl).
## Stehende Ziele, reine Spielsekunden. Aufruf: … --headless -s werkzeuge/turm_messung.gd -- [art=lanze]
## Ausgabe: je Zeile „MESS|Art|Stufe 2|Stufe 3|Stufe 4|Werte“.

const SEK := 24.0


func _alles() -> void:
	Werte.setze_anfuehrer("irrtuermer")
	s.budget = 999999
	var nur := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("art="):
			nur = a.get_slice("=", 1)
	for art: String in Werte.TURM_STUFE_2_WAHL:
		if nur != "" and art != nur:
			continue
		var w2: Array = [""] + (Werte.TURM_STUFE_2_WAHL[art] as Dictionary).keys()
		for zwei: String in w2:
			print("MESS|%s|%s|||%s" % [art, zwei, _miss(art, 2, zwei, "", "")])
			for drei: String in Werte.turm_stufe_3(art):
				print("MESS|%s|%s|%s||%s" % [art, zwei, drei, _miss(art, 3, zwei, drei, "")])
		for vier: String in Werte.TURM_STUFE_4_WAHL[art]:
			for drei: String in Werte.turm_stufe_3(art):
				print("MESS|%s||%s|%s|%s" % [art, drei, vier, _miss(art, 4, "", drei, vier)])
	Werte.setze_anfuehrer("brakk")


func _miss(art: String, stufe: int, zwei: String, drei: String, vier: String) -> String:
	if art in ["geschuetz", "lanze"]:
		var werte := PackedStringArray()
		for gruppe: int in [1, 5]:
			var t := _stelle(art, stufe, zwei, drei, vier)
			var ziele: Array[Gegner] = []
			for i in gruppe:
				ziele.append(_gegner("hund", t + Vector2i(3, 0), 1.0e6, Vector2(float(i % 3) * 22.0, float(i / 3) * 22.0)))
			_takt(ziele)
			var summe := 0.0
			for g in ziele:
				summe += 1.0e6 - g.leben
			werte.append("%.1f" % (summe / SEK))
			_raeumen()
		return "Schaden/s einzeln %s · Rudel zu fünft %s" % [werte[0], werte[1]]
	if art == "frost":
		var t := _stelle(art, stufe, zwei, drei, vier)
		var g := _gegner("hund", t + Vector2i(2, 0), 1.0e6)
		var verlust := _takt([g] as Array[Gegner])
		_raeumen()
		return "Tempo genommen %.0f %%" % (verlust * 100.0)
	if art == "heil":
		var t := _stelle(art, stufe, zwei, drei, vier)
		var e := _truppe(t + Vector2i(1, 0))
		e.max_leben = 1.0e6
		e.leben = 5.0e5
		_takt([] as Array[Gegner])
		var voll := (e.leben - 5.0e5) / SEK
		e.leben = 1000.0
		_takt([] as Array[Gegner])
		var schwer := (e.leben - 1000.0) / SEK
		_raeumen()
		return "Leben/s halb voll %.1f · schwer verletzt %.1f" % [voll, schwer]
	var t := _stelle(art, stufe, zwei, drei, vier)
	s.turm_formen.pflege()
	var zeile := "Takt der Stellungen ×%.2f · Umkreis %.1f" % [1.0 / float(k.turm_wert(t, "feuer_faktor", 1.0)), float(k.turm_wert(t, "reichweite"))]
	_raeumen()
	return zeile


func _stelle(art: String, stufe: int, zwei: String, drei: String, vier: String) -> Vector2i:
	var t := _frei(9, 5) + Vector2i(0, 2)
	_turm(t, art, stufe, drei, vier)
	if zwei != "":
		k.turm_wahl2[t] = zwei
	else:
		k.turm_wahl2.erase(t)
	s.turm_formen.runde_ende()
	return t


## Lässt den Turm `SEK` Sekunden feuern; zurück kommt der Anteil des Tempos, den der erste Gegner im Schnitt verliert.
func _takt(ziele: Array[Gegner]) -> float:
	var dt := 0.05
	var verlust := 0.0
	var n := int(SEK / dt)
	for i in n:
		s.turmfeuer.tick(dt)
		m.tick(dt)
		s._kampf_sek += dt
		for g in ziele:
			g.gefroren = maxf(0.0, g.gefroren - dt)
			g.eingefroren = maxf(0.0, g.eingefroren - dt)
			g.offen = maxf(0.0, g.offen - dt)
		if not ziele.is_empty():
			var g := ziele[0]
			verlust += 1.0 if g.eingefroren > 0.0 else ((1.0 - g.frost_tempo) if g.gefroren > 0.0 else 0.0)
	return verlust / n
