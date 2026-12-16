class_name PaulMisch
extends RefCounted
## Pauls Mischzauber (Teil von PaulZauber), Werte in Werte.PAUL_EGO:
##   QV  Falschgeld  – erscheint ohne Flug als Hologramm am Ziel und bleibt als Münzhaufen liegen: ein Köder
##                     (PaulKoeder), auf den die Gegner in Reichweite schießen; platzt nach „liegt“ s oder „leben“
##                     Schaden. Auf die Silhouette gezielt wird sie selbst der Köder.
##   VX  Zaubertrick – Paul und die Silhouette tauschen den Platz (ohne Silhouette: Paul springt zum Fadenkreuz, die
##                     Silhouette bleibt, wo er stand). Auf der Strecke reißt der Boden auf (Erdbeben).
##   QQV Schmiergeld – Fläche: Gegner darin greifen nicht an und treiben langsam in eine Zufallsrichtung (Bosse: nur
##                     gebremst). Echo ja.
##   XXX Inflation   – Kettenblitz vom Gegner am Fadenkreuz, sichtbar langsam: alle „sprung_takt“ s ein Sprung; je
##                     „je_jetons“ Jetons im Vorrat einer mehr. Am letzten Ziel ein Knall („knall“ im „knall_radius“).
##                     Springt auch über Silhouetten, deren Band dabei jeden Gegner darauf mittrifft.
##   QVV Einsatz     – Wette: ein Holofeld am Ziel (oder an der Silhouette). Wird darin „anteil“ der Leben aller Gegner
##                     im Feld zerstört oder fällt darin eine Elite, gibt es Jetons und einen Knall (beides wächst je
##                     Welle), sonst den Stempel „VERFEHLT“.
##   VVV Spiegelkabinett – zwei Spiegel-Silhouetten links und rechts der echten (oder von Paul), mit allen Regeln; sie
##                     stehen, bis die große Abklingzeit um ist, und „plus“ s länger.
##   QVX Jackpot     – PaulZauber wirkt die drei Grundzauber klein nacheinander; hier kommt der Ringregen dazu.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const GELD := Color("9fe07a")     # Schmiergeld
const RISS := Color("ff9a4a")     # Erdbeben
const STEMPEL := Color("c8322e")  # wie Pauls Akten (paul_tafel.gd)
const STEMPEL_PFAD := "res://assets/neu/anfuehrer/paul_koffer/stempel/verfehlt.png"

var z: PaulZauber
var kit: EgoPaul
var ego: EgoModus
var koeder: Array = []            # PaulKoeder (ohne Typ: freigegebene dürfen kurz drinstehen)
var schmier: Array = []           # {p, r, rest, voll, knoten, richtung: {Gegner: Vector2}, echo}
var risse: Array = []             # {a, b, rest, schon, knoten: Array}
var einsaetze: Array = []         # {p, r, rest, voll, kills, drin: {Gegner: true}, knoten, staerke}
var stempel: Array = []           # {p3, text, farbe, t}
var ringregen_liste: Array = []   # {p, rest, ringe: Array[String], knoten: Array[Sprite3D], staerke}
var ringregen_n := 0              # so oft hat ein Ring des Ringregens gewirkt (Prüfung)
var ketten: Array = []            # Inflation: {punkt, getroffen, genutzt, rest, t, schaden, illusion, letztes}
var _stempel_bild: Texture2D = load(STEMPEL_PFAD) if ResourceLoader.exists(STEMPEL_PFAD) else null


func _init(p_z: PaulZauber) -> void:
	z = p_z
	kit = p_z.kit
	ego = p_z.ego


func w(schluessel: String) -> Dictionary:
	return Werte.PAUL_EGO[schluessel]


func wirke(o: Dictionary) -> void:
	match str(o["spell"]):
		"falschgeld":
			_falschgeld(o)
		"schmiergeld":
			_schmiergeld(o)
		"inflation":
			_inflation(o)
		"zaubertrick":
			_zaubertrick(o)
		"einsatz":
			_einsatz(o)
		"spiegel":
			_spiegel(o)


