extends RefCounted
## Station B5: Normalspiel (PaulLand, Brakk) – Werkzeughinweise jeder Bauleisten-Kachel, Absagen beim Bauen,
## Rundenabrechnung mit Zinsmeldung, Beginn der letzten Runde und Gegenangriff.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	Werte.setze_anfuehrer("brakk")
	var s := tour.spiel_starten("normal")
	await tour.warte(3.0)
	tour.ignoriere("^\\d+:\\d\\d$")
	tour.ignoriere("^Bauzeit")
	s.set("welle", 11)
	s.set("budget", 9000)
	for typ: int in [Karte.FABRIK, Karte.WALL, Karte.STELLUNG, Karte.TURM, Karte.BATTERIE, Karte.TOR, Karte.PANZER,
			Karte.KOMMANDANT]:
		s.set("werkzeug", typ)
		s.set("_meldung_zeit", 0.0)
		await tour.warte(0.3)
		await tour.aufnehmen("werkzeug_%d" % typ)
	s.set("werkzeug", Karte.FREI)
	# Absagen: Zone, schon bebaut, Ausbau ohne Erdwall, zu wenig Budget
	var k: Karte = s.get("karte")
	var frei := Karte.KEINE
	for x in range(Werte.ZONE_SPALTEN + 3, Werte.SPALTEN - 2):
		var z := Vector2i(x, 2)
		if k.ist_bebaubar(z) and not k.pfad.has(z):
			frei = z
			break
	var faelle := [["zone", Vector2i(1, 5), Karte.FABRIK], ["stellung", frei, Karte.STELLUNG],
		["panzer", frei, Karte.PANZER], ["tor", frei, Karte.TOR], ["turm", frei, Karte.TURM]]
	for f: Array in faelle:
		s.call("melde", s.call("bau_hindernis", f[1], f[2]), 5.0)
		await tour.warte(0.3)
		await tour.aufnehmen("absage_%s" % f[0])
	s.set("budget", 0)
	s.call("melde", s.call("bau_hindernis", frei, Karte.FABRIK), 5.0)
	await tour.warte(0.3)
	await tour.aufnehmen("absage_budget")
	# Rundenende (Abrechnung, Zinsmeldung) und letzte Runde
	s.set("budget", 600)
	s.set("welle", 6)
	s.call("_welle_geschafft")
	await tour.warte(1.5)
	await tour.aufnehmen("abrechnung")
	s.set("welle", Werte.LETZTE_RUNDE - 1)
	s.call("_welle_geschafft")
	await tour.warte(1.5)
	await tour.aufnehmen("letzte_runde")
	s.call("_starte_gegenangriff")
	await tour.warte(1.0)
	await tour.aufnehmen("gegenangriff")
