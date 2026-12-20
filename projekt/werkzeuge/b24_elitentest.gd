extends SceneTree
## Befehl 24 – Vielfalt der Eliten: zehn Elitetrupps greifen den stehenden Brakk an (Rollen, Fähigkeiten, nie zwei zugleich),
## danach bleibt nach Tod, Bergung, Beam, Duellbeginn und Laufende kein Frontschild stehen.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_elitentest.gd -- [Samen] [Trupps]

const JE_TRUPP := 16.0
var spiel: Node
var o: Order24
var k: Kommandant
var warte := 10
var fehler: Array[String] = []
var samen := 5
var trupps := 10
var nr := 0
var seit := 0.0
var ids: Array = []
var gruppe := -1
var dinge := {}
var alle := {}
var zwei := 0
var liste: Array = []
var log_ab := 0
var vor := {}
var platz := Vector2.ZERO
var fall := 0
var stufe := 0
var traeger: Einheit


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	samen = int(a[0]) if a.size() > 0 else 5
	trupps = int(a[1]) if a.size() > 1 else 10
	seed(samen)
	Nemesis.datei = "user://nemesis_elite%d.json" % samen
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"karte": "3-zitadelle", "geheim_ab": 0, "herausforderer": false, "brakk_schaden": 1, "flucht_sek": 0, "jagd_start": 0, "jagd_anteil": 0,
		"welle_takt": 9999, "elite_ab": 0, "elite_takt": 1, "vorstoss": false}, true)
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
	if not o.laeuft and stufe < 4:
		o.verrat_ueberspringen = true
		return false
	k = spiel.kommandant
	k.leben = k.max_leben
	k.oben = false
	if platz != Vector2.ZERO:
		k.position = platz
	match stufe:
		0:
			if o.zeit > 3.0 and o.jagd:
				platz = _freier_platz()
				_welle()
				stufe = 1
		1:
			_beobachten()
			if o.zeit - seit > JE_TRUPP:
				_abrechnen()
				if nr >= trupps:
					_verteilung()
					stufe = 2
				else:
					_welle()
		2:
			_waise_vor()
		3:
			_waise_nach()
		4:
			print("TEST ELITEN OK" if fehler.is_empty() else "TEST ELITEN FEHLER %d: %s" % [fehler.size(), str(fehler)])
			Nemesis.zuruecksetzen()
			quit(0 if fehler.is_empty() else 1)
			return true
	return false


func _freier_platz() -> Vector2:
	var beste := Vector2.ZERO
	var meiste := -1
	for y in range(3, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN + 2, Werte.SPALTEN - 10):
			var m := o.karte.mitte(Vector2i(x, y))
			if not o.karte.ist_frei(Vector2i(x, y)) or m.distance_to(o.schild_mitten[0]) < 12.0 * Werte.ZELLE:
				continue
			var n := _ring(m).size()
			if n > meiste:
				meiste = n
				beste = m
	return beste


## freie Felder in 9–11 Feldern mit Sicht auf Brakk
func _ring(m: Vector2) -> Array:
	var aus: Array = []
	for i in 72:
		for d: float in [9.0, 10.0, 11.0]:
			var p := m + Vector2.from_angle(TAU * i / 72.0) * d * Werte.ZELLE
			var z := o.karte.zelle_bei(p)
			if o.karte.in_karte(z) and o.karte.ist_frei(z) and o.karte.ist_begehbar(z) and o.karte.sicht_frei(o.karte.mitte(z), m):
				aus.append(o.karte.mitte(z))
	return aus


func _raeumen() -> void:
	for x: Variant in o._truppen():
		o.nemesis._wegbeamen(x as Einheit, false)


func _welle() -> void:
	_raeumen()
	k.position = platz
	if nr >= trupps / 2 - 1:   # zweite Hälfte ohne Benannte: die Namenlosen müssen es auch können
		o.nemesis.personen = o.nemesis.personen.filter(func(p: Dictionary) -> bool: return not Nemesis.benannt(p))
	o.taktik.erzwingen = "sturm"
	o._jagdwelle()
	nr += 1
	seit = o.zeit
	ids = []
	dinge = {}
	var ring := _ring(platz).filter(func(p: Vector2) -> bool:   # ohne weiten Umweg um die Wälle
		var weg := o.karte.einheiten_weg(o.karte.zelle_bei(p), o.karte.zelle_bei(platz))
		return not weg.is_empty() and weg.size() <= 14)
	var nah: Array = ring.filter(func(p: Vector2) -> bool: return p.distance_to(ring[nr * 7 % ring.size()] as Vector2) < 4.0 * Werte.ZELLE)
	for t: Dictionary in o.trupps:
		if (t.get("eliten", []) as Array).is_empty() or t.has("gesetzt"):
			continue
		t["gesetzt"] = true
		t.erase("etappen")   # der Anmarsch vom Schild ist übersprungen
		gruppe = int(t["gruppe"])
		ids.append_array(t["eliten"])
		for x: Variant in t["mitglieder"]:
			(x as Einheit).position = nah.pick_random()
			(x as Einheit)._punkte.clear()
	var gr := {}
	for t: Dictionary in o.trupps:
		if int(t.get("gruppe", -1)) == gruppe and not (t["eliten"] as Array).is_empty():
			gr = o.speerspitze.gruppe(t)
	dinge["rolle"] = "Schild" if int(gr.get("traeger", 0)) != 0 else "Sturm"
	log_ab = o.nemesis.faehigkeiten.log.size()
	vor = o.speerspitze.zaehler.duplicate()
	var ohne := ids.filter(func(id: int) -> bool: return NemesisFaehigkeiten.von_person(o.nemesis.person_von(instance_from_id(id) as Einheit)).is_empty())
	if ids.size() < 3 or not ohne.is_empty():
		pruefe(false, "Trupp %d: %d Eliten, %d ohne Fähigkeit" % [nr, ids.size(), ohne.size()])


