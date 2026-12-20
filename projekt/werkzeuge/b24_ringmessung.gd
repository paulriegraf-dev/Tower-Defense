extends SceneTree
## Befehl 24 – was die Ringe gegen den Technoclan bringen: Schüsse bis zum Fall (normale Truppe, Elite, Frontbrecher =
## Technogunner mit Bollwerk) und ein Pulk aus 12 Truppen (Kills je Schuss, Schaden/s). Brakk schießt mit EgoModus._schiess.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_ringmessung.gd -- satz|einzeln [Minute …]
##
## „satz“: die drei Ringsätze je Minute; „einzeln“: jeder Ring allein auf Stufe 3. Ohne Minute: 6, 11 und 16.
## Jeder Satz läuft ohne („vorher“) und mit dem späten Abschlag auf Sprung und Durchschlag (BefehlRinge).

const SAETZE := {
	"a Sprung+Durchschlag": ["abpraller", "durchschuss"],
	"b Glut+Takt": ["laser", "feuerteam"],
	"c Sprung+Glut": ["abpraller", "laser"],
}
const STUFE := {6: 6, 11: 9, 16: 10}   # Annahme: Brakks Stufe zu dieser Minute
const PULK := 12

var spiel: Node
var o: Order24
var k: Kommandant
var warte := 10
var faelle: Array = []
var fall := {}
var ziele: Array = []
var plaetze: Array[Vector2] = []
var ort := Vector2.INF
var schuesse := 0
var erster := 0
var start := 0.0
var leben_summe := 0.0
var werte := {}


func _initialize() -> void:
	seed(5)
	Nemesis.datei = "user://nemesis_ringmessung.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"karte": "3-zitadelle", "geheim_ab": 0, "herausforderer": false, "brakk_schaden": 0, "flucht_sek": 99999, "jagd_start": 99999, "sabotage_ende_fabriken": 99,
		"vorstoss": false, "vorstoss_start": 99999, "medkit_takt": 99999, "lager_neu_ab": 99999, "tore_ab": 99999, "produktion_sek": 99999}, true)
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	var args := OS.get_cmdline_user_args()
	var minuten: Array = []
	for a: String in args.slice(1):
		minuten.append(int(a))
	if minuten.is_empty():
		minuten = STUFE.keys()
	var saetze := SAETZE.duplicate()
	if args.size() > 0 and args[0] == "einzeln":
		saetze = {"ohne Ring": []}
		for ring: String in BrakkFortschritt.RINGE:
			saetze[str(BrakkFortschritt.RINGE[ring]["name"])] = [ring]
	for m: int in minuten:
		for s: String in saetze:
			for art: String in ["technogunner", "scharfschuetze", "plasmawerfer", "elite", "front", "pulk"]:
				for alt: bool in [true, false]:
					if alt or saetze[s].any(func(r: String) -> bool: return r in BefehlRinge.RINGE):
						faelle.append({"m": m, "satz": s + (" vorher" if alt else " nachher"), "ringe": saetze[s], "art": art, "alt": alt})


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
	if spiel.ego == null or o.zeit < 3.0:
		return false
	k = spiel.kommandant
	if ort == Vector2.INF:
		ort = _platz()
		for x in 4:
			for y in [0.0, -1.0, 1.0]:
				plaetze.append(ort + Vector2(3.0 + x, y) * Werte.ZELLE)
		_naechster()
		return false
	k.position = ort
	k.oben = false
	k.leben = k.max_leben
	for x: Variant in o._truppen():
		if not ziele.has(x):
			_weg(x)
	var ziel: Einheit = null
	for i in ziele.size():
		if is_instance_valid(ziele[i]) and (ziele[i] as Einheit).leben > 0.0:
			var e := ziele[i] as Einheit
			e.position = plaetze[i]
			e._punkte.clear()
			if ziel == null:
				ziel = e
	if ziel == null:
		_messwert()
		if faelle.is_empty():
			_tabelle()
			Nemesis.zuruecksetzen()
			quit(0)
			return true
		_naechster()
		return false
	if ziel != ziele[0] and erster == 0:
		erster = schuesse
	if schuesse > 400 or o.zeit - start > 120.0:
		print("RING hängt: ", fall)
		quit(1)
		return true
	if spiel.ego._takt > 0.0 or (float(spiel.ego._gesperrt[0]) > 0.0 and float(spiel.ego._gesperrt[1]) > 0.0):
		return false
	o._ziele_pflegen()
	for t: Gegner in spiel.ego_gegner():
		if (t as Order24.TechnoZiel).einheit == ziel:
			spiel.hd.kamera.global_position = spiel.ego._zu3d(k.position, 0.6)
			spiel.hd.kamera.look_at(spiel.ego._ziel_mitte(t))
			spiel.ego._schiess()
			schuesse += 1
	return false