func weiter(dt: float) -> void:
	for k: Variant in koeder.duplicate():
		if not is_instance_valid(k) or (k as PaulKoeder).fertig:
			koeder.erase(k)
			continue
		(k as PaulKoeder).weiter(dt)
	_schmier_weiter(dt)
	_risse_weiter(dt)
	_einsatz_weiter(dt)
	_ketten_weiter(dt)
	_ringregen_weiter(dt)
	for st: Dictionary in stempel:
		st["t"] = float(st["t"]) + dt
	stempel = stempel.filter(func(st: Dictionary) -> bool: return float(st["t"]) < 1.8)


# ------------------------------------------------------------------ Falschgeld (Köder)

func _falschgeld(o: Dictionary) -> void:
	var sil := kit.silhouette_bei(o["ziel"]) if o["sil"] == null else null
	if sil != null:
		koeder_legen(sil.fuss2d, float(o["staerke"]), true)   # die Silhouette wird selbst der Köder
		kit.zaehle("relais")
		return
	# erscheint ohne Flug als Hologramm am Ziel: Lichtsäule, dann liegt der Münzhaufen
	var p: Vector2 = o["ziel"]
	var p3 := ego._zu3d(p, 0.0)
	ego.fx.strahl(p3, p3 + Vector3(0, 1.4, 0), Color(PaulZauber.GOLD, 0.8), 0.12, 0.35)
	ego.fx._einschlag(p3 + Vector3(0, 0.3, 0), Color("70d0da"), 1.2)
	koeder_legen(p, float(o["staerke"]), bool(o["illusion"]))


## Münzhaufen an `p` (Pixel) als Köder.
func koeder_legen(p: Vector2, staerke: float, illusion: bool) -> PaulKoeder:
	var k := PaulKoeder.new()
	k.illusion = illusion
	k.einrichten(kit, p, float(w("falschgeld")["liegt"]), staerke)
	koeder.append(k)
	kit.klang("paul_glitzer", "ui-klick", -8.0)
	return k


func koeder_aktiv() -> bool:
	for k: Variant in koeder:
		if is_instance_valid(k) and not (k as PaulKoeder).fertig:
			return true
	return false


# ------------------------------------------------------------------ Schmiergeld

func _schmiergeld(o: Dictionary) -> void:
	var d := w("schmiergeld")
	var p: Vector2 = o["ziel"]
	var echo := bool(o["echo"])
	var radius := float(d["radius"]) * kit.trank_faktor("weite")
	var sek := float(d["sek"]) * z.echo_faktor(o) * (float(w("zauber")["halb"]) if bool(o["halb"]) else 1.0)
	var mi := z.flach_bild(PaulZauber.bild("bannkreis"), radius * (0.8 if echo else 1.0), GELD)   # Kreis des Bannkreises, grün getönt
	mi.position = ego._zu3d(p, 0.03)
	schmier.append({"p": p, "r": radius * Werte.ZELLE, "rest": sek, "voll": sek, "knoten": mi, "richtung": {}, "echo": echo, "funke": 0.0})
	ego.spiel.effekte.welle(p, radius * Werte.ZELLE, Color(GELD, 0.5 if echo else 1.0), "funk", 0.5)
	if not echo:
		kit.klang("paul_muenzregen", "gold_zaehlen", -10.0)


