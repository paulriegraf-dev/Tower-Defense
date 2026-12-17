class_name PaulGross
extends RefCounted
## Pauls neue große Zauber (Teil von PaulZauber), Werte in Werte.PAUL_EGO:
##   QQX Zahltag   – Aura um Paul (oder die Silhouette, an der er wirkt): „schaden“ alle „takt“ s an jeden Gegner im
##                   „radius“, je „jeton_jeder“ Treffer ein Jeton; „sek“ s lang.
##   QXX Kurssturz – eine fallende Kurslinie durch alles bis „weite“ Felder: „schaden“ an jeden Gegner darauf, dazu
##                   „verwundbar“ s markiert (nimmt mehr Schaden).
##   VXX Sturmlauf – „kanal“ s lang dashen Paul und seine Silhouetten abwechselnd durch den nächsten Gegner in „weite“
##                   Feldern (und „durch“ Felder hinaus): „schaden“ und Stoß auf der Strecke.
##   VVX Echo-Sturm – jede Silhouette wirkt den zuletzt gewirkten mittleren Zauber mit „staerke“; ohne Silhouette
##                   wirkt Paul ihn selbst.

const KURS := Color("e0503a")   # rot wie ein fallender Kurs

var z: PaulZauber
var kit: EgoPaul
var ego: EgoModus
var auren: Array = []      # {p, sil, rest, takt, n, staerke, illusion, knoten}
var stuerme: Array = []    # {rest, takt, reihe: Array, i, staerke, illusion}
var sturm_dashs := 0       # Prüfung: so viele Dashs hat der Sturmlauf gemacht
var echo_zahl := 0         # Prüfung: so oft hat der Echo-Sturm einen Zauber wiederholt


func _init(p_z: PaulZauber) -> void:
	z = p_z
	kit = p_z.kit
	ego = p_z.ego


func w(schluessel: String) -> Dictionary:
	return Werte.PAUL_EGO[schluessel]


func wirke(o: Dictionary) -> void:
	match str(o["spell"]):
		"zahltag":
			_zahltag(o)
		"kurssturz":
			_kurssturz(o)
		"sturmlauf":
			_sturmlauf(o)
		"echosturm":
			_echosturm(o)


func weiter(dt: float) -> void:
	_auren_weiter(dt)
	_stuerme_weiter(dt)


# ------------------------------------------------------------------ Zahltag

func _zahltag(o: Dictionary) -> void:
	var d := w("zahltag")
	var r := float(d["radius"]) * kit.trank_faktor("weite")
	var mi := z.flach_bild(PaulZauber.bild("bannkreis"), r, PaulZauber.GOLD)
	auren.append({"sil": o["sil"], "rest": float(d["sek"]) * z.echo_faktor(o), "voll": float(d["sek"]), "takt": 0.0, "n": 0,
		"staerke": float(o["staerke"]), "illusion": bool(o["illusion"]), "r": r * Werte.ZELLE, "knoten": mi})
	z.texte.append({"p3": ego._fuss3d() + Vector3(0, 1.6, 0), "text": tr("Zahltag!"), "farbe": PaulZauber.GOLD, "t": 0.0})
	var au: Dictionary = auren[-1]
	z.fx.spiele("aura", ego._zu3d(_aura_mitte(au), 0.0), r * 2.0 / 1.1, Color(1, 1, 1, 0.35), float(au["rest"]), Vector2.ZERO,
		func() -> Vector3: return ego._zu3d(_aura_mitte(au), 0.0))
	kit.klang("paul_kasse", "gold_zaehlen", -4.0)


func _aura_mitte(a: Dictionary) -> Vector2:
	var sil: Variant = a["sil"]
	if sil != null and is_instance_valid(sil) and (sil as PaulSilhouette).sichtbar():
		return (sil as PaulSilhouette).fuss2d
	return ego._fuss2d()


