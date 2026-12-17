extends RefCounted
class_name Auftragsbot
## Labor (Paul): verfolgt die genommenen Akten wie ein bemühter Spieler, damit sich Erfüllungsquoten je Seltenheit
## messen lassen. Die Wahl im Koffer bleibt zufällig (TD_PAUL_AUTOWAHL); dieser Bot sorgt nur dafür, dass die
## Bau-Ziele (bau, anzahl, abriss, upgrade, stufe, besetzt, ausgaben, budget) vor dem Wellenstart erreicht werden.
## Weglänge: probiert Erdwälle und behält nur die, die den Weg verlängern.
## Nicht verfolgt (zählen nur, wenn sie von selbst klappen): Formationen, Turmtausch, Ortsaufträge, Leben,
## Checkpoints, Kills (dafür baut er höchstens einen passenden Bau mehr).
##   labor.gd … spiele <aus.jsonl> <samen> <n> paul einfach auftragsbot=1   (setzt TD_PAUL_AUTOWAHL und TD_STATISTIK)

const VERFOLGT := ["bau:", "anzahl:", "abriss:", "upgrade", "stufe:", "besetzt", "ausgaben", "budget", "kills:", "weg"]
const TURM_HILFSWAELLE := 6   # Erdwälle je Bauphase, um eine Turm-Form zu bilden
const WEG_VERSUCHE := 20   # Erdwälle, die je Schritt für einen längeren Gegnerweg ausprobiert werden
const SCHRITTE_MAX := 60   # Aktionen je Bauphase für die Akten

var rng := RandomNumberGenerator.new()


func _init(samen: int) -> void:
	rng.seed = samen   # eigener Zufall: die Partie selbst zieht dadurch nicht anders


## Vor dem Kaufplan: Bau- und Abriss-Ziele erfüllen. Gibt die Budget-Rücklage zurück, die der Kaufplan nicht
## antasten soll (höchstes offenes Budget-Ziel).
func vor_kauf(bot: BotApi) -> int:
	var schritte := 0
	var fortschritt := true
	while fortschritt and schritte < SCHRITTE_MAX:
		fortschritt = false
		for offen: Array in _offene(bot.spiel):
			var zaehler: String = offen[0]
			if zaehler == "budget" or zaehler.begins_with("ausgaben"):
				continue
			if _schritt(bot, zaehler):
				fortschritt = true
				schritte += 1
	var ruecklage := 0
	for offen: Array in _offene(bot.spiel, true):   # Budget-Ziele stehen zu Beginn oft schon: immer zurücklegen
		if str(offen[0]) == "budget":
			ruecklage = maxi(ruecklage, ceili(float(offen[1])))
	return ruecklage


## Nach dem Kaufplan: Ausgabe-Ziele mit Erdwällen und Ausbaustufen auffüllen, Stellungen besetzen.
func nach_kauf(bot: BotApi) -> void:
	var schritte := 0
	while schritte < SCHRITTE_MAX:
		var offen := _offene(bot.spiel).filter(func(o: Array) -> bool: return str(o[0]).begins_with("ausgaben"))
		if offen.is_empty() or not (_ausbau(bot, "") or _baue(bot, "wall")):
			break
		schritte += 1
	bot.besatzung_zuweisen()
	_weg(bot)   # Weg-Ziele prüft der Wellenstart mit dem angezeigten Weg


## Offene Mindest-Ziele der genommenen Akten, die vor dem Wellenstart entschieden werden: [[zaehler, ziel], …].
## `auch_budget`: Budget-Ziele mitliefern (sonst nur Bau-Ziele).
func _offene(spiel: Node, auch_budget: bool = true) -> Array:
	var aus: Array = []
	var auftrag: Dictionary = spiel.auftrag
	for lauf: Dictionary in auftrag.get("liste", []):
		if str(lauf.get("fertig", "")) != "" or lauf.has("ort"):
			continue
		var a := Auftraege.eintrag(str(lauf["id"]))
		for i in (a["bed"] as Array).size():
			var b: Array = a["bed"][i]
			var z := Auftraege._zaehler(lauf, b)
			if str(b[2]) != "min" or not VERFOLGT.any(func(p: String) -> bool: return z.begins_with(p)):
				continue
			if z == "budget" and not auch_budget:
				continue
			if z == "budget" or not Auftraege._bed_ok(spiel, auftrag, lauf, a, i):
				aus.append([z, float((lauf["ziele"] as Array)[i])])
	return aus


## Ein Schritt in Richtung eines Zählers; true, wenn etwas gebaut, abgerissen oder ausgebaut wurde.
func _schritt(bot: BotApi, zaehler: String) -> bool:
	var g := zaehler.get_slice(":", 1)
	if zaehler.begins_with("bau:") or zaehler.begins_with("anzahl:"):
		return _baue(bot, g)
	if zaehler.begins_with("abriss:"):
		return _reisse_ab(bot, g)
	if zaehler == "upgrade":
		return _ausbau(bot, "")
	if zaehler.begins_with("stufe:"):
		return _ausbau(bot, g)
	if zaehler == "weg":
		return _weg_laenger(bot)
	if zaehler == "besetzt":
		bot.besatzung_zuweisen()
		return _baue(bot, "stellung")
	if zaehler.begins_with("kills:"):   # Kills entscheiden sich in der Welle: sorgt nur dafür, dass es den Schützen gibt
		var k: Karte = bot.spiel.karte
		if g == "turm" and not k.ausbau.values().has(Karte.TURM):
			return _baue(bot, "turm")
		if g == "truppen" and (bot.spiel.fabriken as Dictionary).is_empty():
			return _baue(bot, "fabrik")
	return false