func _schmier_weiter(dt: float) -> void:
	var d := w("schmiergeld")
	var noch: Array = []
	for s: Dictionary in schmier:
		s["rest"] = float(s["rest"]) - dt
		var p: Vector2 = s["p"]
		var richtung: Dictionary = s["richtung"]
		var ende := float(s["rest"]) <= 0.0
		for g: Gegner in ego.spiel.ego_gegner():
			if not is_instance_valid(g) or g._tot:
				continue
			var drin := not ende and g.position.distance_to(p) <= float(s["r"])
			if not drin:
				if richtung.has(g):
					richtung.erase(g)
					g.plane_neu()   # wieder auf den eigenen Weg
				continue
			if BrakkFortschritt.gross(g):
				g.frost_tempo = minf(g.frost_tempo, 0.5) if g.gefroren > 0.0 else 0.5   # Bosse lassen sich nur bremsen
				g.gefroren = maxf(g.gefroren, 0.2)
				continue
			if not richtung.has(g):
				var a := z.rng.randf() * TAU
				richtung[g] = Vector2(cos(a), sin(a))
			g.betaeubt = maxf(g.betaeubt, 0.15)   # greift nicht an, läuft nicht
			var neu: Vector2 = g.position + (richtung[g] as Vector2) * float(d["drift"]) * Werte.ZELLE * dt
			var zelle := ego.karte.zelle_bei(neu)
			if ego.karte.ist_begehbar(zelle) and ego.karte.ist_frei(zelle) and zelle.x >= Werte.ZONE_SPALTEN:
				g.position = neu
			else:
				richtung[g] = -(richtung[g] as Vector2)
		var mi: MeshInstance3D = s["knoten"]
		if is_instance_valid(mi):
			var lebt := float(s["voll"]) - float(s["rest"])
			var a := clampf(minf(lebt / 0.25, float(s["rest"]) / 0.5), 0.0, 1.0) * (0.5 if bool(s["echo"]) else 1.0)
			(mi.material_override as StandardMaterial3D).albedo_color = Color(Color("b8ff60"), 0.9 * a * (0.85 + 0.15 * sin(lebt * 5.0)))
			mi.rotate_y(-dt * 0.8)
		s["funke"] = float(s["funke"]) - dt
		if float(s["funke"]) <= 0.0 and not ende:
			s["funke"] = 0.3 if bool(s["echo"]) else 0.12
			var a := z.rng.randf() * TAU
			var q := p + Vector2(cos(a), sin(a)) * sqrt(z.rng.randf()) * float(s["r"])
			var q3 := ego._zu3d(q, 0.1)
			ego.fx.strahl(q3, q3 + Vector3(0, 0.5, 0), GELD, 0.04, 0.35)   # aufsteigende Scheine
		if not ende:
			noch.append(s)
		elif is_instance_valid(mi):
			mi.queue_free()
	schmier = noch


# ------------------------------------------------------------------ Inflation (Kettenblitz)

func _inflation(o: Dictionary) -> void:
	var d := w("inflation")
	var erstes := _gegner_am(o)
	if erstes == null:
		ego.spiel.melde(tr("Kein Gegner am Fadenkreuz."), 1.0)
		ego.fx._einschlag(ego._zu3d(o["ziel"], 0.3), PaulZauber.FARBE["X"], 0.6)
		return
	var spruenge := mini(int(d["max"]), int(d["spruenge"]) + kit.jetons / int(d["je_jetons"]))
	var schaden := float(d["schaden"]) * float(o["staerke"])
	var getroffen := {}
	kit.illusion = bool(o["illusion"])
	_kette_treffer(erstes, schaden, ego._zu3d(o["von"], 0.8), getroffen)
	kit.illusion = false
	ketten.append({"punkt": erstes.position, "getroffen": getroffen, "genutzt": {}, "rest": spruenge,
		"t": float(d["sprung_takt"]), "schaden": schaden, "illusion": bool(o["illusion"]), "letztes": erstes.position})
	kit.klang("paul_glitzer", "tc-rail", -8.0)


func _ketten_weiter(dt: float) -> void:
	var d := w("inflation")
	var noch: Array = []
	for k: Dictionary in ketten:
		k["t"] = float(k["t"]) - dt
		if float(k["t"]) > 0.0:
			noch.append(k)
			continue
		k["t"] = float(d["sprung_takt"])
		if int(k["rest"]) > 0 and _kette_springt(k):
			k["rest"] = int(k["rest"]) - 1
			noch.append(k)
			continue
		_kette_knall(k)
	ketten = noch