func _auren_weiter(dt: float) -> void:
	var d := w("zahltag")
	var noch: Array = []
	for a: Dictionary in auren:
		a["rest"] = float(a["rest"]) - dt
		a["takt"] = float(a["takt"]) - dt
		var p := _aura_mitte(a)
		var mi: MeshInstance3D = a["knoten"]
		if is_instance_valid(mi):
			mi.position = ego._zu3d(p, ego.hd.H + 0.04 if ego.brakk.oben and a["sil"] == null else 0.04)
			mi.rotate_y(dt * 2.0)
			var lebt := float(a["voll"]) - float(a["rest"])
			(mi.material_override as StandardMaterial3D).albedo_color = Color(PaulZauber.GOLD, clampf(minf(lebt / 0.2, float(a["rest"]) / 0.4), 0.0, 1.0) * 0.7)
		if float(a["takt"]) <= 0.0:
			a["takt"] = float(a["takt"]) + float(d["takt"])
			kit.illusion = bool(a["illusion"])
			for g: Gegner in ego.spiel.ego_gegner().duplicate():
				if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or g.position.distance_to(p) > float(a["r"]):
					continue
				kit.trifft(g, float(d["schaden"]) * float(a["staerke"]), "zahltag")
				a["n"] = int(a["n"]) + 1
				if int(a["n"]) % int(d["jeton_jeder"]) == 0:
					kit.jeton(1)
					z._muenze_faellt(ego._zu3d(p, 1.6))
			kit.illusion = false
		if float(a["rest"]) > 0.0:
			noch.append(a)
		elif is_instance_valid(mi):
			mi.queue_free()
	auren = noch


# ------------------------------------------------------------------ Kurssturz

func _kurssturz(o: Dictionary) -> void:
	var d := w("kurssturz")
	var von: Vector2 = o["von"]
	var r: Vector2 = o["r"]
	var bis := von + r * float(d["weite"]) * kit.trank_faktor("weite") * Werte.ZELLE   # durch alles, auch Mauern
	var breite := float(d["breite"]) * Werte.ZELLE
	kit.illusion = bool(o["illusion"])
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
			continue
		if Geometry2D.get_closest_point_to_segment(g.position, von, bis).distance_to(g.position) > breite:
			continue
		kit.markiere(g, float(d["verwundbar"]))
		kit.trifft(g, float(d["schaden"]) * float(o["staerke"]), "kurssturz")
		if is_instance_valid(g):
			ego.fx._einschlag(ego._zu3d(g.position, 0.6), KURS, 0.9)
	kit.illusion = false
	# Kurslinie: Zickzack, das von Schulterhöhe zum Boden fällt
	var stuecke := 8
	var alt := ego._zu3d(von, 1.3)
	var quer := Vector2(-r.y, r.x)
	for i in range(1, stuecke + 1):
		var k := float(i) / stuecke
		var p := von.lerp(bis, k) + quer * (0.25 if i % 2 == 0 else -0.25) * Werte.ZELLE
		var neu := ego._zu3d(p, lerpf(1.3, 0.1, k) + (0.25 if i % 2 == 1 else 0.0))
		ego.fx.strahl(alt, neu, KURS, 0.07, 0.5)
		ego.fx.strahl(alt, neu, Color.WHITE, 0.025, 0.5)
		alt = neu
	ego.fx._einschlag(alt, KURS, 1.4)
	ego._trauma = minf(1.0, ego._trauma + 0.2)
	z.texte.append({"p3": ego._zu3d(bis, 1.2), "text": tr("Kurssturz!"), "farbe": KURS, "t": 0.0})
	kit.klang("paul_muenzen", "hit-boom", -8.0)


# ------------------------------------------------------------------ Sturmlauf

func _sturmlauf(o: Dictionary) -> void:
	var d := w("sturmlauf")
	var reihe: Array = [null]   # null = Paul
	for s: PaulSilhouette in kit.silhouetten:
		if s.sichtbar():
			reihe.append(s)
	stuerme.append({"rest": float(d["kanal"]), "takt": 0.0, "reihe": reihe, "i": 0, "staerke": float(o["staerke"]),
		"illusion": bool(o["illusion"])})
	ego.brakk.unverwundbar = maxf(ego.brakk.unverwundbar, float(d["kanal"]))
	z.fx.spiele("aura", ego._fuss3d(), 1.5, Color(1, 1, 1, 0.5), float(d["kanal"]), Vector2.ZERO, func() -> Vector3: return ego._fuss3d())
	kit.klang("paul_glitzer", "ui-klick", -4.0)


