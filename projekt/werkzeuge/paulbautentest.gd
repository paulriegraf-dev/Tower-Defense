extends SceneTree
## Pauls Bauten: [8]-Leiste, Bau auf dem Boden und auf dem Erdwall, Wegsperre wie bei der Fabrik, Wirkung beim
## Anklicken, Maut (zählt, hält jeden n-ten an), Inkasso-Kreis = Anzeige, alter Spielstand.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/paulbautentest.gd
##
## Am Ende „TEST PAULBAUTEN OK“ oder die Fehler.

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


func p() -> PaulModus:
	return s().paul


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
		0: _aufbau()
		1: _leiste()
		2: _boden()
		3: _wall()
		4: _wirkung()
		5: _maut()
		6: _sperre()
		7: _stand()
		8: _uebersicht()
		9:
			print("TEST PAULBAUTEN OK" if fehler.is_empty() else "TEST PAULBAUTEN FEHLER: %s" % ", ".join(fehler))
			quit(0 if fehler.is_empty() else 1)
	return false


## Freies Feld mit freiem Umfeld (2 Felder rundum), nicht auf dem Gegnerweg.
func _frei(ab_x: int = 0) -> Vector2i:
	var k: Karte = s().karte
	for x in range(maxi(ab_x, Werte.ZONE_SPALTEN + 4), Werte.SPALTEN - 3):
		for y in range(2, Werte.ZEILEN - 2):
			var z := Vector2i(x, y)
			var ok := not k.pfad.has(z)
			for dx in range(-2, 3):
				for dy in range(-2, 3):
					if not k.ist_bebaubar(z + Vector2i(dx, dy)):
						ok = false
			if ok:
				return z
	return Karte.KEINE


## Paul läuft zu seinem Bauplatz und baut (wie im Spiel, nur ohne Warten auf den Weg).
func _paul_baut(z: Vector2i, art: String) -> String:
	p().platzieren = art
	var t := p()._setzen(z)
	var fig := p().figur()
	if fig == null or fig.bau.is_empty():
		return t
	s().kommandant.position = fig.bau["steh"]
	fig.weiter(0.05)
	fig.weiter(float(Werte.FIGUR_PAUL["bauzeit"]) + 0.1)
	return t


func _aufbau() -> void:
	while s().welle < 2:
		s()._naechste_bauphase()
	p().tafel.zu()
	p().angebot.clear()
	p().perk_offen = 0
	s().budget = 3000
	var z := _frei()
	pruefe(s().baue(z, Karte.KOMMANDANT, true) and p().figur() != null, "Figur Paul steht")


func _leiste() -> void:
	pruefe(p().taste_8() and p().leiste_modus() == "wahl" and p().bauten_werkzeug(), "[8]: Leiste der Bauten offen")
	pruefe(p().leiste != null and p().leiste.arten().size() == Werte.PAUL_LADEN.size(), "Leiste: %d Kärtchen" % Werte.PAUL_LADEN.size())
	p().laden_waehlen("maut")
	pruefe(p().platzieren == "maut" and not p().wahl and p().leiste_modus() == "", "Kärtchen gewählt: Leiste weg, Mautstelle an der Maus")
	pruefe(p().taste_8() and p().wahl and p().platzieren == "", "[8] nochmal: neu wählen")
	s().werkzeug = Karte.WALL
	p()._process(0.0)
	pruefe(not p().bauten_werkzeug(), "anderes Werkzeug legt Pauls Bauten weg")
	s().werkzeug = Karte.FREI


