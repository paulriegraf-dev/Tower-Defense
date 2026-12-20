extends SceneTree
## Befehl 24, Überläufer – wie stark sind die Myriaden bei Minute 16?
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_myriadenmessung.gd -- duell|halten [alt] [Anzahl]
##
## „duell“: eine Myriaden-Welle gegen eine gleich teure Technoclan-Welle am ersten Checkpoint. Gleich teuer heißt hier:
## je Technoclan-Truppe der Stufe 3 eine Ladung einer Myriaden-Fabrik (myr_wert = 60). `Anzahl` Duelle je Mischung.
## „halten“: zehn Fabriken ohne Ringfeld, Brakk weit weg – wie viele Jagdwellen übersteht das Myriaden-HQ?
## „alt“: ohne Wachstum und Aufschläge (Grundwerte der Myriaden, HQ ohne Zuschlag für die Fabriken).

const TRUPPEN := 10
const MISCHUNGEN := {
	"Hunde": ["hund"],
	"Sphären und Schilde": ["sphaere", "sphaere", "sphaere", "schild"],
	"gemischt": ["hund", "hund", "sphaere", "schild", "hund", "sphaere", "sani"],
}
const HALTEN_SEK := 240.0

var spiel: Node
var o: Order24
var k: Kommandant
var warte := 10
var alt := false
var art := "duell"
var duelle: Array = []
var lauf := {}
var siege := {}
var start := -1.0
var wellen_start := 0
var erste_einnahme := -1.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	art = args[0] if args.size() > 0 else "duell"
	alt = args.has("alt")
	var je := int(args[-1]) if args.size() > 1 and args[-1].is_valid_int() else 8
	for m: String in MISCHUNGEN:
		for i in je:
			duelle.append({"name": m, "nr": i})
	seed(7)
	Nemesis.datei = "user://nemesis_myriaden.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"geheim_ab": 2, "herausforderer": false, "brakk_schaden": 0, "flucht_sek": 0, "elite_ab": 0, "elite_takt": 99999, "elite_jede": 0,
		"ueberleben_sek": 0, "lager_neu_ab": 99999, "tore_ab": 99999, "medkit_takt": 99999}, true)
	if art == "duell":
		r.merge({"welle_takt": 99999, "welle_takt_min": 99999, "jagd_anteil": 0, "produktion_sek": 99999, "myr_takt": 99999}, true)
	if alt:
		r.merge({"myr_fabrik_leben_mal": 1.0, "myr_leben_mal": 1.0 / 1.96, "myr_schaden_mal": 1.0 / 1.46}, true)   # hebt das Wachstum bei Minute 16 auf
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
	k.leben = k.max_leben
	k.position = o.karte.mitte(Vector2i(Werte.SPALTEN - 2, 1 if o.karte.checkpoints[0].y > Werte.ZEILEN / 2 else Werte.ZEILEN - 2))
	if not o.geheim:
		return false
	if start < 0.0:
		start = o.zeit
		var m := BefehlGegenangriff.wachstum(o, 960.0)
		print("MYR Wachstum bei Minute 16: Leben × %.2f, Schaden × %.2f" % [m["leben"], m["schaden"]])
		o.zeit = 960.0 + o.plan_pause
		start = o.zeit
		if art == "halten":
			_fabriken()
			o._naechste_welle = o.zeit + 20.0   # erst ein Wellenzyklus der Myriaden, dann greift der Technoclan an
			wellen_start = o.wellen
		else:
			_duell_start()
		return false
	return _halten() if art == "halten" else _duell()


# ------------------------------------------------------------------ Duell

