class_name HeldAura
extends Node2D
## Aura des Helden im Normalmodus (ab Stufe 5) und alles, was der Held zentral an anderen ändert: Schaden nach Stufe,
## Beute, Tempo und Schutz der Truppen, Reichweite der Türme. Werte: Werte.HELD_AURA, Werte.HELD_MEISTER.
## Ohne Held, im Brakk-Modus und solange er gefallen ist, liefern alle Abfragen neutrale Werte.
## Bild: Bodenring, Schimmer und je Nutznießer ein Funke aus EINER Textur (ein Zeichenaufruf je Held); der Knoten liegt
## im Baum vor `figuren`, also unter den Einheiten (HD-2D: flach auf dem Boden).

const TEXTUR := "res://assets/neu/anfuehrer/held_fx/aura.png"
const T_RING := Rect2(0, 0, 192, 192)        # Ring, 2-fach gezeigt: Radius 96 Texturpunkte = Aura-Radius
const T_SCHEIN := Rect2(192, 0, 64, 40)
const T_FUNKE := [Rect2(192, 48, 8, 8), Rect2(200, 48, 8, 8), Rect2(208, 48, 8, 8), Rect2(216, 48, 8, 8)]
const ZEICHNE_MS := 33                       # so oft wird neu gezeichnet, solange er läuft …
const RUHE_MS := 100                         # … und im Stand (langsames Atmen braucht nicht mehr)

var spiel: Node
var karte: Karte
var leuchtspur := {}            # Gegner (instance_id) -> bis (Spielzeit): Meister „Leuchtspur“
var _nachwachsen: Array = []    # [Zelle, Rest] – Meister „Selbstbau“
var _auferstanden := -1         # Runde, in der „Zweites Leben“ schon verbraucht ist
var _gefallene: Array = []      # „Schutzengel“: [Fabrik, Ort] der Truppen, die diese Runde gefallen sind
var _engel := -1                # Runde, in der er schon geholfen hat
var _sammel_in := 0.0
var _verteilt := false          # „Kettennetz“ teilt gerade auf
var _tex: Texture2D
var _zeichne_ab := 0
var _zuletzt := Vector2.INF
var bilanz_schutz := 0.0        # abgehaltener und geheilter Schaden, zusätzliche Beute: liest nur das Labor (held_bot.gd)
var bilanz_gold := 0


func einrichten(p_spiel: Node) -> void:
	spiel = p_spiel
	karte = p_spiel.karte
	if ResourceLoader.exists(TEXTUR):
		_tex = load(TEXTUR)


## Der Held im Feld (null = keiner, gefallen oder Brakk-Modus).
func held() -> Kommandant:
	var k: Kommandant = spiel.kommandant
	return k if k != null and is_instance_valid(k) and k.stufen != null and not k.gefallen else null


func _art() -> Dictionary:
	return Werte.HELD_AURA[spiel.kommandant.stufen.held]


func radius() -> float:
	return float(_art()["radius"]) * Werte.ZELLE


## Wirkt die Aura von `name` ("" = irgendeine) an diesem Punkt?
func wirkt(p: Vector2, name := "") -> bool:
	var k := held()
	if k != null and k.stufen.hat("oberbefehl"):
		return name == "" or k.stufen.held == name
	return k != null and k.stufen.offen("aura") and (name == "" or k.stufen.held == name) and k.position.distance_squared_to(p) <= radius() * radius()


func _perk(id: String) -> Dictionary:
	var k := held()
	return k.stufen.karte(id) if k != null else {}


# ------------------------------------------------------------ Schaden (gegner.gd, nimm_schaden)

