extends RefCounted
## Station B8: Befehl 24 – jede Zeile der Verrat-Sequenz, HUD in der Flucht mit Startmeldung, Hinweise unter der Uhr
## (in Deckung, markiert), Elite-Tafel, Überläufer (Banner, Funk, Lichtmenü, Bauliste), Niederlage mit Deathscreen.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")
const Classic := preload("res://werkzeuge/sprache/stationen/B7_classic.gd")


func ablauf(tour: Tour) -> void:
	var nemesis_alt := Nemesis.datei
	Nemesis.datei = "user://nemesis_sprachtour.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var spiel := tour.spiel_starten("normal")
	Classic._ignoriere_zeiten(tour)
	tour.ignoriere("· \\d+:\\d\\d$")
	tour.ignoriere("\\d+:\\d\\d")      # Uhr und Restzeit der Flucht
	tour.ignoriere("^\\d+ ?%$")
	tour.ignoriere("^[01 ·]+$")        # Funk des Schwarms, je nach Bild halb getippt
	tour.ignoriere("^!$")              # Hinweiszeichen der Minikarte
	tour.ignoriere("^\\[F\\] halten:|^\\[C\\] Sprengladung setzen$|^Technoclan am Checkpoint|^Checkpoint – ")   # hängt vom Standort ab
	var o: Order24 = null
	var bis := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < bis and (o == null or o.verrat == null):
		await tour.warte(0.5)
		o = spiel.get("order24")
	var k: Kommandant = spiel.get("kommandant")
	if k != null:
		k.unverwundbar = 1.0e9   # Brakk fällt nicht, solange die Station läuft (sonst kommt der Deathscreen zu früh)
	if o == null or o.verrat == null:
		await tour.aufnehmen("ohne_verrat")
	else:
		var v := o.verrat
		for i in v.zeilen.size():
			v.weiter()   # Zeile fertig tippen
			await tour.warte(0.15)
			await tour.aufnehmen("verrat_%d" % i)
			v.weiter()   # nächste Zeile
			await tour.warte(0.05)
			if o.verrat == null:
				break
	await tour.warte(2.0)
	await tour.aufnehmen("flucht")
	o.in_deckung = true
	o.markiert_bis = o.zeit + 30.0
	await tour.warte(0.3)
	await tour.aufnehmen("hinweise")
	o.in_deckung = false
	o.markiert_bis = 0.0
	# Elite-Tafel: einer der Drei vom Appell tritt auf
	var p: Dictionary = {}
	for q: Dictionary in o.nemesis.personen:
		if Nemesis.benannt(q):
			p = q
			break
	if not p.is_empty():
		o.tafeln.leeren()
		o.nemesis._elite_tafel(p)
		await tour.warte(0.6)
		await tour.aufnehmen("elite_tafel")
	# Überläufer: Banner, Funk des Schwarms, Lichtmenü und Bauliste
	o.ueberlaeufer._geheim_starten()
	await tour.warte(0.8)
	await tour.aufnehmen("ueberlaeufer_banner")
	if o.funk != null:
		for i in o.funk.zeilen.size():
			o.funk.weiter()
			await tour.warte(0.15)
			await tour.aufnehmen("funk_%d" % i)
			if o.funk == null:
				break
			o.funk.weiter()
			await tour.warte(0.05)
			if o.funk == null:
				break
	o._lichtmenue_bis = o.zeit + 25.0
	await tour.warte(0.5)
	await tour.aufnehmen("lichtmenue")
	# Niederlage: Deathscreen und Bericht
	o.deckung_sek = o.zeit * 0.5   # fester Anteil in Deckung (sonst schwankt die Zeile von Lauf zu Lauf)
	o._ende(false)
	await tour.warte(1.5)
	await tour.aufnehmen("ende")
	Nemesis.datei = nemesis_alt
	OS.set_environment("TD_KARTE_NAME", "paulland")