func _duell_start() -> void:
	lauf = duelle.pop_front()
	seed(100 + int(lauf["nr"]))
	for e: Variant in spiel.einheiten.duplicate():
		if e != k:
			_weg(e)
	for g: Variant in spiel.gegner.duplicate():
		if g != o.brakk_ziel:
			spiel.gegner.erase(g)
			(g as Node).queue_free()
	for i in o.karte.cp_feind.size():
		o.karte.cp_feind[i] = false
	var cp: Vector2i = o.karte.checkpoints[0]
	var felder: Array[Vector2i] = []
	for y in range(-3, 4):
		for x in range(-1, 4):
			var z := cp + Vector2i(x, y)
			if o.karte.in_karte(z) and o.karte.ist_begehbar(z) and o.karte.ist_frei(z):
				felder.append(z)
	felder.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(cp) < b.distance_squared_to(cp))
	lauf["tc"] = []
	for i in TRUPPEN:
		var typ: String = ["technogunner", "scharfschuetze", "plasmawerfer"][i % 3]
		var e := o._neue_truppe(typ, felder[i % felder.size()], 3, str(Order24.faehigkeiten_stufe3(typ).pick_random()))
		e.position = o.karte.mitte(felder[i % felder.size()])
		o.alarm[e.get_instance_id()] = {"ziel": cp, "bis": o.zeit + 999.0}
		(lauf["tc"] as Array).append(e)
	lauf["myr"] = []
	var guthaben := TRUPPEN * o.wf("myr_wert")
	var typen: Array = MISCHUNGEN[lauf["name"]]
	var n := 0
	while guthaben >= Phantom.preis(typen[n % typen.size()]):
		var typ: String = typen[n % typen.size()]
		guthaben -= Phantom.preis(typ)
		var g: Gegner = spiel._neuer_gegner(typ, Werte.ANGRIFFS_ZELLE, 0)
		o.ueberlaeufer.gegenangriff.neu(g)
		(lauf["myr"] as Array).append(g)
		n += 1
	lauf["ab"] = o.zeit
	lauf["n"] = n
	o.ueberlaeufer.gegenangriff.aufbruch()


func _duell() -> bool:
	for e: Variant in spiel.einheiten.duplicate():
		if e != k and not (lauf["tc"] as Array).has(e):
			_weg(e)
	var tc := (lauf["tc"] as Array).filter(func(e: Variant) -> bool: return is_instance_valid(e) and (e as Einheit).leben > 0.0).size()
	var myr := (lauf["myr"] as Array).filter(BefehlGegenangriff._lebt).size()
	var sek: float = o.zeit - float(lauf["ab"])
	if tc > 0 and myr > 0 and sek < 120.0:
		return false
	var name := str(lauf["name"])
	if not siege.has(name):
		siege[name] = [0, 0, ""]
	siege[name][1] += 1
	siege[name][0] += 1 if myr > tc else 0   # nach 120 s zählt, von wem mehr stehen
	siege[name][2] += " %d:%d" % [myr, tc]
	if not duelle.is_empty():
		_duell_start()
		return false
	for m: String in siege:
		print("MYR Duell%s | %s | %d von %d gewonnen | übrig Myriaden:Technoclan%s" % [" ALT" if alt else "", m, siege[m][0], siege[m][1], siege[m][2]])
	return _fertig()


# ------------------------------------------------------------------ Halten

func _fabriken() -> void:
	spiel.budget = 100000
	var gebaut := 0
	for x in Werte.ZONE_SPALTEN:
		for y in Werte.ZEILEN:
			var z := Vector2i(x, y)
			if gebaut < 10 and z.distance_to(Werte.ANGRIFFS_ZELLE) <= 5.0 and o.myr_bauen("", z, o.karte.mitte(z)) == "":
				gebaut += 1
	print("MYR %d Fabriken gebaut" % gebaut)
	o.ueberlaeufer._myr_uhr = o.wf("myr_takt") - 1.0


func _halten() -> bool:
	if o.vorstoss_anteil > 0.0 and erste_einnahme < 0.0:
		erste_einnahme = o.zeit - start
	var sek := o.zeit - start
	if not o.ueberlaeufer.myr_hq_besetzt and sek < HALTEN_SEK:
		return false
	print("MYR Halten%s | %s nach %.0f s | %d Jagdwellen | erste Einnahme nach %.0f s, Ring zuletzt %d %% | Checkpoints %s | Gegenangriffe %d" % [" ALT" if alt else "",
		"HQ gefallen" if o.ueberlaeufer.myr_hq_besetzt else "HQ steht", sek, o.wellen - wellen_start, erste_einnahme, roundi(100.0 * o.vorstoss_anteil), str(o.karte.cp_feind), o.ueberlaeufer.gegenangriff.wellen])
	return _fertig()


func _fertig() -> bool:
	print("MYR FERTIG nach %.0f s" % (Time.get_ticks_msec() / 1000.0))
	Nemesis.zuruecksetzen()
	quit(0)
	return true


func _weg(e: Variant) -> void:
	if is_instance_valid(e) and (e as Einheit).leben > 0.0:
		(e as Einheit).nimm_schaden(1.0e9)   # fallen lassen, damit auch Stellungen ihre Besatzung austragen
	spiel.einheiten.erase(e)