func _beobachten() -> void:
	var aktiv := 0
	for id: int in ids:
		if o.speerspitze.schilde.has(id) or o.nemesis.faehigkeiten.laeuft(id):
			aktiv += 1
	if OS.has_environment("TD_ELITE_MEHR") and fmod(o.zeit - seit, 2.0) < 0.02:
		for id: int in ids:
			var e: Variant = instance_from_id(id)
			if Nemesis.lebt(e):
				print("SPUR %4.1f %-14s %4.1f Felder Sicht %s Vorn %s Leben %d %s" % [o.zeit - seit, Nemesis.art_von(e as Einheit), (e as Einheit).position.distance_to(platz) / Werte.ZELLE, o.karte.sicht_frei((e as Einheit).position, platz),
					o.speerspitze._ist_vorn(e as Einheit, o.taktik.trupp_von(e as Einheit), k), int((e as Einheit).leben), str(o.taktik.trupp_von(e as Einheit).get("verhalten"))])
	if aktiv > 1:
		zwei += 1


func _abrechnen() -> void:
	var n := {}
	for i in range(log_ab, o.nemesis.faehigkeiten.log.size()):
		var l: Dictionary = o.nemesis.faehigkeiten.log[i]
		if ids.has(int(l["id"])) and (str(l["was"]) == "an" or (str(l["f"]) == "markierung" and str(l["was"]) == "wirkt")):
			n[str(l["f"])] = int(n.get(str(l["f"]), 0)) + 1
	for z: String in ["schilde", "deckung"]:
		var d := int(o.speerspitze.zaehler[z]) - int(vor[z])
		if d > 0:
			n[z] = d
	for f: String in n:
		alle[f] = int(alle.get(f, 0)) + int(n[f])
	print("ELITE Trupp %2d %-6s %s" % [nr, dinge["rolle"], str(n)])
	liste.append([dinge["rolle"], n])


func _verteilung() -> void:
	print("ELITE gesamt %s · Sturm nach Schild %d" % [str(alle), int(o.speerspitze.zaehler["schildsturm"])])
	pruefe(liste.all(func(x: Array) -> bool: return (x[1] as Dictionary).size() >= 2), "jeder Elitetrupp zeigt mindestens zwei verschiedene Dinge")
	var schild := liste.filter(func(x: Array) -> bool: return x[0] == "Schild").size()
	pruefe(schild >= trupps / 2 and schild < trupps, "Rollen wechseln: %d mit Schildträger, %d mit Stürmer" % [schild, trupps - schild])
	pruefe(liste.all(func(x: Array) -> bool: return x[0] == "Schild" or not (x[1] as Dictionary).has("schilde")), "Stürmerwellen ohne Schild")
	pruefe(int(o.speerspitze.zaehler["schildsturm"]) > 0, "Schildträger gehen in den Sturmlauf über")
	pruefe(zwei == 0, "nie zwei Fähigkeiten zugleich in einem Trupp (%d Bilder)" % zwei)
	pruefe(alle.size() >= 5, "%d verschiedene Dinge gesehen" % alle.size())


const FAELLE := ["Tod", "Bergung", "Beam", "Duellbeginn", "Freigabe", "Laufende"]

func _waise_vor() -> void:
	_raeumen()
	o.speerspitze.ende()
	traeger = o._neue_truppe("technogunner", o.karte.zelle_bei(platz), 4)
	traeger.position = platz + Vector2(3.0 * Werte.ZELLE, 0)
	o.nemesis.einkleiden(traeger, o.nemesis.neue_person("technogunner"))
	o.speerspitze._schild_auf(traeger, k)
	o._ziele_pflegen()
	o.speerspitze.weiter(0.05, k)
	if _bilder() != 1 or _ziele() != 1:
		pruefe(false, "%s: Schild steht nicht (%d Bilder, %d Ziele)" % [FAELLE[fall], _bilder(), _ziele()])
	match FAELLE[fall]:
		"Tod":
			o.nemesis._person_von.erase(traeger.get_instance_id())
			traeger.nimm_schaden(99999.0)
		"Bergung":
			traeger.nimm_schaden(99999.0)
		"Beam":
			o.nemesis._wegbeamen(traeger)
		"Duellbeginn":
			o.herausforderer.zustand = "duell"
			o.herausforderer.seit = 0.0
			o.speerspitze.waechter()
			pruefe(_bilder() == 0 and _ziele() == 0, "Duellbeginn: Schild sofort weg")
			o.herausforderer.zustand = "ruhe"
		"Freigabe":
			spiel.einheiten.erase(traeger)
			traeger.queue_free()
		"Laufende":
			o.vorbei = true
	seit = Time.get_ticks_msec()
	stufe = 3
	nr = 0


func _waise_nach() -> void:
	nr += 1
	if nr == 2:
		pruefe(_ziele() == 0, "%s: kein Schild-Ziel mehr" % FAELLE[fall])
	if nr < 90:
		return
	pruefe(_bilder() == 0 and o.speerspitze.schilde.is_empty(), "%s: kein Schildbild bleibt stehen" % FAELLE[fall])
	o.vorbei = false
	fall += 1
	stufe = 2 if fall < FAELLE.size() else 4


func _bilder() -> int:
	return (spiel.hd as Node).get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and (n as MeshInstance3D).mesh == NemesisPlasmaSchild._form and not n.is_queued_for_deletion()).size()


func _ziele() -> int:
	return o.ego_ziele().filter(func(t: Variant) -> bool: return (t as Order24.TechnoZiel).art == "schild").size()
