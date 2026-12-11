class_name PaulTraenke
extends RefCounted
## Pauls Tränke aus dem Gacha-Automaten (PaulGacha). Jeder wirkt bis zum Ende der nächsten Welle: zieht Paul ihn in
## der Bauphase, läuft er die ganze nächste Welle; endet die Welle, ist er weg. Derselbe Trank noch einmal: die höhere
## Stufe gilt, die Dauer beginnt neu. Verschiedene Tränke wirken zugleich, Fallen nimmt keinen.
## Die Wirkung fragen EgoPaul, PaulZauber, PaulMisch und PaulVorschau über EgoPaul.trank_faktor(art) ab:
##   tempo  Wurftempo          weite  Zauberradius und -reichweite    kasino  Jackpot- und Kleiner-Gewinn-Chance
##   kraft  Schaden            sprint Lauftempo                       kuehl   Abklingzeiten (R, Blink, Dash)
## Zwei seltene Tränke haben eigene Abläufe hier:
##   glueck   Glückstrunk – jeder Zauber wird zeitversetzt an zufälligen Stellen mit Gegnern wiederholt.
##   granate  Granatwerfer – Linksklick wirft Granaten wie Sonde 7s Luftschlag, bis das Magazin leer ist.
## Werte: Werte.PAUL_EGO["traenke"].

const Stil := preload("res://scripts/ui/ui_stil.gd")
const BILD := "res://assets/neu/ego/paul/symbole/traenke.png"
const NAME := {"tempo": "Tempotrank", "weite": "Weitentrank", "kasino": "Kasinotrank", "kraft": "Krafttrank",
	"sprint": "Sprinttrank", "kuehl": "Kühltrank", "glueck": "Glückstrunk", "granate": "Granatwerfer"}
const FARBE := {"tempo": Color("ffd66b"), "weite": Color("7cc8ff"), "kasino": Color("ff7ab0"), "kraft": Color("ff6a4a"),
	"sprint": Color("8cf07a"), "kuehl": Color("9ee8ff"), "glueck": Color("7cf2a8"), "granate": Color("ffb070")}
const ROEMISCH := ["", "I", "II", "III", "IV"]
const OHNE_GLUECK := ["zaubertrick", "spiegel", "jackpot"]   # versetzen Paul oder haben eigene Walzen

var kit: EgoPaul
var ego: EgoModus
var aktiv := {}                   # Trank -> {"stufe": 1..4, "lief": in einer Welle gewirkt (endet mit ihr)}
var magazin := 0                  # Granaten des Granatwerfers in dieser Welle
var rng := RandomNumberGenerator.new()
var glueck_zahl := 0              # so oft hat der Glückstrunk wiederholt (Prüfung)
var glueck_orte: Array[Vector2] = []   # wo zuletzt (Prüfung)
var _glueck: Array = []           # {rest, spell, halb, bonus}
var _granaten: Array = []         # {p, v, knoten, dreh, farbe, spur, funke}
var _takt := 0.0
var hbild: HeldWaffenbild         # Granatwerfer-Bild der Sonde 7 in der Ego-Sicht
static var _tex: Texture2D = null


func _init(p_kit: EgoPaul) -> void:
	kit = p_kit
	ego = p_kit.ego
	rng.randomize()
	hbild = HeldWaffenbild.new(ego, "paul")


func w() -> Dictionary:
	return Werte.PAUL_EGO["traenke"]


func stufe(id: String) -> int:
	return int((aktiv[id] as Dictionary)["stufe"]) if aktiv.has(id) else 0


## Wirkung eines Tranks als Faktor (1 = ohne Trank).
func faktor(art: String) -> float:
	var st := stufe(art)
	if st == 0:
		return 1.0
	var x := float((w()[art] as Array)[st - 1])
	match art:
		"kasino":
			return x
		"kuehl":
			return 1.0 - x
	return 1.0 + x


## Ein Trank aus dem Automaten: höhere Stufe gilt, die Dauer beginnt neu.
func gib(id: String, st: int) -> void:
	aktiv[id] = {"stufe": maxi(stufe(id), st), "lief": false}
	if id == "granate":
		magazin = _magazin_voll()


func _magazin_voll() -> int:
	return int((w()["granate"]["magazin"] as Array)[stufe("granate") - 1]) if stufe("granate") > 0 else 0


