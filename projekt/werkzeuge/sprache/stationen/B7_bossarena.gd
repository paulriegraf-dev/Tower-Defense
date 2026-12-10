extends RefCounted
## Station B7: Bossarena (Scharfschütze) – Ansage, Duell, Ergebnistafel.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")
const Classic := preload("res://werkzeuge/sprache/stationen/B7_classic.gd")


func ablauf(tour: Tour) -> void:
	var nemesis_alt := Nemesis.datei
	Nemesis.datei = "user://nemesis_sprachtour.json"
	OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
	Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
	BrakkBossarena.laeuft = true
	BrakkBossarena.wahl = {"boss": "scharfschuetze", "stufe": 6, "ringe": "standard", "frei": [], "ladungen": 1,
		"phase2": false, "klon": false}
	var spiel := tour.spiel_starten("normal")
	Classic._ignoriere_zeiten(tour)
	tour.ignoriere("· \\d+:\\d\\d$")   # Uhr der Partie
	tour.ignoriere("^(Sturm|Salve|Laservisier|Reihenwelle|Zielmarkierung|ANVISIERT)$")   # Angriff des Bosses, je nach Lauf schon unterwegs
	tour.ignoriere("Ø \\d")            # gemessener Abstand schwankt
	await tour.warte(6.0)
	await tour.aufnehmen("ansage")
	var o: Order24 = spiel.get("order24")
	var bis := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < bis and not (o != null and o.herausforderer != null and o.herausforderer.zustand == "duell"):
		await tour.warte(0.5)
		o = spiel.get("order24")
	await tour.warte(2.0)
	await tour.aufnehmen("duell")
	o.arena._tafel_zeigen()
	await tour.warte(1.5)
	await tour.aufnehmen("tafel")
	BrakkBossarena.laeuft = false
	Nemesis.datei = nemesis_alt
	OS.set_environment("TD_KARTE_NAME", "paulland")