func _naechster() -> void:
	fall = faelle.pop_front()
	seed(40)
	o.werte["daempf_ab"] = 1.0e8 if fall["alt"] else float(Order24.STANDARD["daempf_ab"])
	o.werte["daempf_voll"] = 2.0e8 if fall["alt"] else float(Order24.STANDARD["daempf_voll"])
	o.zeit = float(fall["m"]) * 60.0 + o.plan_pause
	var f := k.fortschritt
	f.stufe = int(STUFE.get(fall["m"], 10))
	f.ringe.clear()
	f.ring_stufen.clear()
	for r: String in fall["ringe"]:
		f.ringe.append(r)
		f.ring_stufen[r] = 3
	f.gewaehlt = 0
	f.wechsel_rest = 0.0
	spiel.ego._wirbel = 0.0
	spiel.ego._hitze = [0.0, 0.0]
	spiel._braende.clear()
	ziele = []
	var stufe := 3 if o.plan_zeit() >= o.wf("faehigkeit_ab") else (2 if o.plan_zeit() >= o.wf("stufe2_ab") else 1)
	var arten: Array = [fall["art"]]
	match fall["art"]:
		"elite":
			arten = ["scharfschuetze"]
		"front":
			arten = ["technogunner"]
		"pulk":
			arten = []
			for i in PULK:
				arten.append(["technogunner", "scharfschuetze", "plasmawerfer"][i % 3])
	leben_summe = 0.0
	for typ: String in arten:
		var elite: bool = fall["art"] == "elite"
		var kann := Order24.faehigkeiten_stufe3(typ).filter(func(x: String) -> bool: return (x == "bollwerk") == (fall["art"] == "front"))
		var e := o._neue_truppe(typ, o.karte.zelle_bei(plaetze[ziele.size()]), 4 if elite else stufe, str(kann[0]) if stufe == 3 and not elite and not kann.is_empty() else "")
		if elite:
			e.max_leben *= Werte.ELITE_WELLE_LEBEN
		e.leben = e.max_leben
		leben_summe += e.max_leben
		ziele.append(e)
	schuesse = 0
	erster = 0
	start = o.zeit


func _messwert() -> void:
	var schl := "%d|%s" % [fall["m"], fall["satz"]]
	if not werte.has(schl):
		werte[schl] = {"normal": []}
	var w: Dictionary = werte[schl]
	match fall["art"]:
		"elite", "front":
			w[fall["art"]] = schuesse
		"pulk":
			w["pulk"] = schuesse
			w["erster"] = erster
			w["dps"] = leben_summe / maxf(0.1, o.zeit - start)
		_:
			(w["normal"] as Array).append("%d (%.0f)" % [schuesse, leben_summe])


func _tabelle() -> void:
	print("RING Min | Satz | Techno/Scharf/Plasma: Schüsse (Leben) | Elite | Frontbrecher (erst ab 12:30) | Pulk: erster fällt nach | Kills je Schuss | Schaden/s")
	for schl: String in werte:
		var w: Dictionary = werte[schl]
		print("RING %s | %s | %s | %d | %d | %d | %.2f | %.0f" % [schl.get_slice("|", 0), schl.get_slice("|", 1), " / ".join(w["normal"]), w["elite"], w["front"], w["erster"], float(PULK) / float(w["pulk"]), w["dps"]])
	print("RING FERTIG nach %.0f s" % (Time.get_ticks_msec() / 1000.0))


func _weg(e: Variant) -> void:
	if is_instance_valid(e):
		spiel.einheiten.erase(e)
		(e as Node).queue_free()


## Feld mit dem kürzesten Aufräumen: links Brakk, rechts davon Platz für den Pulk, weit weg vom Schild. Was dort steht, weicht.
func _platz() -> Vector2:
	var bestes := Vector2i.ZERO
	var wenig := 999
	for y in range(3, Werte.ZEILEN - 3):
		for x in range(Werte.ZONE_SPALTEN, Werte.SPALTEN - 8):
			if o.karte.mitte(Vector2i(x, y)).distance_to(o.schild_mitten[0]) <= 6.0 * Werte.ZELLE:
				continue
			var voll := 0
			for dy in range(-1, 2):
				for dx in 8:
					voll += 0 if o.karte.ist_frei(Vector2i(x + dx, y + dy)) else 1
			if voll < wenig:
				wenig = voll
				bestes = Vector2i(x, y)
	for dy in range(-1, 2):
		for dx in 8:
			var z := bestes + Vector2i(dx, dy)
			if o.karte.feld.has(z):
				spiel.fabriken.erase(z)
				o.karte.entferne(z)
			if o.karte.gelaende.has(z):
				o.karte.setze_gelaende(z, "")
	print("RING Platz %s, %d Felder geräumt" % [str(bestes), wenig])
	return o.karte.mitte(bestes)
