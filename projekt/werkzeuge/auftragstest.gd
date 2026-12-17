extends SceneTree
## Pauls Aufträge: jede Karte für sich und das Ziehen im Spiel.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/auftragstest.gd
##
##   Text = Prüfung (Platzhalter, feste Zahlen, Begriff „Truppenfabrik“), Kategorie und Stufe gültig, Ziele und Lohn
##   wachsen R3/R8/R14/R20, Koffer arm und reich (nie zwei gleiche Kategorien, nur machbare Karten), Ketten mit 16+
##   Gliedern (Kleinunternehmer + Kettenwette + Mischmeister) ohne Endlos-Gold, Richtungen, Ränge und Mischrichtungen.
##   Am Ende „TEST AUFTRAEGE OK“ oder die Fehler.

var bot: BotApi = null
var warte := 8
var schritt := 0
var fehler: Array[String] = []


func _initialize() -> void:
	BrakkTutorial.erzwingen = false
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("paul")
	Werte.herausforderung = ""
	Zufall.gewuenscht = 777
	var sp: Node = load("res://main.tscn").instantiate()
	root.add_child(sp)
	bot = BotApi.new(sp)


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	match schritt:
		0: _karten()
		1: _koffer()
		2: _kette()
		3: _richtungen()
		4: _ohne_spuren()
		5: _gabelung()
		6: _d4()
		_:
			print("TEST AUFTRAEGE OK" if fehler.is_empty() else "TEST AUFTRAEGE FEHLER: " + ", ".join(fehler))
			quit(0 if fehler.is_empty() else 1)
			return true
	schritt += 1
	return false


const ZAHLWORT := {2: "zwei", 3: "drei", 4: "vier"}


func _karten() -> void:
	while bot.spiel.welle < 2:
		bot.spiel._naechste_bauphase()
	pruefe(bot.spiel.paul != null, "Paul-Teil angelegt")
	var alle: Array = Auftraege.LISTE + Auftraege.ORT_LISTE
	print("Aufträge: %d (Koffer %d, Ort %d)" % [alle.size(), Auftraege.LISTE.size(), Auftraege.ORT_LISTE.size()])
	pruefe(alle.size() >= 80, "mindestens 80 Aufträge (%d)" % alle.size())
	var nackt := RegEx.create_from_string("(?<!Truppen)(?<!Gratis-)\\bFabrik(?!menü)")
	var je_kat := {}
	var ids := {}
	var schlecht: Array = []
	for a: Dictionary in alle:
		var id := str(a["id"])
		var text := str(a["text"])
		var bed: Array = a["bed"]
		if ids.has(id):
			schlecht.append(id + ": doppelte Kennung")
		ids[id] = true
		var kat := Auftraege.kategorie(a)
		je_kat[kat] = int(je_kat.get(kat, 0)) + 1
		if not Auftraege.KATEGORIEN.has(kat) or int(a["stufe"]) < 0 or int(a["stufe"]) > 3:
			schlecht.append(id + ": Kategorie/Stufe")
		for i in 6:   # Platzhalter nur für vorhandene Ziele
			if text.contains("{%d}" % i) and i >= bed.size():
				schlecht.append(id + ": {%d} ohne Ziel" % i)
		for i in bed.size():
			var z: Variant = bed[i][1]
			var gleich_vorher := range(i).any(func(j: int) -> bool: return str(bed[j][1]) == str(z))   # „je {0}“ gilt für beide
			if text.contains("{%d}" % i) or gleich_vorher:
				continue
			if z is Dictionary:
				schlecht.append(id + ": wachsendes Ziel %d nicht im Text" % i)
			elif z is int and int(z) >= 2 and (str(bed[i][0]).begins_with("bau:") or str(bed[i][0]).begins_with("abriss:") or str(bed[i][0]) == "upgrade") \
					and not (text.contains(str(z)) or text.to_lower().contains(str(ZAHLWORT.get(int(z), "?")))):
				schlecht.append(id + ": Zahl %d fehlt im Text" % int(z))
		if nackt.search(text) != null:
			schlecht.append(id + ": „Fabrik“ ohne Truppen-")
		var ziele: Array = []
		var lohn: Array = []
		for w: int in [3, 8, 14, 20]:
			ziele.append(bed.map(func(b: Array) -> float: return Auftraege._ziel(b[1], w, bot.spiel)))
			lohn.append(Auftraege.lohn(a, w))
		for k in 3:
			for i in bed.size():
				if float(ziele[k + 1][i]) < float(ziele[k][i]) - 0.001 and not (bed[i][1] is Dictionary and (bed[i][1] as Dictionary).has("budget_anteil")):
					schlecht.append(id + ": Ziel %d fällt" % i)
			if int(lohn[k + 1]) < int(lohn[k]):
				schlecht.append(id + ": Lohn fällt")
	print("je Kategorie: %s" % str(je_kat))
	pruefe(schlecht.is_empty(), "Text = Prüfung, Ziele und Lohn wachsen: %s" % (str(schlecht) if not schlecht.is_empty() else "alle %d" % alle.size()))
	pruefe(je_kat.values().all(func(n: int) -> bool: return n >= 10), "jede Kategorie mindestens 10 Aufträge")


