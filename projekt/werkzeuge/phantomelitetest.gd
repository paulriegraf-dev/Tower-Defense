extends SceneTree
## PE2: Phantom-Eliten – Draft, Elite-Preise, Boss-Karte, Aufzeichnung und Verteidigung.
##   (a) Draft: zwei verschiedene Typen aus dem Pool, kein in Akt 3 gewählter Typ in Akt 4
##   (b) Preise: Hund R12 mit Galopp 20, R10 10; Budget mit/ohne Special gleich; Boss R14 = 0,35 × Budget
##   (c) Fortsetzen (PE1) in R13 behält Wahl und Angebote
##   (d) R14: eine Boss-Karte, keine zweite; Special erlischt nach dem Tod des Bosses; Boss durch = genau 10 Leben
##   (e) Aufzeichnung: Rundeneintrag mit elite {typ, boss}; die Verteidigung spielt Special und Boss nach, Boss durch = 10 Leben
##   (f) altes Angriffs-Phantom ohne `elite`: keine Akte, kein Boss, keine Myriaden-Eliten in den Runden seines Plans
## Eigener Benutzerordner (APPDATA) nötig – der Test schreibt den Zwischenstand.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/phantomelitetest.gd
## Legt Partie-Protokolle in partien/ an (Verteidigung) – danach löschen.

const BAU := "res://Phantom Dateien/Verteidiger/verteidigung-20261124-143910.json"
const ANGRIFF := "res://Phantom Dateien/Angreifer/angriff-20261124-225311.json"

var M: GDScript
var spiel: Node
var fehler: Array[String] = []


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	M = load("res://scripts/main.gd")
	_los()


func _neu(start: String, phantom: String = "", verteidigung: String = "") -> void:
	if spiel != null:
		spiel.queue_free()
		await process_frame
		await process_frame
	OS.set_environment("TD_PHANTOM", phantom)
	OS.set_environment("TD_PHANTOM_V", verteidigung)
	M.naechster_start = start
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	for i in 3:
		await process_frame


## Angriff: Bauphase der Runde `nr` herstellen (Bau des Phantoms, leeres Band).
func _runde(nr: int) -> void:
	var pp: PhantomPartie = spiel.phantom_partie
	spiel._setze_runde(nr)
	pp.lade_stand()
	pp.zeige_laufband()


## Wartet, bis `bed` stimmt (höchstens `sek` Spielsekunden).
func _warte(bed: Callable, sek: float = 90.0) -> bool:
	for i in int(sek * 60.0):
		await process_frame
		if bed.call():
			return true
	return false


