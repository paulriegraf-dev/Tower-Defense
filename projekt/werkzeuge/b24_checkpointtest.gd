extends SceneTree
## Befehl 24, Überläufer – Brakk nimmt einen Checkpoint mit [F] ein: allein 3 s, mit zwei Technoclan langsamer, ab vier
## gesperrt, mit Myriaden schneller, Kampfunfähige zählen nicht, [F] löst nichts anderes aus. Dazu der Gegenangriff:
## sammeln, gemeinsam aufbrechen, Wache am Checkpoint, Wachstum.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_checkpointtest.gd [-- masse [fabriken] [schiesst]]
##
## „masse“ stellt den späten Andrang nach (Minute 16, echte Wellen, Brakk hält [F] am Checkpoint) und rechnet daneben die
## alte Regel mit (ein Technoclan in 2 Feldern sperrt und lässt den Fortschritt sinken). „fabriken“: zehn Myriaden-Fabriken
## helfen. „schiesst“: alle 2,5 s fällt der nächste Technoclan (so viel schafft Brakk laut b24_ringmessung im Pulk).

var spiel: Node
var o: Order24
var k: Kommandant
var u: BefehlUeberlaeufer
var warte := 10
var fehler: Array[String] = []
var schritt := 0
var seit := 0.0
var feinde: Array = []
var freunde: Array = []
var masse := false
var alt := 0.0
var alt_nach := -1.0
var neu_nach := -1.0
var gesperrt_alt := 0
var gesperrt_neu := 0
var bilder := 0
var summe_tc := 0
var summe_myr := 0
var einnahmen := 0
var schuss := 0.0
var merk := {}


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	masse = OS.get_cmdline_user_args().has("masse")
	seed(11)
	Nemesis.datei = "user://nemesis_cp.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"geheim_ab": 2, "herausforderer": false, "brakk_schaden": 0, "flucht_sek": 0, "ueberleben_sek": 0, "geheim_cp_sek": 9999,
		"elite_ab": 0, "elite_takt": 99999, "elite_jede": 0, "vorstoss": false}, true)
	if not masse:
		r.merge({"welle_takt": 99999, "welle_takt_min": 99999, "jagd_anteil": 0, "produktion_sek": 99999, "lager_neu_ab": 99999, "myr_takt": 6}, true)
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	o = spiel.order24
	if o == null:
		return false
	if not o.laeuft:
		o.verrat_ueberspringen = true
		return false
	k = spiel.kommandant
	u = o.ueberlaeufer
	k.leben = k.max_leben
	if not o.geheim or spiel.ego == null:
		return false
	return _masse() if masse else _test()


## Ein begehbares Feld schräg neben dem Checkpoint (sonst daneben).
func _stand() -> Vector2:
	var cp: Vector2i = o.karte.checkpoints[0]
	for d: Vector2i in [Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 0), Vector2i(0, 0)]:
		if o.karte.ist_begehbar(cp + d) and o.karte.ist_frei(cp + d):
			return o.karte.mitte(cp + d)
	return o.karte.mitte(cp)


func _truppen(n: int) -> void:
	for i in n:
		feinde.append(o._neue_truppe("technogunner", o.karte.checkpoints[0], 1))


func _myriaden(n: int) -> void:
	for i in n:
		var g: Gegner = spiel._neuer_gegner("sani", o.karte.checkpoints[0], 0)
		g.wartet = true
		freunde.append(g)


## Was nicht zum Test gehört, weit weg; die Testfiguren am Checkpoint.
func _ordnen() -> void:
	var cp := o.karte.mitte(o.karte.checkpoints[0])
	k.position = _stand()
	for e: Einheit in o._truppen():
		if feinde.has(e):
			e.position = cp + Vector2(0.0, 1.2 * Werte.ZELLE)
			e.leben = e.max_leben
		elif e.position.distance_to(cp) < 6.0 * Werte.ZELLE:
			spiel.einheiten.erase(e)
			e.queue_free()
	for g: Variant in freunde:
		if is_instance_valid(g):
			(g as Gegner).position = cp + Vector2(0.0, -1.2 * Werte.ZELLE)
			(g as Gegner).leben = (g as Gegner).max_leben


