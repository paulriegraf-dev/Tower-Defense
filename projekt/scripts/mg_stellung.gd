class_name MgStellung
extends Node
## MG-Stellung (20.11. Paul, Sonde 7; 27.11. Knoten-Umbau Paket B – vorher in main.gd): Das Nest schießt mit seinen
## eigenen Werten (Werte.MG_NEST, MG_AUSBAU, MG_SONDER); die Truppe darin ist nur Besatzung. Leuchtspur, Ladeschuss,
## Hülsenregen, Railgun, Sperrfeuer, Splittergurt, Ausbau. Regeln unverändert. Kindknoten von main.gd
## im Normalmodus (stoss_an) Feuerstoß und Abkühlen, Besatzung bringt Truppenart und Karte mit.
## (`spiel.mg_stellung`); main leitet mg_werte, mg_reichweite, mg_feuer, mg_huelsen_punkte hierher weiter
## (die rufen Einheit, Fabrikmenü und Effekte auf).

var spiel: Node
var karte: Karte
var effekte: Effekte
var gegner: Array[Gegner]


func richte_ein(s: Node) -> void:
	spiel = s
	karte = s.karte
	effekte = s.effekte
	gegner = s.gegner


var schuesse: Dictionary = {}        # Nest -> Schusszähler (Leuchtspur)
var ladung: Dictionary = {}          # Nest -> Spielzeit des letzten Ladeschusses
var huelsen: Array = []   # [Position, Restzeit, Nest] – Hülsenregen


## Feuerstoß und Abkühlen – nur Normalmodus, Sandbox und Phantom-Verteidigung.
## Im Brakk-Mode (auch mit Sonde 7) und im Phantom-Angriff schießt das Nest wie bisher (alter Pfad unten unverändert).
func stoss_an() -> bool:
	return Werte.mg_stellung() and not bool(spiel.brakk_modus) and str(spiel.phantom_modus) != "angriff"


func werte(z: Vector2i) -> Dictionary:
	var wahl: Array = karte.mg_wahl.get(z, [])
	return Werte.mg_werte(int(karte.mg_stufe.get(z, 0)), wahl, stoss_an())


func reichweite(z: Vector2i) -> float:
	var w := werte(z)
	var plus := 0.0
	if stoss_an() and besatzung(z) != null:
		plus = float(nest_mod(z)["reichweite"])   # Scharfschütze, Lafette, Späher
	return maxf(0.5, float(w["reichweite"]) + plus + (Werte.WACHPOSTEN_BONUS if karte.ist_wachposten(z) else 0.0) + karte.anhoehe_bonus(z) + karte.peil_weite(z) + Werte.mod("truppen_reichweite"))


# ------------------------------------------------------------------ 7.12. (S1) Besatzung bringt ihre Truppe mit

## Die Truppe, die gerade im Nest `z` sitzt (nicht nur unterwegs dorthin) – sonst null.
func besatzung(z: Vector2i) -> Einheit:
	var alle := besatzungen(z)
	return alle[0] if not alle.is_empty() else null


## Alle, die gerade im Nest sitzen (mit „Zweiter Platz“ bis zu zwei). Der Erste bedient das Geschütz: nur er löst Schüsse aus.
func besatzungen(z: Vector2i) -> Array[Einheit]:
	var aus: Array[Einheit] = []
	var e: Variant = karte.posten.get(z)
	if e != null and is_instance_valid(e) and (e as Einheit).im_nest():
		aus.append(e)
	if karte.posten2.has(z) and zweiter_platz(z):
		var e2 := karte.zweiter_posten(z)
		if e2 != null and e2.im_nest():
			aus.append(e2)
	return aus


## Hat das Nest den Ausbau „Zweiter Platz“? (Nur im Stoß-Modus: im Phantom-Angriff bleibt die Besatzung verborgen.)
func zweiter_platz(z: Vector2i) -> bool:
	var wahl: Array = karte.mg_wahl.get(z, [])
	return not wahl.is_empty() and str(wahl[0]) == "doppel" and stoss_an() and karte.ausbau.get(z, Karte.FREI) == Karte.STELLUNG


## Fabriken mit einem gelben Pfeil auf diese Stellung.
func pfeile(z: Vector2i) -> Array:
	return spiel.fabriken.keys().filter(func(f: Vector2i) -> bool: return (spiel.fabriken[f].get("stellungen", []) as Array).has(z))


## Darf `sucher` hier noch einen Platz nehmen? Pfeile gelten je Platz: für jede andere Fabrik mit Pfeil, deren Truppe
## noch fehlt, bleibt einer frei. (Wer schon auf den Plätzen sitzt, prüft karte.finde_posten.)
func platz_frei(z: Vector2i, sucher: Einheit) -> bool:
	var plaetze := 2 if zweiter_platz(z) else 1
	var da: Array = []
	for e: Variant in [karte.posten.get(z), karte.zweiter_posten(z)]:
		if e != null and is_instance_valid(e) and e != sucher:
			da.append((e as Einheit).fabrik_zelle)
	for f: Vector2i in pfeile(z):
		if f != sucher.fabrik_zelle and not da.has(f):
			plaetze -= 1
	return da.size() < plaetze


