extends RefCounted
## Station B8: Herausforderer (Bossarena) – Technogunner, Plasmawerfer und Sonde 7: Auftritt mit Tafel und Duell.
## Der Scharfschütze steht schon in B7_bossarena.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")
const Classic := preload("res://werkzeuge/sprache/stationen/B7_classic.gd")


func ablauf(tour: Tour) -> void:
	var nemesis_alt := Nemesis.datei
	Nemesis.datei = "user://nemesis_sprachtour.json"
	Classic._ignoriere_zeiten(tour)
	tour.ignoriere("· \\d+:\\d\\d$")
	tour.ignoriere("Ø \\d")
	# Angriffe und Ansagen des Bosses kommen je nach Lauf zu verschiedenen Zeiten
	tour.ignoriere("^(Jagdanker|Minigun|Sturmring|Bunkerfeuer|Mörser|Abpraller|Sturm|Brandfächer|ANVISIERT|DRUCK|STRAHL|Tumble!)$")
	tour.ignoriere("^(Jagdanker|Vom Wall|Wallsprenger|Im Gel|Heil-Impuls|Boden bricht|Sonde 7: )")
	for boss: String in ["technogunner", "plasmawerfer", "sonde"]:
		Nemesis.zuruecksetzen()
		OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
		Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
		BrakkBossarena.laeuft = true
		BrakkBossarena.wahl = {"boss": boss, "stufe": 6, "ringe": "standard", "frei": [], "ladungen": 1, "phase2": false, "klon": false}
		var spiel := tour.spiel_starten("normal")
		Zufall.gewuenscht = 4242
		await tour.warte(6.0)
		await tour.aufnehmen("%s_ansage" % boss)
		var o: Order24 = spiel.get("order24")
		var bis := Time.get_ticks_msec() + 40000
		while Time.get_ticks_msec() < bis and not (o != null and o.herausforderer != null and o.herausforderer.zustand == "duell"):
			await tour.warte(0.5)
			o = spiel.get("order24")
		await tour.warte(2.0)
		await tour.aufnehmen("%s_duell" % boss)
		BrakkBossarena.laeuft = false
		spiel.queue_free()
		await tour.warte(0.3)
	Nemesis.datei = nemesis_alt
	OS.set_environment("TD_KARTE_NAME", "paulland")
