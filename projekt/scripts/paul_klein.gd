class_name PaulKlein
extends RefCounted
## Pauls kleine Zauber (ein Element) und die neuen mittleren (Teil von PaulZauber), Werte in Werte.PAUL_EGO:
##   Q  Münzfächer   – Kegel aus „muenzen“ Münzen von der Hand (je „schaden“ × Münzschaden).
##   X  Würfelwurf   – ein Würfel fliegt die Linie entlang und trifft jeden Gegner darauf einmal; die gewürfelte
##                     Augenzahl gibt allen denselben Zustand: 1 Frost, 2 Betäubung, 3 Markierung, 4 Rückstoß,
##                     5 doppelter Schaden, 6 ein Jeton je Treffer.
##   V  Doppelgänger – setzt eine Silhouette ans Ziel (bis „sil_max“ stehen zugleich).
##   QQ Geldwirbel   – lädt „cast“ s vor Paul und fährt dann die Linie entlang: Schaden, hebt hoch (betäubt
##                     „hoch_sek“ s) und schiebt „stoss“ Felder weiter (wie ein Wirbelsturm).
##   QX Schnellfeuer – Münzwurf ×„faktor“ so schnell, „sek“ Sekunden lang.

const WUERFEL := Color("b070e0")
const AUGEN := ["", "Frost", "Betäubt", "Markiert", "Rückstoß", "Doppelt", "Jeton"]

var z: PaulZauber
var kit: EgoPaul
var ego: EgoModus
var wuerfel: Array = []           # {p, r, rest, auge, staerke, schon: {Gegner: true}, illusion}
var wirbel: Array = []            # {phase, t, p, r, rest, staerke, schon, knoten: Array[Sprite3D], illusion}
var schnell_rest := 0.0
var letzte_augen := 0             # Prüfung


func _init(p_z: PaulZauber) -> void:
	z = p_z
	kit = p_z.kit
	ego = p_z.ego


func w(schluessel: String) -> Dictionary:
	return Werte.PAUL_EGO[schluessel]


func wirke(o: Dictionary) -> void:
	match str(o["spell"]):
		"muenzfaecher":
			_faecher(o)
		"wuerfelwurf":
			_wuerfel(o)
		"doppelgaenger":
			_doppelgaenger(o)
		"geldwirbel":
			_wirbel(o)
		"schnellfeuer":
			_schnellfeuer(o)


## Faktor auf den Wurftakt (Schnellfeuer).
func tempo_faktor() -> float:
	return float(w("schnellfeuer")["faktor"]) if schnell_rest > 0.0 else 1.0


func weiter(dt: float) -> void:
	schnell_rest = maxf(0.0, schnell_rest - dt)
	_wuerfel_weiter(dt)
	_wirbel_weiter(dt)


# ------------------------------------------------------------------ Münzfächer

func _faecher(o: Dictionary) -> void:
	var d := w("muenzfaecher")
	var n := int(d["muenzen"])
	var von := kit.hand3d() if o["sil"] == null else (o["sil"] as PaulSilhouette).position + Vector3(0, 0.7, 0)
	var r2: Vector2 = o["r"]
	var winkel := deg_to_rad(float(d["winkel"]))
	for i in n:
		var a := -winkel / 2.0 + winkel * float(i) / float(maxi(1, n - 1))
		var r := r2.rotated(a)
		kit.muenze_los(von, Vector3(r.x, 0.0, r.y), float(d["schaden"]) * float(o["staerke"]), float(d["weite"]), "muenzfaecher", bool(o["illusion"]))
	ego.fx._einschlag(von, PaulZauber.GOLD, 1.0)
	z.fx.spiele("kegel", Vector3(von.x, von.y - 0.55, von.z), float(d["weite"]) / 2.3 * 0.75, Color(1, 1, 1, 0.8), 0.6, r2)
	ego._kick += 0.03
	kit.klang("paul_muenzen", "brakk-schuss-a", -3.0)


# ------------------------------------------------------------------ Würfelwurf

func _wuerfel(o: Dictionary) -> void:
	var d := w("wuerfelwurf")
	var auge := z.rng.randi_range(1, 6)
	letzte_augen = auge
	var von: Vector2 = o["von"]
	var r: Vector2 = o["r"]
	var bis := kit.boden_bis(von, von + r * float(d["weite"]) * kit.trank_faktor("weite") * Werte.ZELLE)
	var b := {"p": von, "r": r, "rest": von.distance_to(bis), "auge": auge, "staerke": float(o["staerke"]),
		"schon": {}, "illusion": bool(o["illusion"])}
	wuerfel.append(b)
	z.fx.spiele("linie", ego._zu3d(von, 0.08), 1.6, Color(1, 1, 1, 0.9), von.distance_to(bis) / (float(d["tempo"]) * Werte.ZELLE) + 0.15,
		r, func() -> Vector3: return ego._zu3d(b["p"], 0.08))
	var a3 := ego._zu3d(von, 0.5)
	ego.fx.kugel(a3, ego._zu3d(bis, 0.5), WUERFEL, false, Color.WHITE, float(d["tempo"]), 0.25, 2.2)
	z.texte.append({"p3": ego._zu3d(bis, 1.2), "text": "%d · %s" % [auge, tr(AUGEN[auge])], "farbe": WUERFEL.lightened(0.3), "t": 0.0})
	kit.klang("paul_muenzen", "hit-thud", -8.0)


