extends SceneTree
## Funk in Befehl 24 (befehl24_funk.gd, befehl24_funkzeilen.gd): Bestand der Zeilen; Reaktion 3–10 s nach dem Ereignis
## oder gar nicht; Vorrang; nie im Kampf, nie zwei in 15 s; Treffer brechen ein offenes Fenster nicht mehr ab (21.12.); Leerlauf nur alle funk_abstand s.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_funktest.gd

var spiel: Node
var o: Order24
var f: BefehlFunk
var k: Kommandant
var warte := 10
var fehler: Array[String] = []
var geprueft := 0
var schritt := 0
var seit := 0.0
var freund: Einheit = null
var person := {"name": "Grimm", "rang": 2, "beiname": "", "art": "scharfschuetze", "chronik": []}


func pruefe(ok: bool, text: String) -> void:
	geprueft += 1
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	seed(7)
	Nemesis.datei = "user://nemesis_funk.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"karte": "3-zitadelle", "geheim_ab": 0, "herausforderer": false, "brakk_schaden": 0, "flucht_sek": 0, "jagd_start": 1, "vorstoss": false,
		"welle_groesse": 4, "welle_takt": 9999, "elite_takt": 0, "lager_neu_ab": 99999, "tore_ab": 99999}, true)
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _weiter() -> void:
	schritt += 1
	seit = o.zeit


func _art(was: String) -> Array:
	return f.protokoll.filter(func(x: Dictionary) -> bool: return x["was"] == was)


func _starts() -> Array:
	return _art("start")


func _still() -> void:
	f._zu()
	f._offen = {}
	f._letzter = -INF
	f._treffer = -INF
	f.protokoll.clear()


## Alle Truppen weit weg von Brakk, außer `nah` (so viele Felder).
func _ruhe(nah: Einheit = null, felder: float = 3.0) -> void:
	for e: Einheit in o._truppen():
		e.position = k.position + (Vector2(felder * Werte.ZELLE, 0) if e == nah else Vector2(40.0 * Werte.ZELLE, 0))