## Neuer Pfeil der Fabrik `fabrik`: ist kein Platz mehr für ihre Truppe, geht eine Truppe ohne Pfeil.
func raeume_platz(z: Vector2i, fabrik: Vector2i) -> void:
	var da: Array[Einheit] = []
	for e: Variant in [karte.zweiter_posten(z), karte.posten.get(z)]:
		if e != null and is_instance_valid(e):
			da.append(e)
	if da.any(func(e: Einheit) -> bool: return e.fabrik_zelle == fabrik) or da.size() < (2 if zweiter_platz(z) else 1):
		return
	var mit := pfeile(z)
	for e: Einheit in da:
		if not mit.has(e.fabrik_zelle):
			(karte.posten if karte.posten.get(z) == e else karte.posten2).erase(z)
			karte.ruecke_auf(z)
			e.verdraengt()
			return


## Truppenart einer Einheit ("technogunner", "scharfschuetze", "plasmawerfer"; sonst "").
static func truppe(e: Einheit) -> String:
	for t: String in ["technogunner", "scharfschuetze", "plasmawerfer"]:
		if str(e.daten.get("name", "")) == str(Werte.EINHEITEN[t]["name"]):
			return t
	return ""


## Was die Besatzung `e` dem Nest gibt. Schlüssel: truppe, wahl2 (nur wirksame Karte, Verbund = ""), schaden (×),
## pause (×), reichweite (+Felder), stoss_plus (+s), farbe (Truppenfarbe für Akzent, Mündung und Geschoss).
func besatzung_mod(e: Einheit) -> Dictionary:
	var t := truppe(e)
	var m := {"truppe": t, "wahl2": "", "schaden": 1.0, "pause": 1.0, "reichweite": 0.0, "stoss_plus": 0.0,
		"farbe": Color(str(e.daten.get("schussfarbe", Werte.MG_NEST["farbe"])))}
	m["schaden"] = _grund_schaden(e)
	match t:
		"technogunner":
			m["stoss_plus"] = float(Werte.MG_BESATZUNG["techno_stoss"])
		"scharfschuetze":
			m["reichweite"] = float(Werte.MG_BESATZUNG["scharf_reichweite"])
	if Werte.stufen_aktiv() and e.wahl2 != "" and not StufenV2.ist_verbund(e.wahl2):
		m["wahl2"] = e.wahl2   # Verbund-Karten wirken wie bisher als Stellung (einheit.gd, stufen_v2.gd)
		_karte_dazu(m, e.wahl2)
	return m


## Grundpaket der Truppenstufe 2 und Elite-Werte (die Elite-Fähigkeit gilt im Nest nicht).
func _grund_schaden(e: Einheit) -> float:
	var t := truppe(e)
	return (float(Werte.STUFE_2_GRUND["schaden"]) if t != "" and e.ausbaustufe >= 2 and Werte.v2(t) else 1.0) \
		* (float(Werte.ELITE["schaden"]) if bool(e.daten.get("elite", false)) else 1.0)


func _karte_dazu(m: Dictionary, karte_name: String) -> void:
	match karte_name:
		"lafette":
			m["reichweite"] = float(m["reichweite"]) + Werte.LAFETTE_REICHWEITE
		"spaeher":
			m["reichweite"] = float(m["reichweite"]) + Werte.SPAEHER_REICHWEITE
		"kaliber":
			m["schaden"] = float(m["schaden"]) * Werte.KALIBER_SCHADEN
		"ueberladung":
			m["schaden"] = float(m["schaden"]) * Werte.UEBERLADUNG_SCHADEN
			m["pause"] = float(m["pause"]) * Werte.UEBERLADUNG_PAUSE


## Was alle im Nest `z` zusammen geben – Schlüssel wie besatzung_mod, dazu "es" (die Truppen), "karten" (jede einmal) und
## "plasma" (× Nest-Schuss für die Entladung). Zwei gleiche Arten: die Eigenart zählt doppelt; Grundpaket und Elite nur das bessere.
func nest_mod(z: Vector2i, sonst: Einheit = null) -> Dictionary:
	var es := besatzungen(z)
	if es.is_empty() and sonst != null:
		es.append(sonst)
	var m := besatzung_mod(es[0])
	m["es"] = es
	m["karten"] = [m["wahl2"]] if str(m["wahl2"]) != "" else []
	m["plasma"] = float(Werte.MG_BESATZUNG["plasma_mal"]) if str(m["truppe"]) == "plasmawerfer" else 0.0
	if es.size() < 2:
		return m
	var b := besatzung_mod(es[1])
	var eigen := float((werte(z)["s"] as Dictionary).get("eigenart", 1.0))   # Gespann
	var karten: Array = m["karten"]
	if str(b["wahl2"]) != "" and not karten.has(b["wahl2"]):
		karten.append(b["wahl2"])
	var grund := 1.0
	var weite := 0.0
	var stoss_plus := 0.0
	var plasma := 0.0
	for e in es:
		grund = maxf(grund, _grund_schaden(e))
		match truppe(e):
			"technogunner":
				stoss_plus += float(Werte.MG_BESATZUNG["techno_stoss"])
			"scharfschuetze":
				weite += float(Werte.MG_BESATZUNG["scharf_reichweite"])
			"plasmawerfer":
				plasma += float(Werte.MG_BESATZUNG["plasma_mal"])
	m["schaden"] = grund
	m["pause"] = 1.0
	m["reichweite"] = weite * eigen
	m["stoss_plus"] = stoss_plus * eigen
	m["plasma"] = plasma * eigen
	for k: String in karten:
		_karte_dazu(m, k)
	m["farbe"] = (m["farbe"] as Color).lerp(b["farbe"], 0.5)
	return m