func _leeren() -> void:
	for e: Variant in feinde:
		if is_instance_valid(e):
			spiel.einheiten.erase(e)
			(e as Node).queue_free()
	for g: Variant in freunde:
		if is_instance_valid(g):
			spiel.gegner.erase(g)
			(g as Node).queue_free()
	feinde = []
	freunde = []
	o.karte.cp_feind[0] = false
	o.ego_taste(spiel.ego, "F", false)


func _druecken() -> void:
	_ordnen()
	pruefe(o.ego_taste(spiel.ego, "F", true) and u._cp_f, "[F] gehört dem Checkpoint")
	pruefe(o.sabo.is_empty() and (spiel.ego._terminal == null or not spiel.ego._terminal.visible), "… und löst weder Sabotage noch Terminal aus")
	seit = o.zeit


## Wartet auf die Einnahme und prüft ihre Dauer.
func _dauer(soll: float, was: String) -> void:
	if o.karte.cp_feind[0] or _seit() > soll + 2.0:
		pruefe(o.karte.cp_feind[0] and absf(_seit() - soll) < 0.25, "%s: nach %.1f s eingenommen (Soll %.1f)" % [was, _seit(), soll])
		_leeren()
		schritt += 1


func _test() -> bool:
	if schritt < 12:
		_ordnen()
	match schritt:
		0:
			pruefe(o.cp_vor_brakk(k) == 0, "schräg neben dem Checkpoint ist nah genug")
			_druecken()
			schritt = 1
		1:
			_dauer(3.0, "ohne Gegner")
		2:
			_truppen(2)
			_druecken()
			pruefe(is_equal_approx(u.cp_tempo(0), 0.5), "zwei Technoclan: halbes Tempo")
			schritt = 3
		3:
			if _seit() > 1.5 and _seit() < 1.6 and not merk.has("ring"):
				merk["ring"] = true
				pruefe(absf(u.cp_anteil(0) - 0.25) < 0.05, "der Ring steht nach 1,5 s bei %d %%" % roundi(100.0 * u.cp_anteil(0)))
			_dauer(6.0, "zwei Technoclan")
		4:
			_truppen(4)
			_druecken()
			schritt = 5
		5:
			if _seit() > 6.0:
				pruefe(not o.karte.cp_feind[0] and u.cp_anteil(0) == 0.0, "vier Technoclan: gesperrt")
				for i in 2:
					(feinde[i] as Einheit).kampfunfaehig = true
				pruefe(is_equal_approx(u.cp_tempo(0), 0.5), "Kampfunfähige zählen nicht")
				_leeren()
				schritt = 6
		6:
			_myriaden(2)
			_druecken()
			schritt = 7
		7:
			_dauer(2.0, "mit zwei Myriaden")
		8:
			_myriaden(6)
			_druecken()
			pruefe(is_equal_approx(u.cp_tempo(0), 2.0), "sechs Myriaden: höchstens doppelt so schnell")
			_truppen(4)
			schritt = 9
			merk["sperre"] = o.zeit
		9:
			if _seit() > 2.0:
				pruefe(u.cp_tempo(0) == 0.0 and not o.karte.cp_feind[0], "vier Technoclan sperren auch dann")
				_leeren()
				_druecken()
				schritt = 10
		10:   # einen Augenblick hinausgeraten: der Fortschritt sinkt nur, ohne neu zu drücken geht es weiter
			if _seit() < 1.5 or _seit() > 2.0:
				_dauer(4.0, "0,5 s hinausgeraten")
			else:
				k.position = o.karte.mitte(o.karte.checkpoints[0]) + Vector2(0.0, 3.0) * Werte.ZELLE
		11:
			_leeren()
			_gegenangriff_start()
			schritt = 12
		12:
			return _gegenangriff()
	return false


