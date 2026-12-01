class_name Stufen
extends RefCounted
## Balance-Labor: Wallformen in Ausbaustufen (labor/bauweisen/wallformen.json, "stufen": [{"ab": Runde, "teile": [...]}]).
## Eine Stufe wird geplant, sobald ihre Runde erreicht ist – relativ zum dann geltenden Gegnerweg, zu den Checkpoints
## und zur Basis; Stufen mit „reaktiv“ und „meiste Treffer“ nutzen, was der Beobachter in den Wellen gesehen hat.
## Ein Planeintrag: {"z": Feld, "aus": ""|"stellung"|"turm", "panzer": bool, "turm": Turmart der Mitte oder ""}.
## „aus“ merkt das Feld für den Ausbau vor (gebaut wird er von den Regeln des Kaufplans); Panzer und Formturm gehören
## zur Stufe und baut die Bauweise selbst.


static func eintrag(z: Vector2i, aus: String = "", turm: String = "", panzer: bool = false) -> Dictionary:
	return {"z": z, "aus": aus, "turm": turm, "panzer": panzer}


## Alle Teile einer Stufe planen und an `plan` anhängen. `merker` behält, was spätere Stufen brauchen. Gibt zurück, wie
## viele Teile auf dieser Karte keinen Platz fanden.
static func plane(bot: BotApi, stufe: Dictionary, merker: Dictionary, plan: Array, variante: int) -> int:
	var nicht := 0
	for teil: Dictionary in stufe.get("teile", []):
		var neu: Array = []
		match str(teil.get("was", "")):
			"schlange":
				neu = _schlange(bot.spiel.karte, teil, merker, variante % 2 == 1)
			"luecken_stellungen":
				_luecken_stellungen(merker, plan)
				continue
			"panzer_schwach":
				for w: Vector2i in bot.spiel.karte.schwachstellen(int(teil.get("zahl", 3))):
					neu.append(eintrag(w, "", "", true))
			"riegel":
				neu = _riegel(bot.spiel.karte, teil, merker, variante % 2 == 1)
			"formturm":
				neu = _formturm_teil(bot, teil, merker, plan)
			"wachposten":
				neu = _wachposten(bot.spiel.karte, 3 + (variante % 2), variante % 2 == 1)
			"wachposten_reihe":
				neu = _wachposten_reihe(bot.spiel.karte, 3 + (variante % 2), variante % 2 == 1, int(teil.get("hinter_cp", 0)), plan)
			"umweg_reaktiv":
				neu = _umweg_reaktiv(bot, int(teil.get("zahl", 3)))
			_:
				push_error("Unbekannter Stufen-Teil: %s" % str(teil.get("was", "")))
		if neu.is_empty():
			nicht += 1
		plan.append_array(neu)
	return nicht


# ------------------------------------------------------------------ Hilfen

static func _cp(k: Karte, i: int) -> Vector2i:
	if k.checkpoints.is_empty():
		return k.basis
	return k.checkpoints[mini(i, k.checkpoints.size() - 1)]


## Höhe, auf der der Weg die Spalte x kreuzt (sonst die Mitte).
static func _weg_y(k: Karte, x: int) -> int:
	for z: Vector2i in Wegbau.route(k):
		if z.x == x:
			return z.y
	return Werte.ZEILEN / 2


## Erdwall-Zeile in Spalte x von y0 bis y1; gebaut wird zur Lücke hin (`unten` = die Lücke bleibt unten).
static func _zeile(k: Karte, x: int, y0: int, y1: int, unten: bool) -> Array:
	var ys: Array = range(y0, y1 + 1)
	if not unten:
		ys.reverse()
	var aus: Array = []
	for y: int in ys:
		var z := Vector2i(x, y)
		if k.in_karte(z) and (k.ist_bebaubar(z) or k.inhalt(z) == Karte.WALL):
			aus.append(z)
	return aus


# ------------------------------------------------------------------ W1 Schlange

