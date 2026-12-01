class_name Reaktionen
extends RefCounted
## Balance-Labor: Reaktionsregeln eines Kaufplans – {"tu": "leck"}, "sprenger", "konter", "fabrik_bedraengt". Die
## Bauweise ruft jede höchstens einmal je Bauphase auf, in der Reihenfolge des Kaufplans (R1, R2, R4, R3), vor der
## übrigen Regelliste. Bezahlt wird aus dem laufenden Geld (Gratis-Wälle und -Stellungen zuerst), die Rücklage des
## Anführers bleibt liegen. Der Gegnerweg wird dabei nie geschlossen (Wegbau). Keine Regel baut eine Fabrik.
## Manche Reaktionen setzen nur einen Wunsch, den die Regeln „fabrik“ und „stellung“ danach erfüllen.

const NAMEN: Array[String] = ["leck", "sprenger", "konter", "fabrik_bedraengt"]
const BESONDERE: Array[String] = ["rauch", "schild", "schwarm", "belagerung"]

var zaehler := {"leck": 0, "sprenger": 0, "konter": 0, "fabrik_bedraengt": 0}
var phase: Array[String] = []      # was in dieser Bauphase geschah (fürs Protokoll)
var wunsch_truppen: Array = []     # nächste neue Fabriken bekommen diese Truppen
var flanken_stellungen := 0        # so viele Stellungen sollen den Weg von der Seite oder von hinten bestreichen
var _scharf_ausbauen := Vector2i(-1, -1)   # diese Scharfschützen-Fabrik soll auf Stufe 2
var _extra := 0                    # Rücklage


func fuehre_aus(bot: BotApi, name: String, ruecklage: int) -> void:
	_extra = ruecklage
	var text := ""
	match name:
		"leck":
			text = _leck(bot)
		"sprenger":
			text = _sprenger(bot)
		"konter":
			text = _konter(bot)
		"fabrik_bedraengt":
			text = _fabrik_bedraengt(bot)
	if text != "":
		zaehler[name] += 1
		phase.append("%s: %s" % [name, text])


func _kann_zahlen(bot: BotApi, preis: int) -> bool:
	return preis == 0 or int(bot.spiel.budget) - preis >= _extra


func _wall(bot: BotApi, z: Vector2i) -> bool:
	var k: Karte = bot.spiel.karte
	if k.inhalt(z) == Karte.WALL:
		return true
	if not k.ist_bebaubar(z) or not _kann_zahlen(bot, bot.spiel.kosten_bei(z, Karte.WALL)) or not Wegbau.offen_mit(k, [z]):
		return false
	return bot.baue(z, "wall")["ok"]


func _panzer(bot: BotApi, z: Vector2i) -> bool:
	if bot.spiel.karte.panzer.has(z) or not _kann_zahlen(bot, Werte.KOSTEN_PANZER):
		return false
	return bot.baue(z, "panzer")["ok"]


func _stellung(bot: BotApi, z: Vector2i) -> bool:
	if not _kann_zahlen(bot, bot.spiel.kosten(Karte.STELLUNG)) or bot.spiel.bau_hindernis(z, Karte.STELLUNG) != "":
		return false
	return bot.baue(z, "stellung")["ok"]


## Hat eine Truppe keine Stellung? (Plätze der Fabriken gegen Zahl der Stellungen)
func _truppe_ohne_stellung(bot: BotApi) -> bool:
	var s: Node = bot.spiel
	var truppen := 0
	for z: Vector2i in s.fabriken:
		if not s.karte.paar.has(z):
			truppen += int(s.truppen_limit(z))
	var stellungen := 0
	for z: Vector2i in s.karte.ausbau:
		if s.karte.ausbau[z] == Karte.STELLUNG:
			stellungen += 1
	return truppen > stellungen


# ------------------------------------------------------------------ R1