## Scharfschütze im Nest: im Stoß zuerst das Ziel mit dem höchsten Maximalleben in Reichweite und Sicht.
## Ein Schildträger (Provokation) geht weiter vor. `standard` = das Ziel nach den üblichen Regeln.
func nest_ziel(e: Einheit, z: Vector2i, weite: float, standard: Node2D) -> Node2D:
	if not stoss_an() or not (standard is Gegner) or (standard as Gegner).rolle == "schild" \
			or (truppe(e) != "scharfschuetze" and not besatzungen(z).any(func(x: Einheit) -> bool: return truppe(x) == "scharfschuetze")):
		return standard
	if int(_st(z)["phase"]) == KUEHL:
		return standard
	var bester: Gegner = standard as Gegner
	for g: Gegner in gegner:
		if not is_instance_valid(g) or g._tot or g.max_leben <= bester.max_leben or spiel._geschuetzt(g) \
				or e.position.distance_to(g.position) > weite or not karte.sicht_von_wall(z, e.position, g.position):
			continue
		bester = g
	return bester


# ------------------------------------------------------------------ 7.12. (S1) Feuerstoß und Abkühlen

const BEREIT := 0
const STOSS := 1
const KUEHL := 2
## Nest -> {"phase", "zeit" (Stoß: verbraucht), "dauer", "kontakt" (Stoßzeit beim letzten Ziel), "ohne" (s ohne Ziel),
##   "rest"/"kuehl" (Abkühlen), "hitze" 0..1, "hitze0", "blitz" (Mündungsfeuer), "dampf", "ort" (letztes Ziel),
##   "plasma" (Entladungs-Schaden, 0 = keine), "farbe", "quelle" (Schadensliste)}
var stoss: Dictionary = {}
var _runde := -1
var _bilder: Dictionary = {}   # Nest -> Node2D (Zeichenebene über dem Nestbild, aus main._mg_bilder_abgleichen)
var _nester: Dictionary = {}   # Nest -> MgBild (nicht im Brakk-Modus)


func _st(z: Vector2i) -> Dictionary:
	if not stoss.has(z):
		stoss[z] = {"phase": BEREIT, "zeit": 0.0, "dauer": 1.0, "kontakt": 0.0, "ohne": 0.0, "rest": 0.0, "kuehl": 1.0,
			"hitze": 0.0, "hitze0": 0.0, "blitz": 0.0, "dampf": 0.0, "ort": Vector2.INF, "plasma": 0.0, "farbe": Color(Werte.MG_NEST["farbe"]), "quelle": ""}
	return stoss[z]


## Stoßdauer eines Nests mit Besatzung `e` (Grund × Langer Gurt + Technogunner).
func stoss_dauer(z: Vector2i, e: Einheit) -> float:
	return float(werte(z)["stoss_sek"]) + (float(nest_mod(z, e)["stoss_plus"]) if e != null else 0.0)


## Wie schnell das Nest `z` abkühlt (Faktor ≥ 1): Kühlkreislauf in sich selbst oder bis 1,5 Felder daneben.
func kuehl_tempo(z: Vector2i) -> float:
	var f := 1.0
	var s: Dictionary = Werte.MG_SONDER_STOSS["kuehlkreislauf"]
	for n: Vector2i in karte.mg_stufe:
		if int(karte.mg_stufe[n]) < 3 or karte.ausbau.get(n, Karte.FREI) != Karte.STELLUNG:
			continue
		var w: Array = karte.mg_wahl.get(n, [])
		if w.size() < 3 or str(w[2]) != "kuehlkreislauf" or Vector2(n - z).length() > float(s["felder"]):
			continue
		var bonus := float(s["nachbar"]) * (float(s["funk"]) if spiel.funk_faktor(n) < 1.0 else 1.0)
		f = maxf(f, 1.0 + bonus)
	if besatzungen(z).size() > 1:   # Zweiter Platz: sie wechseln sich am Gerät ab
		f = maxf(f, minf(f / float(Werte.MG_DOPPEL["kuehl"]), float(werte(z)["kuehl_sek"]) / float(Werte.MG_DOPPEL["kuehl_min"])))
	return f


## Je Simulationsschritt im Kampf (aus main.gd): Stoß- und Abkühlzeiten, Ladeschuss, Zeichnen.
func tick(delta: float) -> void:
	if not stoss_an():
		return
	if int(spiel.welle) != _runde:
		_runde = int(spiel.welle)
		stoss.clear()   # Rundenstart: alle Nester bereit
	for z: Vector2i in stoss.keys():
		if karte.ausbau.get(z, Karte.FREI) != Karte.STELLUNG:
			stoss.erase(z)
			continue
		var st: Dictionary = stoss[z]
		st["blitz"] = maxf(0.0, float(st["blitz"]) - delta)
		st["dampf"] = maxf(0.0, float(st["dampf"]) - delta)
		match int(st["phase"]):
			STOSS:
				st["zeit"] = float(st["zeit"]) + delta
				st["ohne"] = float(st["ohne"]) + delta
				st["hitze"] = clampf(float(st["zeit"]) / float(st["dauer"]), 0.0, 1.0)
				if float(st["zeit"]) >= float(st["dauer"]):
					_stoss_ende(z, st, float(st["dauer"]))
				elif float(st["ohne"]) >= float(Werte.MG_STOSS["ohne_ziel_sek"]):
					_stoss_ende(z, st, float(st["kontakt"]))   # vorzeitig: anteilig abkühlen
			KUEHL:
				st["rest"] = float(st["rest"]) - delta * kuehl_tempo(z)
				st["hitze"] = float(st["hitze0"]) * clampf(float(st["rest"]) / float(st["kuehl"]), 0.0, 1.0)
				if float(st["rest"]) <= 0.0:
					st["phase"] = BEREIT
					st["hitze"] = 0.0
	_ladeschuesse()
	for z: Vector2i in _bilder:
		var b: Variant = _bilder[z]
		if b != null and is_instance_valid(b):
			(b as Node2D).queue_redraw()