func _los() -> void:
	await process_frame
	M.loesche_zwischenstand()

	# ---------------------------------------------------------------- (a) Draft
	var pool3: Array = (Werte.ELITE_POOLS[2] as Array).filter(func(t: String) -> bool: return Werte.ELITE_GEBAUT.has(t))
	var pool4: Array = (Werte.ELITE_POOLS[3] as Array).filter(func(t: String) -> bool: return Werte.ELITE_GEBAUT.has(t))
	var ok_a3 := true
	var ok_a4 := true
	var gesehen := {}
	var rng := RandomNumberGenerator.new()
	for s in 300:
		rng.seed = s
		var d := Phantom.neuer_draft(rng)
		var a3 := Phantom.elite_angebote(d, 11)
		ok_a3 = ok_a3 and a3.size() == 2 and a3[0] != a3[1] and pool3.has(a3[0]) and pool3.has(a3[1])
		for t: String in a3:
			gesehen[t] = true
		var wahl: String = a3[s % 2]
		d["wahl"]["11"] = wahl
		var a4 := Phantom.elite_angebote(d, 15)
		ok_a4 = ok_a4 and a4.size() == 2 and a4[0] != a4[1] and pool4.has(a4[0]) and pool4.has(a4[1]) and not a4.has(wahl)
	pruefe(ok_a3, "a: Akt 3 bietet zwei verschiedene Typen aus seinem Pool (300 Läufe)")
	pruefe(ok_a4, "a: Akt 4 ebenso, ohne den in Akt 3 gewählten Typ")
	pruefe(gesehen.size() == pool3.size(), "a: jeder Typ des Pools kommt vor (%d von %d)" % [gesehen.size(), pool3.size()])

	# ---------------------------------------------------------------- (b) Preise
	var e := {"folge": {}, "wahl": {"11": "hund"}}
	pruefe(Phantom.preis_im_lauf("hund", 12, e) == 20, "b: Hund R12 mit Galopp kostet 20 (%d)" % Phantom.preis_im_lauf("hund", 12, e))
	pruefe(Phantom.preis_im_lauf("hund", 10, e) == 10, "b: Hund R10 kostet 10 (%d)" % Phantom.preis_im_lauf("hund", 10, e))
	pruefe(Phantom.preis_im_lauf("hund", 15, e) == 10 and Phantom.preis_im_lauf("schild", 12, e) == Phantom.preis("schild"), "b: andere Akte und Typen zum Grundpreis")
	pruefe(Phantom.preis("hund") == 10, "b: Grundpreis bleibt 10")
	var bp := Phantom.boss_preis(14)
	pruefe(bp == roundi(Phantom.budget(14) * 0.35 / 5.0) * 5 and bp % 5 == 0, "b: Boss R14 kostet 0,35 × Budget %d = %d" % [Phantom.budget(14), bp])
	pruefe(Phantom.trupp_preis_im_lauf(Phantom.boss_trupp("sphaere"), 18, e) == Phantom.boss_preis(18) and (Phantom.boss_trupp("sphaere")["typen"] as Array).count("schild") == 2, "b: Sphären-Boss bringt zwei Schildträger im Preis mit")

	# ---------------------------------------------------------------- Angriff bis R14
	await _neu("", BAU)
	var pp: PhantomPartie = spiel.phantom_partie
	var lb: Laufband = spiel._laufband
	pruefe(spiel.phantom_modus == "angriff" and pp.elite.has("folge"), "Angriff gestartet, Draft gemischt")
	pp.elite = {"folge": {"11": ["hund", "schild", "sani"], "15": ["hund", "schwarm", "sphaere"]}, "wahl": {}}
	_runde(10)
	var budget_ohne := lb.budget()
	_runde(11)
	pruefe(pp.elite_draft_offen() and lb._draft.size() == 3, "a: R11 Draft offen mit zwei Karten und „Kein Elite-Akt“")
	lb._vorlage()
	pruefe(lb.plan.is_empty(), "a: Vorlage gesperrt, solange nicht gewählt")
	lb._waehle_elite("hund")
	pruefe(Phantom.elite_typ(11, pp.elite) == "hund" and not pp.elite_draft_offen(), "a: Hund gewählt, Draft zu")
	lb._waehle_elite("schild")
	pruefe(Phantom.elite_typ(13, pp.elite) == "hund", "a: Wahl steht fest (zweite Wahl ohne Wirkung)")
	pruefe(Phantom.elite_angebote(pp.elite, 15) == ["schwarm", "sphaere"], "a: Akt 4 bietet nicht noch einmal den Hund")
	_runde(12)
	pruefe(lb.budget() == Phantom.budget(12) and budget_ohne == Phantom.budget(10), "b: Budget R12 unberührt vom Special (%d)" % lb.budget())
	lb.zeige([{"weg": "l", "typen": ["hund", "hund", "schild"], "pause": 0.0}])
	pruefe(lb.verbraucht() == 40 + Phantom.preis("schild"), "b: Band R12 rechnet Hund mit 20 (%d)" % lb.verbraucht())
	lb._vorlage()
	pruefe(lb.verbraucht() <= lb.budget(), "b: Vorlage im Elite-Akt passt ins Budget (%d / %d)" % [lb.verbraucht(), lb.budget()])
	lb._leeren()

	# ---------------------------------------------------------------- (c) Fortsetzen in R13
	_runde(13)
	var folge_vor: Dictionary = (pp.elite["folge"] as Dictionary).duplicate(true)
	spiel._speichere_zwischenstand()
	await _neu("fortsetzen")
	pp = spiel.phantom_partie
	lb = spiel._laufband
	pruefe(spiel.welle == 13 and Phantom.elite_typ(13, pp.elite) == "hund" and pp.elite["folge"] == folge_vor, "c: fortgesetzt in R13, Wahl und Angebote gleich")

	# ---------------------------------------------------------------- (d) Boss-Karte in R14
	_runde(14)
	pruefe(lb._boss_frei(), "d: R14 bietet die Boss-Karte an")
	lb._boss_hinzu()
	lb._boss_hinzu()
	pruefe((lb.plan as Array).filter(func(t: Dictionary) -> bool: return str(t.get("boss", "")) != "").size() == 1, "d: höchstens eine Boss-Karte")
	pruefe(lb.verbraucht() == Phantom.boss_preis(14), "d: Boss-Karte kostet %d (Band %d)" % [Phantom.boss_preis(14), lb.verbraucht()])
	lb.gewaehlt = -1
	for i in 6:
		lb._fuege_hinzu("hund", lb.plan.size())   # neuer Trupp hinter dem Boss
	lb.gewaehlt = 0
	lb._fuege_hinzu("hund", 0)
	pruefe((lb.plan[0]["typen"] as Array).size() == 1, "d: in die Boss-Karte kommt nichts dazu")
	pruefe(spiel.elitewellen.boss_runde(14) and spiel.elitewellen.typ_der_runde(14) == "hund", "d: Elitewellen sehen Akt und Boss des Angreifers")
	var leben0: int = spiel.leben
	spiel.starte_welle()
	var ew: EliteWellen = spiel.elitewellen
	pruefe(await _warte(func() -> bool: return ew.boss != null), "d: Boss erschienen")
	pruefe(await _warte(func() -> bool: return spiel.gegner.any(func(g: Gegner) -> bool: return is_instance_valid(g) and not g.boss and g.typ == "hund" and g.faehigkeit == "galopp")), "d: Hunde mit Galopp unterwegs")
	var b: Gegner = ew.boss
	var hunde: Array = spiel.gegner.filter(func(g: Gegner) -> bool: return is_instance_valid(g) and not g.boss and g.typ == "hund")
	pruefe(b != null and b.boss and not hunde.is_empty() and is_equal_approx(b.max_leben / (hunde[0] as Gegner).max_leben, float(Werte.ELITE_BOSS_LEBEN["hund"])), "d: Boss mit Leben wie bei den Elitewellen (×%s)" % str(Werte.ELITE_BOSS_LEBEN["hund"]))
	b.nimm_schaden(1.0e9)
	await process_frame
	var galopp: Array = spiel.gegner.filter(func(g: Gegner) -> bool: return is_instance_valid(g) and g.typ == "hund" and g.galopp_rest > 0)
	pruefe(ew.boss == null and ew._special_aus and galopp.is_empty(), "d: Boss tot -> Special erloschen (%d Hunde springen noch)" % galopp.size())
	# zweiter Versuch: der Boss kommt durch
	await _neu("", BAU)
	pp = spiel.phantom_partie
	lb = spiel._laufband
	pp.elite = {"folge": {"11": ["hund", "schild"], "15": ["schwarm", "sphaere"]}, "wahl": {"11": "hund"}}
	_runde(14)
	lb._boss_hinzu()
	spiel.starte_welle()
	ew = spiel.elitewellen
	pruefe(await _warte(func() -> bool: return ew.boss != null), "d: Boss erschienen (2)")
	leben0 = spiel.leben
	spiel.gegner_am_ziel(ew.boss)
	pruefe(leben0 - spiel.leben == Werte.PHANTOM_BOSS_LEBEN or (leben0 <= Werte.PHANTOM_BOSS_LEBEN and spiel.leben == 0), "d: Boss durch kostet %d Leben (%d -> %d)" % [Werte.PHANTOM_BOSS_LEBEN, leben0, spiel.leben])

	# ---------------------------------------------------------------- (e) Aufzeichnung -> Verteidigung
	pp.runde_fertig()
	var eintrag: Dictionary = pp.angriff_log.back()
	pruefe(eintrag.get("elite", {}) == {"typ": "hund", "boss": true}, "e: Rundeneintrag hat elite %s" % str(eintrag.get("elite", {})))
	pruefe(int(eintrag["punkte"]) == Phantom.boss_preis(14), "e: Punkte = was wirklich ausgegeben wurde (%d)" % int(eintrag["punkte"]))
	var trupps: Array = (eintrag["trupps"] as Array).duplicate(true)
	await _neu("", "", ANGRIFF)
	pp = spiel.phantom_partie
	pruefe(spiel.phantom_modus == "verteidigung", "e: Verteidigung gestartet")
	for r: Dictionary in pp.angriff_phantom["runden"]:
		if int(r["runde"]) == 14:
			r["trupps"] = trupps + (r["trupps"] as Array).slice(0, 2)
			r["elite"] = {"typ": "hund", "boss": true}
		elif int(r["runde"]) in [11, 12, 13]:
			r["elite"] = {"typ": "hund", "boss": false}
	spiel._setze_runde(14)
	ew = spiel.elitewellen
	pruefe(ew.typ_der_runde(12) == "hund" and ew.boss_runde(14) and not ew.boss_runde(13), "e: Verteidigung kennt Akt und Boss des Angreifers")
	pruefe(ew.ansage(14).contains("%d" % Werte.PHANTOM_BOSS_LEBEN), "e: Ansage nennt die %d Leben: %s" % [Werte.PHANTOM_BOSS_LEBEN, ew.ansage(14)])
	pruefe(ew.leiste().get("bosse", []) == [14], "e: Rundenleiste zeigt den Boss in R14")
	var w: Dictionary = spiel.naechste_welle()
	pruefe((w["eliten"] as Array).has("boss:hund"), "e: Welle R14 bringt die Boss-Karte mit")
	spiel.starte_welle(true)
	pruefe(await _warte(func() -> bool: return ew.boss != null), "e: Boss erscheint in der Verteidigung")
	var vb: Gegner = ew.boss
	pruefe(vb != null and vb.typ == "hund" and vb.faehigkeit == "boss_hund", "e: Boss ist der Spawner-Hund")
	pruefe(await _warte(func() -> bool: return spiel.gegner.any(func(g: Gegner) -> bool: return is_instance_valid(g) and not g.boss and g.typ == "hund" and g.faehigkeit == "galopp")), "e: Hunde der Verteidigung mit Galopp")
	leben0 = spiel.leben
	if is_instance_valid(vb):
		spiel.gegner_am_ziel(vb)
	pruefe(leben0 - spiel.leben == Werte.PHANTOM_BOSS_LEBEN or (leben0 <= Werte.PHANTOM_BOSS_LEBEN and spiel.leben == 0), "e: Boss durch kostet den Verteidiger %d Leben (%d -> %d)" % [Werte.PHANTOM_BOSS_LEBEN, leben0, spiel.leben])

	# ---------------------------------------------------------------- (f) altes Angriffs-Phantom
	await _neu("", "", ANGRIFF)
	ew = spiel.elitewellen
	pp = spiel.phantom_partie
	var still := true
	var myriaden := 0
	for r in range(Phantom.ANGRIFF_AB_RUNDE, Werte.LETZTE_RUNDE + 1):
		if ew.typ_der_runde(r) != "" or ew.boss_runde(r) or not pp.elite_der_runde(r).is_empty():
			still = false
		if not pp.trupps(r).is_empty():
			var wr := Werte.welle_aus_plan({"name": "x", "trupps": pp.trupps(r)}, r)
			myriaden += (wr["eliten"] as Array).filter(func(x: Variant) -> bool: return str(x) != "").size()
	pruefe(still and ew.leiste().is_empty(), "f: altes Phantom ohne Akte und Boss")
	pruefe(myriaden == 0, "f: keine Myriaden-Eliten in den Runden seines Plans (%d)" % myriaden)

	M.loesche_zwischenstand()
	print("TEST PHANTOMELITE OK" if fehler.is_empty() else "TEST PHANTOMELITE FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)
