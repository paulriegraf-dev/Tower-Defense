extends RefCounted
## Station B6: Sonde 7 und Irrtürmer im Normalspiel – Texte von namhaften Truppen (Abzeichen, Elite-Zusatz,
## Gedenkzeilen), Turm-Stufe 4 (Grenze je Turmart) und die Fähigkeitsanzeige der Figuren, als Meldung im HUD.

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
	# Irrtürmer: Grenze für Stufe-4-Türme je Turmart. Fester Zufall gilt nur für eine Partie, daher neu setzen.
	Zufall.gewuenscht = 4242
	Werte.setze_anfuehrer("irrtuermer")
	s = tour.spiel_starten("normal")
	await tour.warte(3.0)
	await tour.aufnehmen("hud_irrtuermer")
	var k: Karte = s.get("karte")
	var tuerme: Array[Vector2i] = [Vector2i(20, 3), Vector2i(22, 3), Vector2i(24, 3)]
	for i in tuerme.size():
		k.ausbau[tuerme[i]] = Karte.TURM
		k.turm_art[tuerme[i]] = "geschuetz"
		k.turm_stufe[tuerme[i]] = 4 if i < Werte.STUFE_4_JE_ART else 3
	var ts4: TurmStufe4 = s.get("turm_stufe4")
	await _melde(tour, s, "meldung_stufe4", [ts4.grenze_hindernis(tuerme[tuerme.size() - 1])])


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