## Wellenstart: alle Tränke wirken jetzt in dieser Welle; der Granatwerfer lädt nach.
func runde_start() -> void:
	for id: String in aktiv:
		(aktiv[id] as Dictionary)["lief"] = true
	if aktiv.has("granate"):
		magazin = _magazin_voll()


## Wellenende: was in der Welle gewirkt hat, ist aufgebraucht.
func runde_ende() -> void:
	for id: String in aktiv.keys():
		if bool((aktiv[id] as Dictionary)["lief"]):
			aktiv.erase(id)
	if not aktiv.has("granate"):
		magazin = 0


## Ziehung im Automaten: Gewichte, ab Stufe III die seltenen mit „selten_ab3“ (die anderen teilen sich den Rest).
func ziehe(st: int) -> String:
	var reihe: Array = w()["reihe"]
	var gew: Array = (w()["gewicht"] as Array).duplicate()
	if st >= 3:
		var selten: Array = w()["selten"]
		var rest := 100.0 - float(w()["selten_ab3"]) * selten.size()
		var sonst := 0.0
		for i in reihe.size():
			if not selten.has(reihe[i]):
				sonst += float(gew[i])
		for i in reihe.size():
			gew[i] = float(w()["selten_ab3"]) if selten.has(reihe[i]) else float(gew[i]) * rest / sonst
	var summe := 0.0
	for x: Variant in gew:
		summe += float(x)
	var r := rng.randf() * summe
	for i in reihe.size():
		r -= float(gew[i])
		if r < 0.0:
			return str(reihe[i])
	return str(reihe[reihe.size() - 1])


static func trank_name(id: String) -> String:
	return Sprache.t(str(NAME[id]))


## Wirkung in Worten (Automat, Werte-Fenster, Übersicht).
static func wirkung(id: String, st: int) -> String:
	var d: Dictionary = Werte.PAUL_EGO["traenke"]
	match id:
		"tempo":
			return Sprache.t("Wurftempo +%d %%") % roundi(float(d["tempo"][st - 1]) * 100.0)
		"weite":
			return Sprache.t("Zauberradius und Reichweite +%d %%") % roundi(float(d["weite"][st - 1]) * 100.0)
		"kasino":
			return Sprache.t("Jackpot und Kleiner Gewinn ×%s") % Sprache.komma(str(float(d["kasino"][st - 1])))
		"kraft":
			return Sprache.t("Schaden von Münzen und Zaubern +%d %%") % roundi(float(d["kraft"][st - 1]) * 100.0)
		"sprint":
			return Sprache.t("Lauftempo +%d %%") % roundi(float(d["sprint"][st - 1]) * 100.0)
		"kuehl":
			return Sprache.t("Abklingzeiten −%d %%") % roundi(float(d["kuehl"][st - 1]) * 100.0)
		"glueck":
			return Sprache.t("Jeder Zauber kommt %d× irgendwo auf dem Feld wieder (%d %% Stärke)") % [int(d["glueck"]["wdh"][st - 1]), roundi(float(d["glueck"]["staerke"]) * 100.0)]
		"granate":
			return Sprache.t("Linksklick wirft Granaten der Sonde 7: %d je Welle, Schaden ×%s") % [int(d["granate"]["magazin"][st - 1]), Sprache.komma(str(float(d["granate"]["schaden"][st - 1])))]
	return ""


## Symbol des Tranks (traenke.png: 8 Felder à 32 Pixel in der Reihenfolge von „reihe“).
static func symbol(ci: CanvasItem, id: String, r: Rect2, farbe: Color = Color.WHITE) -> void:
	if _tex == null:
		if ResourceLoader.exists(BILD):
			_tex = load(BILD) as Texture2D
		else:
			var img := Image.load_from_file(ProjectSettings.globalize_path(BILD))
			_tex = ImageTexture.create_from_image(img) if img != null else null
	var i := (Werte.PAUL_EGO["traenke"]["reihe"] as Array).find(id)
	if _tex == null or i < 0:
		ci.draw_circle(r.get_center(), r.size.x * 0.35, FARBE.get(id, Color.WHITE))
		return
	ci.draw_texture_rect_region(_tex, r, Rect2(i * 32, 0, 32, 32), farbe)