## Querreihen vor einem Checkpoint mit versetzten Lücken (zwei Felder, abwechselnd oben und unten). "reihen" nennt die
## Reihen: 0 und 1 liegen zwei und vier Spalten vor dem Checkpoint, 2 die dritte. "halb": kurze Reihen um den Weg.
static func _schlange(k: Karte, teil: Dictionary, merker: Dictionary, spiegel: bool) -> Array:
	var cp := _cp(k, int(teil.get("cp", 0)))
	var spalten: Array = []
	for dx: int in [-2, -4, -6, 2, 4, 6]:
		var x := cp.x + dx
		if spalten.size() < 3 and x >= Werte.ZONE_SPALTEN + 1 and x < Werte.SPALTEN - 1:
			spalten.append(x)
	var sortiert := spalten.duplicate()
	sortiert.sort()
	var halb := int(teil.get("halb", 0))
	var aus: Array = []
	for nr: int in teil.get("reihen", [0, 1]):
		if nr >= spalten.size():
			continue
		var x: int = spalten[nr]
		var luecke_oben := (sortiert.find(x) % 2 == 0) != spiegel
		var y0 := 2 if luecke_oben else 0
		var y1 := Werte.ZEILEN - 1 if luecke_oben else Werte.ZEILEN - 3
		var kante := Vector2i(x, y0 if luecke_oben else y1)
		if halb > 0:
			var mitte := _weg_y(k, x)
			y0 = clampi(mitte - (halb if luecke_oben else halb + 1), 0, Werte.ZEILEN - 1)
			y1 = clampi(mitte + (halb + 1 if luecke_oben else halb), 0, Werte.ZEILEN - 1)
			kante = Vector2i(x, y0 if luecke_oben else y1)
		var felder := _zeile(k, x, y0, y1, not luecke_oben)
		for z: Vector2i in felder:
			aus.append(eintrag(z))
		if halb == 0 and not felder.is_empty():
			if not merker.has("luecken"):
				merker["luecken"] = []
			merker["luecken"].append({"mitte": Vector2i(x, 0 if luecke_oben else Werte.ZEILEN - 1), "kante": kante})
	return aus


## Die Wälle an den Lückenkanten für Stellungen vormerken.
static func _luecken_stellungen(merker: Dictionary, plan: Array) -> void:
	for l: Dictionary in merker.get("luecken", []):
		for p: Dictionary in plan:
			if p["z"] == l["kante"] and str(p["turm"]) == "":
				p["aus"] = "stellung"
				p.erase("gemerkt")


# ------------------------------------------------------------------ W2 Stellungsriegel

## Zeile quer hinter ("dx" > 0) oder vor einem Checkpoint. "gegen": die Lücke liegt am anderen Ende als bei der ersten
## Zeile, damit der Weg pendelt.
static func _riegel(k: Karte, teil: Dictionary, merker: Dictionary, spiegel: bool) -> Array:
	var cp := _cp(k, int(teil.get("cp", 0)))
	var x := clampi(cp.x + int(teil.get("dx", 2)), Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 2)
	if not merker.has("riegel_unten"):
		merker["riegel_unten"] = (_cp(k, 0).y < Werte.ZEILEN / 2) != spiegel
		merker["zeilen"] = []
	var unten: bool = merker["riegel_unten"]
	if bool(teil.get("gegen", false)):
		unten = not unten
	(merker["zeilen"] as Array).append(Vector2i(x, cp.y))
	var alle := int(teil.get("stellung_alle", 0))
	var aus: Array = []
	for z: Vector2i in _zeile(k, x, 0, Werte.ZEILEN - 1, unten):
		var stellung := alle > 0 and posmod(z.y - cp.y, alle) == 0
		aus.append(eintrag(z, "stellung" if stellung else "", "", bool(teil.get("panzer", false))))
	return aus


# ------------------------------------------------------------------ Formtürme

## Felder eines Formturm-Bausteins nahe `anker` (Mitte zuerst), in allen acht Lagen gesucht; [] = passt nirgends.
static func baustein(k: Karte, anker: Vector2i, form: String, belegt: Dictionary, radius: int = 5) -> Array:
	var weg := {}
	for z: Vector2i in Wegbau.route(k):
		weg[z] = true
	var mitten: Array = []
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var z := anker + Vector2i(dx, dy)
			if k.in_karte(z) and z.x >= Werte.ZONE_SPALTEN and Vector2(dx, dy).length() <= radius:
				mitten.append(z)
	var wert := func(z: Vector2i) -> float: return Vector2(z - anker).length() + (1.5 if weg.has(z) else 0.0)
	mitten.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var wa: float = wert.call(a)
		var wb: float = wert.call(b)
		return wa < wb or (wa == wb and (a.x < b.x or (a.x == b.x and a.y < b.y))))
	for mitte: Vector2i in mitten:
		for lage in 8:
			var felder: Array = []
			var neu: Array = []
			for o: Vector2i in Bauweise.FORMEN[form]:
				var v := Vector2i(o.x * (-1 if lage >= 4 else 1), o.y)
				for i in lage % 4:
					v = Vector2i(-v.y, v.x)
				var f := mitte + v
				if belegt.has(f) or not k.in_karte(f):
					break
				if k.inhalt(f) == Karte.WALL:
					if k.ausbau.has(f) or k.stuetze_von.has(f):
						break
				elif k.ist_bebaubar(f):
					neu.append(f)
				else:
					break
				felder.append(f)
			if felder.size() == (Bauweise.FORMEN[form] as Array).size() and Wegbau.offen_mit(k, neu):
				return felder
	return []