## Ein Sprung der Inflation zum nächsten Gegner oder einer Silhouette in „weite“. false = keiner mehr da.
func _kette_springt(k: Dictionary) -> bool:
	var weite := float(w("inflation")["weite"]) * Werte.ZELLE
	var punkt: Vector2 = k["punkt"]
	var getroffen: Dictionary = k["getroffen"]
	var genutzt: Dictionary = k["genutzt"]
	var schaden := float(k["schaden"])
	var naechstes: Variant = null
	var beste := weite
	for g: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(g) and not g._tot and not getroffen.has(g) and not ego.spiel._geschuetzt(g) and punkt.distance_to(g.position) < beste:
			beste = punkt.distance_to(g.position)
			naechstes = g
	for s: PaulSilhouette in kit.silhouetten:
		if s.sichtbar() and not genutzt.has(s) and punkt.distance_to(s.fuss2d) < beste:
			beste = punkt.distance_to(s.fuss2d)
			naechstes = s
	if naechstes == null:
		return false
	if naechstes is PaulSilhouette:
		var s: PaulSilhouette = naechstes
		genutzt[s] = true
		ego.fx.strahl(ego._zu3d(punkt, 0.5), s.position + Vector3(0, 0.6, 0), PaulZauber.FARBE["X"], 0.06, 0.4)
		kit.illusion = true
		if s.band_aktiv:
			for g: Gegner in s.auf_band(ego._fuss2d(), float(w("silhouette")["band_breite"]) * Werte.ZELLE):
				if not getroffen.has(g):
					_kette_treffer(g, schaden, s.position + Vector3(0, 0.6, 0), getroffen)
		k["punkt"] = s.fuss2d
	else:
		var g: Gegner = naechstes
		kit.illusion = bool(k["illusion"])
		_kette_treffer(g, schaden, ego._zu3d(punkt, 0.5), getroffen)
		k["punkt"] = g.position
		k["letztes"] = g.position
	kit.illusion = false
	ego._trauma = minf(1.0, ego._trauma + 0.06)
	kit.klang("paul_glitzer", "tc-rail", -12.0)
	return true


## Ende der Kette: Knall am letzten getroffenen Gegner.
func _kette_knall(k: Dictionary) -> void:
	var d := w("inflation")
	var p: Vector2 = k["letztes"]
	var r := float(d["knall_radius"]) * Werte.ZELLE
	kit.illusion = bool(k["illusion"])
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p) <= r:
			kit.trifft(g, float(d["knall"]) * float(k["schaden"]) / float(d["schaden"]), "inflation")
	kit.illusion = false
	ego.spiel.effekte.welle(p, r, PaulZauber.FARBE["X"], "funk", 0.45)
	ego.fx._einschlag(ego._zu3d(p, 0.5), PaulZauber.FARBE["X"], 1.6)
	ego._trauma = minf(1.0, ego._trauma + 0.2)
	Ton.spiele(ego.spiel, "hit-boom", -8.0)


func _kette_treffer(g: Gegner, schaden: float, von3: Vector3, getroffen: Dictionary) -> void:
	getroffen[g] = true
	var zu := ego._ziel_mitte(g)
	ego.fx.strahl(von3, zu, PaulZauber.FARBE["X"], 0.06, 0.4)
	ego.fx.strahl(von3, zu, PaulZauber.GOLD, 0.025, 0.4)
	ego.spiel.effekte.strahl(ego._zu2d(von3), g.position, PaulZauber.FARBE["X"], 2.0)
	kit.trifft(g, schaden, "inflation")


## Gegner unter dem Fadenkreuz, sonst der nächste am Zielpunkt (höchstens einen Sprung weit).
func _gegner_am(o: Dictionary) -> Gegner:
	if o["sil"] == null:
		var p := kit.zielpunkt(float(w("inflation")["ziel_weite"]))
		for g: Gegner in ego.spiel.ego_gegner():
			if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and ego._ziel_mitte(g).distance_to(p) <= ego._ziel_radius(g, 0.5):
				return g
	var ziel: Vector2 = o["ziel"] if o["sil"] == null else (o["von"] as Vector2) + (o["r"] as Vector2) * Werte.ZELLE * 2.0
	var bester: Gegner = null
	var beste := float(w("inflation")["weite"]) * Werte.ZELLE
	for g: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(ziel) < beste:
			beste = g.position.distance_to(ziel)
			bester = g
	return bester


# ------------------------------------------------------------------ Zaubertrick (Tausch + Erdbeben)

func _zaubertrick(o: Dictionary) -> void:
	var d := w("zaubertrick")
	var von := ego._fuss2d()
	var von3 := ego._fuss3d()
	var s := kit.tausch_silhouette()
	var ziel := Vector2.INF
	if s != null:
		ziel = s.fuss2d
	else:
		ziel = kit.platz_bei(kit.ziel_boden(float(d["weite"])))
		if ziel.x == INF:
			ego.spiel.melde(tr("Dort ist kein Platz."), 1.2)
			return
	kit.versetze(ziel)
	kit.blink_kopien(von3, ego._fuss3d())
	ego.brakk.unverwundbar = maxf(ego.brakk.unverwundbar, 0.2)
	var sek := float(w("blink")["silhouette_sek"])
	if s != null:
		s.setze(von3, sek)
	else:
		kit.silhouette_setzen(von3, sek)
	kit.zaehle("tausche")
	riss(von, ego._fuss2d())
	ego._fov_puls = maxf(ego._fov_puls, 4.0)
	ego._trauma = minf(1.0, ego._trauma + 0.25)
	kit.klang("paul_glitzer", "hit-thud", -6.0)