## Fünf Fabriken ohne Ringfeld: je Takt drei Hunde, also fünfzehn je Welle.
func _gegenangriff_start() -> void:
	for g: Variant in spiel.gegner.duplicate():
		if g != o.brakk_ziel:
			spiel.gegner.erase(g)
			(g as Node).queue_free()
	spiel.budget = 10000
	var gebaut := 0
	for x in Werte.ZONE_SPALTEN:
		for y in Werte.ZEILEN:
			var z := Vector2i(x, y)
			if gebaut < 5 and o.myr_bauen("", z, o.karte.mitte(z)) == "":
				gebaut += 1
	var frueh := BefehlGegenangriff.wachstum(o, 0.0)
	var spaet := BefehlGegenangriff.wachstum(o, 960.0)
	pruefe(is_equal_approx(float(spaet["leben"]), o.leben_mal(960.0, true) * 1.5) and is_equal_approx(float(spaet["schaden"]), o.schaden_mal(960.0) * 1.3), "Wachstum wie der Technoclan × 1,5/1,3 (Minute 16: Leben × %.2f, Schaden × %.2f)" % [spaet["leben"], spaet["schaden"]])
	pruefe(float(spaet["schaden"]) > float(frueh["schaden"]), "spätere Einheiten sind stärker")
	u._myr_uhr = 0.0
	seit = o.zeit
	merk["wellen"] = u.gegenangriff.wellen


func _gegenangriff() -> bool:
	k.position = o.karte.mitte(Vector2i(Werte.SPALTEN - 2, Werte.ZEILEN - 2))
	for e: Einheit in o._truppen():   # kein Widerstand, hier zählt der Ablauf
		spiel.einheiten.erase(e)
		e.queue_free()
	var ga := u.gegenangriff
	var alle: Array = spiel.gegner.filter(func(g: Variant) -> bool: return g != o.brakk_ziel and BefehlGegenangriff._lebt(g))
	if _seit() > 11.0 and not merk.has("gesammelt"):
		merk["gesammelt"] = true
		merk["erste"] = ga.sammler.duplicate()
		var hq := o.karte.mitte(Werte.ANGRIFFS_ZELLE)
		pruefe(alle.size() == 15 and ga.sammler.size() == 15, "15 Hunde gebaut, alle sammeln sich (%d/%d)" % [alle.size(), ga.sammler.size()])
		pruefe(alle.all(func(g: Gegner) -> bool: return g.position.distance_to(hq) <= 5.0 * Werte.ZELLE), "sie stehen am Myriaden-HQ")
		pruefe(u.gegenangriff.am_hq(), "das HQ gilt als verteidigt")
		var erwartet := (float(Werte.gegner_daten("hund")["leben"]) + (Werte.GEGNER_GRUND_LEBEN if Werte.plan_runde(int(spiel.welle)) >= Werte.GRUND_LEBEN_AB_RUNDE else 0.0)) * float(BefehlGegenangriff.wachstum(o, o.plan_zeit())["leben"])
		pruefe(absf((alle[0] as Gegner).max_leben / erwartet - 1.0) < 0.03, "ein Hund hat %.0f Leben (Soll %.0f)" % [(alle[0] as Gegner).max_leben, erwartet])
	if merk.has("gesammelt") and ga.wellen > int(merk["wellen"]) and not merk.has("los"):
		merk["los"] = o.zeit
		var erste: Array = merk["erste"]
		pruefe(erste.all(func(g: Variant) -> bool: return BefehlGegenangriff._lebt(g) and (g as Gegner).angehalten == 0.0 and (g as Gegner).trupp.size() == erste.size()), "alle brechen zugleich als ein Trupp auf")
		pruefe(not ga.sammler.any(func(g: Variant) -> bool: return erste.has(g)), "die nächsten sammeln sich schon")
	var wache: Array = ga.wachen.get(0, [])
	if merk.has("los") and o.karte.cp_feind[0] and wache.size() > 0 and not merk.has("wache"):
		merk["wache"] = o.zeit
		print("INFO Checkpoint 1 gehört den Myriaden nach %.0f s" % (o.zeit - float(merk["los"])))
	if merk.has("wache") and o.zeit - float(merk["wache"]) > 8.0 and not merk.has("ende"):
		merk["ende"] = true
		var mitte := o.karte.mitte(o.karte.checkpoints[0])
		pruefe(wache.size() == int(o.w("myr_wache")) and wache.all(func(g: Gegner) -> bool: return g.position.distance_to(mitte) <= 2.0 * Werte.ZELLE), "%d bleiben am Checkpoint, der Rest zieht weiter" % wache.size())
		o.karte.cp_feind[0] = false
		merk["zurueck"] = o.zeit
	if merk.has("zurueck") and (o.karte.cp_feind[0] or o.zeit - float(merk["zurueck"]) > 12.0):
		pruefe(o.karte.cp_feind[0], "ein verlorener Checkpoint wird zurückgeholt (%.0f s)" % (o.zeit - float(merk["zurueck"])))
		return _fertig()
	if _seit() > 120.0:
		pruefe(false, "Gegenangriff hängt: %s" % str(merk.keys()))
		return _fertig()
	return false