## Faktor auf einen Treffer an `g`: Stufe des Helden auf seinen eigenen Schaden, Leuchtspur auf den der Truppen.
func schaden_faktor(g: Gegner) -> float:
	var k: Kommandant = spiel.kommandant
	if k == null or not is_instance_valid(k) or k.stufen == null:
		return 1.0
	var quelle: String = spiel.schadensquelle
	if quelle == k.kit.quelle:
		return k.stufen.schaden_faktor()
	if not leuchtspur.is_empty() and quelle.begins_with("fabrik:") and float(leuchtspur.get(g.get_instance_id(), -1.0)) > spiel._kampf_sek:
		return float(k.stufen.karte("leuchtspur").get("mal", 1.0))
	return 1.0


## Ein Gegner fällt: Kills des Helden geben ihm etwas EXP, Kills mit Q/E/R mehr (beim Irrtürmer auch die des Turms, den er überlädt).
func kill() -> void:
	var k := held()
	if k == null:
		return
	if spiel.schadensquelle == k.kit.quelle:
		k.stufen.kill(spiel.welle, k.kit.teil in ["q", "e", "r"])
	elif str(spiel.schadensquelle).begins_with("turm:") and spiel.schadensobjekt != Karte.KEINE and turm_takt(spiel.schadensobjekt) > 1.0:
		k.stufen.kill(spiel.welle, true)


## Panzerung, die der Schwarzmarkt an `g` wegnimmt.
func panzer_weg(g: Gegner) -> float:
	var p := _perk("schwarzmarkt")
	return 0.0 if p.is_empty() or not wirkt(g.position) else minf(float(p["hoechst"]), float(spiel.budget) / float(p["je"]))


## „Goldene Runde“: so oft zählt die Beute gerade (1 = normal).
func gold_mal() -> int:
	var k: Kommandant = spiel.kommandant
	if k == null or not is_instance_valid(k) or not (k.kit is FigurPaul) or not (k.kit as FigurPaul).goldene_runde():
		return 1
	return int(k.stufen.karte("goldene_runde")["mal"])


## Beute eines besiegten Gegners (main.gegner_besiegt): Pauls Aura „Kleingeld“, dazu das Trinkgeld der Truppen.
func beute(g: Gegner, praemie: int) -> int:
	praemie *= gold_mal()
	if not wirkt(g.position, "paul"):
		return praemie
	var aus := praemie + maxi(1, roundi(praemie * float(_art()["beute"])))
	bilanz_gold += aus - praemie
	return aus


func trinkgeld(g: Gegner) -> void:
	var p := _perk("trinkgeld")
	if p.is_empty() or not (spiel.schuetze is Einheit) or not is_instance_valid(spiel.schuetze) or not str(spiel.schadensquelle).begins_with("fabrik:"):
		return
	if wirkt((spiel.schuetze as Einheit).position):
		bilanz_gold += int(p["gold"]) * gold_mal()
		spiel._praemie_gutschreiben(int(p["gold"]) * gold_mal(), g.position)


# ------------------------------------------------------------ Truppen (einheit.gd)

## Faktor auf Schussrate und Lauftempo einer Truppe (1 = normal).
func truppen_tempo(e: Einheit) -> float:
	var k := held()
	if k == null or e == k or not k.stufen.offen("aura") or not wirkt(e.position):
		return 1.0
	var f := float(_art().get("tempo", 1.0))
	if k.kit is FigurPaul and (k.kit as FigurPaul).boost_rest > 0.0:
		f *= float(k.stufen.karte("happy_hour").get("truppen", 1.0))
	return f


## Schaden, der bei `e` ankommt: Sondennetz, Kettennetz, Notfallsender.
func schaden_an(e: Einheit, menge: float) -> float:
	var k := held()
	if k == null or menge <= 0.0 or e is Kommandant or not wirkt(e.position, "sonde7"):
		return menge
	if _verteilt:
		return menge
	bilanz_schutz += menge * float(_art()["schutz"])
	menge *= 1.0 - float(_art()["schutz"])
	if k.stufen.hat("kettennetz"):
		var netz: Array = []
		for u in spiel.einheiten:
			if is_instance_valid(u) and not (u is Kommandant) and not u.in_batterie() and wirkt(u.position):
				netz.append(u)
		if netz.size() > 1:
			var teil := menge / netz.size()
			for u: Einheit in netz:
				if u != e:
					u.leben = maxf(1.0, u.leben - teil)   # das Netz allein bringt niemanden um
					u.queue_redraw()
			menge = teil
	var sender := k.stufen.karte("notfallsender")
	if not sender.is_empty() and e.leben - menge < e.max_leben * float(sender["anteil"]):
		(k.kit as FigurSonde).notfall()
	return menge