static func _formturm_teil(bot: BotApi, teil: Dictionary, merker: Dictionary, plan: Array) -> Array:
	var k: Karte = bot.spiel.karte
	var form := str(teil.get("form", "t"))
	var anker := _anker(bot, str(teil.get("ort", "")), merker)
	if anker == Karte.KEINE:
		return []
	if not merker.has("anker"):
		merker["anker"] = []
	(merker["anker"] as Array).append(anker)
	var belegt := {}
	for p: Dictionary in plan:
		belegt[p["z"]] = true
	var felder := baustein(k, anker, form, belegt)
	var aus: Array = []
	for i in felder.size():
		var arm_stellung: bool = i > 0 and bool(teil.get("arme_stellung", false))
		aus.append(eintrag(felder[i], "turm" if i == 0 else ("stellung" if arm_stellung else ""), str(teil.get("art", "")) if i == 0 else ""))
	return aus


## Wohin ein Formturm soll.
static func _anker(bot: BotApi, ort: String, merker: Dictionary) -> Vector2i:
	var k: Karte = bot.spiel.karte
	var r := Wegbau.route(k)
	if r.size() < 3:
		return Karte.KEINE
	var i1 := Wegbau.index_bei(r, _cp(k, 0))
	var i2 := Wegbau.index_bei(r, _cp(k, 1))
	var frueher: Array = merker.get("anker", [])
	match ort:
		"vor_cp1":
			return r[clampi(i1 - 3, 0, r.size() - 1)]
		"naechster_knick":
			var ab := Wegbau.index_bei(r, frueher[0]) if not frueher.is_empty() else i1
			for i in range(maxi(ab + 3, 1), r.size() - 1):
				if (r[i] as Vector2i) - (r[i - 1] as Vector2i) != (r[i + 1] as Vector2i) - (r[i] as Vector2i):
					return r[i]
			return r[clampi(ab + 5, 0, r.size() - 1)]
		"dazwischen":
			if frueher.size() < 2:
				return r[clampi(i1, 0, r.size() - 1)]
			return r[(Wegbau.index_bei(r, frueher[0]) + Wegbau.index_bei(r, frueher[1])) / 2]
		"langer_gang_vor_cp2":
			var von := i1 if i1 < i2 else 0
			var bis := maxi(i2, von + 1)
			var beste_mitte := (von + bis) / 2
			var beste := 0
			var start := von
			for i in range(von + 1, mini(bis + 1, r.size())):
				if i + 1 >= mini(bis + 1, r.size()) or (r[i] as Vector2i) - (r[i - 1] as Vector2i) != (r[i + 1] as Vector2i) - (r[i] as Vector2i):
					if i - start > beste:
						beste = i - start
						beste_mitte = (start + i) / 2
					start = i
			return r[clampi(beste_mitte, 0, r.size() - 1)]
		"zwischen_zeilen":
			return r[clampi((i1 + i2) / 2, 0, r.size() - 1)]
		"beste_luecke":
			var bestes := Karte.KEINE
			var s_best := -1.0
			for l: Dictionary in merker.get("luecken", []):
				var s := Beobachter.im_umkreis(bot.beobachter.posten_schaden, l["kante"], 3.0)
				if s > s_best:
					s_best = s
					bestes = l["mitte"]
			return bestes
		"meiste_treffer":
			return _wegfeld(r, bot.beobachter.treffer_gesamt, 1.0, true)
	push_error("Unbekannter Ort für einen Formturm: %s" % ort)
	return Karte.KEINE


## Das Feld der Route mit den meisten bzw. wenigsten Treffern im Umkreis (Anfang und Ende ausgenommen).
static func _wegfeld(r: Array, treffer: Dictionary, radius: float, meiste: bool) -> Vector2i:
	var bestes := Karte.KEINE
	var s_best := -INF
	for i in range(2, r.size() - 2):
		var s := Beobachter.im_umkreis(treffer, r[i], radius) * (1.0 if meiste else -1.0)
		if s > s_best:
			s_best = s
			bestes = r[i]
	return bestes


# ------------------------------------------------------------------ W6 Wachposten