## Leben oder Checkpoint verloren: 2–4 Wälle als Umweg kurz vor dem verlorenen Ziel, dazu eine Stellung darauf.
func _leck(bot: BotApi) -> String:
	var b: Beobachter = bot.beobachter
	if b.leben_verloren <= 0 and b.cp_verloren.is_empty():
		return ""
	var k: Karte = bot.spiel.karte
	var ziel: Vector2i = k.basis if b.leben_verloren > 0 else k.checkpoints[b.cp_verloren.back()]
	var vorher := Wegbau.laenge(k)
	# nur so viele planen, wie sich bezahlen lassen – eine halbe Linie bringt keinen Umweg
	var bezahlbar: int = bot.spiel.freie_waelle + maxi(0, int(bot.spiel.budget) - _extra) / maxi(1, Werte.kosten_wall())
	var gebaut: Array = []
	for z: Vector2i in Wegbau.umweg_felder(k, Wegbau.fenster_vor(k, ziel), mini(4, bezahlbar)):
		if _wall(bot, z):
			gebaut.append(z)
	if gebaut.is_empty():
		return ""
	var dazu := ""
	if _truppe_ohne_stellung(bot):
		for z: Vector2i in gebaut:
			if _stellung(bot, z):
				dazu = ", Stellung darauf"
				break
	return "%d Wälle vor %s, Weg %d → %d%s" % [gebaut.size(), "der Basis" if ziel == k.basis else "Checkpoint %d" % (b.cp_verloren.back() + 1), vorher, Wegbau.laenge(k), dazu]


# ------------------------------------------------------------------ R2

static func welle_hat(nr: int, typ: String) -> bool:
	for t: Dictionary in Werte.wellen_plan(nr).get("trupps", []):
		if (t.get("typen", []) as Array).has(typ):
			return true
	return false


static func erste_runde_mit(typ: String) -> int:
	for nr in range(1, Werte.LETZTE_RUNDE + 1):
		if welle_hat(nr, typ):
			return nr
	return -1


## Vor einer Welle mit Sprengern: Panzer auf die Schwachstelle, reicht das Geld nicht, ein Vorriegel davor.
func _sprenger(bot: BotApi) -> String:
	if not welle_hat(bot.spiel.welle, "sprenger"):
		return ""
	var k: Karte = bot.spiel.karte
	var schwach := Karte.KEINE
	for w: Vector2i in k.schwachstellen(5):
		if not k.panzer.has(w):
			schwach = w
			break
	if schwach == Karte.KEINE:
		return ""
	if _panzer(bot, schwach):
		return "Panzer auf %s" % str(schwach)
	# Vorriegel: zwei Wälle 1–2 Felder davor, auf der Seite, von der gesprengt wird
	k.ersparnisse()
	var zugang := Karte.KEINE
	var beste := 0.0
	for p: Array in k._ersparnis_seite:
		if p[0] == schwach and float(k._ersparnis_seite[p]) > beste:
			beste = float(k._ersparnis_seite[p])
			zugang = p[1]
	if zugang == Karte.KEINE:
		return ""
	var hin: Vector2i = zugang - schwach
	var quer := Vector2i(hin.y, hin.x)
	var gebaut := 0
	for f: Vector2i in [schwach + hin * 2, schwach + hin * 2 + quer, schwach + hin * 2 - quer, schwach + hin + quer, schwach + hin - quer]:
		if gebaut < 2 and k.ist_bebaubar(f) and _wall(bot, f):
			gebaut += 1
	return "Vorriegel aus %d Wällen vor %s" % [gebaut, str(schwach)] if gebaut > 0 else ""


# ------------------------------------------------------------------ R4

## In der Bauphase vor dem ersten Auftritt eines besonderen Gegners.
func _konter(bot: BotApi) -> String:
	var s: Node = bot.spiel
	var k: Karte = s.karte
	# ein früher begonnener Ausbau der Scharfschützen geht weiter (zählt nicht neu)
	_scharfschuetzen_ziehen(bot)
	var teile: PackedStringArray = []
	for typ: String in BESONDERE:
		if erste_runde_mit(typ) != s.welle:
			continue
		match typ:
			"rauch":
				var scharf := Vector2i(-1, -1)
				var hat := false
				for z: Vector2i in s.fabriken:
					if not k.paar.has(z) and str(s.fabriken[z]["typ"]) == "scharfschuetze":
						hat = true
						if int(s.fabriken[z].get("stufe", 0)) < 2:
							scharf = z
							break
				if scharf.x >= 0:
					_scharf_ausbauen = scharf
					_scharfschuetzen_ziehen(bot)
					teile.append("Rauch: Scharfschützen %s auf Stufe 2 (jetzt %d)" % [str(scharf), int(s.fabriken[scharf].get("stufe", 0))])
				elif not hat:
					wunsch_truppen.append("scharfschuetze")
					teile.append("Rauch: nächste Fabrik Scharfschützen")
			"schild":
				flanken_stellungen = 2
				teile.append("Schild: die nächsten zwei Stellungen seitlich oder hinten")
			"schwarm":
				wunsch_truppen.append("plasmawerfer")
				teile.append("Schwarm: nächste Fabrik Plasmawerfer")
			"belagerung":
				var gepanzert: Array = []
				for w: Vector2i in dock_waelle(k):
					if gepanzert.size() < 2 and _panzer(bot, w):
						gepanzert.append(w)
				if not gepanzert.is_empty():
					teile.append("Belagerung: Panzer auf %s" % str(gepanzert))
	return "; ".join(teile)