func _baue(bot: BotApi, typ: String) -> bool:
	var moegliche := bot.erlaubte_aktionen([typ]).filter(func(a: Dictionary) -> bool: return str(a["a"]) == "bau")
	if typ == "turm" and moegliche.is_empty():
		return _turm_form(bot)
	for n in mini(8, moegliche.size()):
		var a: Dictionary = moegliche[rng.randi_range(0, moegliche.size() - 1)]
		if bool(bot.fuehre_aus(a).get("ok", false)):
			return true
	return false


## Türme stehen auf Erdwall-Formen: fehlt ein Turmplatz, einen Erdwall neben einen vorhandenen setzen, bis eine Form
## entsteht (höchstens TURM_HILFSWAELLE je Bauphase).
func _turm_form(bot: BotApi) -> bool:
	var schon := int(bot.spiel.auftrag.get("_bot_hilfswaelle", 0))
	if schon >= TURM_HILFSWAELLE:
		return false
	var k: Karte = bot.spiel.karte
	var neben := {}
	for z: Vector2i in k.feld:
		if int(k.feld[z]) == Karte.WALL and not k.ausbau.has(z):
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				neben[z + d] = true
	var moegliche := bot.erlaubte_aktionen(["wall"]).filter(func(a: Dictionary) -> bool:
		return str(a["a"]) == "bau" and neben.has(Vector2i(int(a["x"]), int(a["y"]))))
	if moegliche.is_empty():
		moegliche = bot.erlaubte_aktionen(["wall"]).filter(func(a: Dictionary) -> bool: return str(a["a"]) == "bau")
	if moegliche.is_empty():
		return false
	bot.spiel.auftrag["_bot_hilfswaelle"] = schon + 1
	return bool(bot.fuehre_aus(moegliche[rng.randi_range(0, moegliche.size() - 1)]).get("ok", false))


## Einen Erdwall setzen, der den Gegnerweg verlängert; Versuche ohne Wirkung werden wieder abgerissen.
func _weg_laenger(bot: BotApi) -> bool:
	var am_weg := {}   # nur Felder direkt neben dem Gegnerweg können ihn verlängern
	for f: Vector2i in bot.spiel.karte.pfad:
		am_weg[f] = true   # ein Wall auf dem Weg zwingt zum Umweg
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			am_weg[f + d] = true
	var moegliche := bot.erlaubte_aktionen(["wall"]).filter(func(a: Dictionary) -> bool:
		return str(a["a"]) == "bau" and am_weg.has(Vector2i(int(a["x"]), int(a["y"]))))
	for n in mini(WEG_VERSUCHE, moegliche.size()):
		var a: Dictionary = moegliche[rng.randi_range(0, moegliche.size() - 1)]
		var vorher := _weg(bot)
		if not bool(bot.fuehre_aus(a).get("ok", false)):
			continue
		if _weg(bot) > vorher:
			return true
		bot.abreissen(Vector2i(int(a["x"]), int(a["y"])))
	return false


## Gegnerweg jetzt (die Anzeige rechnet ihn sonst nur alle 0,4 s neu, der Bot baut aber in einem Bild).
func _weg(bot: BotApi) -> int:
	bot.spiel._weg_in = 0.0
	bot.spiel._aktualisiere_weganzeige(0.0)
	return int((bot.spiel.weg_info as Array)[0])


## Abriss eines Baus der Art `typ`, der schon zu Beginn der Bauphase stand (nur der zählt netto). Fehlt einer, wird
## er nicht erst gebaut – das zählte netto nicht.
func _reisse_ab(bot: BotApi, typ: String) -> bool:
	var k: Karte = bot.spiel.karte
	var art: int = BotApi.TYPEN.get(typ, -1)
	var felder: Array = []
	for z: Vector2i in k.feld:
		if not k.fest.has(z) and int(k.feld[z]) == art:
			felder.append(z)
	if typ == "fabrik":
		for z: Vector2i in bot.spiel.fabriken:
			if not k.paar.has(z) and not felder.has(z):
				felder.append(z)
	for i in range(felder.size() - 1, 0, -1):   # mischen mit dem eigenen Zufall
		var j := rng.randi_range(0, i)
		var t: Vector2i = felder[i]
		felder[i] = felder[j]
		felder[j] = t
	for z: Vector2i in felder:
		if bool(bot.abreissen(z).get("ok", false)):
			return true
	return false


## Eine bezahlbare Ausbaustufe; `nur` = "turm" beschränkt auf Türme.
func _ausbau(bot: BotApi, nur: String) -> bool:
	var k: Karte = bot.spiel.karte
	var wahlen := bot.ausbau_wahlen().filter(func(a: Dictionary) -> bool:
		return str(a["a"]) == "aufwerten" and not str(a.get("wahl", "")).begins_with("neben:") \
			and (nur == "" or (nur == "turm" and int(k.ausbau.get(Vector2i(int(a["x"]), int(a["y"])), -1)) == Karte.TURM)))
	if wahlen.is_empty():
		return false
	return bool(bot.fuehre_aus(wahlen[rng.randi_range(0, wahlen.size() - 1)]).get("ok", false))