func weiter(dt: float, frei: bool, links: bool) -> void:
	_takt = maxf(0.0, _takt - dt)
	var noch: Array = []
	for e: Dictionary in _glueck:
		e["rest"] = float(e["rest"]) - dt
		if float(e["rest"]) <= 0.0:
			_glueck_wirke(e)
		else:
			noch.append(e)
	_glueck = noch
	if frei and links and granatwerfer() and _takt <= 0.0 and not kit.zauber.zaubert():
		_granate_werfen()
	_granaten_weiter(dt)


func beenden() -> void:
	_glueck.clear()
	for gs: Dictionary in _granaten:
		if is_instance_valid(gs["knoten"]):
			(gs["knoten"] as Node).queue_free()
	_granaten.clear()


# ------------------------------------------------------------------ Glückstrunk

## Nach einem Zauber: Wiederholungen planen (je eine nach „verz“ Sekunden).
func glueck_planen(spell: String, halb: bool, bonus: float) -> void:
	var st := stufe("glueck")
	if st == 0 or OHNE_GLUECK.has(spell):
		return
	var g: Dictionary = w()["glueck"]
	for i in int((g["wdh"] as Array)[st - 1]):
		_glueck.append({"rest": rng.randf_range(float(g["verz"][0]), float(g["verz"][1])), "spell": spell, "halb": halb, "bonus": bonus})


## Zufällige Stelle mit einem Gegner auf dem ganzen Feld, ohne Gegner ein zufälliges Wegstück; INF = keine.
func _glueck_ort() -> Vector2:
	var ziele: Array[Gegner] = []
	for g: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g):
			ziele.append(g)
	if not ziele.is_empty():
		return ziele[rng.randi_range(0, ziele.size() - 1)].position
	var weg: Array[Vector2i] = ego.karte.pfad
	if weg.is_empty():
		return Vector2(INF, INF)
	return ego.karte.mitte(weg[rng.randi_range(0, weg.size() - 1)])


func _glueck_wirke(e: Dictionary) -> void:
	var ort := _glueck_ort()
	if ort.x == INF:
		return
	var z := kit.zauber
	var o := z._ort(str(e["spell"]), bool(e["halb"]), float(e["bonus"]) * float(w()["glueck"]["staerke"]))
	var r: Vector2 = o["r"]
	o["ziel"] = ort
	o["von"] = ort - r * Werte.ZELLE * 1.5   # Geschosse rollen das letzte Stück zum Ort
	o["glueck"] = true                        # ohne Relais und Echo
	z._wirke_ort(o)
	glueck_zahl += 1
	glueck_orte.append(ort)
	ego.fx._einschlag(ego._zu3d(ort, 0.6), FARBE["glueck"], 1.2)
	z.texte.append({"p3": ego._zu3d(ort, 1.3), "text": Sprache.t("Glückstreffer!"), "farbe": FARBE["glueck"], "t": 0.0})
	kit.klang("paul_glitzer", "ui-klick", -8.0)


# ------------------------------------------------------------------ Granatwerfer

func granatwerfer() -> bool:
	return aktiv.has("granate") and magazin > 0


func _granate_werfen() -> void:
	var d: Dictionary = Werte.SONDE7["luftschlag"]
	_takt = float(d["takt"])
	magazin -= 1
	var von := kit.hand3d() if ego.schulter_an() else ego.hd.kamera.global_position + ego._blick() * 0.5 + ego._rechts() * 0.18 - Vector3(0, 0.15, 0)
	var blick := (kit.zielpunkt(12.0) - von).normalized()
	var farbe := kit.ring_farbe()
	var teile := Granate.koerper(ego, farbe)
	ego.hd.add_child(teile[0])
	(teile[0] as Node3D).position = von
	_granaten.append({"p": von, "v": (blick + Vector3(0, 0.15, 0)).normalized() * float(d["tempo"]), "knoten": teile[0],
		"dreh": teile[1], "farbe": farbe, "weg": 0.0, "funke": 0.0})
	hbild.schuss()
	kit.granate_geworfen()
	kit.klang("sonde_granate_abschuss", "brakk-schuss-a", -4.0)
	if magazin <= 0:
		ego.spiel.melde(Sprache.t("Granatwerfer leer – wieder Münzen."), 1.6)