func _scharfschuetzen_ziehen(bot: BotApi) -> void:
	var s: Node = bot.spiel
	if _scharf_ausbauen.x < 0:
		return
	if not s.fabriken.has(_scharf_ausbauen):
		_scharf_ausbauen = Vector2i(-1, -1)
		return
	for i in 2:
		if int(s.fabriken[_scharf_ausbauen].get("stufe", 0)) >= 2:
			_scharf_ausbauen = Vector2i(-1, -1)
			return
		var wahlen: Array = bot.ausbau_wahlen().filter(func(a: Dictionary) -> bool: return a["a"] == "aufwerten" and Vector2i(a["x"], a["y"]) == _scharf_ausbauen)
		if wahlen.is_empty() or int(s.budget) - _extra <= 0 or not bot.aufwerten(_scharf_ausbauen, str(wahlen[0]["wahl"]))["ok"]:
			return


## Wälle, an denen ein Belagerungsturm andocken dürfte: zuerst sein Ziel vom Start aus, dann die Wälle mit Stellung
## oder Turm, die der Zone am nächsten sind.
static func dock_waelle(k: Karte) -> Array:
	var aus: Array = []
	var ziel := k.andockziel(k.start_zelle())
	if not ziel.is_empty():
		aus.append(ziel["wall"])
	var rest: Array = k.ausbau.keys().filter(func(z: Vector2i) -> bool: return k.ausbau[z] == Karte.STELLUNG or k.ausbau[z] == Karte.TURM)
	var start := k.start_zelle()
	rest.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := Vector2(a - start).length()
		var db := Vector2(b - start).length()
		return da < db or (da == db and (a.x < b.x or (a.x == b.x and a.y < b.y))))
	for z: Vector2i in rest:
		if not aus.has(z):
			aus.append(z)
	return aus


## Wie viele Wegfelder (bis 3 Felder weit) bestreicht eine Stellung auf `z` an der Front vorbei? Ein Gegner schaut in
## Laufrichtung; getroffen wird er von der Seite oder von hinten, wenn die Stellung nicht vor ihm liegt.
static func flanken_wert(r: Array, z: Vector2i) -> int:
	var n := 0
	for i in r.size() - 1:
		var p: Vector2i = r[i]
		var zu := Vector2(z - p)
		if zu.length() <= 3.0 and zu.length() > 0.0 and Vector2((r[i + 1] as Vector2i) - p).dot(zu.normalized()) <= 0.2:
			n += 1
	return n


# ------------------------------------------------------------------ R3

## Eine Fabrik nahm in der letzten Welle Schaden: erst Stellungen für ihre Truppen, dann den Weg von der Schussstelle
## der Battlesphäre wegdrücken, geht das nicht, wird die nächste neue Fabrik eine mit Plasmawerfern.
func _fabrik_bedraengt(bot: BotApi) -> String:
	var s: Node = bot.spiel
	var k: Karte = s.karte
	var fabrik := Karte.KEINE
	var schlimmste := 0.0
	var b: Beobachter = bot.beobachter
	for z: Vector2i in b.fabriken_getroffen:
		if s.fabriken.has(z) and not k.paar.has(z) and float(b.fabriken_getroffen[z]["schaden"]) > schlimmste:
			schlimmste = float(b.fabriken_getroffen[z]["schaden"])
			fabrik = z
	if fabrik == Karte.KEINE:
		return ""
	var kopf := "Fabrik %s (%d %%)" % [str(fabrik), roundi(schlimmste * 100.0)]
	if (s.zugewiesen(fabrik) as Array).size() < 2:
		var neu := _stellungen_fuer(bot, fabrik)
		if neu > 0:
			return "%s: %d Stellung(en) zugewiesen" % [kopf, neu]
	var sphaere: Vector2i = b.fabriken_getroffen[fabrik]["sphaere"]
	if sphaere != Karte.KEINE:
		var abstand := Vector2(sphaere - fabrik).length()
		var plan := _wegdruecken(k, fabrik, abstand)
		if not plan.is_empty():
			var gebaut := 0
			for w: Vector2i in plan:
				if not _wall(bot, w):
					break
				gebaut += 1
			if gebaut > 0:
				return "%s: %d von %d Wällen gegen die Sphäre bei %s" % [kopf, gebaut, plan.size(), str(sphaere)]
	if not wunsch_truppen.has("plasmawerfer"):
		wunsch_truppen.append("plasmawerfer")
		return "%s: nächste Fabrik Plasmawerfer" % kopf
	return ""


