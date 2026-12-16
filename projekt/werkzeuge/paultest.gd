extends SceneTree
## 8.12. (Paul, „so what“-Held): Anführer Paul im Normalmodus.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/paultest.gd
##
##   Zinsstaffel umgedreht, Erdwall-Preis normal, Figur 150 mit Kit; Koffer: Karten, Nehmen, Mischen, Reichtum macht
##   Karten seltener; Marken → Beförderung → Perk; Goldene Munition ohne Deckel; Plünderung; Laden: Bau auf Erdwall,
##   Kapsel, Wette, Sparschwein; Reality Shift; Kleingeld; Generator v2 (Kategorien, Kampf-/Taktik-Zähler, Kettenwette,
##   Stränge, 9.12.); Spielstand. Am Ende „TEST PAUL OK“ oder die Fehler.

const KOMMANDANT := Karte.KOMMANDANT

var bot: BotApi = null
var warte := 0
var schritt := 0
var fehler: Array[String] = []


func _initialize() -> void:
	BrakkTutorial.erzwingen = false
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "normal")
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Werte.setze_anfuehrer("paul")
	Werte.herausforderung = ""
	Zufall.gewuenscht = 4242
	var sp: Node = load("res://main.tscn").instantiate()
	root.add_child(sp)
	bot = BotApi.new(sp)
	warte = 8


func s() -> Node:
	return bot.spiel


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	var jetzt := schritt
	schritt += 1
	match jetzt:
		0: _regeln()
		1: _koffer()
		2: _figur()
		3: _laden()
		4: _gold()
		5: _generator()
		6: _a1()
		7: _a2()
		8: _a3()
		9: _stand()
		10:
			print("TEST PAUL OK" if fehler.is_empty() else "TEST PAUL FEHLER: %s" % ", ".join(fehler))
			quit(0 if fehler.is_empty() else 1)
	return false


func _frei() -> Vector2i:
	var k: Karte = s().karte
	for x in range(Werte.ZONE_SPALTEN + 4, Werte.SPALTEN - 3):
		for y in range(2, Werte.ZEILEN - 2):
			var z := Vector2i(x, y)
			var ok := true
			for dx in range(-2, 3):
				for dy in range(-2, 3):
					if not k.ist_bebaubar(z + Vector2i(dx, dy)):
						ok = false
			if ok:
				return z
	return Karte.KEINE


func _regeln() -> void:
	pruefe(Werte.anfuehrer == "paul", "Anführer Paul")
	pruefe(Werte.zinsen(100, 5) == 2 and Werte.zinsen(1000, 5) == 2 + 7 + 20 + 60, "Zinsen umgedreht: 100 → %d, 1000 → %d" % [Werte.zinsen(100, 5), Werte.zinsen(1000, 5)])
	pruefe(Werte.zinsen(2000, 5) > Werte.zinsen(1000, 5) + 150, "Zinsen über 1000 mit 16 %%: %d" % Werte.zinsen(2000, 5))
	pruefe(Werte.kosten_wall() == Werte.KOSTEN_WALL, "Erdwall normal (%d)" % Werte.kosten_wall())
	pruefe(Erfolge.SPARER_BUDGET == 1250, "Sparer: 1250")


func _koffer() -> void:
	while s().welle < 2:
		s()._naechste_bauphase()
	var p: PaulModus = s().paul
	pruefe(p != null, "Paul-Teil angelegt")
	if p == null:
		return
	pruefe(p.angebot.size() == Werte.PAUL_KARTEN and p.wahl_rest == 1 and p.tafel.modus == "koffer", "Koffer offen mit %d Karten" % p.angebot.size())
	var id := str(p.angebot[0]["id"])
	s().budget = 500
	var preis := p.misch_preis()
	pruefe(p.neu_mischen() == "" and int(s().budget) == 500 - preis, "Neu mischen kostet %d" % preis)
	p.karte_nehmen(0)
	pruefe((s().auftrag["liste"] as Array).size() == 1 and p.angebot.is_empty() and p.wahl_rest == 0, "Karte genommen, Koffer leer")
	# Reichtum: viel Geld → mehr seltene Karten
	s().welle = 8
	var arm := 0
	var reich := 0
	for i in 200:
		s().budget = 100
		for l: Dictionary in Auftraege.angebot(s(), 3, []):
			if int(Auftraege.eintrag(str(l["id"]))["stufe"]) >= 2:
				arm += 1
		s().budget = 3000
		for l: Dictionary in Auftraege.angebot(s(), 3, []):
			if int(Auftraege.eintrag(str(l["id"]))["stufe"]) >= 2:
				reich += 1
	pruefe(reich > arm * 1.3, "Reichtum: seltene Karten %d (reich) vs. %d (arm)" % [reich, arm])
	s().welle = 2
	# Marken → Beförderung
	p.marken = 0
	for i in 3:
		p.erfuellt(Auftraege.eintrag("mauerbau"))
	pruefe(p.stufe == 1 and p.perk_offen == 1 and p.perk_angebot.size() == 3, "3 Marken → Beförderung, 3 Perks zur Wahl")
	var perk := str(p.perk_angebot[0])
	p.perk_waehlen(perk)
	pruefe(int(p.perks.get(perk, 0)) == 1 and p.perk_offen == 0, "Perk %s gewählt" % perk)
	p.perk_waehlen("zinseszins")   # nicht im Angebot: nichts
	p.perks["zinseszins"] = 1
	Werte.PAUL_ZINS_PLUS = 0.03
	pruefe(Werte.zinsen(100, 5) == 5, "Zinseszins: 100 → %d" % Werte.zinsen(100, 5))
	Werte.PAUL_ZINS_PLUS = 0.0
	p.perks.erase("zinseszins")


