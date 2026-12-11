extends RefCounted
## Station B6: Paul als Anführer im Normalspiel – Koffer mit allen Auftragskarten (auch Kettenwette und Strang),
## Auftragsliste im HUD, Beförderung mit Outfit-Leiste, Pauls Laden mit jeder Bau-Tafel, dazu die Texte, die Paul
## und die Aufträge als Meldung liefern (Kredit, Sparschwein, Perk-Stufen, Titel, Übersicht, Prüfung am Rundenende).

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	Zufall.gewuenscht = 4242   # die Tour setzt den festen Zufall nur für die erste Partie des Laufs
	Werte.setze_anfuehrer("paul")
	var s := tour.spiel_starten("normal")
	await tour.warte(3.0)
	s.set("welle", 12)
	s.set("budget", 1200)
	s.call("_paul_da")
	var p: PaulModus = s.get("paul")
	await tour.aufnehmen("hud")
	# Koffer: alle Auftragskarten, je drei
	s.set("auftrag", Auftraege.paket(s))
	var nr := 0
	for i in range(0, Auftraege.LISTE.size(), 3):
		p.angebot = []
		for a: Dictionary in Auftraege.LISTE.slice(i, i + 3):
			p.angebot.append(Auftraege.lauf_neu(s, a))
		p.wahl_rest = 1 + nr % 2
		await _koffer(tour, p, "koffer_%02d" % nr)
		nr += 1
	# Strang-Kapitel im Koffer und eine genommene Strang-Akte
	p.angebot = [Auftraege.strang_karte(s, "bauimperium", 0), Auftraege.lauf_neu(s, Auftraege.eintrag("mauerbau"))]
	var strang_lauf := Auftraege.strang_karte(s, "krieg", 0)
	if not strang_lauf.is_empty():
		(s.get("auftrag")["liste"] as Array).append(strang_lauf)
	await _koffer(tour, p, "koffer_strang")
	(s.get("auftrag")["liste"] as Array).clear()
	# Kettenwette
	s.get("auftrag")["kette"] = true
	(s.get("auftrag")["liste"] as Array).append(Auftraege.lauf_neu(s, Auftraege.eintrag("mauerbau")))
	p.wahl_rest = 2
	p.angebot = [Auftraege.lauf_neu(s, Auftraege.eintrag("turmfieber")), Auftraege.lauf_neu(s, Auftraege.eintrag("sparverbot"))]
	await _koffer(tour, p, "koffer_kette")
	s.get("auftrag").erase("kette")
	(s.get("auftrag")["liste"] as Array).clear()
	p.angebot = []
	# Auftragsliste im HUD
	for id: String in ["mauerbau", "kleiner_einkauf", "abrissbirne", "truppenlob", "unterschrift", "grundbesitz"]:
		(s.get("auftrag")["liste"] as Array).append(Auftraege.lauf_neu(s, Auftraege.eintrag(id)))
	await tour.warte(0.6)
	await tour.aufnehmen("hud_auftraege")
	# Beförderung: drei Perks zur Wahl, zwei schon getragen (Outfit-Leiste, Stufen)
	p.perks = {"goldkugeln": 2, "werbedeal": 1, "zinseszins": 1}
	p.stufe = 3
	p.perk_offen = 1
	p.perk_angebot = ["zinseszins", "kettenwette", "versicherung"]
	p.tafel.perks_auf(false)
	await tour.warte(2.6)
	await tour.aufnehmen("perks")
	p.tafel.zu()
	p.perk_offen = 0
	p.perk_angebot = []
	# Pauls Bauten: Leiste über der Konsole ([8]) und jede Bau-Tafel
	p.wahl = true
	await tour.warte(0.8)
	await tour.aufnehmen("laden")
	p.wahl = false
	for art: String in Werte.PAUL_LADEN:
		p.tafel.bau_auf(art)
		await tour.warte(0.6)
		await tour.aufnehmen("bau_" + art)
	p.kredit = {"schuld": 300, "faellig": 14}
	p.tafel.bau_auf("kredit")
	await tour.warte(0.6)
	await tour.aufnehmen("bau_kredit_laeuft")
	p.tafel.zu()
	p.kredit = {}
	# Texte, die als Meldung erscheinen
	var meldungen: Array = [p.kredit_nehmen(), p.kredit_nehmen(), p.kredit_zurueck(), p.schwein_einzahlen(), p.schwein_abheben()]
	await _melde(tour, s, "meldung_laden", meldungen)
	var stufen: Array = []
	for id: String in PaulModus.PERKS:
		stufen.append(p.stufen_text(id, 2))
	await _melde(tour, s, "meldung_perkstufen", stufen)
	var titel: Array = []
	for i in PaulModus.TITEL.size() + 2:
		titel.append(PaulModus.titel(i))
	await _melde(tour, s, "meldung_titel", titel)
	var teile: Array = []
	for id: String in PaulModus.TEIL_NAMEN:
		teile.append(tour.tr(str(PaulModus.TEIL_NAMEN[id])))
	await _melde(tour, s, "meldung_teile", teile)
	await _melde(tour, s, "meldung_uebersicht", Auftraege.uebersicht())
	var auftrag: Dictionary = s.get("auftrag")
	await _melde(tour, s, "meldung_titel_auftrag", [Auftraege.titel(auftrag), Auftraege.titel({"liste": [{}]}),
		Auftraege.sach_text({"sach": {"fabrik": 2, "waelle": 6, "stellungen": 2, "leben": 1}})])
	await _melde(tour, s, "meldung_anfuehrer", _anfuehrer_texte(tour))
	# Auszahlung und Strafe einzeln, dann die Prüfung beim Wellenstart: nicht erfüllt, Deal mit Haken verfehlt
	var lohn := Auftraege.lauf_neu(s, Auftraege.eintrag("grundbesitz"))
	await _melde(tour, s, "meldung_lohn", [Auftraege._zahle(s, lohn, Auftraege.eintrag("grundbesitz")),
		Auftraege._zahle(s, lohn, Auftraege.eintrag("grundbesitz"), 1.5), Auftraege._strafe(s, Auftraege.eintrag("sparverbot"))])
	Auftraege.pruefe(s, auftrag, "welle")
	await tour.warte(0.6)
	await tour.aufnehmen("pruefung")
	var kette := Auftraege.paket(s)
	kette["kette"] = true
	for id: String in ["mauerbau", "turmfieber"]:
		(kette["liste"] as Array).append(Auftraege.lauf_neu(s, Auftraege.eintrag(id)))
	Auftraege.pruefe(s, kette, "welle")
	await tour.warte(0.6)
	await tour.aufnehmen("pruefung_kette")


func _koffer(tour: Tour, p: PaulModus, teil: String) -> void:
	p.tafel.koffer_auf()
	await tour.warte(1.9)
	await tour.aufnehmen(teil)
	p.tafel.zu()
	await tour.warte(0.1)


func _melde(tour: Tour, s: Node, teil: String, texte: Array) -> void:
	s.call("melde", " | ".join(PackedStringArray(texte.map(func(t: Variant) -> String: return str(t)))), 30.0)
	await tour.warte(0.4)
	await tour.aufnehmen(teil)


## Tabellentexte der Anführer (gezeigt in der Anführerwahl und in der Übersicht, angeschlossen dort).
func _anfuehrer_texte(tour: Tour) -> Array:
	var aus: Array = []
	for a: Dictionary in Anfuehrer.LISTE:
		for f: String in ["name", "thema", "kurz"]:
			aus.append(tour.tr(str(a[f])))
		for f: String in ["perks", "nachteile", "genauer"]:
			for t: String in a[f]:
				aus.append(tour.tr(t))
		aus.append(Anfuehrer.freischalt_text(str(a["id"])))
	return aus
