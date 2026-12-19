class_name HeldBot
extends RefCounted
## Balance-Labor: kauft und führt den Helden des Normalmodus so gut, wie ein geübter Spieler es kann (Obergrenzen-Messung),
## und misst seinen Beitrag. Aufruf: werkzeuge/labor.gd … held=schaden|stuetze [held_ab=3] [ausbilden=0|1].
##   Kauf in Runde `ab` (bis dahin hält er das Geld zurück). Posten: das Feld, von dem aus am meisten Gegnerweg in
##   Reichweite und Sicht liegt, und zwar dort, wo in den letzten Runden wirklich Gegner liefen (spuren); wer klettert,
##   sucht zuerst Erdwälle, Irrtürmer einen Platz mit Türmen in Reichweite der Überladung. Jede Bauphase neu.
##   Q/E sofort bei Bereitschaft auf die dichteste Gruppe, R einmal je Runde im dicksten Moment.
##   Karten nach fester Liste: KARTEN[held][art].
##   ausbilden=1: je Bauphase eine Stufe kaufen, wenn sie höchstens AUSBILDEN_ANTEIL des Budgets kostet.
## beitrag() je Runde: Eigenschaden nach n/q/e/r/karte, ermöglichter Schaden (Aura, Überladung, Großer Plop, Leuchtspur),
## verhinderter Schaden und Heilung, Gold, Stufe.

const KARTEN := {
	"brakk": {"schaden": ["hitzestau", "durchschlag", "spiegelsaeule", "sammelruf", "fehlkopie", "doppelgaenger"],
		"stuetze": ["querschlaeger", "splitterladung", "wandersaeule", "letzte_order", "fliessband", "oberbefehl"]},
	"sonde7": {"schaden": ["querfeuer", "rueckstosssprung", "ueberheilung", "kettennetz", "orbit", "feuersturm"],
		"stuetze": ["leuchtspur", "magnetschrot", "notfallsender", "zweites_leben", "bombenteppich", "schutzengel"]},
	"irrtuermer": {"schaden": ["zweihaender", "sicherung_raus", "schleuderplop", "turmfluesterer", "riesenplop", "ueberlast"],
		"stuetze": ["rueckkopplung", "ueberspannung", "huckepack", "selbstbau", "formwandel", "plop_armee"]},
	"paul": {"schaden": ["wechselkurs", "happy_hour", "inflation", "schwarzmarkt", "umzug", "jackpot"],
		"stuetze": ["kopf_oder_zahl", "schmiergeld", "kofferwurf", "trinkgeld", "zweite_chance", "goldene_runde"]},
}
const AUSBILDEN_ANTEIL := 0.3

var bot: BotApi
var spiel: Node
var held := "brakk"
var art := "schaden"
var ab := 3
var ausbilden := false
var runde := {}
var spuren := {}                   # Wegfeld -> so viele Gegner standen dort (halbiert sich je Runde)
var _bild := 0
var _horcher_vorher := Callable()


func _init(p_bot: BotApi, p_held: String, p_art: String, p_ab: int, p_ausbilden: bool) -> void:
	bot = p_bot
	spiel = bot.spiel
	held = p_held
	art = p_art
	ab = p_ab
	ausbilden = p_ausbilden
	_horcher_vorher = spiel.schaden_horcher
	spiel.schaden_horcher = _treffer


func k() -> Kommandant:
	return spiel.kommandant


## Vor dem Einkauf des Bauplans. Rückgabe: so viel Geld soll der Plan nicht sehen (Sparen auf den Helden).
func vor_kauf() -> int:
	runde = {"n": 0.0, "q": 0.0, "e": 0.0, "r": 0.0, "karte": 0.0, "ermoeglicht": 0.0, "gesamt": 0.0, "wirkungen": {"q": 0, "e": 0, "r": 0}}
	if k() == null:
		var preis: int = spiel.kosten(Karte.KOMMANDANT)
		if spiel.welle < ab:
			return 0 if spiel.welle < ab - 1 else mini(int(spiel.budget), int(preis * 0.6))
		if spiel.budget < preis:
			return int(spiel.budget)
		for z: Vector2i in _felder(true):   # gekauft wird er auf freiem Feld, auf den Wall klettert er danach
			if bot.baue(z, "kommandant")["ok"]:
				break
	if k() == null:
		return 0
	for platz: String in HeldStufen.KARTEN_PLAETZE:
		if k().stufen.karte_frei(platz):
			k().waehle_meister(platz, str(KARTEN[held][art][HeldStufen.KARTEN_PLAETZE.find(platz)]))
	if ausbilden and k().stufen.stufe < HeldStufen.hoechste() and k().stufen.preis() <= spiel.budget * AUSBILDEN_ANTEIL:
		var vorher: int = spiel.budget
		k().ausbilden()
		runde["ausbilden"] = vorher - int(spiel.budget)
	if k().kit is FigurPaul and k().stufen.hat("goldene_runde") and spiel.welle >= 18:
		(k().kit as FigurPaul).starte_goldene_runde()
	return 0