## Bodenriss von `a` nach `b`: „riss_sek“ lang, jeder Gegner darauf einmal Schaden und Rückstoß.
func riss(a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) < 4.0:
		return
	var knoten: Array = []
	var n := maxi(3, int(a.distance_to(b) / Werte.ZELLE * 2.0))
	var quer := (b - a).normalized().orthogonal()
	var alt := ego._zu3d(a, 0.04)
	for i in range(1, n + 1):
		var t := float(i) / n
		var zack := 0.0 if i == n else (0.18 if i % 2 == 0 else -0.18) * Werte.ZELLE
		var neu := ego._zu3d(a.lerp(b, t) + quer * zack, 0.04)
		var mi := ego.fx._quad(BrakkFx._streifen(), Color(RISS, 0.9), Vector2(1, 1), false)
		ego.fx._richte(mi, alt, neu, 0.09)
		knoten.append(mi)
		alt = neu
	risse.append({"a": a, "b": b, "rest": float(w("zaubertrick")["riss_sek"]), "schon": {}, "knoten": knoten})
	ego.spiel.effekte.linie(a, b, RISS)


func _risse_weiter(dt: float) -> void:
	var d := w("zaubertrick")
	var noch: Array = []
	for r: Dictionary in risse:
		r["rest"] = float(r["rest"]) - dt
		var schon: Dictionary = r["schon"]
		var breite := float(d["breite"]) * Werte.ZELLE
		for g: Gegner in ego.spiel.ego_gegner().duplicate():
			if not is_instance_valid(g) or g._tot or schon.has(g) or ego.spiel._geschuetzt(g):
				continue
			var nah := Geometry2D.get_closest_point_to_segment(g.position, r["a"], r["b"])
			if nah.distance_to(g.position) > breite:
				continue
			schon[g] = true
			kit.trifft(g, float(d["schaden"]) * kit.f().schaden_faktor() * kit.gold_faktor, "erdbeben")
			if is_instance_valid(g) and not g._tot and not BrakkFortschritt.gross(g):
				kit.presse(g, nah, float(d["rueck"]) * Werte.ZELLE)
			ego._funke(ego._zu3d(g.position, 0.3), 0.1, RISS)
		var a := clampf(float(r["rest"]) / 0.4, 0.0, 1.0)
		for mi: MeshInstance3D in r["knoten"]:
			if is_instance_valid(mi):
				(mi.material_override as StandardMaterial3D).albedo_color = Color(RISS, 0.9 * a * (0.7 + 0.3 * sin(float(r["rest"]) * 25.0)))
		if float(r["rest"]) > 0.0:
			noch.append(r)
		else:
			for mi: MeshInstance3D in r["knoten"]:
				if is_instance_valid(mi):
					mi.queue_free()
	risse = noch


# ------------------------------------------------------------------ Einsatz (Wette)

func _einsatz(o: Dictionary) -> void:
	var d := w("einsatz")
	var sil := kit.haupt()
	var p: Vector2 = sil.fuss2d if sil != null and not bool(o["echo"]) else o["ziel"]
	var radius := float(d["radius"]) * kit.trank_faktor("weite")
	var r := radius * Werte.ZELLE
	var mi := z.flach_bild(PaulZauber.bild("bannkreis"), radius, PaulZauber.GOLD)
	mi.position = ego._zu3d(p, 0.04)
	einsaetze.append({"p": p, "r": r, "rest": float(d["sek"]), "voll": float(d["sek"]), "drin": {}, "knoten": mi,
		"staerke": float(o["staerke"]), "gesamt": 0.0, "weg": 0.0, "elite": false, "eliten": {}})
	ego.spiel.effekte.welle(p, r, PaulZauber.GOLD, "funk", 0.5)
	kit.klang("paul_kasse", "ui-klick", -4.0)


