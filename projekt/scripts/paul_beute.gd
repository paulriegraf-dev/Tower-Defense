class_name PaulBeute
extends RefCounted
## Gacha-Beute neben den Tränken (PaulTraenke hält sie in `aktiv` bzw. im Beutel; hier die eigenen Abläufe):
##   Runen       doppel/hast/arkan wirken über PaulTraenke.faktor; illusion stellt zum Wellenstart Silhouetten für die
##               ganze Welle; schild füllt zum Wellenstart einen Lebenspuffer; regen heilt Paul laufend.
##   Gegenstände liegen im Beutel, [T] benutzt den ältesten: auffrischer, rauch (Gegner zielen nicht auf Paul,
##               BrakkGeschosse._ziel), midas (Kills geben Gold). aegis wirkt von selbst, wenn Paul fällt.
##   Leihwaffen  ladestrahl (Brakks Ladestrahl auf Linksklick: halten lädt, loslassen schießt eine Linie durch Gegner),
##               sondeschild (Sondes Schild, lädt nach, bricht mit Blitz), pliplop (Irrtürmers PliPlop als Begleiter).
## Werte: Werte.PAUL_EGO["traenke"].

const STRAHL := Color("ff9a3a")
const SCHILD := Color("7cc8ff")
const PLIPLOP_BILD := "res://assets/neu/tuerme/pliplop/pliplop_breitwalze1_rollen.png"

var tr_: PaulTraenke
var kit: EgoPaul
var ego: EgoModus
var beutel: Array = []            # Gegenstände {id, stufe}, ältester vorn
var schild := 0.0                 # Rest der Schildrune in dieser Welle
var sonde_schild := 0.0           # Rest von Sondes Schild
var rauch := 0.0                  # Sekunden, in denen Gegner nicht auf Paul zielen
var midas := 0.0                  # Sekunden, in denen Kills Gold geben
var laden := -1.0                 # Ladestrahl: Sekunden geladen (−1 = nicht)
var strahl_n := 0                 # Prüfung: Schüsse des Ladestrahls
var begleiter_n := 0              # Prüfung: Schüsse des Begleiters
var aegis_n := 0                  # Prüfung: so oft hat die Ägis gerettet
var illusionen: Array[PaulSilhouette] = []
var begleiter: Sprite3D = null
var _sonde_ab := 0.0
var _beg_takt := 0.0
var _midas_gold := 2


func _init(p_tr: PaulTraenke) -> void:
	tr_ = p_tr
	kit = p_tr.kit
	ego = p_tr.ego


func w() -> Dictionary:
	return tr_.w()


## Wert eines Eintrags je Stufe: `w()[id]` (Liste) oder `w()[id][feld]` (Liste).
func wert(id: String, feld: String = "") -> float:
	var st := maxi(1, tr_.stufe(id))
	var d: Variant = w()[id] if feld == "" else (w()[id] as Dictionary)[feld]
	return float((d as Array)[st - 1])


static func art(id: String) -> String:
	var d: Dictionary = Werte.PAUL_EGO["traenke"]
	var i := (d["reihe"] as Array).find(id)
	return str((d["art"] as Array)[i]) if i >= 0 else "trank"


# ------------------------------------------------------------------ Welle

func runde_start() -> void:
	schild = wert("schild") if tr_.aktiv.has("schild") else 0.0
	sonde_schild = wert("sondeschild", "schild") if tr_.aktiv.has("sondeschild") else 0.0
	_sonde_ab = 0.0
	if tr_.aktiv.has("illusion"):
		_illusionen_stellen()
	if tr_.aktiv.has("pliplop") and begleiter == null:
		_begleiter_holen()


## Vor PaulTraenke.runde_ende: was nur die Welle hält, geht.
func runde_ende() -> void:
	for s in illusionen:
		if is_instance_valid(s):
			kit.silhouetten.erase(s)
			s.weg()
	illusionen.clear()
	schild = 0.0
	sonde_schild = 0.0
	laden = -1.0
	if begleiter != null and not (tr_.aktiv.has("pliplop") and not bool((tr_.aktiv["pliplop"] as Dictionary)["lief"])):
		_begleiter_weg()


func beenden() -> void:
	runde_ende()
	_begleiter_weg()
	rauch = 0.0
	midas = 0.0


func _illusionen_stellen() -> void:
	var d: Dictionary = w()["illusion"]
	var n := int((d["sil"] as Array)[tr_.stufe("illusion") - 1])
	var mitte := ego._fuss2d()
	var r := Vector2(ego._rechts().x, ego._rechts().z).normalized()
	for i in n:
		var seite := -1.0 if i % 2 == 0 else 1.0
		var p := kit.boden_bis(mitte, mitte + r * seite * float(d["abstand"]) * Werte.ZELLE)
		var sil := kit.silhouette_setzen(ego._zu3d(p, 0.0), 9999.0)
		illusionen.append(sil)
	ego.spiel.effekte.welle(mitte, float(d["abstand"]) * Werte.ZELLE, PaulSilhouette.FARBE, "funk", 0.5)


