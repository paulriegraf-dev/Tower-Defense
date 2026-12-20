extends SceneTree
## Befehl 24: Sonde 7 baut die gefallene Front neu (befehl24_frontumbau.gd), neue Lager fallen vom Himmel, Zufluchten
## vorn schließen, Heilen am Myriaden-HQ. Headless auf der großen Karte:
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_umbautest.gd
##
## Schreibt nur user://nemesis_umbautest.json. Am Ende „TEST UMBAU OK“ oder die Fehler.

var spiel: Node
var o: Order24
var f: BefehlFrontumbau
var warte := 10
var schritt := 0
var fehler: Array[String] = []
var geprueft := 0
var bilder := 0
var getroffen := 0                # so oft stand Brakk unter einem Teil
var schwach := 5.0                # Brakks Leben vor dem Treffer
var gefallen := false
var ziel := Karte.KEINE
var lager_vorher := 0


func _initialize() -> void:
	Nemesis.datei = "user://nemesis_umbautest.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
	Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"brakk_schaden": 0, "geheim_ab": 0, "jagd_start": 99999, "vorstoss": false, "tore_ab": 99999, "lager_neu_ab": 99999}, true)
	Order24.test_werte = r
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	geprueft += 1
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _fertig() -> bool:
	Nemesis.zuruecksetzen()
	if fehler.is_empty():
		print("TEST UMBAU OK (%d Prüfungen)" % geprueft)
	else:
		print("TEST UMBAU FEHLER (%d): %s" % [fehler.size(), "; ".join(PackedStringArray(fehler))])
	quit(0 if fehler.is_empty() else 1)
	return true


func _brakk_auf(z: Vector2i) -> void:
	spiel.kommandant.oben = false
	spiel.ego.hoehe = 0.0
	spiel.ego._setze_fuss(o.karte.mitte(z))


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	o = spiel.order24
	if o == null:
		return false
	if not o.laeuft:
		o.verrat_ueberspringen = true
		return false
	f = o.front
	var k: Kommandant = spiel.kommandant
	gefallen = gefallen or k.gefallen
	bilder += 1
	if bilder > 60 * 90:
		pruefe(false, "Zeitüberschreitung in Schritt %d" % schritt)
		return _fertig()
	match schritt:
		0:
			if not f._bereit:
				return false
			_ausloeser()
			schritt = 1
		1:
			if f.begonnen < 0.0:
				return false
			_beginn()
			schritt = 2
		2:
			_unter_teile_stellen(k)
			if f.fertig and not f._laeuft():
				_ende_umbau()
				bilder = 0
				schritt = 3
		3:
			lager_vorher = o.fabrik_hp.size()
			f._ruhe_bis = -1.0
			f.protokoll.clear()
			o._neues_lager()
			pruefe(o.fabrik_hp.size() == lager_vorher and f._laeuft(), "Neues Lager: steht nicht sofort, es fällt")
			schritt = 4
		4:
			if not f._laeuft():
				var arten := f.protokoll.filter(func(p: Dictionary) -> bool: return p["was"] == "einschlag").map(func(p: Dictionary) -> String: return p["art"])
				pruefe(o.fabrik_hp.size() == lager_vorher + 1 and arten.has("fabrik") and arten.size() > 1, "Neues Lager: gefallen (%s)" % str(arten))
				_heilen(k)
				return _fertig()
	return false