func _einsatz_weiter(dt: float) -> void:
	var d := w("einsatz")
	var noch: Array = []
	for e: Dictionary in einsaetze:
		e["rest"] = float(e["rest"]) - dt
		var p: Vector2 = e["p"]
		var drin: Dictionary = e["drin"]
		for g: Variant in drin.keys():   # zerstörtes Leben im Feld zählt; wer darin stirbt, mit seinem Rest
			var alt := float(drin[g])
			if not is_instance_valid(g) or (g as Gegner)._tot:
				drin.erase(g)
				e["weg"] = float(e["weg"]) + alt
				if (e["eliten"] as Dictionary).has(g):
					e["elite"] = true
				continue
			var gg: Gegner = g
			e["weg"] = float(e["weg"]) + maxf(0.0, alt - gg.leben)
			drin[g] = gg.leben
			if gg.position.distance_to(p) > float(e["r"]):
				drin.erase(g)
		for g: Gegner in ego.spiel.ego_gegner():
			if is_instance_valid(g) and not g._tot and not drin.has(g) and g.position.distance_to(p) <= float(e["r"]):
				drin[g] = g.leben
				e["gesamt"] = float(e["gesamt"]) + g.leben
				if g.elite:
					(e["eliten"] as Dictionary)[g] = true
		var mi: MeshInstance3D = e["knoten"]
		if is_instance_valid(mi):
			var lebt := float(e["voll"]) - float(e["rest"])
			var a := clampf(minf(lebt / 0.25, float(e["rest"]) / 0.4), 0.0, 1.0)
			(mi.material_override as StandardMaterial3D).albedo_color = Color(PaulZauber.GOLD.lightened(0.35), a * (0.8 + 0.2 * sin(lebt * 8.0)))
			mi.rotate_y(dt * 1.2)
		if bool(e["elite"]) or (float(e["gesamt"]) > 0.0 and float(e["weg"]) >= float(d["anteil"]) * float(e["gesamt"])):
			_einsatz_gewonnen(e)
		elif float(e["rest"]) <= 0.0:
			kit.zaehle("einsaetze_verloren")
			stempel.append({"p3": ego._zu3d(p, 1.2), "text": tr("VERFEHLT"), "farbe": STEMPEL, "t": 0.0})
			Ton.spiele(ego.spiel, "paul_stempel", -4.0, 0.0, "hit-thud")
		else:
			noch.append(e)
			continue
		if is_instance_valid(mi):
			mi.queue_free()
	einsaetze = noch


func _einsatz_gewonnen(e: Dictionary) -> void:
	var d := w("einsatz")
	var p: Vector2 = e["p"]
	var r := float(e["r"])
	kit.zaehle("einsaetze_gewonnen")
	var welle := maxi(1, ego.spiel.welle)
	var lohn := einsatz_lohn(welle)
	kit.jeton(lohn)
	var knall := float(d["schaden"]) * (1.0 + float(d["schaden_je_welle"]) * float(welle - 1))
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or g.position.distance_to(p) > r:
			continue
		kit.trifft(g, knall * float(e["staerke"]), "einsatz")
		if is_instance_valid(g) and not g._tot and not BrakkFortschritt.gross(g):
			kit.presse(g, p, float(d["rueck"]) * Werte.ZELLE)
	for i in 40:   # Münzregen
		var a := z.rng.randf() * TAU
		z._muenze_faellt(ego._zu3d(p + Vector2(cos(a), sin(a)) * sqrt(z.rng.randf()) * r, z.rng.randf_range(1.5, 3.2)))
	ego.spiel.effekte.welle(p, r, PaulZauber.GOLD, "funk", 0.6)
	ego.fx._einschlag(ego._zu3d(p, 0.4), PaulZauber.GOLD, 2.0)
	ego._trauma = minf(1.0, ego._trauma + 0.35)
	ego._einfrieren(0.06)
	z.texte.append({"p3": ego._zu3d(p, 1.4), "text": tr("+%d Jetons") % lohn, "farbe": PaulZauber.GOLD, "t": 0.0})
	Ton.spiele(ego.spiel, "hit-boom", -6.0)
	kit.klang("paul_jackpot", "paul_glitzer")