func _figur() -> void:
	s().budget = 1000
	var z := _frei()
	pruefe(s().kosten(KOMMANDANT) == 150, "Figur 150")
	pruefe(s().baue(z, KOMMANDANT, true) and s().kommandant != null and s().kommandant.kit is FigurPaul, "Figur Paul gekauft, Kit FigurPaul")
	pruefe(int(s().budget) == 850, "150 bezahlt")
	var k: Kommandant = s().kommandant
	var kit: FigurPaul = k.kit
	pruefe(k._sprite._bilder.size() == 7 and k._sprite.texture != null, "Blatt mit 7 Zeilen")
	pruefe(float(k.daten["tempo"]) < 2.0, "9.12.: langsamer (Tempo %s)" % str(k.daten["tempo"]))
	var p: PaulModus = s().paul
	s()._welle["leben_faktor"] = 1.0
	# 9.12.: [Q] Schmiergeld – Gegner in der Nähe bleiben stehen, kostet, Paul kurz unverwundbar
	var gq: Gegner = s()._neuer_gegner("hund", s().karte.zelle_bei(k.position), 0)
	gq.position = k.position + Vector2(20, 0)
	s().budget = 1000
	var tq := k.taste_q(k.position)
	pruefe(gq.betaeubt > 0.0 and int(s().budget) == 970 and k.unverwundbar > 0.0, "Q: Schmiergeld (−30, „%s“)" % tq)
	pruefe(k.taste_q(k.position).contains("wieder in"), "Q: danach Pause")
	# 9.12.: [E] Koffer-Wurf – Schaden am Zielpunkt
	gq.betaeubt = 0.0
	var l0 := gq.leben
	k.taste_e(gq.position)
	kit.weiter(0.7)
	pruefe(gq.leben < l0 or gq._tot, "E: Koffer-Wurf trifft (%s → %s)" % [str(l0), str(gq.leben)])
	if is_instance_valid(gq):
		gq.queue_free()
		s().gegner.erase(gq)
	s().budget = 850
	for m: Dictionary in p.muenzen:   # Münzen aus dem Koffer-Wurf weg
		m["rest"] = 0.0
	p.muenzen.clear()
	# Kleingeld
	p.perks.erase("trinkgeld")   # der zufällig gewählte Perk darf die Münze nicht verdoppeln
	s()._welle["leben_faktor"] = 1.0
	var g: Gegner = s()._neuer_gegner("hund", s().karte.zelle_bei(k.position), 0)
	g.position = k.position + Vector2(10, 0)
	p.gegner_besiegt(g, 10)
	pruefe(p.muenzen.size() == 1, "Kleingeld: Münze liegt")
	var b0: int = s().beute
	pruefe(p.muenze_aufheben(k.position, Werte.ZELLE) and int(s().beute) == b0 + 5, "Kleingeld: aufgehoben, +5 Beute")
	# Reality Shift
	s().karte.cp_feind[0] = true
	s().beute = 40
	var t := k.taste_r(k.position)
	pruefe(not s().karte.cp_feind[0] and int(s().beute) == 0 and kit.shift_genutzt, "R: Reality Shift („%s“)" % t)
	pruefe(k.taste_r(k.position).contains("einmal je Partie"), "R: nur einmal je Partie")
	g.queue_free()
	s().gegner.erase(g)