# ------------------------------------------------------------------ Andrang bei Minute 16

func _masse() -> bool:
	if seit == 0.0:
		if OS.get_cmdline_user_args().has("fabriken"):
			spiel.budget = 100000
			for x in Werte.ZONE_SPALTEN:
				for y in Werte.ZEILEN:
					if o.myr_fabriken.size() < 10:
						o.myr_bauen("", Vector2i(x, y), o.karte.mitte(Vector2i(x, y)))
		o.zeit = 960.0 + o.plan_pause
		seit = o.zeit
	k.position = _stand()
	schuss += 1.0 / 60.0 / Engine.time_scale
	if schuss >= 2.5 and OS.get_cmdline_user_args().has("schiesst"):
		schuss = 0.0
		var nahe := o._truppen().filter(func(e: Einheit) -> bool: return not e.kampfunfaehig)
		nahe.sort_custom(func(a: Einheit, b: Einheit) -> bool: return a.position.distance_squared_to(k.position) < b.position.distance_squared_to(k.position))
		if not nahe.is_empty():
			(nahe[0] as Einheit).nimm_schaden(1.0e9)
	if not u._cp_f and not o.karte.cp_feind[0]:
		o.ego_taste(spiel.ego, "F", true)
	var cp := o.karte.mitte(o.karte.checkpoints[0])
	if _seit() < 25.0:   # erst sind die Jäger da
		u._cp_brakk[0] = 0.0
		return false
	var dt := 1.0 / 60.0 / Engine.time_scale
	bilder += 1
	summe_tc += o._truppen().filter(func(e: Einheit) -> bool: return not e.kampfunfaehig and e.position.distance_to(cp) <= 2.0 * Werte.ZELLE).size()
	summe_myr += u.gegenangriff.nah(cp, 2.0)
	if u._technoclan_nah(cp, 2.0):
		gesperrt_alt += 1
		alt = maxf(0.0, alt - dt)
	else:
		alt += dt
	gesperrt_neu += 1 if u.cp_tempo(0) == 0.0 else 0
	if alt >= 3.0 and alt_nach < 0.0:
		alt_nach = _seit() - 25.0
	if o.karte.cp_feind[0]:
		if neu_nach < 0.0:
			neu_nach = _seit() - 25.0
		einnahmen += 1
		o.karte.cp_feind[0] = false   # weiter messen
	if _seit() < 85.0:
		return false
	print("MASSE 60 s am Checkpoint, Minute 16: alte Regel gesperrt %d %% der Zeit, eingenommen nach %.0f s | neue Regel gesperrt %d %%, eingenommen nach %.0f s (-1 = gar nicht)" % [
		100 * gesperrt_alt / bilder, alt_nach, 100 * gesperrt_neu / bilder, neu_nach])
	print("MASSE im Mittel %.1f Technoclan und %.1f Myriaden in 2 Feldern, %d Einnahmen" % [float(summe_tc) / bilder, float(summe_myr) / bilder, einnahmen])
	return _fertig()


func _seit() -> float:
	return o.zeit - seit


func _fertig() -> bool:
	print("TEST CHECKPOINT OK" if fehler.is_empty() else "TEST CHECKPOINT FEHLER %d: %s" % [fehler.size(), str(fehler)])
	Nemesis.zuruecksetzen()
	quit(0 if fehler.is_empty() else 1)
	return true