func _granaten_weiter(dt: float) -> void:
	var noch: Array = []
	for gs: Dictionary in _granaten:
		var platzt := false
		var schritte := maxi(1, ceili((gs["v"] as Vector3).length() * dt / 0.08))
		for i in schritte:
			var alt: Vector3 = gs["p"]
			gs["v"] = (gs["v"] as Vector3) - Vector3(0, Granate.SCHWERE * dt / float(schritte), 0)
			var neu: Vector3 = alt + (gs["v"] as Vector3) * dt / float(schritte)
			gs["weg"] = float(gs["weg"]) + alt.distance_to(neu)
			var z := Vector2i(floori(neu.x), floori(neu.z))
			var mauer := ego.hd.ist_hoch(z) and neu.y <= ego.hd.H and not (ego.brakk.oben and z == ego.karte.zelle_bei(ego._fuss2d()))
			var schild: bool = not ego.spiel.endkampf and neu.x < float(Werte.ZONE_SPALTEN)
			if neu.y <= 0.02 or mauer or schild or float(gs["weg"]) > 20.0 or kit._gegner_bei(neu) != null:
				gs["p"] = alt if mauer else neu
				platzt = true
				break
			gs["p"] = neu
		Granate.spur(ego, gs, dt)
		Granate.ausrichten(gs, dt)
		if platzt:
			_platzt(gs)
			(gs["knoten"] as Node).queue_free()
		else:
			noch.append(gs)
	_granaten = noch


## Einschlag wie Sonde 7s Luftschlag: Flächenschaden im Radius, Schaden mit Stufe, Krafttrank und Trankstufe.
func _platzt(gs: Dictionary) -> void:
	var d: Dictionary = Werte.SONDE7["luftschlag"]
	var p3: Vector3 = gs["p"]
	var p := ego._zu2d(p3)
	var radius := float(d["radius"]) * Werte.ZELLE
	var st := maxi(1, stufe("granate"))
	var schaden := float(d["schaden"]) * kit.f().schaden_faktor() * float((w()["granate"]["schaden"] as Array)[st - 1]) * faktor("kraft")
	ego._trauma = minf(1.0, ego._trauma + 0.2)
	kit.klang("sonde_granate_einschlag", "hit-boom", -6.0)
	ego.spiel.effekte.flaeche(p, radius, gs["farbe"])
	ego._funke(p3, 0.2, gs["farbe"])
	var kill := false
	var n := 0
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or g.position.distance_to(p) > radius:
			continue
		kit.trifft(g, schaden, "granate", kit.ring())
		n += 1
		kill = kill or not is_instance_valid(g) or g._tot
	if n > 0:
		ego._treffer_gefuehl(p3, kill)


## Ego-Sicht: Sondes Granatwerfer statt der Münzhand – 1 Schuss, 2–4 Rückstoß, 5–7 Trommel lädt, 8 bereit.
func male_werfer(g: Vector2, wpx: float) -> void:
	var p := hbild.px(wpx)
	var t := hbild.seit_schuss()
	var takt := float(Werte.SONDE7["luftschlag"]["takt"])
	var nr := 8
	if t < 0.05:
		nr = 1
	elif t < 0.17:
		nr = 2 + mini(2, int((t - 0.05) / 0.04))
	elif _takt > 0.0:
		nr = 5 + mini(2, int((t - 0.17) / maxf(0.01, takt - 0.17) * 3.0))
	hbild.zeichne("luftschlag", nr, g, p, hbild.rueck(0.2))
	if nr == 1:
		hbild.licht(hbild.punkt("muendung"), p, 1.0, kit.ring_farbe())


## Buff-Leiste: aktive Tränke als Symbole mit Stufe (römisch); `o` linke obere Ecke, Höhe 36. Breite zurück.
func male_leiste(ci: CanvasItem, o: Vector2) -> float:
	if aktiv.is_empty():
		return 0.0
	var reihe: Array = w()["reihe"]
	var x := o.x
	for id: String in reihe:
		if not aktiv.has(id):
			continue
		var r := Rect2(x, o.y, 36.0, 36.0)
		ci.draw_rect(r, Color(0.04, 0.05, 0.08, 0.62))
		ci.draw_rect(r, Color(FARBE[id], 0.7), false, 1.0)
		symbol(ci, id, Rect2(r.position + Vector2(2, 2), Vector2(32, 32)))
		var txt: String = ROEMISCH[stufe(id)]
		if id == "granate":
			txt += " ·%d" % magazin
		Stil.schreibe(ci, r.position + Vector2(2.0, 31.0), txt, 12, Color.WHITE)
		x += 40.0
	return x - o.x