func _laden() -> void:
	var p: PaulModus = s().paul
	pruefe(p.taste_8() and p.wahl and p.leiste_modus() == "wahl" and not p.tafel.offen(), "[8] mit Figur: Leiste „Pauls Bauten“ statt Tafel")
	pruefe(p.taste_8() and not p.wahl, "[8] nochmal: Leiste wieder weg")
	# ein freier Erdwall
	s().budget = 2000
	var w := _frei() + Vector2i(4, 0)
	s().freie_waelle = 5
	pruefe(s().baue(w, Karte.WALL, true), "Erdwall gebaut")
	p.laden_waehlen("kapsel")
	pruefe(p.platzieren == "kapsel", "Kapselautomat wird gesetzt")
	var b0: int = s().budget
	var t := p._setzen(w)
	var fig := p.figur()   # 9.12.: Paul baut selbst – er läuft hin, gebaut und bezahlt wird erst dort
	pruefe(fig != null and fig.bau.get("z", Karte.KEINE) == w and p.bauten.is_empty() and int(s().budget) == b0, "Paul macht sich auf den Weg („%s“)" % t)
	s().kommandant.position = fig.bau["steh"]
	fig.weiter(0.05)
	fig.weiter(float(Werte.FIGUR_PAUL["bauzeit"]) + 0.1)
	pruefe(p.bauten.get(w, "") == "kapsel" and int(s().budget) == b0 - 120, "Kapselautomat auf dem Wall")
	pruefe(s().bau_hindernis(w, Karte.STELLUNG) != "", "Keine Stellung auf dem Laden-Bau")
	b0 = s().budget
	var k1 := p.kapsel_ziehen()
	pruefe(k1 != "" and p.kapsel_zahl == 1 and p.kapsel_preis() == Werte.PAUL_KAPSEL_PREIS, "Kapsel: erster Zug gratis („%s“), der nächste kostet %d" % [k1, p.kapsel_preis()])
	p.kapsel_ziehen()
	pruefe(p.kapsel_preis() == Werte.PAUL_KAPSEL_PREIS * 2, "Kapsel: Preis verdoppelt sich (%d)" % p.kapsel_preis())
	p.kapsel_pech = Werte.PAUL_KAPSEL_PECH
	s().budget = 5000
	p.kapsel_ziehen()
	pruefe(p.kapsel_letzte >= 1 and p.kapsel_pech == 0, "Kapsel: Pech-Schutz gibt mindestens selten")
	p.buff.clear()   # gezogene Buffs sollen die folgenden Prüfungen nicht verschieben
	p.glitzer_frei = 0
	p.perk_offen = 0
	p.perk_angebot = []
	p.tafel.zu()
	# Glitzer: Staub auf einen Erdwall
	var gw := w + Vector2i(0, 2)
	s().baue(gw, Karte.WALL, true)
	p.glitzer_frei = 1
	p.glitzer_verteilen()
	p._setzen(gw)
	pruefe(p.glitzer.has(gw) and p.glitzer_frei == 0 and p.platzieren == "", "Glitzer-Staub: Erdwall glitzert")
	# Kredithai
	p.bauten[w + Vector2i(0, 1)] = "kredit"
	s().budget = 100
	var betrag := p.kredit_betrag()
	var kt := p.kredit_nehmen()
	pruefe(int(s().budget) == 100 + betrag and int(p.kredit["schuld"]) > betrag, "Kredit: +%d, Schuld %d („%s“)" % [betrag, int(p.kredit.get("schuld", 0)), kt])
	pruefe(p.kredit_nehmen() != "" and int(s().budget) == 100 + betrag, "Kredit: kein zweiter, solange einer läuft")
	var leben0: int = s().leben
	s().budget = 0
	s().welle = int(p.kredit["faellig"])
	p.runde_ende(0, 60.0)
	pruefe(p.kredit.is_empty() and int(s().leben) == leben0 - Werte.PAUL_KREDIT_STRAFE, "Kredit geplatzt: %d Leben weg" % Werte.PAUL_KREDIT_STRAFE)
	s().leben = leben0
	s().welle = 2
	p.bauten.erase(w + Vector2i(0, 1))
	# Sparschwein: Zins nach Lage
	var hinten: Vector2i = s().karte.basis + Vector2i(-1, 0)
	var vorn: Vector2i = Werte.ANGRIFFS_ZELLE + Vector2i(2, 0)
	p.bauten[hinten] = "schwein"
	var z_hinten := p.schwein_zins()
	p.bauten.erase(hinten)
	p.bauten[vorn] = "schwein"
	var z_vorn := p.schwein_zins()
	pruefe(z_vorn > z_hinten * 3.0, "Sparschwein: vorn %d %%, hinten %d %%" % [roundi(z_vorn * 100.0), roundi(z_hinten * 100.0)])
	s().budget = 400
	p.schwein_einzahlen()
	p.runde_ende(0, 60.0)
	pruefe(p.schwein == 100 + roundi(100 * z_vorn), "Sparschwein: Zins gutgeschrieben (%d)" % p.schwein)
	p.bauten.erase(vorn)
	p.schwein = 0
	# Bau-Stufen und Kombination
	var st0 := p.stufe
	p.bau_stufen["maut"] = 3
	pruefe(p.bau_stufe("maut") == 3 and p.bau_name("maut") == "Zollstation", "Bau-Stufe 3 einzeln: %s" % p.bau_name("maut"))
	p.bau_stufen.erase("maut")
	p.stufe = st0
	p.perks["trinkgeld"] = 1
	p.perks["steuertrick"] = 1
	pruefe(p.kombi("abzocker") and not p.kombi("bling"), "Kombi Abzocker aktiv (Bauchtasche + Sonnenbrille)")
	p.perks.erase("trinkgeld")
	p.perks.erase("steuertrick")


func _gold() -> void:
	var p: PaulModus = s().paul
	s().budget = 5000
	p.welle_beginnt()
	pruefe(is_equal_approx(p.gold_faktor, 2.0), "Goldene Munition: 5000 Gold → ×%.2f (ohne Deckel)" % p.gold_faktor)
	s().budget = 1000
	p.einbruch()
	pruefe(int(s().budget) == 970, "Plünderung: −3 %% (%d)" % s().budget)