func _boden() -> void:
	var k: Karte = s().karte
	var z := _frei(Werte.ZONE_SPALTEN + 8)
	pruefe(p().bau_grund(z, "maut") == "", "Boden: freies Feld ist baubar")
	var b0: int = s().budget
	var t := _paul_baut(z, "maut")
	pruefe(p().bauten.get(z, "") == "maut" and p().boden.has(z), "Mautstelle auf dem Boden („%s“)" % t)
	pruefe(int(s().budget) == b0 - int(Werte.PAUL_LADEN["maut"]["preis"]), "bezahlt, als sie stand")
	pruefe(not k.ist_frei(z) and k.sperre.has(z) and not k.pfad.has(z), "Boden-Bau ist ein Hindernis (nicht frei, nicht auf dem Weg)")
	var paul_z := k.zelle_bei(s().kommandant.position)
	pruefe(paul_z != z, "Paul steht neben dem Bau, nicht darin (%s)" % str(paul_z))
	var ziel := z + Vector2i(0, 2)
	pruefe(not k.einheiten_weg(paul_z, ziel).is_empty(), "Paul kommt danach weiter herum")
	pruefe(s().bau_hindernis(z, Karte.WALL) != "" and s().bau_hindernis(z, Karte.FABRIK) != "", "auf dem Bau geht kein Erdwall und keine Fabrik")
	var bild: Node2D = p()._bilder.get(z)
	pruefe(bild != null and k.zelle_bei(bild.position) == z, "Bild steht auf dem Feld (HD nimmt Bodenhöhe)")
	pruefe(p().wirk_weite("maut") == Werte.PAUL_MAUT_WEITE * Werte.ZELLE, "Wirkkreis Maut = PAUL_MAUT_WEITE")


func _wall() -> void:
	var k: Karte = s().karte
	var w := _frei(Werte.ZONE_SPALTEN + 12)
	s().freie_waelle = 5
	pruefe(s().baue(w, Karte.WALL, true), "Erdwall gebaut")
	var t := _paul_baut(w, "inkasso")
	pruefe(p().bauten.get(w, "") == "inkasso" and not p().boden.has(w), "Inkassobüro auf dem Erdwall („%s“)" % t)
	pruefe(k.inhalt(w) == Karte.WALL and not k.sperre.has(w), "Erdwall bleibt Erdwall")
	var sw := _frei(Werte.ZONE_SPALTEN + 16)
	s().baue(sw, Karte.WALL, true)
	s().baue(sw, Karte.STELLUNG, true)
	pruefe(p().bau_grund(sw, "kapsel") != "", "nicht auf einer Stellung")


## Klick auf stehende Bauten: Inkasso/Maut gewählt wie ein Turm (Wirkzeile, Kreis = Anzeige), Kapsel mit kleiner Tafel.
func _wirkung() -> void:
	var mz: Vector2i = p().boden.keys()[0]
	var iz := Karte.KEINE
	for z: Vector2i in p().bauten:
		if str(p().bauten[z]) == "inkasso":
			iz = z
	pruefe(p().bau_klick(mz) and p().gewaehlt == mz and p().leiste_modus() == "wirkung" and (p().tafel.offen() == (s().phase == PaulModus.BAU)), "Klick auf Maut: gewählt, Wirkzeile (Bauphase: dazu Ausbau-Tafel)")
	if p().tafel.offen():
		pruefe(_tafel_frei(), "Maut-Tafel: im Bild, nicht über HUD und Wirkkreis (%s)" % str(p().tafel._bau_rect()))
	var zl := p().wirkung_zeilen(mz)
	pruefe(zl.size() >= 3 and str(zl[1]).contains("Gold") and str(zl[-1]).contains("abreißen"), "Maut-Wirkung: %s" % " | ".join(zl))
	pruefe(p().bau_klick(mz) and p().gewaehlt == Karte.KEINE, "nochmal: abgewählt")
	p().bau_klick(iz)
	var r := p().wirk_weite("inkasso")
	pruefe(is_equal_approx(r, float(Werte.PAUL_INKASSO[p().bau_stufe("inkasso") - 1][0]) * Werte.ZELLE), "Inkasso-Kreis = PAUL_INKASSO (%d px)" % roundi(r))
	var m: Vector2 = s().karte.mitte(iz)
	pruefe(p()._inkasso_bei(m + Vector2(r - 1.0, 0)) == iz and p()._inkasso_bei(m + Vector2(r + 1.0, 0)) == Karte.KEINE, "Inkasso wirkt genau im gezeichneten Kreis")
	pruefe(str(p().wirkung_zeilen(iz)[1]).contains("%d %%" % roundi(float(Werte.PAUL_INKASSO[p().bau_stufe("inkasso") - 1][1]) * 100.0)), "Inkasso-Wirkung nennt die Prämie")
	p().gewaehlt = Karte.KEINE
	var kz := _frei(Werte.ZONE_SPALTEN + 4)
	_paul_baut(kz, "kapsel")
	pruefe(p().bau_klick(kz) and p().tafel.modus == "bau" and p().tafel.bau_z == kz and p().gewaehlt == kz, "Kapselautomat: kleine Tafel am Bau")
	var tr_ := p().tafel._bau_rect()
	pruefe(tr_.size.x < 340 and _tafel_frei(), "Bau-Tafel im Bild, nicht über dem HUD (%s)" % str(tr_))
	p().tafel.zu()
	p()._process(0.0)
	pruefe(p().gewaehlt == Karte.KEINE, "Tafel zu: Kapsel abgewählt")
	p()._entfernen(kz, false)