## Truppe fällt: „Zweites Leben“ richtet sie wieder auf (true), „Letzte Order“ lässt ein Hologramm weiterfeuern.
func rettet(e: Einheit) -> bool:
	var k := held()
	if k == null or e is Kommandant or e.klon:
		return false
	if not wirkt(e.position):
		_merke(e)
		return false
	var leben2 := k.stufen.karte("zweites_leben")
	if not leben2.is_empty() and _auferstanden != int(spiel.welle):
		_auferstanden = int(spiel.welle)
		e.leben = e.max_leben * float(leben2["anteil"])
		HeldFx.zeige(spiel, "beam", e.position, Color(str(_art()["farbe"])).lightened(0.4), 0.0, 0.8)
		Ton.am_ort(spiel, "sonde_heilpuls", e.position, "heil")
		return true
	var order := k.stufen.karte("letzte_order")
	if not order.is_empty() and float(e.daten.get("schaden", 0.0)) > 0.0:
		HeldKopie.neu(spiel, e.daten, e.position, float(order["sek"]), float(e.daten["schaden"]), float(e.daten["abklingzeit"]),
			e.reichweite_jetzt(), false, "fabrik:%d,%d" % [e.fabrik_zelle.x, e.fabrik_zelle.y])
	_merke(e)
	return false


## Gefallene für den „Schutzengel“ merken, überall auf der Karte.
func _merke(e: Einheit) -> void:
	if not _perk("schutzengel").is_empty() and _engel != int(spiel.welle) and not e.ist_pilot and not e.has_meta("koloss") and spiel.fabriken.has(e.fabrik_zelle):
		_gefallene.append([e.fabrik_zelle, e.position])


## „Schutzengel“ (Heilpuls): Alle bis jetzt Gefallenen der Runde stehen wieder auf, wo sie gefallen sind. Ohne Gefallene
## bleibt er für später aufgehoben.
func schutzengel() -> void:
	if _engel == int(spiel.welle) or _gefallene.is_empty() or not spiel.im_kampf():
		return
	_engel = int(spiel.welle)
	for f: Array in _gefallene:
		if not spiel.fabriken.has(f[0]):
			continue   # seine Fabrik steht nicht mehr
		var fabrik: Dictionary = spiel.fabriken[f[0]]
		var ort: Vector2 = (spiel.kommandant as Kommandant).kit.freies_feld(f[1])   # fiel vielleicht oben auf einem Erdwall
		var e := Einheit.new()
		spiel.figuren.add_child(e)
		e.start(spiel, karte, fabrik["typ"], f[0], int(fabrik.get("stufe", 0)), str(fabrik.get("faehigkeit", "")), str(fabrik.get("wahl2", "")))
		e.position = ort
		e.schutz_geben()
		spiel.einheiten.append(e)
		(fabrik["einheiten"] as Array).append(e)
		HeldFx.zeige(spiel, "beam", ort, Color(str(_art()["farbe"])).lightened(0.4), 0.0, 0.8)
	_gefallene.clear()


# ------------------------------------------------------------ Türme (karte.turm_wert, main.turm_takt, turmfeuer.gd)

func turm_weite(z: Vector2i) -> float:
	return float(_art()["reichweite"]) if wirkt(karte.mitte(z), "irrtuermer") else 0.0