## Bis zu zwei Stellungen nahe dem Wegstück an der Fabrik bauen (vorhandene Wälle zuerst) und ihr zuweisen.
func _stellungen_fuer(bot: BotApi, fabrik: Vector2i) -> int:
	var s: Node = bot.spiel
	var k: Karte = s.karte
	var r := Wegbau.route(k)
	var i := Wegbau.index_bei(r, fabrik)
	if i < 0:
		return 0
	var stueck: Array = r.slice(maxi(0, i - 3), i + 4)
	var nah := func(z: Vector2i) -> bool: return stueck.any(func(p: Vector2i) -> bool: return Vector2(p - z).length() <= 2.5)
	var fehlt := 2 - (s.zugewiesen(fabrik) as Array).size()
	var zahl := 0
	var felder: Array = []
	for z: Vector2i in k.feld:
		if k.feld[z] == Karte.WALL and not k.ausbau.has(z) and nah.call(z):
			felder.append(z)
	for z: Vector2i in Wegbau.felder_um_stueck(k, stueck, 2):
		if not r.has(z) and nah.call(z):
			felder.append(z)
	var nach_fabrik := func(a: Vector2i, b2: Vector2i) -> bool:
		var wa := Vector2(a - fabrik).length() + (0.0 if k.inhalt(a) == Karte.WALL else 100.0)
		var wb := Vector2(b2 - fabrik).length() + (0.0 if k.inhalt(b2) == Karte.WALL else 100.0)
		return wa < wb or (wa == wb and (a.x < b2.x or (a.x == b2.x and a.y < b2.y)))
	felder.sort_custom(nach_fabrik)
	for z: Vector2i in felder:
		if zahl >= fehlt:
			break
		if not _kann_zahlen(bot, (0 if k.inhalt(z) == Karte.WALL else s.kosten_bei(z, Karte.WALL)) + s.kosten(Karte.STELLUNG)):
			break
		if _wall(bot, z) and _stellung(bot, z) and bot.zuweisung(fabrik, z)["ok"]:
			zahl += 1
	return zahl


## 1–3 Wälle, nach denen kein Wegfeld mehr so nah an der Fabrik liegt wie die Stelle, von der die Sphäre schoss.
## [] = mit drei Wällen nicht zu schaffen.
static func _wegdruecken(k: Karte, fabrik: Vector2i, abstand: float) -> Array:
	var zu_nah := func(dazu: Array) -> Array:
		return Wegbau.hauptweg(k, dazu).filter(func(p: Vector2i) -> bool: return p.x >= Werte.ZONE_SPALTEN and Vector2(p - fabrik).length() <= abstand + 0.01)
	var plan: Array = []
	for schritt in 3:
		var jetzt: Array = zu_nah.call(plan)
		if jetzt.is_empty():
			return plan
		var bestes := Karte.KEINE
		var rest_beste := jetzt.size()
		for f: Vector2i in Wegbau.felder_um_stueck(k, jetzt, 1):
			if plan.has(f):
				continue
			var rest: int = (zu_nah.call(plan + [f]) as Array).size()
			if rest < rest_beste and Wegbau.offen_mit(k, plan + [f]):
				rest_beste = rest
				bestes = f
		if bestes == Karte.KEINE:
			return []
		plan.append(bestes)
	return plan if (zu_nah.call(plan) as Array).is_empty() else []