func _stoss_beginn(z: Vector2i, st: Dictionary, e: Einheit) -> void:
	st["phase"] = STOSS
	st["zeit"] = 0.0
	st["kontakt"] = 0.0
	st["ohne"] = 0.0
	st["dauer"] = maxf(0.1, stoss_dauer(z, e))
	st["plasma"] = 0.0


## Stoß endet nach `verbraucht` Sekunden Feuer: Abkühlen = verbraucht / Stoßdauer × Abkühlzeit (mindestens kuehl_min).
func _stoss_ende(z: Vector2i, st: Dictionary, verbraucht: float) -> void:
	var voll := float(werte(z)["kuehl_sek"])
	var kuehl := voll if verbraucht >= float(st["dauer"]) else maxf(float(Werte.MG_STOSS["kuehl_min"]), verbraucht / float(st["dauer"]) * voll)
	st["phase"] = KUEHL
	st["kuehl"] = kuehl
	st["rest"] = kuehl
	st["hitze0"] = float(st["hitze"])
	st["dampf"] = 0.9
	Ton.am_ort(spiel, "abkuehlen", karte.mitte(z))   # vorhandener Klang (Block D2)
	# Plasmawerfer: Entladung um das letzte Ziel
	if float(st["plasma"]) > 0.0 and st["ort"] != Vector2.INF:
		var r := float(Werte.MG_BESATZUNG["plasma_radius"]) * Werte.ZELLE
		spiel.schadensquelle = str(st["quelle"])
		spiel.flaechenschaden(st["ort"], r, float(st["plasma"]), st["farbe"])
		effekte.flaeche(st["ort"], r, st["farbe"])


## Ladeschuss im Stoß-Modus: eigener Mörser alle 6 s – auch beim Abkühlen, solange eine Besatzung drin ist.
func _ladeschuesse() -> void:
	for z: Vector2i in karte.mg_stufe:
		if int(karte.mg_stufe[z]) < 3:
			continue
		var wahl: Array = karte.mg_wahl.get(z, [])
		if wahl.size() < 3 or str(wahl[2]) != "ladeschuss":
			continue
		var e := besatzung(z)
		if e == null or (spiel.im_rauch(e.position) and not spiel.peilung(z)):
			continue
		var w := werte(z)
		var s: Dictionary = w["s"]
		if spiel.spielzeit() - float(ladung.get(z, -100.0)) < float(s["sek"]):
			continue
		var dicht := _dichteste(e.position, reichweite(z) * Werte.ZELLE, float(s["radius"]) * Werte.ZELLE)
		if dicht == null:
			continue
		ladung[z] = spiel.spielzeit()
		var schaden := float(w["schaden"]) * float(besatzung_mod(e)["schaden"]) * Werte.mod_faktor("truppen_schaden")
		var k: Variant = _nester.get(z)
		var von: Vector2 = (k as MgBild).moerser() if k != null and is_instance_valid(k) else e.position + Vector2(0, -10)
		var punkt := dicht.position
		var quelle := "fabrik:%d,%d" % [e.fabrik_zelle.x, e.fabrik_zelle.y]
		effekte.batterie_schuss(von, punkt, float(s["radius"]) * Werte.ZELLE)
		get_tree().create_timer(Effekte.BOLZEN_FLUG, false, true).timeout.connect(
			_einschlag.bind(punkt, float(s["radius"]) * Werte.ZELLE, schaden * float(s["mal"]), quelle))


func _einschlag(punkt: Vector2, radius: float, schaden: float, quelle: String) -> void:
	spiel.schadensquelle = quelle
	spiel.flaechenschaden(punkt, radius, schaden, Color("9be37b"))