## Nach dem Einkauf: Posten neu wählen (die Wälle haben sich geändert).
func nach_kauf() -> void:
	if k() == null:
		return
	runde["stufe"] = k().stufen.stufe
	for w: Vector2i in spuren:
		spuren[w] = float(spuren[w]) * 0.5
	for z: Vector2i in _felder():
		if k().befehl_lauf(spiel.karte.mitte(z)) == "":
			return


## Felder nach Wegabdeckung, beste zuerst.
func _felder(nur_boden: bool = false) -> Array:
	var karte: Karte = spiel.karte
	var d: Dictionary = (Werte.FIGUREN[held] if Werte.FIGUREN.has(held) else Werte.KOMMANDANT.merged(Werte.FIGUR_BRAKK, true))
	var weite := float(d["reichweite"]) * Werte.ZELLE
	var bonus := float(d["wall_bonus"]) * Werte.ZELLE
	var liste: Array = []
	var dichteste := 1.0
	for w: Vector2i in spuren:
		dichteste = maxf(dichteste, float(spuren[w]))
	for x in range(Werte.ZONE_SPALTEN + 1, Werte.SPALTEN - 2):
		for y in Werte.ZEILEN:
			var z := Vector2i(x, y)
			var wall: bool = not nur_boden and bonus > 0.0 and karte.inhalt(z) == Karte.WALL and not karte.ausbau.has(z) and not karte.stuetze_von.has(z)
			if not wall and not karte.ist_begehbar(z):
				continue
			if not wall and z in karte.pfad:
				continue   # nicht mitten auf dem Gegnerweg
			var p := karte.mitte(z)
			var zahl := 0.0
			for w: Vector2i in karte.pfad:
				if w.x >= Werte.ZONE_SPALTEN and p.distance_to(karte.mitte(w)) <= weite + (bonus if wall else 0.0) \
						and (karte.sicht_von_wall(z, p, karte.mitte(w)) if wall else karte.sicht_frei(p, karte.mitte(w))):
					zahl += 0.1 + float(spuren.get(w, 0.0)) / dichteste if not spuren.is_empty() else 1.0
			if held == "irrtuermer" and zahl > 0.0:
				var kraft := 0.0
				for t: Vector2i in karte.ausbau:
					if karte.turm_aktiv(t) and p.distance_to(karte.mitte(t)) <= float(d["q"]["weite"]) * Werte.ZELLE:
						kraft = maxf(kraft, float(karte.turm_wert(t, "schaden", 0.0)) / maxf(0.05, float(karte.turm_wert(t, "abklingzeit", 1.0))))
				zahl *= 2.0 if kraft > 0.0 else 1.0
			if zahl > 0.0:
				liste.append([zahl, z])
	liste.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	return liste.slice(0, 12).map(func(e: Array) -> Vector2i: return e[1])


## Jedes Bild der Welle: Fähigkeiten.
func tick() -> void:
	_bild += 1
	if _bild % 30 == 0:
		for g in spiel.gegner:
			if is_instance_valid(g) and not g._tot:
				var w: Vector2i = spiel.karte.zelle_bei(g.position)
				spuren[w] = float(spuren.get(w, 0.0)) + 1.0
	if k() == null or k().gefallen or spiel.phase != 1:
		return
	var kit := k().kit
	for t: String in ["q", "e", "r"]:
		if kit.gesperrt(t) != "":
			continue
		var p := _ziel(t)
		if p == Vector2.INF:
			continue
		kit.taste(t, p)
		runde["wirkungen"][t] = int(runde["wirkungen"][t]) + 1


func _gegner(weite: float) -> Array:
	return spiel.gegner.filter(func(g: Gegner) -> bool: return is_instance_valid(g) and not g._tot and not spiel._geschuetzt(g) \
			and g.position.distance_to(k().position) <= weite * Werte.ZELLE)


## Punkt, an dem im Umkreis `radius` am meisten Gegnerleben steht ([Punkt, Zahl der Gegner]).
func _dicht(gegner: Array, radius: float) -> Array:
	var bester := Vector2.INF
	var beste := 0.0
	var zahl := 0
	for g: Gegner in gegner:
		var w := 0.0
		var n := 0
		for h: Gegner in gegner:
			if h.position.distance_to(g.position) <= radius * Werte.ZELLE:
				w += minf(h.leben, 150.0)
				n += 1
		if w > beste:
			beste = w
			bester = g.position
			zahl = n
	return [bester, zahl]