func _stuerme_weiter(dt: float) -> void:
	var d := w("sturmlauf")
	var noch: Array = []
	for st: Dictionary in stuerme:
		st["rest"] = float(st["rest"]) - dt
		st["takt"] = float(st["takt"]) - dt
		var reihe: Array = st["reihe"]
		if float(st["takt"]) <= 0.0:
			# in einem Kanal dashen alle der Reihe nach, mindestens dreimal
			st["takt"] = float(d["kanal"]) / float(maxi(3, reihe.size() * 2))
			var wer: Variant = reihe[int(st["i"]) % reihe.size()]
			st["i"] = int(st["i"]) + 1
			if wer == null or (is_instance_valid(wer) and (wer as PaulSilhouette).sichtbar()):
				_sturm_dash(wer, st)
		if float(st["rest"]) > 0.0:
			noch.append(st)
	stuerme = noch


## Ein Dash des Sturmlaufs: von Paul oder einer Silhouette durch den nächsten Gegner.
func _sturm_dash(wer: Variant, st: Dictionary) -> void:
	var d := w("sturmlauf")
	var sil: PaulSilhouette = wer if wer != null else null
	var von := sil.fuss2d if sil != null else ego._fuss2d()
	var ziel: Gegner = null
	var beste := float(d["weite"]) * Werte.ZELLE
	for g: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(von) < beste:
			beste = g.position.distance_to(von)
			ziel = g
	if ziel == null:
		return
	var r := (ziel.position - von).normalized()
	var bis := kit.boden_bis(von, ziel.position + r * float(d["durch"]) * Werte.ZELLE)
	sturm_dashs += 1
	if sil == null:
		kit.zauber_dash(r, von.distance_to(bis))
	else:
		ego.fx.strahl(sil.position + Vector3(0, 0.5, 0), ego._zu3d(bis, 0.5), PaulSilhouette.FARBE, 0.12, 0.3)
		sil.setze(ego._zu3d(bis, 0.0), sil.rest_sek)
	var breite := float(d["breite"]) * Werte.ZELLE
	kit.illusion = sil != null or bool(st["illusion"])
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
			continue
		if Geometry2D.get_closest_point_to_segment(g.position, von, bis).distance_to(g.position) > breite:
			continue
		kit.trifft(g, float(d["schaden"]) * float(st["staerke"]), "sturmlauf")
		if is_instance_valid(g) and not g._tot and not BrakkFortschritt.gross(g):
			kit.presse(g, g.position - Vector2(-r.y, r.x), float(d["stoss"]) * Werte.ZELLE)
		ego._funke(ego._zu3d(g.position, 0.5), 0.12, PaulZauber.FARBE["X"])
	kit.illusion = false
	ego._trauma = minf(1.0, ego._trauma + 0.08)


func sturm_laeuft() -> bool:
	return not stuerme.is_empty()


# ------------------------------------------------------------------ Echo-Sturm

func _echosturm(o: Dictionary) -> void:
	var spell := z.letzt_mittel if z.letzt_mittel != "" else "bannkreis"
	var staerke := float(w("echosturm")["staerke"])
	var welche: Array = []
	for s: PaulSilhouette in kit.silhouetten:
		if s.sichtbar():
			welche.append(s)
	if welche.is_empty():
		z.wirke(spell, false, staerke)
		echo_zahl += 1
	for s: PaulSilhouette in welche:
		z.wirke(spell, false, staerke, s)
		echo_zahl += 1
	z.texte.append({"p3": ego._fuss3d() + Vector3(0, 1.8, 0), "text": tr("Echo: %s") % tr(str(PaulZauber.SPELL_NAME[spell])),
		"farbe": PaulSilhouette.FARBE, "t": 0.0})
	kit.zaehle("echosturm")
	if o["sil"] == null:
		kit.klang("paul_glitzer", "paul_glitzer", -4.0)


func beenden() -> void:
	for a: Dictionary in auren:
		if is_instance_valid(a["knoten"]):
			(a["knoten"] as Node).queue_free()
	auren.clear()
	stuerme.clear()