## Ein Schuss im Stoß-Modus. Rückgabe: Pause bis zum nächsten Schuss (0 = kein Schuss: kühlt ab oder sieht nichts).
func _feuer_stoss(e: Einheit, ziel: Node2D, z: Vector2i) -> float:
	var st := _st(z)
	if int(st["phase"]) == KUEHL:
		return 0.0
	var m := nest_mod(z, e)
	var es: Array[Einheit] = m["es"]
	if es[0] != e:
		return 0.0   # auf dem zweiten Platz: eine Mündung, ein Schuss – den löst der Erste aus
	var w := werte(z)
	var sonder := str(w["sonder"])
	var g_ziel: Gegner = ziel as Gegner
	if spiel.im_rauch(e.position) and sonder != "ausguck" and not spiel.peilung(z) and not (g_ziel != null and g_ziel.markiert > 0.0):
		return 0.0   # im Rauch sieht das Nest nichts – zählt als „kein Ziel“
	if int(st["phase"]) == BEREIT:
		_stoss_beginn(z, st, e)
	st["kontakt"] = float(st["zeit"])
	st["ohne"] = 0.0
	var pause := float(w["abklingzeit"]) * float(m["pause"]) * float(spiel.funk_faktor(z))
	if e.sturm_bis > 0.0:
		pause *= float(Werte.KOMMANDANT["sturm_feuer"])
	var farbe: Color = m["farbe"]
	var von := e.position + Vector2(14 * (-1 if ziel.position.x < e.position.x else 1), -10)
	st["schuss"] = int(st.get("schuss", 0)) + 1
	var wer := es[int(st["schuss"]) % es.size()]   # zu zweit zählt der Schaden abwechselnd für beide Fabriken
	spiel.schadensquelle = "fabrik:%d,%d" % [wer.fabrik_zelle.x, wer.fabrik_zelle.y]
	spiel.schuetze = e
	spiel.schuss_herkunft = e.position
	var schaden := float(w["schaden"]) * float(m["schaden"]) * Werte.mod_faktor("truppen_schaden")
	_schussklang(e, z)
	st["blitz"] = 0.07
	st["farbe"] = farbe
	st["quelle"] = spiel.schadensquelle
	st["ort"] = ziel.position
	st["plasma"] = schaden * float(m["plasma"])
	if spiel.brakk_geschosse != null and spiel.brakk_geschosse.ist_brakk(ziel):
		spiel.brakk_geschosse.schiesse_vorblitz(e, "laser", von, 0.45, schaden, "technogunner", spiel.schadensquelle)
		return pause
	var karte_an := not (m["karten"] as Array).is_empty()
	var an := {"stun": false, "doppelt": false}
	if karte_an:
		an = spiel.stufenwerk.turm_angriff(z, m)   # zählt die Nest-Schüsse (Rhythmus, Späher)
		spiel.stufenwerk.beginne_nest(z, es, bool(an["stun"]))
	_treffe(e, ziel, z, w, schaden, farbe, von, false)
	if bool(an["doppelt"]):
		# Rhythmus: der zweite Schuss folgt sofort (aufs nächste Ziel, wenn das erste gefallen ist)
		var noch: Node2D = ziel if is_instance_valid(ziel) and not (g_ziel != null and g_ziel._tot) \
			else spiel.gegner_in_reichweite(e.position, reichweite(z) * Werte.ZELLE, false, z)
		if noch != null:
			_treffe(e, noch, z, w, schaden, farbe, von, false)
	if karte_an:
		spiel.stufenwerk.beende()
	return pause


## Nest-Menü im Stoß-Modus: vier Zeilen wie beim Turm (turm_text) – Nest-Ausbau · Truppenart · Karte · Werte.
func nest_text(z: Vector2i) -> Array:
	var wahl: Array = karte.mg_wahl.get(z, [])
	var namen: Array = []
	for i in wahl.size():
		var q: Dictionary = Werte.mg_ausbau(i, true) if i < 2 else Werte.mg_sonder_wahl(wahl, true)
		namen.append(tr(str(q.get(str(wahl[i]), {}).get("name", wahl[i]))))
	var zeilen: Array = [tr("Nest-Ausbau: %s") % (" · ".join(PackedStringArray(namen)) if not namen.is_empty() else tr("Grund"))]
	var es := besatzungen(z)
	var m := nest_mod(z) if not es.is_empty() else {}
	var doppel := zweiter_platz(z)
	if es.is_empty():
		zeilen.append(tr("Truppe: – (unbesetzt)"))
		zeilen.append(tr("Karte: –"))
	for e in es:
		var t := truppe(e)
		zeilen.append(tr("%s bringt: %s") % [tr(str(Werte.EINHEITEN.get(t, {}).get("name", t))), tr(str(Werte.MG_BESATZUNG_TEXT.get(t, "–")))])
		var kname := str(Werte.STUFE_2_WAHL.get(t, {}).get(e.wahl2, {}).get("name", ""))
		if kname == "" or not Werte.stufen_aktiv():
			zeilen.append(tr("Karte: keine"))
		else:
			var b: Array = Werte.MG_BESATZUNG_KARTE.get(e.wahl2, ["–", ""])
			zeilen.append(tr("%s bringt (%s): %s") % [tr(kname), tr(str(b[0])), tr(str(b[1]))])
	if doppel and es.size() == 1:
		zeilen.append(tr("Zweiter Platz: – (frei)"))
	var w := werte(z)
	var schaden := float(w["schaden"]) * float(m.get("schaden", 1.0))
	var pause := float(w["abklingzeit"]) * float(m.get("pause", 1.0))
	zeilen.append(tr("Werte: Stoß %s s · Abkühlen %s s · %s Schaden alle %s s · Reichweite %s") % [
		_zahl(stoss_dauer(z, besatzung(z))), _zahl(float(w["kuehl_sek"]) / (kuehl_tempo(z) if es.size() > 1 else 1.0)), _zahl(schaden), _zahl(pause, 0.01), _zahl(reichweite(z))])
	return zeilen


static func _zahl(x: float, schritt: float = 0.1) -> String:
	return Sprache.komma(str(snappedf(x, schritt)))


## Nestbild anmelden; im Stoß-Modus dazu die Zeichenebene (Hitzebalken, Mündungsfeuer, Dampf). Aus main.gd.
func richte_bild(k: MgBild, z: Vector2i) -> void:
	_nester[z] = k
	if not stoss_an():
		return   # Phantom-Angriff: ohne Feuerstoß
	var ebene := Node2D.new()
	ebene.name = "Stoss"   # sprache: fest
	ebene.z_index = 1
	k.add_child(ebene)
	ebene.draw.connect(_zeichne.bind(ebene, z))
	_bilder[z] = ebene


## Wo der Schuss im Bild beginnt: an der Mündung des Nests, ohne Nestbild an `sonst`.
func _muendung(z: Vector2i, sonst: Vector2) -> Vector2:
	var k: Variant = _nester.get(z)
	return (k as MgBild).muendung() if k != null and is_instance_valid(k) else sonst