# ------------------------------------------------------------------ Gegenstände

## Gegenstand in den Beutel; ist er voll, fällt der älteste heraus.
func einpacken(id: String, st: int) -> void:
	beutel.append({"id": id, "stufe": st})
	while beutel.size() > int(w()["beutel"]):
		beutel.pop_front()


## [T]: den ältesten benutzbaren Gegenstand einsetzen (die Ägis wirkt von selbst). true = einer gewirkt.
func benutze() -> bool:
	for i in beutel.size():
		var e: Dictionary = beutel[i]
		var id := str(e["id"])
		if id == "aegis":
			continue
		beutel.remove_at(i)
		_wirke(id, int(e["stufe"]))
		return true
	if beutel.is_empty():
		ego.spiel.melde(Sprache.t("Kein Gegenstand im Beutel."), 1.2)
	else:
		ego.spiel.melde(Sprache.t("Die Ägis wirkt von selbst, wenn Paul fällt."), 1.6)
	return false


func _wirke(id: String, st: int) -> void:
	var fuss := ego._fuss2d()
	match id:
		"auffrischer":
			kit.zauber._ab.fill(0.0)
			kit._blink_rest = 0.0
			kit._dash_rest = 0.0
			ego.spiel.effekte.welle(fuss, 1.2 * Werte.ZELLE, Color("7cc8ff"), "funk", 0.5)
			kit.klang("paul_glitzer", "tc-rail", -8.0)
		"rauch":
			rauch = float((w()["rauch"]["sek"] as Array)[st - 1])
			ego.spiel.effekte.welle(fuss, 2.0 * Werte.ZELLE, Color(0.6, 0.62, 0.68), "funk", 1.2)
			Ton.spiele(ego.spiel, "hit-boom", -16.0)
		"midas":
			midas = float((w()["midas"]["sek"] as Array)[st - 1])
			_midas_gold = int((w()["midas"]["gold"] as Array)[st - 1])
			ego.spiel.effekte.welle(fuss, 1.2 * Werte.ZELLE, PaulZauber.GOLD, "funk", 0.5)
			kit.klang("paul_kasse", "ui-klick", -4.0)
	ego.spiel.melde(PaulTraenke.trank_name(id) + "!", 1.2)


## Paul fällt: liegt eine Ägis im Beutel, verbraucht sie sich und er verliert keine Jetons. true = gerettet.
func aegis_rettet() -> bool:
	for i in beutel.size():
		if str((beutel[i] as Dictionary)["id"]) == "aegis":
			beutel.remove_at(i)
			aegis_n += 1
			ego.spiel.melde(Sprache.t("Ägis: keine Jetons verloren."), 2.0)
			return true
	return false


## Ein Kill durch Paul: unter Midas gibt es Gold.
func bei_kill(g: Gegner) -> void:
	if midas <= 0.0:
		return
	ego.spiel.budget += _midas_gold
	kit.zauber.texte.append({"p3": ego._zu3d(g.position, 1.2), "text": "+%d" % _midas_gold, "farbe": PaulZauber.GOLD, "t": 0.0})


# ------------------------------------------------------------------ Schutz

## Treffer auf Paul: erst die Schildrune, dann Sondes Schild nehmen den Verlust.
func nach_treffer(k: Kommandant, verlust: float) -> void:
	var rest := verlust
	if schild > 0.0 and rest > 0.0:
		var n := minf(schild, rest)
		schild -= n
		rest -= n
	if sonde_schild > 0.0 and rest > 0.0:
		var n := minf(sonde_schild, rest)
		sonde_schild -= n
		rest -= n
		if sonde_schild <= 0.0:
			_schild_bricht()
	k.leben += verlust - rest


func _schild_bricht() -> void:
	var d: Dictionary = w()["sondeschild"]
	_sonde_ab = float(d["abkling"])
	var p := ego._fuss2d()
	var r := float(d["radius"]) * Werte.ZELLE
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p) <= r:
			kit.trifft(g, wert("sondeschild", "blitz") * kit.f().schaden_faktor(), "leihschild")
	ego.spiel.effekte.welle(p, r, SCHILD, "funk", 0.45)
	kit.klang("sonde_schild_bruch", "hit-boom", -8.0)


# ------------------------------------------------------------------ Ablauf

func weiter(dt: float, frei: bool, links: bool) -> void:
	rauch = maxf(0.0, rauch - dt)
	midas = maxf(0.0, midas - dt)
	var welle: bool = ego.spiel.phase != 0
	var k: Kommandant = ego.spiel.kommandant
	if welle and tr_.aktiv.has("regen") and k != null and not k.gefallen:
		k.leben = minf(k.max_leben, k.leben + wert("regen") * dt)
	if welle and tr_.aktiv.has("sondeschild") and sonde_schild <= 0.0:
		_sonde_ab -= dt
		if _sonde_ab <= 0.0:
			sonde_schild = wert("sondeschild", "schild")
	_ladestrahl(dt, frei, links)
	if begleiter != null:
		_begleiter_weiter(dt)