func _koffer() -> void:
	var sp: Node = bot.spiel
	var alt_welle: int = sp.welle
	var alt_budget: int = sp.budget
	for w: int in [3, 8, 14, 20]:
		for reich: bool in [false, true]:
			sp.welle = w
			sp.budget = 3000 if reich else 60
			var doppelt := 0
			var unmachbar: Array = []
			var stufen := [0, 0, 0, 0]
			for n in 40:
				var ang := Auftraege.angebot(sp, 3, [])
				var kats: Array = ang.map(func(l: Dictionary) -> String: return Auftraege.kategorie(Auftraege.eintrag(str(l["id"]))))
				for k: String in kats:
					if kats.count(k) > 2:
						doppelt += 1
				for l: Dictionary in ang:
					var a := Auftraege.eintrag(str(l["id"]))
					stufen[int(a["stufe"])] += 1
					if not Auftraege.machbar(sp, a):
						unmachbar.append(str(l["id"]))
			print("R%d %s: Stufen L/N/S/W %s" % [w, "reich" if reich else "arm", str(stufen)])
			pruefe(doppelt == 0 and unmachbar.is_empty(), "Koffer R%d %s: nie dreimal dieselbe Kategorie, alles machbar %s" % [w, "reich" if reich else "arm", str(unmachbar)])
	sp.welle = 3
	sp.budget = 60
	var ak := Auftraege.eintrag("kaufrausch")
	pruefe(not Auftraege.machbar(sp, ak), "Kaufrausch mit 60 Budget nicht im Koffer")
	sp.welle = alt_welle
	sp.budget = alt_budget


func _kette() -> void:
	var sp: Node = bot.spiel
	var p: PaulModus = sp.paul
	var alt: Dictionary = p.perks.duplicate()
	sp.welle = 10
	p.perks = {"kettenwette": 1, "mischmeister": 1, "trinkgeld": 3}
	var auftrag := Auftraege.paket(sp)
	auftrag["kette"] = true
	sp.auftrag = auftrag
	p.wahl_rest = 2
	p.klein_rest = int(Werte.PAUL_KLEIN[2])
	p.misch_zahl = 0
	p._mischen()
	var kosten := 0
	var runden := 0
	while Auftraege.kette_glieder(sp.auftrag) < 16 and runden < 80:
		runden += 1
		if p.wahl_offen() <= 0 or p.angebot.is_empty():
			sp.budget = 999999
			kosten += p.misch_preis()
			p.neu_mischen()
		var i := 0
		while i < p.angebot.size() and p.nehmen_grund(i) != "":
			i += 1
		if i < p.angebot.size():
			p.karte_nehmen(i)
	var gl := Auftraege.kette_glieder(sp.auftrag)
	print("Kette R10: %d Glieder, Verlängern kostete %d, Quote ×%s" % [gl, kosten, str(Auftraege.kette_faktor(gl))])
	pruefe(gl >= 16, "Kette mit Kleinunternehmer III: 16 Glieder möglich (%d)" % gl)
	pruefe(Auftraege.kette_faktor(30) <= Werte.PAUL_KETTE_MAX and Auftraege.kette_faktor(5) > Auftraege.kette_faktor(4), "Kettenquote wächst, gedeckelt bei ×%s" % str(Werte.PAUL_KETTE_MAX))
	p.perks = alt
	sp.auftrag = Auftraege.paket(sp)
	p.klein_rest = 0
	p.wahl_rest = 0