## Klang des Nests (leicht oder schwer); ohne Nestbild der Klang der Truppe.
func _schussklang(e: Einheit, z: Vector2i) -> void:
	var art := Ton.fuer_truppe(e.daten, e.truppe_typ)
	if is_instance_valid(_nester.get(z)):
		art = "mg_schuss_schwer" if MgBild.schwer(karte.mg_wahl.get(z, [])) else "mg_schuss"
	Ton.am_ort(spiel, art, e.position)


const HITZE_KALT := Color("70d0da")   # STIL.md: Technoclan-Akzent Cyan
const HITZE_HEISS := Color("c8322e")  # STIL.md: Signal Rot
const RAND := Color("150520")         # STIL.md: Outline eigene Seite


func _zeichne(c: Node2D, z: Vector2i) -> void:
	if not stoss_an():
		return
	var st := _st(z)
	var lauf := _muendung(z, c.global_position) - c.global_position
	# Hitzebalken (blau → rot im Stoß, beim Abkühlen zurück)
	var hitze := float(st["hitze"])
	var breite := 24.0
	var oben := Vector2(-breite / 2.0, 8)   # unter dem Nest, damit er die Truppe nicht verdeckt
	c.draw_rect(Rect2(oben - Vector2(1, 1), Vector2(breite + 2, 5)), RAND)
	c.draw_rect(Rect2(oben, Vector2(breite, 3)), Color("333e48"))
	if hitze > 0.0:
		c.draw_rect(Rect2(oben, Vector2(breite * hitze, 3)), HITZE_KALT.lerp(HITZE_HEISS, hitze))
	elif int(st["phase"]) == BEREIT:
		c.draw_rect(Rect2(oben, Vector2(breite, 3)), Color(HITZE_KALT, 0.45))
	# Schein in der Truppenfarbe um das Mündungsfeuer (Effekte.fx)
	if float(st["blitz"]) > 0.0:
		c.draw_circle(lauf, 8.0, Color(st["farbe"], 0.35))
	if is_instance_valid(_nester.get(z)):
		(_nester[z] as MgBild).zeichne_huelsen(c)
	# Laufwechsel: Dampf steigt auf, solange das Nest abkühlt (stärker direkt nach dem Stoß)
	if int(st["phase"]) == KUEHL:
		var t := float(spiel.spielzeit())
		var stark := 0.35 + float(st["dampf"])
		for i in 3:
			var phase := fmod(t * 0.9 + i / 3.0, 1.0)
			var p := lauf + Vector2(4 * sin(t * 3.0 + i * 2.1), -phase * 22.0)
			c.draw_circle(p, 2.5 + phase * 3.5, Color(Color("b8c0c6"), (1.0 - phase) * 0.5 * minf(1.0, stark)))


## Kühlkreislauf: MG-Nester in der Nähe eines Nests mit Kühlkreislauf feuern schneller (Faktor ≥ 1).
func _takt(z: Vector2i) -> float:
	var f := 1.0
	var s: Dictionary = Werte.MG_SONDER["takt+lafette"]["kuehlkreislauf"]
	for n: Vector2i in karte.mg_stufe:
		if n == z or int(karte.mg_stufe[n]) < 3 or karte.ausbau.get(n, Karte.FREI) != Karte.STELLUNG:
			continue
		var w: Array = karte.mg_wahl.get(n, [])
		if w.size() < 3 or str(w[2]) != "kuehlkreislauf" or Vector2(n - z).length() > 1.5:
			continue
		var bonus := float(s["nachbar"]) * (float(s["funk"]) if spiel.funk_faktor(n) < 1.0 else 1.0)
		f = maxf(f, 1.0 + bonus)
	return f


## Ein Schuss des MG-Nests auf `z` mit der Truppe `e` als Besatzung. Rückgabe: Pause bis zum nächsten Schuss (0 = kein Schuss).
func feuer(e: Einheit, ziel: Node2D, z: Vector2i) -> float:
	if not is_instance_valid(ziel):
		return 0.0
	if stoss_an():
		return _feuer_stoss(e, ziel, z)
	var w := werte(z)
	var sonder := str(w["sonder"])
	var g_ziel: Gegner = ziel as Gegner
	if spiel.im_rauch(e.position) and sonder != "ausguck" and not spiel.peilung(z) and not (g_ziel != null and g_ziel.markiert > 0.0):
		return 0.0   # im Rauch sieht das Nest nichts – außer mit Ausguck oder Peilsender
	var pause := float(w["abklingzeit"]) / _takt(z) * float(spiel.funk_faktor(z))
	if e.sturm_bis > 0.0:
		pause *= float(Werte.KOMMANDANT["sturm_feuer"])
	var farbe := Color(Werte.MG_NEST["farbe"])
	var von := e.position + Vector2(14 * (-1 if ziel.position.x < e.position.x else 1), -10)
	spiel.schadensquelle = "fabrik:%d,%d" % [e.fabrik_zelle.x, e.fabrik_zelle.y]
	spiel.schuetze = e
	spiel.schuss_herkunft = e.position
	var schaden := float(w["schaden"]) * Werte.mod_faktor("truppen_schaden")
	_schussklang(e, z)
	if spiel.brakk_geschosse != null and spiel.brakk_geschosse.ist_brakk(ziel):
		spiel.brakk_geschosse.schiesse_vorblitz(e, "laser", von, 0.45, schaden, "technogunner", spiel.schadensquelle)   # mit Aufblitzen vorher
		return pause
	_treffe(e, ziel, z, w, schaden, farbe, von, true)
	return pause