func turm_takt(z: Vector2i) -> float:
	var k: Kommandant = spiel.kommandant
	return (k.kit as FigurIrrtuermer).turm_takt(z) if k != null and is_instance_valid(k) and k.kit is FigurIrrtuermer else 1.0


## Turmflüsterer: Ziel des stärksten Turms in der Aura, wenn `z` es auch erreicht (sonst null).
func turm_ziel(z: Vector2i, von: Vector2, weite: float) -> Gegner:
	if _perk("turmfluesterer").is_empty() or not wirkt(karte.mitte(z)):
		return null
	var k: FigurIrrtuermer = spiel.kommandant.kit
	var g: Gegner = k.turm_vorgabe()
	return g if g != null and von.distance_to(g.position) <= weite and karte.sicht_von_wall(z, von, g.position) else null


## Großer Plop: Ist dieser PliPlop verwandelt? („Riesenplop“: nur einer)
func plop(z: Vector2i) -> bool:
	if karte.plop_rest <= 0.0:
		return false
	var k: Kommandant = spiel.kommandant
	var riese := (k.kit as FigurIrrtuermer).riese if k != null and is_instance_valid(k) and k.kit is FigurIrrtuermer else Karte.KEINE
	return riese == Karte.KEINE or riese == z


func plop_groesse() -> float:
	return float(_perk("riesenplop").get("groesse", Werte.FIGUR_IRRTUERMER["r"]["groesse"]))


## Riesenplop: {"mal": Schaden, "radius": Felder} ({} = normaler Schuss).
func plop_riese() -> Dictionary:
	return _perk("riesenplop")


## Formwandel: der Turm, dessen Form dieser PliPlop während des Großen Plops annimmt (KEINE = keiner nah genug).
func plop_form(z: Vector2i) -> Vector2i:
	var p := _perk("formwandel")
	var bester := Karte.KEINE
	if p.is_empty() or not plop(z):
		return bester
	for t: Vector2i in karte.ausbau:
		if karte.ausbau[t] != Karte.TURM or str(karte.turm_art.get(t, "geschuetz")) in ["pliplop", "truppen", "funk", "heil"]:
			continue
		var weit := karte.mitte(t).distance_to(karte.mitte(z))
		if weit <= float(p["weite"]) * Werte.ZELLE and (bester == Karte.KEINE or weit < karte.mitte(bester).distance_to(karte.mitte(z))):
			bester = t
	return bester


## Ein Erdwall ist gefallen (main._bei_zerstoert): „Selbstbau“ merkt ihn vor.
func wall_weg(z: Vector2i) -> void:
	var p := _perk("selbstbau")
	if not p.is_empty() and wirkt(karte.mitte(z)):
		_nachwachsen.append([z, float(p["sek"])])


# ------------------------------------------------------------ Takt

func _physics_process(_takt: float) -> void:
	var k := held()
	if k == null:
		return
	var delta := Werte.sim_schritt()
	if not spiel.im_kampf():
		_nachwachsen.clear()
		return
	for n: Array in _nachwachsen:
		n[1] = float(n[1]) - delta
		if float(n[1]) <= 0.0 and karte.ist_frei(n[0]) and not _besetzt(n[0]):
			karte.setze(n[0], Karte.WALL)
			for g in spiel.gegner:
				g.plane_neu()
			HeldFx.zeige(spiel, "funken", karte.mitte(n[0]), Color(str(_art()["farbe"])).lightened(0.3))
			n[1] = -1000.0
		elif float(n[1]) <= 0.0:
			n[1] = 1.0   # gerade steht jemand da: gleich noch einmal
	_nachwachsen = _nachwachsen.filter(func(n: Array) -> bool: return float(n[1]) > -999.0)
	if k.stufen.held == "irrtuermer" and k.stufen.offen("aura"):
		_warte_tuerme(delta)
	_sammel_in -= delta
	if _sammel_in <= 0.0 and k.stufen.hat("sammelruf"):
		_sammel_in = 0.5
		for e in spiel.einheiten:
			if e != k and is_instance_valid(e) and not (e is Kommandant) and not e.ist_pilot and e.am_boden() and e.folge == null and e.sturm_bis <= 0.0 \
					and k.position.distance_to(e.position) <= radius():   # auch mit „Oberbefehl“ nur aus der Nähe, sonst liefe die ganze Verteidigung weg
				e.folge_kommandant(k)
				k.gesammelt.append(e)