func _richtungen() -> void:
	var sp: Node = bot.spiel
	var p: PaulModus = sp.paul
	p.richtung_zahl = {}
	pruefe(p.rang_zeile() == "", "Rangleiste leer vor der ersten erfüllten Akte")
	var bau := Auftraege.eintrag("mauerbau")
	var mal0 := p.lohn_mal(bau)
	for i in 3:
		p.erfuellt(bau)
	pruefe(p.rang("bau") == 1 and p.haupt_richtung() == "bau" and p.lohn_mal(bau) > mal0, "Rang I Bauherr nach 3 Bau-Akten, Lohn ×%s" % str(p.lohn_mal(bau)))
	sp.welle = 8
	sp.budget = 3000
	sp.auftrag = Auftraege.paket(sp)
	p.wahl_rest = 1
	var immer := true
	for n in 25:
		p.misch_zahl = 0
		p._mischen()
		if not p.angebot.any(func(l: Dictionary) -> bool: return PaulModus.richtung(Auftraege.eintrag(str(l["id"]))) == "bau"):
			immer = false
	pruefe(immer, "ab Rang I liegt immer eine Akte der Hauptrichtung im Koffer")
	var taktik := Auftraege.eintrag("saubere_arbeit")
	for i in 3:
		p.erfuellt(taktik)
	pruefe(p.misch_richtungen().any(func(m: Array) -> bool: return str(m[2]) == "Festungsbauer"), "Mischrichtung Festungsbauer (Bau + Taktik)")
	for i in 7:
		p.erfuellt(bau)
	var w0: int = sp.freie_waelle
	p.bauphase()
	pruefe(p.rang("bau") == 3 and int(sp.freie_waelle) >= w0 + Werte.PAUL_RANG3_WAELLE, "Rang III Bauherr: Gratis-Erdwälle je Bauphase")
	var risiko := Auftraege.eintrag("harte_schule")
	for i in 10:
		p.erfuellt(risiko)
	sp.leben = 10
	Auftraege._strafe(sp, Auftraege.eintrag("fabrikschliessung"))
	pruefe(int(sp.leben) == 9, "Zocker III: Strafe halbiert (2 → 1 Leben, jetzt %d)" % int(sp.leben))
	print("Rangleiste: %s" % p.rang_zeile())
	pruefe(p.rang_zeile().contains("III"), "Rangleiste zeigt Ränge")
	var d := p.speichern()
	p.richtung_zahl = {}
	p.laden(d)
	pruefe(p.rang("bau") == 3, "Ränge im Spielstand")
	p.richtung_zahl = {}


## Paul: kein Phantom, kein Upload, keine Rangliste; im Phantom-Modus kein Paul-Teil und keine Aufträge.
func _ohne_spuren() -> void:
	var sp: Node = bot.spiel
	pruefe(not Anfuehrer.ranglistenfaehig("paul"), "Paul nicht ranglistenfähig (kein Phantom aus dem Sieg, kein Upload, keine Rangliste)")
	var alt: String = sp.phantom_modus
	sp.phantom_modus = "verteidigung"
	pruefe(not PaulModus.passt(sp) and Auftraege.paket(sp).is_empty(), "Phantom-Modus: kein Paul-Teil, keine Aufträge")
	sp.phantom_modus = alt