## Treffer eines Nest-Schusses mit Sonderform (7.12., S1: aus `feuer` ausgelagert, Ablauf unverändert).
## `mit_ladeschuss`: alter Pfad – der Ladeschuss hängt am Schuss; im Stoß-Modus feuert er aus `tick`.
func _treffe(e: Einheit, ziel: Node2D, z: Vector2i, w: Dictionary, schaden: float, farbe: Color, von: Vector2, mit_ladeschuss: bool) -> void:
	var sonder := str(w["sonder"])
	var s: Dictionary = w["s"]
	var g_ziel: Gegner = ziel as Gegner
	var k: Variant = _nester.get(z)
	if k != null and is_instance_valid(k):
		(k as MgBild).schaut(ziel.position.x - e.position.x)
		(k as MgBild).feuert(0.25)
	var lauf := _muendung(z, von)
	if k != null and is_instance_valid(k):
		effekte.fx("muendung", lauf, 0.7 if MgBild.schwer(karte.mg_wahl.get(z, [])) else 0.5, ziel.position.x < e.position.x)
	if g_ziel == null:
		spiel.schuss(lauf, ziel.position, farbe)
		ziel.call("nimm_schaden", schaden)
		return
	if sonder == "ausguck" and BrakkFortschritt.gross(g_ziel):
		schaden *= float(s["gross"])
	# Railgun-Lauf: durch alle in einer Linie, einmal an einem Erdwall abgeprallt
	if sonder == "railgun":
		_railgun(z, von, g_ziel.position, reichweite(z) * Werte.ZELLE, schaden, farbe, float(s["breite"]) * Werte.ZELLE)
		return
	spiel.schuss(lauf, g_ziel.position + Vector2(0, 4), farbe)
	var vorher := g_ziel.leben
	g_ziel.nimm_schaden(schaden)
	spiel.objekt_zaehle(z, "schaden", minf(schaden, maxf(0.0, vorher)))
	var ort := g_ziel.position
	var getoetet := g_ziel._tot or g_ziel.leben <= 0.0
	if getoetet:
		spiel.objekt_zaehle(z, "kills", 1.0)
	# Streuung: Splitter an alle rund ums Ziel
	var splitter := float(w["splitter"]) * Werte.ZELLE
	if splitter > 0.0:
		for g in gegner.duplicate():
			if not is_instance_valid(g) or g == g_ziel or spiel._geschuetzt(g) or g.position.distance_to(ort) > splitter:
				continue
			g.nimm_schaden(schaden * float(w["splitter_anteil"]))
			if sonder == "sperrfeuer":
				g.frost_tempo = minf(g.frost_tempo, float(s["bremse_tempo"])) if g.gefroren > 0.0 else float(s["bremse_tempo"])
				g.gefroren = maxf(g.gefroren, float(s["bremse_sek"]))
	if sonder == "sperrfeuer" and not getoetet and is_instance_valid(g_ziel):
		g_ziel.frost_tempo = minf(g_ziel.frost_tempo, float(s["bremse_tempo"])) if g_ziel.gefroren > 0.0 else float(s["bremse_tempo"])
		g_ziel.gefroren = maxf(g_ziel.gefroren, float(s["bremse_sek"]))
	match sonder:
		"huelsenregen":
			var eigene := huelsen.filter(func(h: Array) -> bool: return h[2] == z).size()
			if Zufall.f() < float(s["chance"]) and eigene < int(s["hoechst"]):
				var p := ort + Vector2(Zufall.von_bis(-0.25, 0.25), Zufall.von_bis(-0.2, 0.2)) * Werte.ZELLE
				huelsen.append([p, float(s["sek"]), z])
				effekte.flaeche(p, Werte.ZELLE * 0.18, Color("ffd34d"))
		"leuchtspur":
			var n := int(schuesse.get(z, 0)) + 1
			schuesse[z] = n
			if n % int(s["jeder"]) == 0 and not getoetet and is_instance_valid(g_ziel):
				spiel.strahl(lauf, ort, Color(1.0, 0.85, 0.3), 2.0)
				g_ziel.markiert = Werte.MARKIERUNG_SEK
				g_ziel.markier_faktor = Werte.MARKIERUNG_FAKTOR
				g_ziel.markiert_brakk = false
		"splittergurt":
			if getoetet:
				spiel.flaechenschaden(ort, float(s["radius"]) * Werte.ZELLE, schaden * float(s["anteil"]), farbe)
		"ladeschuss":
			if mit_ladeschuss and spiel.spielzeit() - float(ladung.get(z, -100.0)) >= float(s["sek"]):
				var dicht := _dichteste(e.position, reichweite(z) * Werte.ZELLE, float(s["radius"]) * Werte.ZELLE)
				if dicht != null:
					ladung[z] = spiel.spielzeit()
					var punkt := dicht.position
					effekte.batterie_schuss(von, punkt, float(s["radius"]) * Werte.ZELLE)
					get_tree().create_timer(Effekte.BOLZEN_FLUG, false, true).timeout.connect(
						func() -> void: spiel.flaechenschaden(punkt, float(s["radius"]) * Werte.ZELLE, schaden * float(s["mal"]), Color("9be37b")))


## Mitte der dichtesten Gegnergruppe in Reichweite (ohne Sichtprüfung: der Mörser geht über die Mauer).
func _dichteste(von: Vector2, weite: float, radius: float) -> Gegner:
	var bestes: Gegner = null
	var meiste := 0
	for g in gegner:
		if spiel._geschuetzt(g) or von.distance_to(g.position) > weite:
			continue
		var n := 0
		for h in gegner:
			if g.position.distance_to(h.position) <= radius:
				n += 1
		if n > meiste:
			meiste = n
			bestes = g
	return bestes


