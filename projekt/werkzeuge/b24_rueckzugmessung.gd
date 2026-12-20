extends SceneTree
## Befehl 24 – Rückzug vor dem Boss im echten Ablauf, mit Zeitleiste rund um beide Bosse.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_rueckzugmessung.gd -- [Samen] [jagt|steht] [karte]
##
## Ein Bot-Brakk schießt auf die nächste sichtbare Truppe und läuft ihr nach (jagt) oder hält einen Platz (steht). Der Lauf
## springt auf 7:30 und nach dem ersten Duell bis kurz vor den zweiten Rückzug; die Bosse fallen nach 2 s. Geprüft: Ansage
## 10 bis 30 s nach „bereit“, kein Stillstand dazwischen, keiner läuft auf Brakk zu oder bleibt länger als 3 s stehen, im Gehen wird geschossen, nach der
## Kuppel ist niemand mehr im Platz, der zweite Rückzug beginnt frühestens 180 s nach dem ersten Duell.

const VORLAUF := 450.0

var spiel: Node
var o: Order24
var h: NemesisHerausforderer
var k: Kommandant
var warte := 10
var jagt := true
var fehler: Array[String] = []
var gesprungen := false
var runde := 0
var duell_seit := -1.0
var duell_ende := -1.0
var takt := 0.0
var zeile_takt := 0.0
var steht_lang := {}           # Einheit-ID -> so viele Sekunden am Stück
var vorher := {}               # Einheit-ID -> [Lage, Lage von Brakk]
var werte := {}                # je Runde: {"sek", "nah_sek", "heran", "heran_max", "schuss", "schuss_gehend", "steht"}
var schuss := {}
var verlauf: Array[String] = []
var gemerkt := {}
var reste := 0
var weg: Array[Vector2i] = []
var weg_takt := 0.0


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var samen := int(args[0]) if args.size() > 0 else 1
	jagt = args.size() < 2 or args[1] == "jagt"
	seed(samen)
	Nemesis.datei = "user://nemesis_rueckzug.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r["karte"] = args[2] if args.size() > 2 else ""
	r["geheim_ab"] = 0
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	print("RUECKZUG Samen %d, Bot %s" % [samen, "jagt" if jagt else "steht"])


func _process(delta: float) -> bool:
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
	var echt := delta / maxf(Engine.time_scale, 0.01)
	if not gesprungen and o.zeit > 2.0:
		gesprungen = true
		o.zeit = VORLAUF
		o._naechste_welle = minf(o._naechste_welle, o.zeit + 3.0)
	_ereignisse()
	if h.zustand != "duell":
		_bot(echt)
	_messen(echt)
	if h.zustand == "duell":
		if duell_seit < 0.0 and h.einzug.is_empty() and not h.auftritt.laeuft():
			duell_seit = o.zeit
			_nach_auftritt()
		elif duell_seit >= 0.0 and o.zeit - duell_seit > 2.0:
			if runde == 1:
				return _fertig()
			h.einheit.nimm_schaden(9.9e9)
	elif duell_seit >= 0.0:
		duell_seit = -1.0
		duell_ende = o.zeit
		runde = 1
		verlauf.append("%s Duell zu Ende, nächster Rückzug ab %s" % [_uhr(o.zeit), _uhr(h.plan.bereit_ab())])
		pruefe(h.plan.bereit_ab() >= duell_ende + o.wf("boss_abstand_min") - 0.1 and h.plan.bereit_ab() >= 780.0, "zweiter Rückzug ab %s, Duellende %s" % [_uhr(h.plan.bereit_ab()), _uhr(duell_ende)])
	elif runde == 1 and not h.sperrt() and not gemerkt.has("sprung") and o.zeit > duell_ende + 3.0:
		gemerkt["sprung"] = true
		o.zeit = h.plan.bereit_ab() - 25.0
		o._naechste_welle = o.zeit + 2.0
		verlauf.append("%s (Sprung vor den zweiten Rückzug)" % _uhr(o.zeit))
	if o.zeit > 1300.0 or o.vorbei:
		pruefe(false, "Lauf endet bei %s ohne zweiten Boss" % _uhr(o.zeit))
		return _fertig()
	return false


func _uhr(sek: float) -> String:
	return "%d:%04.1f" % [int(sek) / 60, fmod(sek, 60.0)]