## Die offene Bau-Tafel liegt im Bild, nicht über Budget, Runde, Aufträgen, Bauleiste und nicht über dem Wirkkreis.
func _tafel_frei() -> bool:
	var t := p().tafel
	var r := t._bau_rect()
	if not Rect2(0, 0, 640, 360).encloses(r):
		return false
	for sp: Rect2 in t._bau_sperren():
		if r.intersects(sp.grow(-2.0)):
			return false
	var weite := p().wirk_weite(t.bau_art)
	if weite > 0.0:
		var inv := t._flaeche.get_global_transform_with_canvas().affine_inverse()
		var ort := p().bild_ort(t.bau_z)
		var a: Vector2 = inv * s().welt_zu_bild(ort)
		var b: Vector2 = inv * s().welt_zu_bild(ort + Vector2(weite, 0.0))
		var rr := (b - a).length()
		if Vector2(clampf(a.x, r.position.x, r.end.x), clampf(a.y, r.position.y, r.end.y)).distance_to(a) < rr:
			return false
	return true


## Maut im Kampf: jeder Gegner zahlt einmal, Bilanz zählt mit; ab Stufe 2 hält die Schranke jeden n-ten an.
func _maut() -> void:
	var mz: Vector2i = p().boden.keys()[0]
	p().bau_stufen["maut"] = 2
	var bs := p().bau_stufe("maut")
	var jeder := int(Werte.PAUL_MAUT_SCHRANKE[bs - 1])
	s().phase = PaulModus.KAMPF
	s()._welle["leben_faktor"] = 1.0
	p().bilanz.clear()
	p()._maut_zahl = 0
	var gs: Array = []
	var gehalten := 0
	for i in jeder * 2:
		var g: Gegner = s()._neuer_gegner("hund", mz, 0)
		g.position = s().karte.mitte(mz) + Vector2(Werte.ZELLE * 0.5, 0)
		g.elite = false
		g.klon = false
		g.betaeubt = 0.0
		gs.append(g)
		p()._physics_process(0.0)
		p()._physics_process(0.0)   # zweimal: zahlt trotzdem nur einmal
		if g.betaeubt > 0.0:
			gehalten += 1
	var b: Dictionary = p().bilanz.get(mz, {})
	pruefe(int(b.get("n", 0)) == jeder * 2 and int(b.get("gold", 0)) == jeder * 2 * int(Werte.PAUL_MAUT[bs - 1]), "Maut zählt: %s" % str(b))
	pruefe(gehalten == 2, "Schranke hält jeden %d. an (%d von %d)" % [jeder, gehalten, jeder * 2])
	var fb := p().feld_bild
	pruefe(fb._maut.has(mz) and is_instance_valid(fb._maut[mz]["arm"]), "Mautstelle: Rumpf, Schranke und Lampe getrennt")
	pruefe(fb._baeume.size() == 2 and float(fb._maut[mz]["unten"]) > 0.0, "Schranke fällt am Bau und als Schlagbaum vor dem Gegner")
	pruefe(fb._flug.size() == jeder * 2, "Münzen fliegen (%d)" % fb._flug.size())
	fb._process(0.2)
	pruefe(float(fb._maut[mz]["winkel"]) < 1.0, "Schranke unten (Winkel %.1f)" % float(fb._maut[mz]["winkel"]))
	fb._process(0.5)
	pruefe(fb._flug.is_empty() and fb._zahlen.size() == jeder * 2 and float(fb._maut[mz]["gruen"]) > 0.0, "Münzen angekommen: „+n“ und Lampe grün")
	for i in 10:
		fb._process(0.2)
	pruefe(float(fb._maut[mz]["winkel"]) == 3.0 and fb._baeume.is_empty(), "nach gut 1 s wieder oben, Schlagbaum weg")
	pruefe(str(p().wirkung_zeilen(mz)[2]).contains("%d" % (jeder * 2)), "Wirkzeile zeigt die laufende Bilanz")
	for g: Gegner in gs:
		s().gegner.erase(g)
		g.queue_free()
	p().bilanz_alt = p().bilanz.duplicate(true)   # wie runde_ende
	s().phase = PaulModus.BAU
	pruefe(str(p().wirkung_zeilen(mz)[2]).begins_with("letzte Runde"), "danach: letzte Runde")
	p().stufe = 0