## Jetons für einen gewonnenen Einsatz in Welle `welle`.
static func einsatz_lohn(welle: int) -> int:
	var d: Dictionary = Werte.PAUL_EGO["einsatz"]
	return int(d["lohn"]) + floori(float(d["lohn_je_welle"]) * float(maxi(1, welle) - 1))


# ------------------------------------------------------------------ Spiegelkabinett

func _spiegel(o: Dictionary) -> void:
	var d := w("spiegel")
	for s: PaulSilhouette in kit.silhouetten.duplicate():
		if s.spiegel:
			kit.silhouetten.erase(s)
			s.weg()
	var echt := kit.haupt()
	var mitte: Vector2 = echt.fuss2d if echt != null else ego._fuss2d()
	var r := Vector2(ego._rechts().x, ego._rechts().z).normalized()
	for seite: float in [-1.0, 1.0]:
		var p := kit.boden_bis(mitte, mitte + r * seite * float(d["abstand"]) * Werte.ZELLE)
		var sil := PaulSilhouette.new(kit, ego._zu3d(p, 0.0), spiegel_sek() * z.echo_faktor(o), true)
		ego.hd.add_child(sil)
		kit.silhouetten.append(sil)
		ego.fx._einschlag(sil.position + Vector3(0, 0.6, 0), PaulSilhouette.FARBE, 1.0)
	kit.klang("paul_glitzer", "ui-klick", -6.0)


## Standzeit der Spiegel: bis die große Abklingzeit um ist, dazu „plus“ s.
func spiegel_sek() -> float:
	return float(z.abkling_von(3)[0]) + float(w("spiegel")["plus"])


# ------------------------------------------------------------------ Ringregen (QVX, drei gleiche)

## Die gekauften Ringe fliegen aus dem Koffer, kreisen „ringe_sek“ um `p` und wirken dann je einmal ihren Effekt
## auf jeden Gegner im Umkreis („ringe_radius“).
func ringregen(p: Vector2) -> void:
	var ringe: Array[String] = kit.f().ringe.duplicate()
	if ringe.is_empty():
		return
	var knoten: Array = []
	for ring in ringe:
		var k := Sprite3D.new()
		k.texture = RingBilder.bild(ring, Einheit.ABZEICHEN.get(ring, PaulZauber.GOLD))
		k.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		k.shaded = false
		k.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		k.pixel_size = 0.032   # 16-px-Ringbild ≈ eine halbe Feldbreite
		k.no_depth_test = true
		ego.hd.add_child(k)
		k.position = ego._fuss3d() + Vector3(0, 0.8, 0)
		knoten.append(k)
	ringregen_liste.append({"p": p, "rest": float(w("jackpot")["ringe_sek"]), "ringe": ringe, "knoten": knoten, "start": ego._fuss3d() + Vector3(0, 0.8, 0),
		"t": 0.0, "staerke": z._staerke(false)})


func _ringregen_weiter(dt: float) -> void:
	var d := w("jackpot")
	var noch: Array = []
	for rr: Dictionary in ringregen_liste:
		rr["t"] = float(rr["t"]) + dt
		rr["rest"] = float(rr["rest"]) - dt
		var t := float(rr["t"])
		var radius := float(d["ringe_radius"])
		var mitte := ego._zu3d(rr["p"], 1.0)
		var n := (rr["knoten"] as Array).size()
		for i in n:
			var k: Sprite3D = rr["knoten"][i]
			if not is_instance_valid(k):
				continue
			var a := TAU * float(i) / n + t * 3.0
			var ziel := mitte + Vector3(cos(a) * radius, 0.25 * sin(t * 5.0 + i), sin(a) * radius)
			k.position = (rr["start"] as Vector3).lerp(ziel, clampf(t / 0.35, 0.0, 1.0))
		if float(rr["rest"]) > 0.0:
			noch.append(rr)
			continue
		var r := radius * Werte.ZELLE
		var schaden := float(d["bombe"]) * float(rr["staerke"])
		for i in n:
			var ring: String = rr["ringe"][i]
			for g: Gegner in ego.spiel.ego_gegner().duplicate():
				if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(rr["p"]) <= r:
					kit.ring_effekt(g, schaden, ring, "ringregen")
			ringregen_n += 1
			var k: Sprite3D = rr["knoten"][i]
			if is_instance_valid(k):
				ego.fx._einschlag(k.position, Einheit.ABZEICHEN.get(ring, PaulZauber.GOLD), 1.2)
				k.queue_free()
		ego.spiel.effekte.welle(rr["p"], r, PaulZauber.GOLD, "funk", 0.6)
		ego._trauma = minf(1.0, ego._trauma + 0.3)
		Ton.spiele(ego.spiel, "hit-boom", -4.0)
	ringregen_liste = noch