func _generator() -> void:
	var p: PaulModus = s().paul
	var sp := s()
	sp.welle = 10
	# Kombination: je Kategorie höchstens eine, höchstens ein Haken, bei 3+ eine leichte/normale ohne Haken
	var gut := true
	for i in 150:
		sp.budget = [100, 800, 3000][i % 3]
		var l := Auftraege.angebot(sp, 4, [])
		var kats: Array = []
		var haken := 0
		var leicht := false
		for lauf: Dictionary in l:
			var a := Auftraege.eintrag(str(lauf["id"]))
			kats.append(Auftraege.kategorie(a))
			if str(a.get("art", "")) == "pflicht":
				haken += 1
			elif int(a["stufe"]) <= 1:
				leicht = true
		var verschieden: Array = []
		for k: String in kats:
			if not verschieden.has(k):
				verschieden.append(k)
		var doppelt := verschieden.size() < mini(kats.size(), 3)   # ohne Fabrik und Turm gibt es hier nur drei Kategorien
		if doppelt or haken > 1 or (l.size() >= 3 and not leicht):
			gut = false
			print("   Angebot: %s" % str(kats))
	pruefe(gut, "Generator: Kategorien verschieden, höchstens ein Haken, eine leichte dabei")
	# 9.12.: Formationen – ein P aus Erdwällen (direkt ins Feld gesetzt, danach zurück)
	var k: Karte = sp.karte
	var basis := Vector2i(2, 2)
	var muster := Auftraege.wort_muster("P")
	var gesetzt: Array = []
	var alt := {}
	for y in muster.size():
		for x in str(muster[y]).length():
			if str(muster[y])[x] == "#":
				var z := basis + Vector2i(x, y)
				alt[z] = k.feld.get(z, Karte.FREI)
				k.feld[z] = Karte.WALL
				gesetzt.append(z)
	pruefe(Auftraege.formation(sp, "P") and not Auftraege.formation(sp, "PAUL"), "Formation: P erkannt, PAUL nicht")
	pruefe(Auftraege.wort_muster("PAUL")[0] == "###.###.#.#.#..", "Formation: Muster PAUL (%s)" % str(Auftraege.wort_muster("PAUL")[0]))
	k.feld[gesetzt[3]] = Karte.FREI
	pruefe(not Auftraege.formation(sp, "P"), "Formation: ein Wall fehlt – kein P")
	for z: Vector2i in alt:
		if int(alt[z]) == Karte.FREI:
			k.feld.erase(z)
		else:
			k.feld[z] = alt[z]
	# Kampf-Zähler aus der Schadensliste
	var fz := Vector2i(-5, -5)
	sp.fabriken[fz] = {"timer": 0.0, "einheiten": [], "typ": "technogunner", "stufe": 0}
	sp.runde_stats = {"turm:geschuetz": {"schaden": 80.0, "kills": 7}, "fabrik:-5,-5": {"schaden": 40.0, "kills": 4}, "batterie:1,1": {"schaden": 5.0, "kills": 1}}
	pruefe(Auftraege.kampf(sp, "turm") == 7.0 and Auftraege.kampf(sp, "truppen") == 4.0 and Auftraege.kampf(sp, "technogunner") == 4.0 and Auftraege.kampf(sp, "turm", "schaden") == 80.0,
		"Kampf-Zähler: Türme 7, Truppen 4, Technogunner 4")
	var auftrag := Auftraege.paket(sp)
	var lauf := {"id": "truppenlob", "ziele": [3.0], "typ": "technogunner", "budget": 50, "welle_ok": false, "fertig": ""}
	pruefe(Auftraege._erfuellt(sp, auftrag, lauf, Auftraege.eintrag("truppenlob"), "ende") and Auftraege.text(lauf).contains("Technogunner"), "Truppenlob: %s" % Auftraege.text(lauf))
	lauf["ziele"] = [5.0]
	pruefe(not Auftraege._erfuellt(sp, auftrag, lauf, Auftraege.eintrag("truppenlob"), "ende"), "Truppenlob: 4 von 5 reicht nicht")
	sp.fabriken.erase(fz)
	sp.runde_stats = {}
	sp._cp_verloren = 1
	var st_lauf := {"id": "standhaft", "ziele": [0.0], "budget": 50, "welle_ok": false, "fertig": ""}
	pruefe(not Auftraege._erfuellt(sp, auftrag, st_lauf, Auftraege.eintrag("standhaft"), "ende"), "Standhaft: verlorener Checkpoint zählt")
	sp._cp_verloren = 0
	var weg := Auftraege.lauf_neu(sp, Auftraege.eintrag("umleitung"))
	pruefe(int(weg["ziele"][0]) == int(sp.weg_info[0]) + 4, "Umleitung: Ziel = Gegnerweg %d + 4" % int(sp.weg_info[0]))
	# Kettenwette: zahlt nur, wenn alle klappen – dann mit Faktor
	p.perks.erase("grosskunde")
	auftrag = Auftraege.paket(sp)
	auftrag["kette"] = true
	auftrag["liste"] = [{"id": "mauerbau", "ziele": [1.0], "budget": 100, "welle_ok": false, "fertig": ""},
		{"id": "postenbau", "ziele": [2.0], "budget": 60, "welle_ok": false, "fertig": ""}]
	auftrag["zaehler"] = {"bau:wall": 3, "bau:stellung": 2}
	auftrag.erase("bestand")   # hier nur die Kette prüfen: Zähler wie in alten Ständen
	sp.budget = 1000
	Auftraege.pruefe(sp, auftrag, "welle")
	pruefe(int(sp.budget) == 1000 + roundi(100 * 1.5) + roundi(60 * 1.5), "Kettenwette ×1,5: Budget %d" % int(sp.budget))
	auftrag = Auftraege.paket(sp)
	auftrag["kette"] = true
	auftrag["liste"] = [{"id": "mauerbau", "ziele": [1.0], "budget": 100, "welle_ok": false, "fertig": ""},
		{"id": "postenbau", "ziele": [2.0], "budget": 60, "welle_ok": false, "fertig": ""}]
	auftrag["zaehler"] = {"bau:wall": 3, "bau:stellung": 1}
	auftrag.erase("bestand")
	sp.budget = 1000
	Auftraege.pruefe(sp, auftrag, "welle")
	pruefe(int(sp.budget) == 1000, "Kettenwette geplatzt: nichts gezahlt (%d)" % int(sp.budget))
	# Strang: Kapitel 1 erfüllt → Kapitel 2 liegt in der nächsten Bauphase bei; Finale zahlt extra
	p.strang = {}
	var k1 := Auftraege.strang_karte(sp, "bauimperium", 0)
	pruefe(not k1.is_empty() and str(k1["strang"]) == "bauimperium", "Strang: Kapitel 1 = %s" % str(k1.get("id", "")))
	p.strang = {"id": "bauimperium", "kapitel": 0, "weiter": false}
	p.strang_kapitel(k1, true)
	pruefe(int(p.strang.get("kapitel", -1)) == 1 and bool(p.strang.get("weiter", false)), "Strang: weiter zu Kapitel 2")
	sp.auftrag = Auftraege.paket(sp)
	p.angebot = Auftraege.angebot(sp, 3, [])
	p._strang_weiter()
	var i2 := -1
	for j in p.angebot.size():
		if (p.angebot[j] as Dictionary).has("strang") and int(p.angebot[j]["kapitel"]) == 1:
			i2 = j
	pruefe(i2 >= 0 and (sp.auftrag["liste"] as Array).is_empty(), "Strang: Kapitel 2 liegt zur Wahl im Koffer (9.12.)")
	p.wahl_rest = 1
	p.karte_nehmen(maxi(0, i2))
	var dabei := (sp.auftrag["liste"] as Array).any(func(l: Dictionary) -> bool: return l.has("strang") and int(l["kapitel"]) == 1)
	pruefe(dabei and int(p.strang.get("kapitel", -1)) == 1 and not bool(p.strang.get("weiter", true)), "Strang: Kapitel 2 genommen, Strang läuft weiter")
	var marken_vor := p.marken_gesamt()
	var fab_vor := int(sp.gratis_fabriken)
	p.strang_kapitel({"strang": "bauimperium", "kapitel": 2, "id": "grossbaustelle"}, true)
	pruefe(p.strang.is_empty() and int(sp.gratis_fabriken) == fab_vor + 1 and p.marken_gesamt() == marken_vor + 4, "Strang-Finale: Gratis-Fabrik und 4 Marken")
	p.strang = {"id": "krieg", "kapitel": 1, "weiter": false}
	p.strang_kapitel({"strang": "krieg", "kapitel": 1, "id": "doppelschlag"}, false)
	pruefe(p.strang.is_empty(), "Strang reißt ab, wenn ein Kapitel verfehlt wird")
	# Fail-safe (9.12.): Bauen und gleich wieder abreißen zählt nicht; netto gegen den Stand zu Bauphasenbeginn
	sp.phase = PaulModus.BAU
	sp.freie_waelle = 0
	sp.budget = 2000
	var w1 := _frei()
	pruefe(sp.baue(w1, Karte.WALL, true), "Fail-safe: Erdwall gebaut")
	auftrag = Auftraege.paket(sp)   # Stand: w1 steht schon
	sp.auftrag = auftrag
	var w2 := w1 + Vector2i(1, 0)
	sp.baue(w2, Karte.WALL, true)
	var w3 := w1 + Vector2i(0, 1)
	sp.baue(w3, Karte.WALL, true)
	sp.reisse_ab(w3)   # in derselben Bauphase gebaut und abgerissen
	pruefe(Auftraege._wert(sp, auftrag, "bau:wall") == 1.0, "Fail-safe: gebaut + abgerissen zählt nicht (bau:wall = %d)" % int(Auftraege._wert(sp, auftrag, "bau:wall")))
	pruefe(float(auftrag["zaehler"].get("ausgaben", 0)) > 0.0 and Auftraege._wert(sp, auftrag, "ausgaben") < float(auftrag["zaehler"].get("ausgaben", 0)), "Fail-safe: Ausgaben netto (%d statt %d)" % [int(Auftraege._wert(sp, auftrag, "ausgaben")), int(auftrag["zaehler"].get("ausgaben", 0))])
	sp.reisse_ab(w1)   # stand schon vorher
	pruefe(Auftraege._wert(sp, auftrag, "abriss:wall") == 1.0, "Fail-safe: Abriss eines alten Erdwalls zählt")
	sp.reisse_ab(w2)
	sp.auftrag = {}
	# Perk Kettenwette: eine Akte mehr, Paket hängt zusammen
	p.perks["kettenwette"] = 1
	sp.welle = 4
	p.bauphase()
	pruefe(p.wahl_rest == 2 and bool(sp.auftrag.get("kette", false)), "Perk Kettenwette: 2 Akten, Kette an")
	p.perks.erase("kettenwette")
	p.tafel.zu()
	sp.welle = 2


