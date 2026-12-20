extends SceneTree
## Befehl 24 – Termine der Bosse: ab 60 s vorher keine Welle, alle Jäger und HQ-Gänger ziehen sich zurück, die Ansage kommt
## ohne Kontakt nach boss_rueckzug_min, sonst spätestens nach boss_rueckzug_max, ein langes Duell verschiebt den zweiten
## Termin. Mit der Kuppel räumt sich die Karte, nach dem Duell sind boss_ruhe_sek Ruhe, dann eine normale Welle.
## Das Verhalten im echten Ablauf misst b24_rueckzugmessung.gd.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_bosstermintest.gd

var spiel: Node
var o: Order24
var h: NemesisHerausforderer
var k: Kommandant
var warte := 10
var fehler: Array[String] = []
var geprueft := 0
var schritt := 0
var seit := 0.0
var wellen := 0
var bleibt := Vector2.ZERO      # hier hält der Test einen Jäger fest
var gehalten: Einheit = null    # … und zwar diesen
var opfer: Einheit = null       # Besatzung, die der Test alarmiert


func pruefe(ok: bool, text: String) -> void:
	geprueft += 1
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	seed(5)
	Nemesis.datei = "user://nemesis_bosstermin.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"karte": "3-zitadelle", "geheim_ab": 0, "herausforderer": true, "brakk_schaden": 0, "flucht_sek": 0, "jagd_start": 1, "vorstoss_start": 2,
		"welle_groesse": 10, "welle_takt": 20, "elite_takt": 0, "truppen_leben": 9000, "lager_neu_ab": 99999, "tore_ab": 99999}, true)
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _weiter() -> void:
	schritt += 1
	seit = o.zeit