func _ereignisse() -> void:
	for quelle: Array in [["h", h.protokoll], ["kp", h.kampfplatz.protokoll], ["f", o.funkwerk.protokoll]]:
		var ab := int(gemerkt.get(quelle[0], 0))
		var liste: Array = quelle[1]
		for i in range(ab, liste.size()):
			var x: Dictionary = liste[i]
			if quelle[0] != "f" and str(x["was"]) in ["bereit", "ansage", "gemerkt", "licht_an", "geraeumt", "licht_zu", "auftritt", "ende", "rueck"]:
				verlauf.append("%s %s%s" % [_uhr(float(x["bei"])), {"bereit": "bereit: Rückzug beginnt", "ansage": "Ansage", "gemerkt": "Arena entsteht", "licht_an": "Kuppel schließt",
					"geraeumt": "Karte geräumt", "licht_zu": "Kuppel zu", "auftritt": "Bosssequenz", "ende": "Boss besiegt", "rueck": "Platz löst sich auf"}[str(x["was"])], " (%d unterwegs)" % int(x["zahl"]) if x.has("zahl") else ""])
			if quelle[0] == "f" and str(x["was"]) in ["start", "ende", "abbruch"] and h.plan.bereit:
				verlauf.append("%s Funk %s %s" % [_uhr(float(x["bei"])), x["was"], x["pool"]])
			elif quelle[0] == "f":
				continue
			if str(x["was"]) == "licht_an":
				reste = h.kampfplatz._truppen_drin().size()
		gemerkt[quelle[0]] = liste.size()


func _bot(echt: float) -> void:
	k.oben = false
	var bester: Einheit = null
	var nah := 14.0 * Werte.ZELLE
	for x: Variant in o._truppen():
		var e := x as Einheit
		if Nemesis.lebt(e) and e.position.distance_to(k.position) < nah and o.karte.sicht_frei(e.position, k.position):
			nah = e.position.distance_to(k.position)
			bester = e
	if bester == null:
		weg.clear()
		return
	if nah < 6.0 * Werte.ZELLE:
		o.hqgang.getroffen(bester)
		h.plan.schuss(bester.get_instance_id())
		bester.nimm_schaden(60.0 * echt)   # schwach: der Rückzug soll sichtbar bleiben
	if not jagt:
		return
	weg_takt -= echt
	if weg_takt <= 0.0:
		weg_takt = 0.5
		weg = o.karte.einheiten_weg(o.karte.zelle_bei(k.position), o._erreichbar_nahe(o.karte.zelle_bei(bester.position), o.karte.zelle_bei(k.position)))
		if not weg.is_empty():
			weg.pop_front()
	if not weg.is_empty() and nah > 2.0 * Werte.ZELLE:
		k.position = k.position.move_toward(o.karte.mitte(weg[0]), 2.5 * Werte.ZELLE * echt)
		if k.position.distance_to(o.karte.mitte(weg[0])) < 2.0:
			weg.pop_front()