## A1 (Auftrags-Fehler): Stufen wie im Fabrikmenü, Frist für die Besatzung, Leben nur durch Gegner, Teilziele einzeln.
func _a1() -> void:
	var sp := s()
	var k: Karte = sp.karte
	var alt_fab: Dictionary = sp.fabriken.duplicate(true)
	var alt_paar: Dictionary = k.paar.duplicate()
	sp.fabriken.clear()
	k.paar.clear()
	# Pauls Fall: Technogunner Stufe 2 und Stufe 1 und ein Scharfschütze Stufe 2 – nicht alle gleich, also verfehlt
	sp.fabriken[Vector2i(-11, -1)] = {"typ": "technogunner", "stufe": 2}
	sp.fabriken[Vector2i(-12, -1)] = {"typ": "technogunner", "stufe": 1}
	sp.fabriken[Vector2i(-13, -1)] = {"typ": "scharfschuetze", "stufe": 2}
	pruefe(not Auftraege.formation(sp, "gleich"), "Gleichschritt: Stufen 2/1/2 verfehlt")
	sp.fabriken[Vector2i(-12, -1)]["stufe"] = 2
	pruefe(Auftraege.formation(sp, "gleich"), "Gleichschritt: drei Fabriken auf Fabrikmenü-Stufe 2 erfüllt (Truppenart egal)")
	for z: Vector2i in sp.fabriken:
		sp.fabriken[z]["stufe"] = 1
	pruefe(not Auftraege.formation(sp, "gleich"), "Gleichschritt: alle Stufe 1 reicht nicht")
	sp.fabriken[Vector2i(-11, -1)]["stufe"] = 1
	sp.fabriken[Vector2i(-12, -1)]["stufe"] = 2
	sp.fabriken[Vector2i(-13, -1)]["stufe"] = 3
	pruefe(Auftraege.formation(sp, "treppe"), "Karriereleiter: Stufen 1, 2, 3 wie im Fabrikmenü")
	sp.fabriken = alt_fab
	k.paar = alt_paar
	pruefe(Auftraege.text(Auftraege.lauf_neu(sp, Auftraege.eintrag("gleichschritt"))).contains("Fabrikmenü"), "Gleichschritt-Text nennt das Fabrikmenü")
	# Volle Besatzung: erst nach der Frist geprüft, Text nennt sie
	var auftrag := Auftraege.paket(sp)
	var bes := {"id": "besatzung", "ziele": [0.0], "budget": 50, "welle_ok": false, "fertig": ""}
	auftrag["liste"] = [bes]
	pruefe(Auftraege.text(bes).contains("%d s" % roundi(Werte.PAUL_AUFTRAG_FRIST)), "Volle Besatzung: Text nennt die Frist (%s)" % Auftraege.text(bes))
	Auftraege.pruefe(sp, auftrag, "welle")
	pruefe(str(bes["fertig"]) == "" and bool(bes["welle_ok"]), "Volle Besatzung: beim Wellenstart noch offen")
	Auftraege.pruefe(sp, auftrag, "frist")
	pruefe(str(bes["fertig"]) == "ja", "Volle Besatzung: nach der Frist entschieden")
	# Kahlschlag: Leben nur durch Gegner, erst am Rundenende; Teilziele einzeln
	auftrag = Auftraege.paket(sp)
	auftrag.erase("bestand")
	auftrag["zaehler"]["abriss:fabrik"] = 2
	auftrag["zaehler"]["abriss:wall"] = 10
	var kahl := {"id": "kahlschlag", "ziele": [2.0, 10.0, 0.0], "budget": 300, "welle_ok": false, "fertig": ""}
	auftrag["liste"] = [kahl]
	sp.leben -= 1   # etwa eine Pflicht-Strafe – kein Gegner
	Auftraege.pruefe(sp, auftrag, "welle")
	var tz: Array = Auftraege.teil_zeilen(sp, auftrag, kahl, Auftraege.eintrag("kahlschlag"))
	pruefe(tz.size() == 3 and str(tz[0][1]) == "ja" and str(tz[1][1]) == "ja" and str(tz[2][1]) == "", "Kahlschlag: Abriss erfüllt, Leben offen (%s)" % str(tz))
	Auftraege.pruefe(sp, auftrag, "ende")
	pruefe(str(kahl["fertig"]) == "ja", "Kahlschlag: Strafe zählt nicht als verlorenes Leben")
	sp.leben += 1
	auftrag = Auftraege.paket(sp)
	auftrag.erase("bestand")
	auftrag["zaehler"]["abriss:fabrik"] = 2
	auftrag["zaehler"]["abriss:wall"] = 10
	kahl = {"id": "kahlschlag", "ziele": [2.0, 10.0, 0.0], "budget": 300, "welle_ok": false, "fertig": ""}
	auftrag["liste"] = [kahl]
	Auftraege.pruefe(sp, auftrag, "welle")
	Auftraege.zaehle(auftrag, "durch")
	Auftraege.pruefe(sp, auftrag, "ende")
	pruefe(str(kahl["fertig"]) == "nein" and str((kahl["teile"] as Array)[2]) == "nein", "Kahlschlag: Gegner durch = verfehlt, Teilziel Leben x")
	# Truppensturm: Werkschutz-Besatzung zählt als Truppen; Checkpoint-Teil sichtbar
	var fz := Vector2i(-5, -5)
	sp.fabriken[fz] = {"timer": 0.0, "einheiten": [], "typ": "technogunner", "stufe": 0}
	sp.runde_stats = {"fabrik:-5,-5": {"schaden": 40.0, "kills": 15}, "turm:truppen": {"schaden": 10.0, "kills": 6}}
	auftrag = Auftraege.paket(sp)
	var sturm := {"id": "truppensturm", "ziele": [20.0, 0.0], "budget": 300, "welle_ok": false, "fertig": ""}
	auftrag["liste"] = [sturm]
	sp._cp_verloren = 0
	Auftraege.pruefe(sp, auftrag, "welle")
	Auftraege.pruefe(sp, auftrag, "ende")
	pruefe(str(sturm["fertig"]) == "ja", "Truppensturm: 15 Fabrik- + 6 Werkschutz-Kills reichen für 20")
	sp.fabriken.erase(fz)
	sp.runde_stats = {}
	# HUD-Zeilen tragen die Teilziele
	var zl: Array = Auftraege.zeilen(sp, auftrag)
	pruefe(not zl.is_empty() and (zl[0]["teile"] as Array).size() == 2, "Auftragsliste: Truppensturm zeigt 2 Teilziele")
	sp.auftrag = {}


