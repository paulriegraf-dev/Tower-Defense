extends RefCounted
## Station B6: Sonde 7 und Irrtürmer im Normalspiel – Texte von namhaften Truppen (Abzeichen, Elite-Zusatz,
## Gedenkzeilen) und die Fähigkeitsanzeige der Figuren, als Meldung im HUD.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	Zufall.gewuenscht = 4242   # die Tour setzt den festen Zufall nur für die erste Partie des Laufs
	Werte.setze_anfuehrer("sonde7")
	var s := tour.spiel_starten("normal")
	await tour.warte(3.0)
	await tour.aufnehmen("hud_sonde")
	var nh: Namhaft = s.get("namhaft")
	var bot := BotApi.new(s)
	s.set("budget", 9000)
	var zf := _platz(s)
	bot.baue(zf, "fabrik")
	var texte: Array = [nh.abzeichen(zf)]
	for typ: String in Werte.ELITE_FAEHIGKEIT_TRUPPE:
		texte.append(nh.elite_zusatz(typ))
	nh.gefallene = [{"name": "Kessler", "runde": 3}, {"name": "Okafor", "runde": 5}, {"name": "Lindqvist", "runde": 7},
		{"name": "Brandt", "runde": 8}, {"name": "Moreau", "runde": 9}]
	texte.append_array(nh.gedenkzeilen())
	nh.gefallene = nh.gefallene.slice(0, 2)
	texte.append_array(nh.gedenkzeilen())
	await _melde(tour, s, "meldung_namhaft", texte)
	await tour._aufraeumen()
	await tour.warte(0.3)
	# Irrtürmer. Fester Zufall gilt nur für eine Partie, daher neu setzen.
	Zufall.gewuenscht = 4242
	Werte.setze_anfuehrer("irrtuermer")
	s = tour.spiel_starten("normal")
	await tour.warte(3.0)
	await tour.aufnehmen("hud_irrtuermer")


func _melde(tour: Tour, s: Node, teil: String, texte: Array) -> void:
	s.call("melde", " | ".join(PackedStringArray(texte.map(func(t: Variant) -> String: return str(t)))), 30.0)
	await tour.warte(0.4)
	await tour.aufnehmen(teil)


func _platz(s: Node) -> Vector2i:
	var k: Karte = s.get("karte")
	var beste := Karte.KEINE
	var wert := INF
	for y in range(2, Werte.ZEILEN - 2):
		for x in range(Werte.ZONE_SPALTEN + 2, Werte.SPALTEN - 3):
			var z := Vector2i(x, y)
			if not k.ist_bebaubar(z) or k.pfad.has(z):
				continue
			var v := Vector2(z).distance_to(Vector2(Werte.SPALTEN * 0.45, Werte.ZEILEN / 2.0))
			if v < wert:
				wert = v
				beste = z
	return beste