## Railgun-Lauf: gerade Linie bis zur Reichweite; trifft sie vorher einen Erdwall (nicht den eigenen), prallt sie einmal ab.
func _railgun(z: Vector2i, von: Vector2, ziel: Vector2, weite: float, schaden: float, farbe: Color, breite: float) -> void:
	var richtung := (ziel - von).normalized()
	var start := von
	var rest := weite
	var getroffen: Array = []
	for abschnitt in 2:
		var ende := start + richtung * rest
		var schritt := 4.0
		var s := 0.0
		var prall := false
		var alt_zelle := karte.zelle_bei(start)
		while s < rest:
			s = minf(rest, s + schritt)
			var p := start + richtung * s
			var zelle := karte.zelle_bei(p)
			if zelle != alt_zelle and zelle != z and karte.inhalt(zelle) == Karte.WALL and s > Werte.ZELLE * 0.6:
				ende = p - richtung * schritt
				var d := zelle - alt_zelle
				if d.x != 0:
					richtung.x = -richtung.x
				if d.y != 0:
					richtung.y = -richtung.y
				prall = abschnitt == 0
				break
			alt_zelle = zelle
		spiel.strahl(_muendung(z, start) if abschnitt == 0 else start, ende, farbe, 3.0)
		for g in gegner.duplicate():
			if not is_instance_valid(g) or spiel._geschuetzt(g) or getroffen.has(g):
				continue
			var nah := Geometry2D.get_closest_point_to_segment(g.position, start, ende)
			if nah.distance_to(g.position) <= breite:
				getroffen.append(g)
				var vorher: float = g.leben
				g.nimm_schaden(schaden)
				spiel.objekt_zaehle(z, "schaden", minf(schaden, maxf(0.0, vorher)))
				if g._tot:
					spiel.objekt_zaehle(z, "kills", 1.0)
		rest -= start.distance_to(ende)
		start = ende
		if not prall or rest <= Werte.ZELLE * 0.3:
			break


## Hülsenregen: wer über liegende Hülsen läuft, rutscht aus (einmal je Hülse).
func huelsen_wirken(delta: float) -> void:
	if huelsen.is_empty():
		return
	var s: Dictionary = Werte.MG_SONDER["takt+streuung"]["huelsenregen"]
	var weg: Array = []
	for h: Array in huelsen:
		h[1] = float(h[1]) - delta
		if float(h[1]) <= 0.0:
			weg.append(h)
			continue
		for g in gegner:
			if is_instance_valid(g) and not g._tot and g.eingefroren <= 0.0 and g.position.distance_to(h[0]) <= Werte.ZELLE * 0.22 \
					and not bool(g.daten.get("flug", false)) and not BrakkFortschritt.gross(g):
				g.eingefroren = maxf(0.0, spiel.turm_pfade.stillstand(g, float(s["stolpern"])))
				weg.append(h)
				effekte.fx("treffer_c", h[0], 0.35, false)
				break
	for h: Array in weg:
		huelsen.erase(h)


## Die Hülsen liegen als kleine goldene Punkte am Boden (in der Karte gezeichnet).
func huelsen_punkte() -> Array:
	var aus: Array = []
	for h: Array in huelsen:
		aus.append(h[0])
	return aus


## MG-Nest ausbauen: Stufe 1 eine von drei (Stoß-Modus), Stufe 2 eine von zwei Richtungen, Stufe 3 eine Sonderform.
func werte_auf(z: Vector2i, wahl: String) -> bool:
	if not spiel.ausbau_moeglich() or not Werte.mg_stellung() or karte.ausbau.get(z, Karte.FREI) != Karte.STELLUNG:
		return false
	wahl = wahl.get_slice("|", wahl.get_slice_count("|") - 1)   # Protokoll/Replay: die ganze Kette, gültig ist die letzte Wahl
	var stufe := int(karte.mg_stufe.get(z, 0))
	if stufe >= 3:
		return false
	var alt: Array = karte.mg_wahl.get(z, [])
	var moeglich: Dictionary = Werte.mg_ausbau(stufe, stoss_an()) if stufe < 2 else Werte.mg_sonder_wahl(alt, stoss_an())   # gleiche Schlüssel, Texte je Modus
	if not moeglich.has(wahl):
		return false
	var preis: int = Werte.KOSTEN_MG_STUFE[stufe]
	if spiel.budget < preis:
		spiel.melde(tr("Nicht genug Budget."))
		return false
	spiel._merke_bezahlt(z, "stufen", preis)
	spiel.budget -= preis
	var neu: Array = alt.duplicate()
	neu.append(wahl)
	karte.mg_wahl[z] = neu
	karte.mg_stufe[z] = stufe + 1
	# Im Protokoll wie ein Turm-Upgrade: Stufe + 1 und die Wahlen als Kette (so liest es auch Phantom._stand)
	spiel._notiere({"a": "upgrade", "x": z.x, "y": z.y, "stufe": stufe + 2, "faehigkeit": "|".join(PackedStringArray(neu))})
	Auftraege.zaehle(spiel.auftrag, "upgrade")
	spiel.melde(tr("MG-Stellung Stufe %d – %s: %s") % [stufe + 1, tr(str(moeglich[wahl]["name"])), tr(str(moeglich[wahl]["text"]))], 5.0)
	karte.queue_redraw()
	return true