## Wie bisher: einzelne Wälle im Abstand 2 zum Weg, abwechselnd links und rechts, jeder mit Stellung.
static func _wachposten(k: Karte, abstand: int, spiegel: bool) -> Array:
	var aus: Array = []
	var r := Wegbau.route(k)
	var weg := {}
	for z: Vector2i in r:
		weg[z] = true
	var i := int(r.size() * 0.1)
	var seite := 1 if not spiegel else -1
	while i < r.size() - 1:
		var z: Vector2i = r[i]
		var dir: Vector2i = (r[i + 1] as Vector2i) - z
		var w: Vector2i = z + Vector2i(dir.y, dir.x) * 2 * seite
		if not weg.has(w):
			aus.append(eintrag(w, "stellung"))
		seite = -seite
		i += abstand
	return aus


## Zweite Reihe hinter einem Checkpoint: bis zu fünf Posten schräg versetzt quer über den Weg – jeder steht einzeln
## (Wachposten), zusammen verlängern sie den Weg. Passt nirgends eine solche Reihe, Posten wie in der ersten Reihe,
## versetzt und auf der anderen Seite.
static func _wachposten_reihe(k: Karte, abstand: int, spiegel: bool, cp_index: int, plan: Array) -> Array:
	var aus: Array = []
	var r := Wegbau.route(k)
	var schon := {}
	for p: Dictionary in plan:
		schon[p["z"]] = true
	var hinter := maxi(0, Wegbau.index_bei(r, _cp(k, cp_index))) + 1
	var einzeln := func(f: Vector2i, neu: Array) -> bool:
		return not schon.has(f) and not Wegbau.N4.any(func(n: Vector2i) -> bool: return schon.has(f + n) or neu.has(f + n) or k.inhalt(f + n) == Karte.WALL)
	var schraeg: Array = [Vector2i(1, -1), Vector2i(1, 1)] if spiegel else [Vector2i(1, 1), Vector2i(1, -1)]
	var reihe := Wegbau.linie(k, Wegbau.felder_um_stueck(k, r.slice(hinter, hinter + 10), 3), schraeg, 5, einzeln)
	if not reihe.is_empty():
		return reihe.map(func(z: Vector2i) -> Dictionary: return eintrag(z, "stellung"))
	var weg := {}
	for z: Vector2i in r:
		weg[z] = true
	var belegt := {}
	for p: Dictionary in plan:
		belegt[p["z"]] = true
	var i := maxi(0, Wegbau.index_bei(r, _cp(k, cp_index))) + 1 + abstand / 2
	var seite := -1 if not spiegel else 1
	while i < r.size() - 1 and aus.size() < 5:
		var z: Vector2i = r[i]
		var dir: Vector2i = (r[i + 1] as Vector2i) - z
		for weite: int in [2, 3]:
			var w: Vector2i = z + Vector2i(dir.y, dir.x) * weite * seite
			if not weg.has(w) and not belegt.has(w) and k.ist_bebaubar(w) and not Wegbau.N4.any(func(n: Vector2i) -> bool: return belegt.has(w + n) or k.inhalt(w + n) == Karte.WALL):
				belegt[w] = true
				aus.append(eintrag(w, "stellung"))
				break
		seite = -seite
		i += abstand
	return aus


## Reaktiv: 2–3 Wälle als Umweg vor dem Ziel, das in der letzten Welle verloren ging (Leben: die Basis, sonst der
## Checkpoint). Ohne Verlust an der Wegstelle mit den wenigsten Treffern.
static func _umweg_reaktiv(bot: BotApi, zahl: int) -> Array:
	var k: Karte = bot.spiel.karte
	var b: Beobachter = bot.beobachter
	var stuecke: Array = []
	if b.leben_verloren > 0:
		stuecke.append(Wegbau.fenster_vor(k, k.basis))
	elif not b.cp_verloren.is_empty():
		stuecke.append(Wegbau.fenster_vor(k, k.checkpoints[b.cp_verloren.back()]))
	else:
		var r := Wegbau.route(k)
		var i := r.find(_wegfeld(r, b.treffer, 2.0, false))
		if i >= 0:
			stuecke.append(r.slice(maxi(0, i - 4), i + 4))
	stuecke.append(Wegbau.fenster_vor(k, k.basis))   # falls dort kein Umweg geht
	for stueck: Array in stuecke:
		var felder := Wegbau.umweg_felder(k, stueck, zahl)
		if not felder.is_empty():
			return felder.map(func(z: Vector2i) -> Dictionary: return eintrag(z))
	return []