func _ausloeser() -> void:
	var karte: Karte = o.karte
	print("Strecke %.1f Felder, Fabriken der Front %s von %s" % [f.laenge(), str(f.start_fabriken), str(o.fabrik_hp.keys())])
	pruefe(f.start_fabriken.size() == 2, "Front: die beiden Außenposten zählen")
	var vorn := o.zuflucht.orte.filter(f.zuflucht_vorn).map(func(ort: Dictionary) -> String: return ort["name"])
	pruefe(vorn.size() == 2 and not vorn.has("hoehle"), "Zufluchten vorn: %s, die Höhle liegt in der Mitte" % str(vorn))
	o.zeit = 331.0
	pruefe(not f.faellig(), "331 s, nichts zerstört: kein Umbau")
	o.zeit = 451.0
	f._ruhe_bis = -1.0
	var z := o.herausforderer.zeiten.duplicate()
	o.herausforderer.zeiten.clear()   # kein Boss im Weg: nur die späteste Zeit zählt
	pruefe(f.faellig(), "451 s, nichts zerstört: Umbau")
	o.herausforderer.zeiten.assign(z)
	o.zeit = 329.0
	o.fabrik_faellt(f.start_fabriken[0], "", 0, 0)
	o.zeit = 331.0
	pruefe(absf(f.gefallen() - 0.5) < 0.01 and not f.faellig(), "331 s, Hälfte zerstört: noch nicht")
	o.fabrik_faellt(f.start_fabriken[1], "", 0, 0)
	o.zeit = 329.0
	pruefe(not f.faellig(), "329 s, alles zerstört: noch nicht")
	o.zeit = 331.0
	pruefe(f.faellig(), "331 s, alles zerstört: Umbau")
	o.herausforderer.plan.bereit = true
	pruefe(not f.faellig(), "nicht beim Rückzug vor dem Boss")
	o.herausforderer.plan.bereit = false
	f.weiter(0.01, true)
	pruefe(not f.faellig() and f._ruhe_bis >= 331.0 + o.wf("boss_ruhe_sek") - 0.1, "nicht im Duell und nicht in der Ruhe danach")
	f._ruhe_bis = -1.0
	# zwei Wälle der Front fehlen, einer ist beschädigt
	var da := f.waelle.keys().filter(func(w: Vector2i) -> bool: return karte.inhalt(w) == Karte.WALL and not karte.ausbau.has(w) and not karte.stuetze_von.has(w))
	karte.entferne(da[0])
	karte.entferne(da[da.size() / 2])
	karte.leben[da[da.size() - 1]] = 1.0
	karte.aktualisiere_pfad()
	_brakk_auf(o.karte.zelle_bei(o.hq_mitte()) + Vector2i(2, 0))


func _beginn() -> void:
	var brakk := spiel.ego._fuss2d() as Vector2
	print("Block %s, Beginn %.1f s" % [str(f.block), f.begonnen])
	pruefe(f._abstand(f.block, brakk) >= 6.0, "Block ≥ 6 Felder von Brakk (%.1f)" % f._abstand(f.block, brakk))
	pruefe(o.zuflucht.orte.map(func(x: Dictionary) -> String: return x["name"]) == ["hoehle"], "nur die Höhle bleibt Zuflucht")
	pruefe(o.medkits.filter(func(m: Dictionary) -> bool: return m.has("zuflucht")).size() == 1 and o.ladungen_boden.filter(func(l: Dictionary) -> bool: return l.has("zuflucht")).size() == 1, "Med-Kit und Sprengstoff der vorderen Zufluchten sind weg")


## Brakk stellt sich mit wenig Leben unter die nächsten markierten Teile.
func _unter_teile_stellen(k: Kommandant) -> void:
	var treffer := f.protokoll.filter(func(p: Dictionary) -> bool: return p["was"] == "brakk_getroffen").size()
	if treffer > getroffen:
		getroffen = treffer
		pruefe(k.leben >= 1.0 and not k.gefallen and o.karte.zelle_bei(spiel.ego._fuss2d()) != ziel, "Treffer %d: Brakk lebt (%.1f) und ist weggestoßen" % [treffer, k.leben])
		ziel = Karte.KEINE
	if getroffen >= 3:
		return
	if ziel == Karte.KEINE or not f._marken.has(ziel):
		ziel = Karte.KEINE
		for z: Vector2i in f._marken:
			if o.karte.ist_frei(z):
				ziel = z
	if ziel != Karte.KEINE:
		_brakk_auf(ziel)
		k.leben = [k.max_leben, 5.0, 1.0][getroffen]