func _ziel(t: String) -> Vector2:
	var kit := k().kit
	var d := kit.d
	match held + ":" + t:
		"brakk:q":
			var b := kit as FigurBrakk
			var bester := Vector2.INF
			var beste := 0.0
			var alle := _gegner(99.0 if kit.hat("durchschlag") else float(d["q"]["weite"]))
			for g: Gegner in alle:
				var ende := b.strahl_ende((g.position - k().position).normalized())
				var w := 0.0
				for h: Gegner in alle:
					if Geometry2D.get_closest_point_to_segment(h.position, k().position, ende).distance_to(h.position) <= float(d["q"]["breite"]) * Werte.ZELLE + 10.0:
						w += minf(h.leben, 150.0)
				if w > beste:
					beste = w
					bester = g.position
			return bester
		"brakk:e", "paul:e":
			return _dicht(_gegner(float(d["e"]["weite"])), float(d["e"]["radius"]))[0]
		"brakk:r":
			if kit.hat("fehlkopie"):
				var dicht := _dicht(_gegner(float(d["r"]["weite"]) + 3.0), 1.5)
				return dicht[0] if int(dicht[1]) >= 4 and spiel.karte.ist_begehbar(spiel.karte.zelle_bei(dicht[0])) else Vector2.INF
			for e in spiel.einheiten:   # vor die Fabrik, aus der gerade eine Truppe kommt
				if is_instance_valid(e) and not (e is Kommandant) and e.am_boden() and not e.klon:
					return e.position
			return Vector2.INF
		"sonde7:q":
			return _dicht(_gegner(float(d["q"]["weite"])), 1.2)[0]
		"sonde7:e":
			var verletzt := 0
			for u in spiel.einheiten:
				if u != k() and is_instance_valid(u) and not u.in_batterie() and k().position.distance_to(u.position) <= float(d["e"]["radius"]) * Werte.ZELLE:
					verletzt += 1
			return k().position if verletzt >= 1 and not _gegner(6.0).is_empty() else Vector2.INF
		"sonde7:r":
			var dicht := _dicht(_gegner(float(d["r"]["weite"])), float(d["r"]["flaeche"]))
			return dicht[0] if int(dicht[1]) >= 3 else Vector2.INF
		"irrtuermer:q":
			var bester := Vector2.INF
			var kraft := 0.0
			for z: Vector2i in spiel.karte.ausbau:
				if not spiel.karte.turm_aktiv(z) or k().position.distance_to(spiel.karte.mitte(z)) > float(d["q"]["weite"]) * Werte.ZELLE:
					continue
				var weite := float(spiel.karte.turm_wert(z, "reichweite", 0.0)) * Werte.ZELLE
				if not spiel.gegner.any(func(g: Gegner) -> bool: return is_instance_valid(g) and g.position.distance_to(spiel.karte.mitte(z)) <= weite):
					continue
				var w := float(spiel.karte.turm_wert(z, "schaden", 0.0)) / maxf(0.05, float(spiel.karte.turm_wert(z, "abklingzeit", 1.0)))
				if w > kraft:
					kraft = w
					bester = spiel.karte.mitte(z)
			return bester
		"irrtuermer:r":
			for z: Vector2i in (kit as FigurIrrtuermer).pliplops():
				if _gegner(99.0).filter(func(g: Gegner) -> bool: return g.position.distance_to(spiel.karte.mitte(z)) <= 3.0 * Werte.ZELLE).size() >= 3:
					return spiel.karte.mitte(z)
			return Vector2.INF
		"paul:q":
			return k().position if not _gegner(float(d["reichweite"])).is_empty() else Vector2.INF
		"paul:r":
			if kit.hat("umzug"):
				return k().position if _gegner(99.0).size() >= 8 else Vector2.INF
			return k().position
	return Vector2.INF


# ------------------------------------------------------------ Beitrag

func _treffer(g: Node2D, menge: float) -> void:
	_horcher_vorher.call(g, menge)
	if menge <= 0.0 or runde.is_empty():
		return
	runde["gesamt"] += menge
	if k() == null or k().kit == null:
		return
	var quelle: String = spiel.schadensquelle
	if quelle == k().kit.quelle:
		runde[k().kit.teil] += menge
		return
	var f := 1.0
	var wer: Variant = spiel.schuetze
	if quelle.begins_with("fabrik:") and typeof(wer) == TYPE_OBJECT and is_instance_valid(wer) and wer is Einheit:
		f *= spiel.held_aura.truppen_tempo(wer)
		if not spiel.held_aura.leuchtspur.is_empty():
			f *= spiel.held_aura.schaden_faktor(g)
	elif quelle.begins_with("turm:") and spiel.schadensobjekt != Karte.KEINE:
		f *= maxf(1.0, spiel.held_aura.turm_takt(spiel.schadensobjekt))
		if quelle == "turm:pliplop" and spiel.held_aura.plop(spiel.schadensobjekt):
			f *= 1.5
	runde["ermoeglicht"] += menge * (1.0 - 1.0 / f)


## Am Rundenende: Zahlen dieser Runde.
func beitrag() -> Dictionary:
	if k() == null:
		return {}
	var aus := runde.duplicate(true)
	var a: HeldAura = spiel.held_aura
	aus["schutz"] = a.bilanz_schutz
	aus["gold"] = a.bilanz_gold
	a.bilanz_schutz = 0.0
	a.bilanz_gold = 0
	aus["gefallen"] = k().gefallen
	for s: String in aus:
		if aus[s] is float:
			aus[s] = snappedf(aus[s], 0.1)
	return aus