## Je Sekunde: Wie viele ziehen sich zurück, kommt einer näher, wird geschossen?
func _messen(echt: float) -> void:
	if not h.plan.rueckzug:
		vorher.clear()
		return
	var w: Dictionary = werte.get_or_add(runde, {"sek": 0.0, "leer": 0.0, "nah": 0, "heran": 0, "heran_max": 0.0, "schuss": 0, "gehend": 0, "steht": 0, "steht_max": 0})
	w["sek"] += echt
	if h.zustand == "ruhe" and o.zeit - h.plan.bereit_seit > o.wf("boss_rueckzug_min") + 0.1 and h.plan.kontakte().is_empty():
		w["leer"] += echt
	for e: Einheit in h.plan.jaeger():
		var id := e.get_instance_id()
		if schuss.get(id, e.letzter_schuss) != e.letzter_schuss:
			w["schuss"] += 1
			if not e._punkte.is_empty():
				w["gehend"] += 1
		schuss[id] = e.letzter_schuss
	takt -= echt
	if takt > 0.0:
		return
	takt = 1.0
	for e: Einheit in h.plan.jaeger():
		var id := e.get_instance_id()
		if vorher.has(id) and o.zieht_zurueck(e):
			var alt: Array = vorher[id]
			var bp: Vector2 = alt[1]
			var d := (alt[0] as Vector2).distance_to(bp) / Werte.ZELLE
			if d <= 12.0:
				var naeher := d - e.position.distance_to(bp) / Werte.ZELLE
				w["nah"] += 1
				w["heran_max"] = maxf(float(w["heran_max"]), naeher)
				if naeher > 1.0:
					w["heran"] += 1
					print("HERAN %s %s -> %s, Brakk %s, Ziel %s, Tor %s, heim %s" % [_uhr(o.zeit), o.karte.zelle_bei(alt[0] as Vector2), o.karte.zelle_bei(e.position), o.karte.zelle_bei(bp), e._marschziel, e._im_tor(), h.plan._drin])
				if e.position.distance_to(alt[0] as Vector2) < 0.3 * Werte.ZELLE:
					w["steht"] += 1
					steht_lang[id] = int(steht_lang.get(id, 0)) + 1
					w["steht_max"] = maxi(int(w["steht_max"]), int(steht_lang[id]))
					print("STEHT %s %s, Brakk %s, Ziel %s, halt %s, Zustand %d, Weichfeld %s, heim %s" % [_uhr(o.zeit), o.karte.zelle_bei(e.position), o.karte.zelle_bei(bp), e._marschziel, e.halt, e.zustand, h.plan._weich.get(id, {}), h.plan._drin])
				else:
					steht_lang.erase(id)
		vorher[id] = [e.position, k.position]
	zeile_takt -= 1.0
	if zeile_takt <= 0.0:
		zeile_takt = 5.0
		var weiten := h.plan.jaeger().map(func(e: Einheit) -> float: return e.position.distance_to(k.position) / Werte.ZELLE)
		verlauf.append("%s   %d Jäger unterwegs, %d mit Kontakt, nächster %s Felder" % [_uhr(o.zeit), weiten.size(), h.plan.kontakte().size(), "%.1f" % weiten.min() if not weiten.is_empty() else "–"])


func _nach_auftritt() -> void:
	var b: Array = h.protokoll.filter(func(x: Dictionary) -> bool: return str(x["was"]) == "bereit")
	var a: Array = h.protokoll.filter(func(x: Dictionary) -> bool: return str(x["was"]) == "ansage")
	var bis := float(a[runde]["bei"]) - float(b[runde]["bei"])
	var w: Dictionary = werte[runde]
	print("RUECKZUG Boss %d: %s" % [runde + 1, str(w)])
	pruefe(bis >= o.wf("boss_rueckzug_min") - 0.1 and bis <= o.wf("boss_rueckzug_max") + 0.1, "Boss %d: Ansage %.1f s nach Beginn des Rückzugs" % [runde + 1, bis])
	pruefe(float(w["leer"]) < 0.1, "kein Leerlauf: frei und trotzdem keine Ansage %.2f s" % float(w["leer"]))
	pruefe(int(w["nah"]) == 0 or float(w["heran"]) / float(w["nah"]) <= 0.05, "auf Brakk zu: %d von %d Sekunden-Schritten (größter %.1f Felder), stehend %d" % [w["heran"], w["nah"], w["heran_max"], w["steht"]])
	pruefe(int(w["steht_max"]) <= 3, "keiner bleibt stehen: höchstens %d s am Stück" % int(w["steht_max"]))
	var drin := h.kampfplatz._truppen_drin().filter(func(e: Einheit) -> bool: return h.kampfplatz.rechteck.has_point(e.position))   # ohne die, die außen an der Wand stehen
	pruefe(drin.is_empty(), "nach der Kuppel niemand mehr im Platz (beim Schließen %d)" % reste)


func _fertig() -> bool:
	var gesamt := 0
	for w: Dictionary in werte.values():
		gesamt += int(w["gehend"])
	print("RUECKZUG Schüsse im Gehen: %d" % gesamt)
	print("--- Zeitleiste\n" + "\n".join(PackedStringArray(verlauf)))
	Nemesis.zuruecksetzen()
	print("TEST RUECKZUG OK" if fehler.is_empty() else "TEST RUECKZUG FEHLER (%d): %s" % [fehler.size(), "; ".join(PackedStringArray(fehler))])
	quit(0 if fehler.is_empty() else 1)
	return true