func _ende_umbau() -> void:
	var karte: Karte = o.karte
	pruefe(getroffen >= 3 and not gefallen, "Brakk stand %d-mal unter einem Teil und lebt" % getroffen)
	var marken := {}
	var kuerzeste := INF
	var letzter := 0.0
	for p: Dictionary in f.protokoll:
		if p["was"] == "marke":
			marken[(p["zellen"] as Array)[0]] = p["t"]
		elif p["was"] == "einschlag":
			kuerzeste = minf(kuerzeste, float(p["t"]) - float(marken.get((p["zellen"] as Array)[0], INF)))
			letzter = p["t"]
	pruefe(kuerzeste >= 1.5 and kuerzeste < INF, "jeder Einschlag mindestens 1,5 s vorher markiert (%.2f s)" % kuerzeste)
	pruefe(letzter >= 10.0 and letzter <= 15.0, "Dauer %.1f s" % letzter)
	var fehlen := f.waelle.keys().filter(func(z: Vector2i) -> bool: return not f.block.has_point(z) and not f.geoeffnet.has(z) and (karte.inhalt(z) != Karte.WALL or float(karte.leben[z]) < karte.max_leben(Karte.WALL)))
	pruefe(fehlen.is_empty(), "alle %d Erdwälle der Front stehen frisch (fehlen: %s, für Wege offen: %s)" % [f.waelle.size(), str(fehlen), str(f.geoeffnet)])
	var zahl := {}
	for z: Vector2i in karte.ausbau:
		if f.block.has_point(z) and karte.ausbau[z] != Karte.FREI:
			var art := "stellung" if karte.ausbau[z] == Karte.STELLUNG else str(karte.turm_art.get(z, "?"))
			zahl[art] = int(zahl.get(art, 0)) + 1
	pruefe(f.fabriken.size() == 2 and f.fabriken.all(func(z: Vector2i) -> bool: return o.fabrik_hp.has(z) and o.rueckseite.has(z) and o.routen.has(z)), "zwei Fabriken stehen, Rückseite und Streife bekannt")
	pruefe(int(zahl.get("stellung", 0)) == 7 and int(zahl.get("geschuetz", 0)) == 2 and int(zahl.get("heil", 0)) == 1, "Block: %s" % str(zahl))
	var besetzt := karte.posten.keys().filter(func(z: Vector2i) -> bool: return f.block.has_point(z) and is_instance_valid(karte.posten[z])).size()
	pruefe(besetzt >= 6, "Besatzung auf %d Stellungen" % besetzt)
	pruefe(o._tasche(f._feld_im_schild()).is_empty(), "keine abgeschlossene Tasche")
	var innen := Werte.ANGRIFFS_ZELLE + Vector2i(2, 0)
	pruefe(f.fabriken.all(func(z: Vector2i) -> bool: return not karte.einheiten_weg(innen, o.rueckseite[z]).is_empty()), "Brakk kommt an beide Rückseiten")
	for y in range(0, Werte.ZEILEN):   # Bild der Front
		var zeile := ""
		for x in range(0, 18):
			var z := Vector2i(x, y)
			zeile += "F" if o.fabrik_hp.has(z) else ("S" if karte.ausbau.get(z, 0) == Karte.STELLUNG else ("T" if karte.ausbau.get(z, 0) == Karte.TURM else ("w" if karte.inhalt(z) == Karte.WALL else ".")))
		print(zeile)


func _heilen(k: Kommandant) -> void:
	for e: Variant in o._truppen().duplicate():
		(e as Einheit).position = o.schild_mitten[0]
	_brakk_auf(o.heilturm)
	k.position = o.karte.mitte(o.heilturm)
	f._ruhe_bis = -1.0
	for m: Dictionary in o.medkits:
		m["da"] = false
	o._medkit_uhr = 0.0
	var je_sek := func() -> float:
		k.leben = k.max_leben * 0.5
		o._medkits_pflegen(k, 1.0)
		return (k.leben / k.max_leben - 0.5) * 100.0
	var ruhig: float = je_sek.call()
	pruefe(absf(ruhig - 2.5) < 0.01 and o.heilt_ruhig, "Heilturm ohne Technoclan in 8 Feldern: %.2f %%/s" % ruhig)
	var e := o._truppen()[0] as Einheit
	e.position = k.position + Vector2(5.0 * Werte.ZELLE, 0)
	var nah: float = je_sek.call()
	pruefe(absf(nah - 1.0) < 0.01, "… mit einem in 5 Feldern: %.2f %%/s" % nah)
	e.position = k.position + Vector2(2.0 * Werte.ZELLE, 0)
	pruefe(absf(je_sek.call()) < 0.01, "… mit einem in 2 Feldern: nichts")
	k.leben = k.max_leben
	var hq := o.medkits.filter(func(m: Dictionary) -> bool: return not m.has("zuflucht"))
	var orte := o.medkits.filter(func(m: Dictionary) -> bool: return m.has("zuflucht"))
	o._medkit_uhr = 0.0
	o._medkits_pflegen(k, 44.0)
	var frueh := bool(hq[0]["da"])
	o._medkits_pflegen(k, 1.5)
	pruefe(not frueh and bool(hq[0]["da"]) and not bool(orte[0]["da"]), "Med-Kit am HQ nach 45 s wieder da, das der Höhle hat seine eigene Uhr")