func _wuerfel_weiter(dt: float) -> void:
	var d := w("wuerfelwurf")
	var noch: Array = []
	for b: Dictionary in wuerfel:
		var s := minf(float(b["rest"]), float(d["tempo"]) * Werte.ZELLE * dt)
		b["rest"] = float(b["rest"]) - s
		b["p"] = (b["p"] as Vector2) + (b["r"] as Vector2) * s
		var p: Vector2 = b["p"]
		for g: Gegner in ego.spiel.ego_gegner().duplicate():
			if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or (b["schon"] as Dictionary).has(g):
				continue
			if g.position.distance_to(p) > float(d["breite"]) * Werte.ZELLE:
				continue
			(b["schon"] as Dictionary)[g] = true
			_wuerfel_treffer(g, b)
		if float(b["rest"]) > 0.5:
			noch.append(b)
	wuerfel = noch


func _wuerfel_treffer(g: Gegner, b: Dictionary) -> void:
	var d := w("wuerfelwurf")
	var auge := int(b["auge"])
	var schaden := float(d["schaden"]) * float(b["staerke"]) * (2.0 if auge == 5 else 1.0)
	match auge:
		1:
			g.frost_tempo = minf(g.frost_tempo, float(d["frost"])) if g.gefroren > 0.0 else float(d["frost"])
			g.gefroren = maxf(g.gefroren, float(d["sek"]))
		2:
			g.betaeubt = maxf(g.betaeubt, float(d["betaeubt"]))
		3:
			kit.markiere(g, float(d["mark_sek"]))
		4:
			if not BrakkFortschritt.gross(g):
				kit.presse(g, g.position - (b["r"] as Vector2), float(d["rueck"]) * Werte.ZELLE)
		6:
			kit.jeton(1)
	kit.illusion = bool(b["illusion"])
	kit.trifft(g, schaden, "wuerfelwurf")
	kit.illusion = false
	if is_instance_valid(g):
		ego._funke(ego._zu3d(g.position, 0.5), 0.1, WUERFEL)


# ------------------------------------------------------------------ Doppelgänger

func _doppelgaenger(o: Dictionary) -> void:
	var d := w("doppelgaenger")
	var p := kit.platz_bei(o["ziel"])
	if p.x == INF:
		p = ego._fuss2d()
	var wo := ego._zu3d(p, 0.0)
	kit.silhouette_setzen(wo, float(d["sek"]))
	ego.fx.strahl(ego._fuss3d() + Vector3(0, 0.6, 0), wo + Vector3(0, 0.6, 0), PaulSilhouette.FARBE, 0.05, 0.25)
	ego.fx._einschlag(wo + Vector3(0, 0.5, 0), PaulSilhouette.FARBE, 1.3)
	kit.zaehle("doppelgaenger")
	kit.klang("paul_glitzer", "ui-klick", -6.0)


# ------------------------------------------------------------------ Geldwirbel

func _wirbel(o: Dictionary) -> void:
	var knoten: Array[Sprite3D] = []
	for i in 8:
		var k := kit.muenz_bild()
		ego.hd.add_child(k)
		knoten.append(k)
	wirbel.append({"phase": "laedt", "t": 0.0, "p": ego._fuss2d(), "r": o["r"], "rest": 0.0, "staerke": float(o["staerke"]),
		"schon": {}, "knoten": knoten, "illusion": bool(o["illusion"]), "sil": o["sil"]})
	kit.klang("paul_muenzregen", "gold_zaehlen", -10.0)