## A2: Abriss 75 %, Lohn sofort bei erreichten Kills, Sparschwein eingemauert.
func _a2() -> void:
	var sp := s()
	var p: PaulModus = sp.paul
	pruefe(is_equal_approx(Werte.erstattung(), 0.75), "Paul: Abriss erstattet 75 %% (%s)" % str(Werte.erstattung()))
	sp.runde_stats = {"turm:geschuetz": {"schaden": 80.0, "kills": 9}}
	var auftrag := Auftraege.paket(sp)
	var lauf := {"id": "turmschuetzen", "ziele": [8.0], "budget": 40, "welle_ok": false, "fertig": ""}
	auftrag["liste"] = [lauf]
	sp.auftrag = auftrag
	sp._auftrag_pruefen("welle")
	var vor := int(sp.budget)
	sp._auftrag_pruefen("sofort")
	pruefe(str(lauf["fertig"]) == "ja" and int(sp.budget) > vor, "Feuerschutz zahlt sofort, wenn die Kills erreicht sind (+%d)" % (int(sp.budget) - vor))
	var flug := false
	for c: Node in (sp._hud.wurzel as Control).get_children():
		flug = flug or c is PaulGeldflug
	pruefe(flug, "Münzflug ins Budget gestartet")
	sp.runde_stats = {}
	sp.auftrag = {}
	# Sparschwein: offen = Lagezins, eingemauert = Satz von hinten
	var k: Karte = sp.karte
	var z := _frei()
	var alt_bauten: Dictionary = p.bauten.duplicate()
	p.bauten.clear()
	p.bauten[z] = "schwein"
	var offen_zu := p.schwein_eingemauert()
	var waelle: Array[Vector2i] = []
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var n := z + Vector2i(dx, dy)
			if (absi(dx) == 2 or absi(dy) == 2) and not k.feld.has(n):
				k.feld[n] = Karte.WALL
				waelle.append(n)
	var hinten := float(Werte.PAUL_SCHWEIN_ZINS[0]) + float(Werte.PAUL_SCHWEIN_STUFE[p.bau_stufe("schwein") - 1])
	pruefe(not offen_zu and p.schwein_eingemauert() and is_equal_approx(p.schwein_zins(), hinten), "Sparschwein: eingemauert gilt der Satz von hinten (%s)" % str(p.schwein_zins()))
	p.schwein = 200
	pruefe(p.schwein_naechste() == roundi(200 * hinten), "Sparschwein: nächste Runde +%d" % p.schwein_naechste())
	p.schwein = 0
	for n: Vector2i in waelle:
		k.feld.erase(n)
	p.bauten = alt_bauten