## Rang II: Gabelung (zwei Spezialisierungen, eine gewählt) und exklusive Rang-Aufträge.
func _gabelung() -> void:
	var sp: Node = bot.spiel
	var p: PaulModus = sp.paul
	p.richtung_zahl = {}
	p.spezial = {}
	p.gabel_offen = []
	sp.welle = 8
	sp.budget = 3000
	var rang_akten := func(r: String) -> bool:
		for st in 4:
			if Auftraege._kandidaten(sp, st, [], [], [], [], false).any(func(a: Dictionary) -> bool: return str(a.get("rang", "")) == r):
				return true
		return false
	pruefe(not rang_akten.call("kampf"), "Rang-Auftrag Kampf vor Rang II nicht im Angebot")
	var kampf := Auftraege.eintrag("turmschuetzen")
	for i in 6:
		p.erfuellt(kampf)
	pruefe(p.rang("kampf") == 2 and p.gabel_offen == ["kampf"], "Rang II Söldner: Gabelung offen")
	var vorher := Auftraege.lauf_neu(sp, Auftraege.eintrag("turmrekord"))
	p.gabel_waehlen("kampf", 0)
	var nachher := Auftraege.lauf_neu(sp, Auftraege.eintrag("turmrekord"))
	pruefe(p.spezial.get("kampf", "") == "scharfschuetze" and p.gabel_offen.is_empty() and float(nachher["ziele"][0]) < float(vorher["ziele"][0]),
		"Scharfschütze: Turm-Kill-Ziel %s → %s" % [str(vorher["ziele"][0]), str(nachher["ziele"][0])])
	for i in 6:
		p.erfuellt(Auftraege.eintrag("harte_schule"))
	p.gabel_waehlen("risiko", 1)
	sp.leben = 10
	sp.budget = 1000
	Auftraege._strafe(sp, Auftraege.eintrag("fabrikschliessung"))
	pruefe(int(sp.leben) == 10 and int(sp.budget) == 800, "Rückversicherung: Gold statt Leben (Leben %d, Budget %d)" % [int(sp.leben), int(sp.budget)])
	pruefe(not rang_akten.call("bau"), "Rang-Auftrag Bau vor Rang II nicht im Angebot")
	for i in 6:
		p.erfuellt(Auftraege.eintrag("schraeglage"))
	pruefe(rang_akten.call("bau"), "ab Rang II Bauherr: Prestigeprojekt im Angebot")
	p.gabel_waehlen("bau", 0)
	var form := Auftraege.eintrag("unterschrift")
	var mauer := Auftraege.eintrag("mauerbau")
	pruefe(p.lohn_mal(form) - p.lohn_mal(mauer) > 0.49, "Architekt: Formation ×%s, Mauerbau ×%s" % [str(p.lohn_mal(form)), str(p.lohn_mal(mauer))])
	var d := p.speichern()
	p.spezial = {}
	p.laden(d)
	pruefe(p.spezial.get("bau", "") == "architekt" and p.spezial.get("risiko", "") == "rueckversicherung", "Spezialisierungen im Spielstand")
	p.richtung_zahl = {}
	p.spezial = {}
	p.gabel_offen = []