func _wirbel_weiter(dt: float) -> void:
	var d := w("geldwirbel")
	var noch: Array = []
	for wb: Dictionary in wirbel:
		wb["t"] = float(wb["t"]) + dt
		var t := float(wb["t"])
		var gross := 1.0
		if str(wb["phase"]) == "laedt":
			var sil: Variant = wb["sil"]
			var fuss: Vector2 = (sil as PaulSilhouette).fuss2d if sil != null and is_instance_valid(sil) else ego._fuss2d()
			wb["r"] = kit.ziel_richtung2d() if sil == null else wb["r"]
			wb["p"] = fuss + (wb["r"] as Vector2) * 0.7 * Werte.ZELLE   # wächst vor Paul
			gross = clampf(t / float(d["cast"]), 0.25, 1.0)
			if t >= float(d["cast"]):
				wb["phase"] = "faehrt"
				var von: Vector2 = wb["p"]
				wb["rest"] = von.distance_to(kit.boden_bis(von, von + (wb["r"] as Vector2) * float(d["weite"]) * kit.trank_faktor("weite") * Werte.ZELLE))
				ego._trauma = minf(1.0, ego._trauma + 0.15)
				wb["fx"] = z.fx.spiele("wirbel", ego._zu3d(wb["p"], 0.0), 0.75, Color(1, 1, 1, 0.85), 30.0, Vector2.ZERO,
					func() -> Vector3: return ego._zu3d(wb["p"], 0.0))
				kit.klang("paul_muenzen", "hit-boom", -10.0)
		else:
			var s := minf(float(wb["rest"]), float(d["tempo"]) * Werte.ZELLE * dt)
			wb["rest"] = float(wb["rest"]) - s
			wb["p"] = (wb["p"] as Vector2) + (wb["r"] as Vector2) * s
			_wirbel_trifft(wb)
		_wirbel_bild(wb, gross)
		if str(wb["phase"]) == "faehrt" and float(wb["rest"]) <= 0.5:
			for k: Sprite3D in wb["knoten"]:
				if is_instance_valid(k):
					k.queue_free()
			ego.fx._einschlag(ego._zu3d(wb["p"], 0.5), PaulZauber.GOLD, 1.4)
			z.fx.stopp(wb.get("fx", {}))
			continue
		noch.append(wb)
	wirbel = noch


## Münzen kreisen als Trichter: unten eng, oben weit.
func _wirbel_bild(wb: Dictionary, gross: float) -> void:
	var p3 := ego._zu3d(wb["p"], 0.0)
	var t := float(wb["t"])
	var knoten: Array = wb["knoten"]
	for i in knoten.size():
		var k: Sprite3D = knoten[i]
		if not is_instance_valid(k):
			continue
		var h := (0.15 + 1.1 * float(i) / knoten.size()) * gross
		var rr := (0.12 + 0.35 * float(i) / knoten.size()) * gross
		var a := t * 9.0 + float(i) * 2.4
		k.position = p3 + Vector3(cos(a) * rr, h, sin(a) * rr)
		k.frame = int(t * 12.0 + i) % 4
	if Engine.get_process_frames() % 3 == 0:
		ego.fx.strahl(p3 + Vector3(0, 0.05, 0), p3 + Vector3(0, 1.2 * gross, 0), Color(PaulZauber.GOLD, 0.35), 0.18 * gross, 0.1)


func _wirbel_trifft(wb: Dictionary) -> void:
	var d := w("geldwirbel")
	var p: Vector2 = wb["p"]
	kit.illusion = bool(wb["illusion"])
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or (wb["schon"] as Dictionary).has(g):
			continue
		if g.position.distance_to(p) > float(d["breite"]) * Werte.ZELLE:
			continue
		(wb["schon"] as Dictionary)[g] = true
		kit.trifft(g, float(d["schaden"]) * float(wb["staerke"]), "geldwirbel")
		if not is_instance_valid(g) or g._tot:
			continue
		g.betaeubt = maxf(g.betaeubt, float(d["hoch_sek"]))   # hochgehoben: tut nichts, bis er landet
		if not BrakkFortschritt.gross(g):
			kit.presse(g, g.position - (wb["r"] as Vector2), float(d["stoss"]) * Werte.ZELLE)
		ego.fx._einschlag(ego._zu3d(g.position, 0.9), PaulZauber.GOLD, 0.9)
	kit.illusion = false


# ------------------------------------------------------------------ Schnellfeuer

func _schnellfeuer(_o: Dictionary) -> void:
	schnell_rest = float(w("schnellfeuer")["sek"])
	var fuss := ego._fuss3d()
	for i in 8:
		var a := TAU * i / 8.0
		ego.fx.strahl(fuss + Vector3(0, 0.1, 0), fuss + Vector3(cos(a) * 0.5, 0.9, sin(a) * 0.5), PaulZauber.GOLD, 0.04, 0.3)
	z.texte.append({"p3": fuss + Vector3(0, 1.6, 0), "text": tr("Schnellfeuer!"), "farbe": PaulZauber.GOLD, "t": 0.0})
	z.fx.spiele("aura", fuss, 1.5, Color(1, 1, 1, 0.45), schnell_rest, Vector2.ZERO, func() -> Vector3: return ego._fuss3d())
	kit.klang("paul_kasse", "ui-klick", -4.0)


func beenden() -> void:
	for wb: Dictionary in wirbel:
		for k: Sprite3D in wb["knoten"]:
			if is_instance_valid(k):
				k.queue_free()
	wirbel.clear()
	wuerfel.clear()
	schnell_rest = 0.0