# ------------------------------------------------------------------ Bild und Ende

## Über allem (PaulZauber.male): Zähler der Einsätze, Stempel. Die Hinweise am Fadenkreuz zeichnet EgoPaul.
func male(ci: CanvasItem, _g: Vector2, _px: float) -> void:
	var kam := ego.hd.kamera
	var d := w("einsatz")
	for e: Dictionary in einsaetze:
		var p3 := ego._zu3d(e["p"], 1.3)
		if kam.is_position_behind(p3):
			continue
		var s := kam.unproject_position(p3)
		Stil.holo = true
		var anteil := float(e["weg"]) / float(e["gesamt"]) if float(e["gesamt"]) > 0.0 else 0.0
		Stil.schreibe_mittig(ci, s, tr("Zerstört %d/%d %%") % [mini(roundi(anteil * 100.0), 100), roundi(float(d["anteil"]) * 100.0)], 20, PaulZauber.GOLD)
		Stil.holo = false
		Stil.schreibe_mittig(ci, s + Vector2(0, 18), "%d s" % ceili(float(e["rest"])), 14, Color(PaulZauber.GOLD, 0.7))
	for st: Dictionary in stempel:
		var p3: Vector3 = st["p3"]
		if kam.is_position_behind(p3):
			continue
		var s := kam.unproject_position(p3)
		var t := float(st["t"])
		var gr := lerpf(1.8, 1.0, clampf(t / 0.15, 0.0, 1.0))   # schlägt auf
		var farbe := Color(st["farbe"], clampf((1.8 - t) / 0.5, 0.0, 1.0))
		# wie Pauls Akten (PaulTafel._abdruck): gedreht über Stil.ebene, auf Deutsch das Stempelbild, sonst Schrift
		Stil.ebene = Transform2D(-0.18, Vector2(gr, gr), 0.0, s)
		ci.draw_set_transform_matrix(Stil.ebene)
		var deutsch := TranslationServer.get_translation_object(TranslationServer.get_locale()) == null
		if deutsch and _stempel_bild != null:
			var g := _stempel_bild.get_size() * 6.0 / Stil.skala()
			ci.draw_texture_rect(_stempel_bild, Rect2(-g / 2.0, g), false, farbe)
		else:
			var text := str(st["text"])
			var b := Stil.breite(text, Stil.GROSS) + 12.0
			ci.draw_rect(Rect2(-b / 2.0, -12.0, b, 24.0), farbe, false, 2.0)
			Stil.schreibe_mittig(ci, Vector2.ZERO, text, Stil.GROSS, farbe)
		Stil.ebene = Transform2D.IDENTITY
		ci.draw_set_transform_matrix(Stil.ebene)


## Rundenende: Köder und Schmiergeld weg (die Zeit läuft in der Bauphase weiter).
func runde_ende() -> void:
	beenden()


func beenden() -> void:
	koeder.clear()
	PaulKoeder.aufraeumen()
	for s: Dictionary in schmier:
		if is_instance_valid(s["knoten"]):
			(s["knoten"] as Node).queue_free()
		for g: Gegner in (s["richtung"] as Dictionary).keys():
			if is_instance_valid(g) and not g._tot:
				g.plane_neu()
	schmier.clear()
	for r: Dictionary in risse:
		for mi: MeshInstance3D in r["knoten"]:
			if is_instance_valid(mi):
				mi.queue_free()
	risse.clear()
	for e: Dictionary in einsaetze:
		if is_instance_valid(e["knoten"]):
			(e["knoten"] as Node).queue_free()
	einsaetze.clear()
	ketten.clear()
	stempel.clear()
	for rr: Dictionary in ringregen_liste:
		for k: Variant in rr["knoten"]:
			if is_instance_valid(k):
				(k as Node).queue_free()
	ringregen_liste.clear()