## Wegsperre: eine Felsmauer quer über die Karte mit genau einer Lücke – dort darf kein Boden-Bau hin.
func _sperre() -> void:
	var k: Karte = s().karte
	var x := -1
	for xx in range(Werte.ZONE_SPALTEN + 3, Werte.SPALTEN - 3):
		var frei := true
		for y in Werte.ZEILEN:
			var c := Vector2i(xx, y)
			if k.feld.has(c) or k.gelaende.has(c) or k.checkpoints.has(c) or k.ist_basis(c) or p().bauten.has(c):
				frei = false
		if frei:
			x = xx
			break
	pruefe(x >= 0, "Spalte für die Felsmauer gefunden (%d)" % x)
	if x < 0:
		return
	var luecke := Vector2i(x, Werte.ZEILEN / 2)
	for y in Werte.ZEILEN:
		if y != luecke.y:
			k.setze_gelaende(Vector2i(x, y), "fels")
	var grund := p().bau_grund(luecke, "maut")
	pruefe(grund != "" and not k.sperre.has(luecke), "Lücke: Bau abgelehnt („%s“)" % grund)
	pruefe(not k.pfad.is_empty() and k.pfad[-1] == k.ziel_zelle(k.checkpoints.size()), "Weg danach unverändert offen")
	var neben := luecke + Vector2i(2, 0)   # direkt dahinter wäre der einzige Ausgang der Lücke
	if k.ist_bebaubar(neben):
		pruefe(p().bau_grund(neben, "maut") == "", "neben der Lücke geht es (Weg läuft außen herum)")
	for y in Werte.ZEILEN:
		if y != luecke.y:
			k.setze_gelaende(Vector2i(x, y), "")


