class_name BossAblauf
extends RefCounted
## Erst-Einsatz der Bossangriffe (nur Messung: werkzeuge/ersteinsatztest.gd und scripts/web_ablauf.gd, Szene „bossarena“):
## löst jeden Angriff eines Bosses nacheinander zum ersten Mal aus. Danach Phase 2 mit deren Angriffen.

const BOSSE := {"scharf": "scharfschuetze", "gunner": "technogunner", "plasma": "plasmawerfer", "sonde": "sonde"}
const P1 := {"scharf": ["salve", "laser", "sturm", "reihe"], "gunner": ["bunker", "sturmring", "kegel", "salve4", "anker", "minigun"],
	"plasma": ["moerser", "abpraller", "sturm", "wallsprenger"], "sonde": ["mg", "schub", "sturz", "ueberflug", "schrot"]}
const P2 := {"scharf": ["zielmarkierung", "pirsch"], "gunner": ["bunker", "sturmring"], "plasma": ["brandfaecher", "sturm", "krone"], "sonde": ["scheuch", "heil", "ruf", "schub", "ueberflug"]}


## Vor dem Start der Bossarena: welcher Boss ("" oder unbekannt = Scharfschütze).
static func waehle(boss: String) -> void:
	Werte.BOSS_KLON_AB = 9999.0   # der Klon kommt erst in seinem Schritt
	BrakkBossarena.wahl = {"boss": str(BOSSE.get(boss, "scharfschuetze")), "stufe": 8, "ringe": "standard",
		"frei": [["laser", 1], ["markierung", 1], ["feuerteam", 1]], "ladungen": 1, "phase2": false, "klon": boss != "sonde", "auftritt": true, "termin": 1}


static func bereit(spiel: Node) -> bool:
	var o: Order24 = spiel.get("order24")
	return o != null and o.herausforderer != null and o.herausforderer.zustand == "duell" and o.herausforderer.einzug.is_empty() and o.herausforderer.kampfplatz.zu()


## Welcher Abschnitt von Aufbau und Auftritts-Szene läuft gerade ("" = keiner)? Die Messung nimmt jeden einzeln.
static func auftritt_teil(spiel: Node) -> String:
	var o: Order24 = spiel.get("order24")
	if o == null or o.herausforderer == null:
		return ""
	var h := o.herausforderer
	var kp := h.kampfplatz
	if h.auftritt.laeuft():
		var t := h.auftritt._t
		for x: Array in [[BefehlBossauftritt.ZURUECK_AB, "Rueckweg"], [BefehlBossauftritt.SPRUCH_AB, "Spruch"], [BefehlBossauftritt.LANDUNG, "Landung"],
				[(BefehlBossauftritt.KOMMT_AB + BefehlBossauftritt.LANDUNG) * 0.5, "Einzug"], [BefehlBossauftritt.KOMMT_AB, "Ankunft"]]:
			if t >= float(x[0]):
				return "Auftritt " + str(x[1])
		return "Auftritt Hinfahrt"
	if h.zustand == "angesagt" and kp.aktiv():
		if kp.licht > 0.0:
			return "Kuppel steigt" if kp.licht < 0.5 else "Kuppel schliesst"
		return "Waelle fallen" if kp._raeumen.is_empty() else "Raeumen"
	return ""


## Schritte [Name, Callable → Sekunden] für den gewählten Boss.
static func plan(spiel: Node) -> Array:
	var boss: String = BOSSE.find_key(str(BrakkBossarena.wahl["boss"]))
	var schritte: Array = []
	for art: String in P1[boss]:
		schritte.append(["Boss " + art, _los.bind(spiel, art)])
	schritte.append(["Boss saeule", _los.bind(spiel, "saeule")])
	if boss != "sonde":
		schritte.append(["Boss klon", func() -> float:   # Maschine, Hologramm, Salve und Sturm des Klons
			Werte.BOSS_KLON_AB = 0.0
			return Werte.BOSS_KLON_ANSAGE + Werte.BOSS_KLON_MASCHINE + 6.0])
	schritte.append(["Boss Phase 2", func() -> float:
		var h: NemesisHerausforderer = spiel.order24.herausforderer
		h.einheit.leben = h.einheit.max_leben * 0.45
		return 2.0])
	for art: String in P2[boss]:
		schritte.append(["Boss %s P2" % art, _los.bind(spiel, art)])
	return schritte


static func _los(spiel: Node, art: String) -> float:
	var o: Order24 = spiel.order24
	var h: NemesisHerausforderer = o.herausforderer
	if h.zustand != "duell" or h.einheit == null:
		return 0.1
	var ego: EgoModus = spiel.ego
	var k: Kommandant = spiel.kommandant
	h.einheit.leben = maxf(h.einheit.leben, h.einheit.max_leben * (0.45 if h.wut else 0.9))
	h.angriff = {}
	h._wartend = ""
	h._bis_angriff = 999.0
	if art == "pirsch":
		(h.typ as NemesisBossScharf).dunkel.start()
		h._bis_angriff = 0.2
		return 9.0
	if art in ["krone", "wallsprenger"]:
		var m := o.karte.zelle_bei(k.position)
		var beste := Karte.KEINE
		for x in range(-9, 10):
			for y in range(-9, 10):
				var z := m + Vector2i(x, y)
				if o.karte.in_karte(z) and o.karte.inhalt(z) == Karte.WALL and h.kampfplatz.im_innern(z) and (beste == Karte.KEINE or m.distance_squared_to(z) < m.distance_squared_to(beste)):
					beste = z
		if beste != Karte.KEINE:
			k.oben = true
			k.zustand = Einheit.Zustand.AUF_POSTEN
			k.posten_zelle = beste
			ego._setze_fuss(o.karte.mitte(beste))
			ego.hoehe = ego.hd.H
		if art == "krone":
			return 6.0
	var zu := h.einheit.position - k.position
	ego.gier = atan2(-zu.x, -zu.y)
	ego.nick = -0.15
	h.beginne_angriff(art)
	return 6.0