func _was(was: String) -> Array:
	return h.protokoll.filter(func(x: Dictionary) -> bool: return str(x["was"]) == was)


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
	h = o.herausforderer
	h.sonde_aus = true
	k = spiel.kommandant
	k.leben = k.max_leben
	match schritt:
		0:
			if not o.jagd:
				return false
			o.zeit = 474.0
			o._naechste_welle = 99999.0
			o.taktik.erzwingen = "hinterhalt"
			o._jagdwelle()
			wellen = o.wellen
			_weiter()
		1:
			if o.zeit > 479.0 and o._naechste_welle != 480.5:
				pruefe(o.hqgang.lebende() > 0 and not h.plan.bereit, "vor 8:00: %d HQ-Gänger, Phase noch nicht da" % o.hqgang.lebende())
				o._naechste_welle = 480.5
			if o.zeit > 480.2:
				pruefe(h.plan.bereit and absf(float(_was("bereit")[0]["bei"]) - 480.0) < 0.1, "ab 8:00 „bereit“: %s" % o.phase_text())
				var alle := h.plan.jaeger()
				pruefe(alle.size() >= 2 and alle.all(o.zieht_zurueck),
					"alle %d Jäger ziehen sich zurück, auch Hinterhalt und HQ-Gänger" % alle.size())
				pruefe(o.hqgang.lebende() == 0, "niemand geht mehr zum Myriaden-HQ")
				pruefe(not h.sperrt() and not o.haelt_feuer(o.brakk_ziel), "sie dürfen dabei schießen")
				for z: Vector2i in h.plan._um_brakk(k):   # ein Feld mit Sicht auf Brakk, nicht im Schild
					if o.karte.ist_begehbar(z) and o.karte.ist_frei(z) and z != o.karte.zelle_bei(k.position) and o.karte.sicht_frei(o.karte.mitte(z), k.position) \
							and o.karte.mitte(z).distance_to(o.schild_mitten[0]) > (Order24.SCHILD_RADIUS + 1.0) * Werte.ZELLE:
						bleibt = o.karte.mitte(z)
						break
				gehalten = alle[0]
				opfer = _stellvertreter()
				_weiter()
		2, 3:
			_an_brakk()
			if schritt == 2 and o.zeit > 491.0:
				pruefe(o.wellen == wellen and o.pilot == null, "in der Phase keine Welle und kein Pilot (fällig war 8:00,5)")
				pruefe(h.zustand == "ruhe", "Jäger mit Kontakt: nach 11 s noch keine Ansage")
				o.alarm[opfer.get_instance_id()] = {"ziel": o.karte.zelle_bei(k.position), "bis": o.zeit + 9.0}
				_weiter()
			elif schritt == 3 and o.zeit > 509.0:
				pruefe(h.zustand == "ruhe" and o.alarm.is_empty(), "nach 29 s noch keine Ansage, kein Alarm für Besatzungen")
				schritt = 4
		4:
			_an_brakk()
			if h.zustand == "angesagt":
				var ab := 480.0 + o.wf("boss_rueckzug_max")
				pruefe(absf(o.zeit - ab) < 0.2, "Deckel: Ansage bei %.1f s (Soll %.1f)" % [o.zeit, ab])
				pruefe(o.phase_text().contains("zieht sich zurück") and o.balken_anteil() > 0.6, "Zeile und Balken (%.2f): %s" % [o.balken_anteil(), o.phase_text()])
				_weiter()
			elif o.zeit > 600.0:
				pruefe(false, "keine Ansage")
				return _fertig()
		5:
			if h.zustand == "duell":
				var dauer := o.zeit - float(_was("ansage")[0]["bei"])
				pruefe(h.kampfplatz.zu() and dauer >= 6.0 and dauer <= h.ansage_sek + 3.0 and o.zeit < 540.0, "Auftritt mit der Kuppel, %.1f s nach der Ansage (bei %.1f s, nicht erst um 9:00)" % [dauer, o.zeit])
				pruefe(h.plan.jaeger().all(func(e: Einheit) -> bool: return h.plan._heim.has(e.get_instance_id())) and o.alarm.is_empty(),
					"Kuppel zu: %d Jäger waren da, %d noch auf dem Heimweg" % [int(_was("geraeumt")[0]["zahl"]), h.plan.jaeger().size()])
				o.vorstoss_anteil = 0.6
				_weiter()
			elif o.zeit > 620.0:
				pruefe(false, "kein Auftritt")
				return _fertig()
		6:
			if o.zeit - seit > 27.0:
				pruefe(h.plan.jaeger().is_empty() and not h.plan.auf_heimweg(), "im Duell ist kein Jäger und kein HQ-Gänger mehr auf der Karte %s" % str(h.plan.jaeger().map(func(e: Einheit) -> Array: return [e.get_meta_list(), e.zustand, o.karte.zelle_bei(e.position), o.nemesis.person_von(e).get("schwaeche", "")])))
				pruefe(is_zero_approx(o.vorstoss_anteil), "Einnahme-Ring auf 0")
				o.zeit = 800.0   # das Duell dauert über den Beginn der nächsten Phase
				h.ende("vertrieben")
				pruefe(h.naechste == 1 and absf(h.plan.bereit_ab() - 980.0) < 0.1, "der zweite Rückzug beginnt bei %.0f s (180 s nach dem Duell)" % h.plan.bereit_ab())
				o._naechste_welle = 800.0   # überfällig
				wellen = o.wellen
				_weiter()
		7:
			if o.wellen > wellen:
				var soll := roundi(o._wellenraster() / o.welle_takt_jetzt() * (10 + floori((o.plan_zeit() - o.wf("jagd_start")) / maxf(10.0, o.wf("welle_wachsen_sek")))))
				pruefe(o.zeit - 800.0 >= o.wf("boss_ruhe_sek"), "erste Welle %.1f s nach dem Duell" % (o.zeit - 800.0))
				pruefe(absi(h.plan.jaeger().size() - mini(soll, int(o.w("jaeger_max")))) <= 1 and o.wellen == wellen + 1, "eine Welle nach Fahrplan: %d Jäger (Soll %d)" % [h.plan.jaeger().size(), soll])
				_weiter()
			elif o.zeit > 880.0:
				pruefe(false, "nach dem Duell keine Welle")
				return _fertig()
		8:
			o.zeit = 975.0
			for e: Einheit in h.plan.jaeger():
				e.nimm_schaden(9.9e9)
			_weiter()
		9:
			if h.zustand == "duell":
				var l := _was("auftritt").map(func(x: Dictionary) -> float: return float(x["leben"]) / k.max_leben)
				pruefe(absf(float(l[0]) / float(l[1]) - _mal(0) / _mal(1)) < 0.01, "Leben je Termin: %.2f × und %.2f × Brakk" % l)
				var soll := 980.0 + o.wf("boss_rueckzug_min")
				pruefe(absf(float(_was("bereit")[1]["bei"]) - 980.0) < 0.1 and absf(float(_was("ansage")[1]["bei"]) - soll) < 0.2, "ohne Jäger kommt die Ansage nach %.0f s (%.1f s)" % [soll - 980.0, float(_was("ansage")[1]["bei"])])
				return _fertig()
			elif o.zeit > 1040.0:
				pruefe(false, "zweiter Boss kam nicht")
				return _fertig()
	return false


func _mal(nr: int) -> float:
	var art := str((_was("auftritt")[nr] as Dictionary)["art"])
	return (Werte.BOSS_LEBEN_ERSTER if nr == 0 else Werte.BOSS_LEBEN_ZWEITER) * (Werte.BOSS_PLASMA_LEBEN_MAL if art == "plasmawerfer" else 1.0)


func _an_brakk() -> void:
	if Nemesis.lebt(gehalten):
		gehalten.position = bleibt
		h.plan._fest.erase(gehalten.get_instance_id())   # zählt als laufend, sonst beamte er nach FEST_SEK heim


## Eine Truppe am Boden, die zu einer Besatzung gehört.
func _stellvertreter() -> Einheit:
	for x: Variant in o._truppen():
		if not o.jaeger.has((x as Node).get_instance_id()):
			return x as Einheit
	return null


func _fertig() -> bool:
	if geprueft < 19:
		fehler.append("nur %d Prüfungen gelaufen" % geprueft)
	print("TEST BOSSTERMIN OK" if fehler.is_empty() else "TEST BOSSTERMIN FEHLER (%d): %s" % [fehler.size(), "; ".join(PackedStringArray(fehler))])
	quit(0 if fehler.is_empty() else 1)
	return true