func _besetzt(z: Vector2i) -> bool:
	for n in spiel.gegner + spiel.einheiten:
		if is_instance_valid(n) and karte.zelle_bei(n.position) == z:
			return true
	return false


## Aura „Wartung“: Türme (samt Erdwall) und PliPlops reparieren sich langsam.
func _warte_tuerme(delta: float) -> void:
	var anteil := float(_art()["reparatur"]) * delta
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] != Karte.TURM or not wirkt(karte.mitte(z)):
			continue
		if float(karte.turm_schaden.get(z, 0.0)) > 0.0 and karte.turm_aktiv(z):
			karte.turm_schaden[z] = maxf(0.0, float(karte.turm_schaden[z]) - karte.turm_leben(z) * anteil)
		if karte.leben.has(z) and float(karte.leben[z]) < karte.max_leben(Karte.WALL):
			karte.leben[z] = minf(karte.max_leben(Karte.WALL), float(karte.leben[z]) + karte.max_leben(Karte.WALL) * anteil)


func neue_runde() -> void:
	_nachwachsen.clear()
	leuchtspur.clear()
	_auferstanden = -1
	_gefallene.clear()
	_engel = -1


# ------------------------------------------------------------ Bild

func _process(_delta: float) -> void:
	var k := held()
	var an := k != null and k.stufen.offen("aura") and spiel.ego == null
	if an != visible:
		visible = an
	if an and Time.get_ticks_msec() >= _zeichne_ab:
		_zeichne_ab = Time.get_ticks_msec() + (RUHE_MS if k.position == _zuletzt else ZEICHNE_MS)
		_zuletzt = k.position
		queue_redraw()


func _draw() -> void:
	var k := held()
	if k == null or _tex == null or not k.stufen.offen("aura"):
		return
	var farbe := Color(str(_art()["farbe"]))
	var atem := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU / 4.5)
	var hervor: bool = spiel.held_steuerung != null and spiel.held_steuerung.hebt_hervor()
	var r := radius()
	var m := k.position
	draw_texture_rect_region(_tex, Rect2(m - Vector2(r, r), Vector2(r, r) * 2.0), T_RING, Color(farbe, (0.75 if hervor else 0.36) + 0.12 * atem))
	draw_texture_rect_region(_tex, Rect2(m + Vector2(-64, -22), Vector2(128, 80)), T_SCHEIN, Color(farbe, 0.5 + 0.15 * atem))
	for p: Vector2 in nutzniesser():
		var i := int(Time.get_ticks_msec() / 220 + int(p.x) * 7) % T_FUNKE.size()
		draw_texture_rect_region(_tex, Rect2((p + Vector2(-8, 14)).round(), Vector2(16, 16)), T_FUNKE[i], Color(farbe.lightened(0.35), 0.9))


## Füße aller, die gerade etwas von der Aura haben (Truppen, Türme, bei Paul die Gegner).
func nutzniesser() -> Array:
	var aus: Array = []
	match spiel.kommandant.stufen.held:
		"irrtuermer":
			for z: Vector2i in karte.ausbau:
				if karte.ausbau[z] == Karte.TURM and wirkt(karte.mitte(z)):
					aus.append(karte.mitte(z))
		"paul":
			for g in spiel.gegner:
				if is_instance_valid(g) and wirkt(g.position):
					aus.append(g.position)
		_:
			for e in spiel.einheiten:
				if is_instance_valid(e) and not (e is Kommandant) and not e.in_batterie() and wirkt(e.position):
					aus.append(e.position)
	return aus