func _stand() -> void:
	var k: Karte = s().karte
	var d := p().speichern()
	var bz: Vector2i = p().boden.keys()[0]
	p().laden(d)
	pruefe(p().boden.has(bz) and k.sperre.has(bz) and p().bauten.size() == 2, "Spielstand: Boden-Bau bleibt Boden-Bau")
	# alter Stand: drei Felder je Bau, steht auf einem Erdwall
	var w := _frei(Werte.ZONE_SPALTEN + 20)
	s().freie_waelle = 2
	s().baue(w, Karte.WALL, true)
	var alt := d.duplicate(true)
	alt["bauten"] = [[w.x, w.y, "schwein"]]
	p().laden(alt)
	pruefe(p().bauten.get(w, "") == "boerse" and p().boden.is_empty() and not k.sperre.has(bz), "alter Spielstand: Sparschwein auf dem Erdwall lädt als Börse")
	var b_alt: int = s().budget
	alt["schwein"] = 120
	alt["kredit"] = {"schuld": 300, "faellig": 9}
	p().laden(alt)
	pruefe(int(s().budget) == b_alt + 120, "alter Spielstand: Sparschwein-Gold kommt aufs Konto, Kredit verfällt")
	p()._bauten_pruefen()
	pruefe(p().bauten.has(w), "… und bleibt nach der Prüfung stehen")


## Übersicht [I]: je Bau eine Zeile mit kleinem Bild und den Werten je Stufe; Ausbau: nur dieser Bau leuchtet.
func _uebersicht() -> void:
	var u := PaulLeiste.uebersicht()
	pruefe(u.size() == 2 and (u[1][2] as Array).size() == Werte.PAUL_LADEN.size() and (u[1][3] as Array).size() == Werte.PAUL_LADEN.size(), "Übersicht: %d Bauten mit Bild" % Werte.PAUL_LADEN.size())
	var ok := true
	for b: Dictionary in u[1][3]:
		var t: Texture2D = b["tex"]
		ok = ok and t != null and t.get_width() <= 32 and t.get_height() <= 32
	pruefe(ok, "Bilder höchstens 32 Bildpunkte")
	var maut := str(u[1][2][Werte.PAUL_LADEN.keys().find("maut")])
	pruefe(maut.contains("Stufe 1 / 2 / 3") and maut.contains(Sprache.t("jeder %d.") % int(Werte.PAUL_MAUT_SCHRANKE[2])), "Maut-Zeile: %s" % maut.replace("\n", " | "))
	pruefe(str(u[0][2][1]).contains(Sprache.t("ausbauen")) or str(u[0][2][1]).contains("Klick"), "Ausbau-Zeile: %s" % str(u[0][2][1]))
	var fb := p().feld_bild
	p().tafel.zu()
	fb._glanz.clear()
	var ziel: Vector2i = p().bauten.keys()[0]
	var art := str(p().bauten[ziel])
	p().bau_stufen[art] = 1
	p().bauten[ziel + Vector2i(3, 0)] = "inkasso" if art != "inkasso" else "maut"   # ein zweiter Bau zum Vergleich
	p()._bauten_zeigen()
	var stufen := {}
	for a: String in p().bauten.values():
		stufen[a] = p().bau_stufe(a)
	bot.spiel.budget = 99999
	bot.spiel.effekte._linien.clear()
	p().ausbauen(art)
	fb._process(0.2)
	var andere_gleich := true
	for z: Vector2i in p().bauten:
		if str(p().bauten[z]) != art:
			andere_gleich = andere_gleich and p().bau_stufe(str(p().bauten[z])) == int(stufen[str(p().bauten[z])]) and (p()._bilder[z] as Node2D).modulate == Color.WHITE
	pruefe(p().bauten.size() > 1 and p().bau_stufe(art) == 2 and andere_gleich, "Ausbau %s: die anderen %d Bauten behalten Stufe und Bild" % [art, p().bauten.size() - 1])
	pruefe(fb._glanz.size() == 1 and fb._glanz[0]["z"] == ziel and (p()._bilder[ziel] as Node2D).modulate != Color.WHITE and bot.spiel.effekte._linien.is_empty(), "nur der ausgebaute Bau leuchtet, kein Ring")
	fb._process(5.0)
	pruefe(fb._glanz.is_empty() and (p()._bilder[ziel] as Node2D).modulate == Color.WHITE, "danach wieder normal")