## A3: Perks je Stufe, Kombi-Anzeige, Auftrags-Skalierung R5–R20, Kettenwette über 3 Glieder.
func _a3() -> void:
	var sp := s()
	var p: PaulModus = sp.paul
	var alt_perks: Dictionary = p.perks.duplicate()
	p.perks.clear()
	p.serie = 0
	# Perks je Stufe
	var texte := {}
	for id: String in ["trinkgeld", "steuertrick", "grossbaustelle", "provision", "dividende", "abrissprofi", "vorkasse"]:
		var t: Array = []
		for n in range(1, 4):
			t.append(p.stufen_text(id, n))
		texte[id] = t
		pruefe(str(t[0]) != str(t[2]) and str(t[1]) != "", "Stufentexte %s: %s" % [id, str(t[2])])
	var mal: Array = []
	for n in range(1, 4):
		p.perks["trinkgeld"] = n
		mal.append(p.lohn_mal())
	pruefe(is_equal_approx(mal[0], 1.2) and is_equal_approx(mal[1], 1.4), "Trinkgeld: Lohn ×%s" % str(mal))
	p.perks.erase("trinkgeld")
	var erst: Array = []
	for n in range(1, 4):
		p.perks["abrissprofi"] = n
		Werte.PAUL_ERSTATTUNG_PLUS = p.abriss_plus()
		erst.append(Werte.erstattung())
	pruefe(is_equal_approx(erst[0], 0.85) and is_equal_approx(erst[2], 1.0), "Abrissprofi: Erstattung %s" % str(erst))
	p.perks.erase("abrissprofi")
	Werte.PAUL_ERSTATTUNG_PLUS = 0.0
	p.perks["provision"] = 1
	p.serie = 4
	pruefe(is_equal_approx(p.lohn_mal(), 1.2), "Provision: 4er-Serie ×%s" % str(p.lohn_mal()))
	p.verfehlt({"stufe": 0, "name": "x"})
	pruefe(p.serie == 0, "Provision: verfehlt löscht die Serie")
	p.perks["provision"] = 3
	p.serie = 4
	p.verfehlt({"stufe": 0, "name": "x"})
	pruefe(p.serie == 2, "Provision III: verfehlt halbiert (%d)" % p.serie)
	p.perks.erase("provision")
	p.serie = 0
	p.perks["dividende"] = 2
	p.runde_erfuellt = 2
	sp.budget = 1000
	p.runde_ende(0, 30.0)
	pruefe(int(sp.budget) == 1080, "Dividende II, 2 Aufträge: 1000 → %d" % int(sp.budget))
	p.perks.erase("dividende")
	# Kombi-Anzeige: Perk × Kategorie
	p.perks["grossbaustelle"] = 1
	var bau_a := Auftraege.eintrag("schraeglage")
	pruefe(p.kombi("lobbyist") and is_equal_approx(p.lohn_mal(bau_a), 1.5), "Kombi Lobbyist: Bau-Auftrag ×%s" % str(p.lohn_mal(bau_a)))
	pruefe(PaulModus.partner_name("kat:bau") == Sprache.t("%s-Aufträge") % Sprache.t("Bau"), "Partner-Name: %s" % PaulModus.partner_name("kat:bau"))
	var mit := PaulModus.kombis_mit("grossbaustelle").map(func(k: Array) -> String: return str(k[0]))
	pruefe(mit.has("lobbyist") and mit.has("bauloewe"), "Kombis des Rucksacks: %s" % str(mit))
	p.perks.clear()
	# Skalierung R5/R10/R15/R20: Lohn und Abriss-Ziel
	var lohn: Array = []
	var ziel: Array = []
	var ak := Auftraege.eintrag("abrisskommando")
	for w: int in [5, 10, 15, 20]:
		lohn.append(Auftraege.lohn(ak, w))
		ziel.append(Auftraege._ziel(ak["bed"][0][1], w, sp))
	print("Skalierung Abrisskommando R5/10/15/20: Ziel %s, Lohn %s" % [str(ziel), str(lohn)])
	pruefe(float(ziel[2]) >= 20.0 and float(ziel[3]) - float(ziel[2]) > float(ziel[1]) - float(ziel[0]) and int(lohn[3]) > int(lohn[2]), "Ab R15 steiler: Ziele %s" % str(ziel))
	pruefe(Auftraege.eintrag("werksabriss").get("ab", 0) == 15 and Auftraege.eintrag("rueckbau").get("ab", 0) == 15, "Späte Abriss-Aufträge ab R15")
	# Kettenwette mit Mischmeister über 3 Glieder
	p.perks["kettenwette"] = 1
	p.perks["mischmeister"] = 1
	var auftrag := Auftraege.paket(sp)
	auftrag["kette"] = true
	sp.auftrag = auftrag
	p.wahl_rest = 2
	p.misch_zahl = 0
	p._mischen()
	var runden := 0
	while Auftraege.kette_glieder(sp.auftrag) < 5 and runden < 12:
		runden += 1
		if p.wahl_rest <= 0:
			sp.budget = 99999
			p.neu_mischen()
		if not p.angebot.is_empty():
			p.karte_nehmen(0)
	var gl := Auftraege.kette_glieder(sp.auftrag)
	pruefe(gl >= 5 and is_equal_approx(Auftraege.kette_faktor(5), 4.0), "Kettenwette: %d Glieder, Faktor bei 5 = ×%s" % [gl, str(Auftraege.kette_faktor(5))])
	p.kette_schliessen()
	sp.auftrag = {}
	p.perks = alt_perks
	p.wahl_rest = 0


func _stand() -> void:
	var p: PaulModus = s().paul
	p.marken = 2
	p.perks["trinkgeld"] = 1
	var d := p.speichern()
	p.marken = 0
	p.perks.clear()
	p.laden(d)
	pruefe(p.marken == 2 and int(p.perks.get("trinkgeld", 0)) == 1 and p.bauten.size() >= 1, "Spielstand: Marken, Perks, Bauten")