## Zähler je Gegnerart, Elite, Boss und Kartendrittel; neue Akten; Risiko-Stempel mit aufgeschobenem Lohn.
func _d4() -> void:
	var sp: Node = bot.spiel
	var p: PaulModus = sp.paul
	sp.welle = 6
	sp.auftrag["zaehler"] = {}
	sp._welle = sp.naechste_welle()
	var g: Gegner = sp._neuer_gegner("hund", Werte.START_ZELLE, sp.karte.erstes_ziel())
	g.mache_elite()
	Auftraege.gegner_tot(sp, g)
	var z: Dictionary = sp.auftrag["zaehler"]
	var dr := Auftraege.drittel(sp, g.position)
	pruefe(int(z.get("kills_typ:hund", 0)) == 1 and int(z.get("kills_elite", 0)) == 1 and int(z.get("kills_zone:%d" % dr, 0)) == 1 and not z.has("kills_boss"),
		"Zähler je Art, Elite, Drittel %d: %s" % [dr, str(z)])
	var jagd := Auftraege.lauf_neu(sp, Auftraege.eintrag("kopfjagd"))
	var feinde := Auftraege._feind_typen(sp)
	pruefe(feinde.has(str(jagd["feind"])) and float(jagd["ziele"][0]) >= 1.0 and float(jagd["ziele"][0]) <= float(feinde[jagd["feind"]]),
		"Kopfjagd: %s × %s (Welle hat %s)" % [str(jagd["feind"]), str(jagd["ziele"][0]), str(feinde)])
	pruefe(Auftraege.text(jagd).contains(Sprache.t(str(Werte.GEGNER[jagd["feind"]]["name"]))), "Kopfjagd-Text nennt die Art: " + Auftraege.text(jagd))
	var front := Auftraege.lauf_neu(sp, Auftraege.eintrag("frontabschnitt"))
	pruefe(int(front["drittel"]) >= 0 and int(front["drittel"]) <= 2 and Auftraege._zaehler(front, front.get("bed", Auftraege.eintrag("frontabschnitt")["bed"][0])).begins_with("kills_zone:"),
		"Frontabschnitt: Drittel %d" % int(front["drittel"]))
	pruefe(Auftraege._moeglich(sp, "elite") == Auftraege.elite_kommt(sp) and not Auftraege._moeglich(sp, "boss"), "Elite/Boss-Akten nur in passenden Wellen")
	# Risiko: Wahnsinn-Akte trägt einen Stempel, der Lohn kommt erst nach der nächsten Runde
	var wahn: Dictionary = {}
	for a: Dictionary in Auftraege.LISTE:
		if int(a["stufe"]) == 3 and not a.has("rang") and not bool(a.get("police", false)):
			wahn = a
			break
	var lauf := Auftraege.lauf_neu(sp, wahn)
	pruefe(Werte.PAUL_RISIKO.has(str(lauf.get("risiko", ""))), "Wahnsinn-Akte %s mit Risiko %s" % [str(wahn["id"]), str(lauf.get("risiko", ""))])
	lauf["risiko"] = "boss"
	sp.budget = 100
	Auftraege._zahle(sp, lauf, wahn)
	pruefe(int(sp.budget) == 100 and p.risiko_offen.size() == 1, "Risiko-Lohn aufgeschoben (Budget %d)" % int(sp.budget))
	var d := p.speichern()
	p.risiko_offen = []
	p.laden(d)
	pruefe(p.risiko_offen.size() == 1, "Risiko im Spielstand")
	p.welle_beginnt()
	var brocken: Gegner = null
	var normal: Gegner = null
	for i in Werte.PAUL_RISIKO_AB_GEGNER + 1:
		var n: Gegner = sp._neuer_gegner("hund", Werte.START_ZELLE, sp.karte.erstes_ziel())
		if bool(n.get_meta("paul_brocken", false)):
			brocken = n
		elif normal == null:
			normal = n
	pruefe(brocken != null and brocken.elite and brocken.max_leben > normal.max_leben * (Werte.PAUL_RISIKO_BOSS_LEBEN - 0.5), "Risiko Boss: ein Brocken in der Welle")
	var lohn := int(p.risiko_aktiv[0]["lohn"])
	p.runde_ende(0, 10.0)
	pruefe(int(sp.budget) == 100 + lohn and p.risiko_aktiv.is_empty(), "Risiko-Lohn nach der Runde (+%d)" % lohn)
	var alt := p.speichern()
	alt.erase("risiko_offen")
	alt.erase("risiko_aktiv")
	p.laden(alt)
	pruefe(p.risiko_offen.is_empty() and p.risiko_aktiv.is_empty(), "Altstand ohne Risiko lädt")
	for gg: Variant in sp.gegner.duplicate():
		sp.gegner_entfernt(gg)