func _bestand() -> void:
	var en := load("res://sprache/en/order24.po") as Translation
	var n := 0
	var ohne: Array = []
	var zu_wenig: Array = []
	var form: Array = []
	for art: String in BefehlFunkzeilen.ANLAESSE:
		var liste: Array = BefehlFunkzeilen.ANLAESSE[art]
		n += liste.size()
		for st in ["1", "2", "3"]:
			var je := liste.filter(func(w: Array) -> bool: return str(w[0]).contains(st)).size()
			if je < (6 if art == "leerlauf" else 2):
				zu_wenig.append("%s/%s: %d" % [art, st, je])
		if liste.size() < 3:
			zu_wenig.append(art)
		for w: Array in liste:
			if (w[1] as Array).size() < 2 or (w[1] as Array).size() > 3:
				form.append(art)
			for z: Array in w[1]:
				if str(en.get_message(str(z[1]))) in ["", str(z[1])]:
					ohne.append(z[1])
				if str(z[1]).contains("Lager"):
					form.append(z[1])
	for t: String in BefehlFunkzeilen.BEFEHLE:
		pruefe((BefehlFunkzeilen.BEFEHLE[t] as Array).size() >= 3, "Befehl %s: %d Fassungen" % [t, (BefehlFunkzeilen.BEFEHLE[t] as Array).size()])
		for z: String in BefehlFunkzeilen.BEFEHLE[t]:
			if str(en.get_message(z)) in ["", z]:
				ohne.append(z)
	for m: String in BefehlFunkzeilen.MUSIK:   # 21.12.: Brakks Sätze zum Musikwechsel
		pruefe((BefehlFunkzeilen.MUSIK[m] as Array).size() >= 2, "Musiksatz %s: mindestens 2 Fassungen" % m)
		for z: String in BefehlFunkzeilen.MUSIK[m]:
			if str(en.get_message(z)) in ["", z]:
				ohne.append(z)
	pruefe(n >= 60, "%d Wortwechsel" % n)
	pruefe(zu_wenig.is_empty(), "je Anlass mindestens 3, je Stufe mindestens 2, Leerlauf 6 (%s)" % str(zu_wenig))
	pruefe(form.is_empty(), "je 2–3 Zeilen, nirgends „Lager“ (%s)" % str(form))
	pruefe(ohne.is_empty(), "jede Zeile hat Englisch (%s)" % str(ohne))
	var fremd: Array = BefehlFunk.RANG.keys().filter(func(a: String) -> bool: return not BefehlFunkzeilen.ANLAESSE.has(a))
	pruefe(fremd.is_empty() and BefehlFunkzeilen.ANLAESSE.size() == BefehlFunk.RANG.size() + 1, "jeder Anlass hat Zeilen und einen Rang %s" % str(fremd))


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
	f = o.funkwerk
	f.musik_saetze = false   # 21.12.: Brakks Musiksätze würden die Abläufe hier stören
	if schritt != 9:
		k.leben = k.max_leben
	if o.zeit - seit > 100.0 and schritt > 0:
		pruefe(false, "Schritt %d hängt (Kampf %s, gesperrt %s, Banner %s, offen %s)" % [schritt, f.kampf(), f.gesperrt(), f._banner(), str(f._offen)])
		return _fertig()
	match schritt:
		0:
			if not o.jagd:
				return false
			_bestand()
			o.zeit = 30.0
			o._naechste_welle = 99999.0
			freund = o._neue_truppe("technogunner", spiel.fabriken.keys()[0], 1)
			_still()
			_weiter()
		1:   # Leerlauf: 12 Felder und 5 s ohne Treffer
			_ruhe(freund, 9.0)
			if o.zeit - seit > 3.0:
				pruefe(_starts().is_empty(), "Technoclan in 9 Feldern: kein Leerlauf")
				f.treffer()
				_weiter()
		2:
			_ruhe()
			if f.laeuft():
				pruefe(o.zeit - seit >= 4.9, "Leerlauf erst %.1f s nach dem letzten Treffer" % (o.zeit - seit))
				pruefe(str(_starts()[0]["pool"]) == "leerlauf" and f.fenster.lage == "rand" and not o.sperrt_steuerung(), "kleines Fenster, Steuerung frei")
				_weiter()
		3:
			_ruhe(freund)
			if o.zeit - seit > 0.5:
				pruefe(f.laeuft() and f.protokoll.back()["was"] != "abbruch", "Kontakt: Funk bleibt seine Lesezeit stehen (21.12., Paul)")
				f.abbrechen()   # wie vorher geschlossen, damit die weiteren Schritte gleich bleiben
				_weiter()
		4:
			_ruhe()
			if _starts().size() > 1:
				pruefe(absf(float(_starts()[1]["bei"]) - float(_starts()[0]["bei"]) - 50.0) < 1.0, "nächster Leerlauf nach %.1f s" % (float(_starts()[1]["bei"]) - float(_starts()[0]["bei"])))
				_weiter()
		5:
			_ruhe()
			if not f.laeuft():
				pruefe(f.protokoll.back()["was"] == "ende" and o.zeit - seit < 25.0, "läuft von selbst durch (%.1f s)" % (o.zeit - seit))
				_still()
				o.sabotage["explosionen"] = int(o.sabotage["explosionen"]) + 1
				o.sabotage["fabriken"] = int(o.sabotage["fabriken"]) + 1
				o.ueberlast.letzte_kette = 0
				_weiter()
		6:   # Reaktion trotz Technoclan in 9 Feldern, 3–10 s nach dem Ereignis
			_ruhe(freund, 9.0)
			if not _starts().is_empty():
				var nach := float(_starts()[0]["bei"]) - seit
				pruefe(str(_starts()[0]["pool"]) == "gesprengt" and nach >= 3.0 and nach <= 10.0, "Fabrik gesprengt: Reaktion nach %.1f s" % nach)
				o.sabotage["pilot"] = int(o.sabotage["pilot"]) + 1   # zweites Ereignis gleich danach
				_weiter()
		7:
			_ruhe()
			if o.zeit - seit > 14.0:
				pruefe(_starts().size() == 1 and _art("verfallen").size() == 1, "zweites Ereignis in den 15 s verfällt (%d Wortwechsel)" % _starts().size())
				_still()
				f.melde("welle_sturm")
				f.melde("sabotiert")
				f.melde("pilot")
				pruefe(str(f._offen["art"]) == "sabotiert", "Vorrang: Fabrik vor Pilot vor Welle")
				_weiter()   # „Boss bereit“ darf unter Beschuss kommen, siehe unten
		8:   # im Kampf: nicht, auch nicht später
			_ruhe(freund)
			if o.zeit - seit > 11.0:
				pruefe(_starts().is_empty() and f._offen.is_empty(), "Technoclan in 3 Feldern: keine Reaktion, nach 10 s verfallen")
				_still()
				k.leben = k.max_leben * 0.2
				_weiter()
		9:
			_ruhe()
			if f.laeuft():
				pruefe(str(_starts()[0]["pool"]) == "schwer", "Brakk schwer getroffen: %s" % str(_starts()[0]["pool"]))
				f.treffer()
				_weiter()
		10:
			_ruhe()
			if o.zeit - seit > 12.0:
				pruefe(_art("abbruch").is_empty() and _starts().size() == 1, "Treffer bricht die Reaktion nicht mehr ab (21.12., Paul), sie kommt nur einmal")
				_still()
				# Welle abgewehrt: alle Angemeldeten liegen
				var ids: Array = []
				for i in 2:
					ids.append(o._neue_truppe("technogunner", spiel.fabriken.keys()[0], 1).get_instance_id())
				o.trupps.append({"welle": 77, "ids": ids, "mitglieder": [], "modus": "jagd"})
				f._welle_befehl = 77
				f.welle("zange", 77)
				o.trupps.pop_back()
				_weiter()
		11:
			_ruhe()
			if o.zeit - seit > 0.5 and f._wellen.has(77):
				pruefe(_art("anlass").is_empty(), "Welle läuft noch: kein Anlass")
				for id: int in f._wellen[77]["ids"]:
					(instance_from_id(id) as Einheit).leben = 0.0
			elif not f._wellen.has(77):
				pruefe(_art("anlass").map(func(x: Dictionary) -> String: return x["pool"]).has("welle_zange"), "Welle abgewehrt gemeldet, nach Taktik")
				_still()
				f._letzter = o.zeit - 16.0   # kein Leerlauf dazwischen
				var e := o._neue_truppe("scharfschuetze", spiel.fabriken.keys()[0], 2)
				o.nemesis.kampfunfaehig.append({"einheit": e, "person": person, "bis": o.nemesis.zeit() + 1.0, "groesse": Vector2.ONE})
				_weiter()
		12:
			_ruhe()
			if f.laeuft():
				pruefe(str(_starts()[0]["pool"]) == "benannt_geborgen" and str(f.fenster.zeilen).contains("Grimm") and not str(f.fenster.zeilen).contains("%s"), "Benannter geborgen, mit Namen: %s" % str(f.fenster.zeilen))
				o.funk = Verrat24.new()   # ein anderer Funkspruch beginnt
				_weiter()
		13:
			_ruhe()
			if o.zeit - seit > 0.5:
				pruefe(not f.laeuft(), "anderer Funkspruch: bricht ab")
				o.funk.free()
				o.funk = null
				o.herausforderer.zustand = "angesagt"
				o.herausforderer.plan.auftritt_um = INF
				_still()
				f.melde("sabotiert")
				_weiter()
		14:
			_ruhe()
			if o.zeit - seit > 5.0:
				pruefe(not f.laeuft() and _starts().is_empty(), "Boss angesagt: kein Funk")
				f._welle_befehl = -9
				f.welle("zange", 3)
				pruefe(not f.laeuft(), "auch kein Befehl")
				# gewonnen: gemeldet wird erst, wenn der Platz wieder offen ist
				o.herausforderer.vorher = person
				o.herausforderer.ergebnisse.append(["Grimm", "vertrieben"])
				f._ereignisse()
				pruefe(_art("anlass").filter(func(x: Dictionary) -> bool: return str(x["pool"]).begins_with("boss")).is_empty(), "Duell vorbei, Platz noch zu: noch nichts")
				o.herausforderer.zustand = "ruhe"
				o.nemesis.ausgeschaltet.append(person)
				f._ereignisse()
				pruefe(str(f._offen.get("art", "")) == "boss_besiegt", "Platz offen: Boss besiegt")
				o.nemesis.ausgeschaltet.erase(person)
				# Phase „bereit“ nennt den Vorgemerkten
				_still()
				o.herausforderer.vorgemerkt = person
				o.herausforderer.plan.bereit = true
				f._ereignisse()
				pruefe(str(f._offen.get("art", "")) == "boss_bereit" and str(f._offen["name"]) == "Grimm", "Boss bereit: Name steht fest")
				f._offen["bei"] = o.zeit - 4.0
				f.treffer()
				o.herausforderer.zustand = "angesagt"
				f._takt = 0.0
				f.weiter(0.1)
				f._takt = 0.0
				f.weiter(0.1)
				pruefe(_starts().size() == 1 and str(_starts()[0]["pool"]) == "boss_bereit" and _art("abbruch").is_empty(), "Boss bereit: kommt auch unter Beschuss und in der Ansage")
				o.herausforderer.zustand = "ruhe"
				o.herausforderer.plan.bereit = false
				_still()
				f._letzter = o.zeit
				for nr in [4, 5, 6, 7, 8]:
					f.welle("zange", nr)
					f._zu()
				f.welle("hinterhalt", 10)
				f._zu()
				var n := _art("befehl").map(func(x: Dictionary) -> int: return x["nr"])
				pruefe(n == [4, 6, 8, 10], "Befehl nur jede zweite Welle: %s" % str(n))
				# der ganze Vorrat einer Stufe ohne Wiederholung
				o.zeit = 700.0
				var gesagt := {}
				for i in 30:
					var w := f._aus("leerlauf")
					if w.is_empty():
						break
					f._gesagt["leerlauf:%d" % int(w["nr"])] = true
					gesagt[w["nr"]] = true
				pruefe(gesagt.size() >= 6 and f._aus("leerlauf").is_empty(), "Stufe 3: %d verschiedene, dann Stille" % gesagt.size())
				return _fertig()
	return false


func _fertig() -> bool:
	if geprueft < 30:
		fehler.append("nur %d Prüfungen gelaufen" % geprueft)
	print("TEST FUNK OK" if fehler.is_empty() else "TEST FUNK FEHLER (%d): %s" % [fehler.size(), "; ".join(PackedStringArray(fehler))])
	quit(0 if fehler.is_empty() else 1)
	return true