func ladestrahl_an() -> bool:
	return tr_.aktiv.has("ladestrahl") and not tr_.granatwerfer()


func _ladestrahl(dt: float, frei: bool, links: bool) -> void:
	if not ladestrahl_an():
		laden = -1.0
		return
	if frei and links and not kit.zauber.zaubert():
		if laden < 0.0:
			laden = 0.0
			kit.klang("ladestrahl_laden", "tc-arc", -8.0)
		laden += dt
	elif laden >= 0.0:
		_ladestrahl_los()


func _ladestrahl_los() -> void:
	var d: Dictionary = w()["ladestrahl"]
	var voll := clampf(laden / float(d["laden"]), 0.25, 1.0)
	laden = -1.0
	strahl_n += 1
	var von := ego._fuss2d()
	var bl := ego._blick()
	var r := Vector2(bl.x, bl.z).normalized()
	var bis := von + r * float(d["weite"]) * Werte.ZELLE
	var breite := float(d["breite"]) * Werte.ZELLE
	var schaden := wert("ladestrahl", "schaden") * voll * kit.f().schaden_faktor() * kit.gold_faktor * tr_.faktor("kraft")
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
			continue
		if Geometry2D.get_closest_point_to_segment(g.position, von, bis).distance_to(g.position) <= breite:
			kit.trifft(g, schaden, "ladestrahl")
	var a := kit.hand3d() if ego.schulter_an() else ego.hd.kamera.global_position + bl * 0.5 + ego._rechts() * 0.18 - Vector3(0, 0.15, 0)
	var b := ego._zu3d(bis, 0.8)
	ego.fx.strahl(a, b, STRAHL, 0.05 + 0.08 * voll, 0.25)
	ego.fx.strahl(a, b, Color.WHITE, 0.02 + 0.03 * voll, 0.18)
	ego._trauma = minf(1.0, ego._trauma + 0.15 * voll)
	kit.klang("ladestrahl_loesen", "tc-rail", -8.0)


func _begleiter_holen() -> void:
	begleiter = Sprite3D.new()
	begleiter.texture = load(PLIPLOP_BILD) as Texture2D
	begleiter.region_enabled = true
	begleiter.region_rect = Rect2(0, 0, 64, 64)
	begleiter.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	begleiter.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	begleiter.pixel_size = 0.6 / 64.0
	begleiter.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	ego.hd.add_child(begleiter)
	begleiter.position = ego._zu3d(ego._fuss2d(), 0.3)


func _begleiter_weg() -> void:
	if begleiter != null and is_instance_valid(begleiter):
		begleiter.queue_free()
	begleiter = null


## Der Begleiter rollt hinter Paul her und schießt auf den nächsten Gegner.
func _begleiter_weiter(dt: float) -> void:
	var d: Dictionary = w()["pliplop"]
	var bl := ego._blick()
	var hinten := ego._fuss2d() - Vector2(bl.x, bl.z).normalized() * 0.8 * Werte.ZELLE + Vector2(ego._rechts().x, ego._rechts().z).normalized() * 0.7 * Werte.ZELLE
	var ziel3 := ego._zu3d(hinten, 0.3)
	begleiter.position = begleiter.position.lerp(ziel3, clampf(dt * 5.0, 0.0, 1.0))
	if ego.spiel.phase == 0:
		return
	_beg_takt -= dt
	if _beg_takt > 0.0:
		return
	var p := hinten
	var beste: Gegner = null
	var ab := float(d["weite"]) * Werte.ZELLE
	for g: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p) < ab:
			ab = g.position.distance_to(p)
			beste = g
	if beste == null:
		return
	_beg_takt = wert("pliplop", "takt")
	begleiter_n += 1
	kit.trifft(beste, wert("pliplop", "schaden") * kit.f().schaden_faktor(), "begleiter")
	ego.fx.strahl(begleiter.position + Vector3(0, 0.15, 0), ego._zu3d(beste.position, 0.5), Color("7cf2a8"), 0.03, 0.12)
	Ton.spiele(ego.spiel, "brakk-schuss-a", -18.0)


## Buff-Leiste: Gegenstände im Beutel hinter den Tränken; `o` linke obere Ecke. Breite zurück.
func male_beutel(ci: CanvasItem, o: Vector2) -> float:
	if beutel.is_empty():
		return 0.0
	var x := o.x
	for e: Dictionary in beutel:
		var id := str(e["id"])
		var r := Rect2(x, o.y, 36.0, 36.0)
		ci.draw_rect(r, Color(0.04, 0.05, 0.08, 0.62))
		ci.draw_rect(r, Color(PaulTraenke.FARBE[id], 0.9), false, 2.0)
		PaulTraenke.symbol(ci, id, Rect2(r.position + Vector2(2, 2), Vector2(32, 32)))
		x += 40.0
	PaulTraenke.Stil.schreibe(ci, Vector2(o.x, o.y + 50.0), ego._t("[T]"), 12, Color.WHITE)
	return x - o.x
