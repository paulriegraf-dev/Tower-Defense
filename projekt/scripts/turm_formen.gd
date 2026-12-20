class_name TurmFormen
extends Node2D
## Die dritten Verwandlungen der Turm-Stufe 4: Salvenführer (Geschütz), Fokusstrahl (Lanze), Kältespeicher (Frost),
## Heilmunition (Heil) und Fabriknetz (Funk). Zahlen in Werte.TURM_STUFE_4_WAHL, Abfragen über Karte.turm_wert.
## Kindknoten von main.gd (`spiel.turm_formen`). turm_stufe4.gd ruft `uebernimmt` und `tick`, Gegner.nimm_schaden meldet
## jeden Treffer an `treffer` (Frost- und Heilmunition), die Funk-Abfragen fragen nach dem Netz.

const F_KERN := Color("eed7d1")
const F_GLUT := Color("e8945a")
const F_ROT := Color("d0503a")
const F_EIS := Color("e5e8e7")
const F_EIS_KANTE := Color("74b3bb")
const F_HEIL := Color("7dff9a")
const F_SALVE := Color("ffd34d")
const SPUREN_HOECHST := 40

var spiel: Node
var karte: Karte
var effekte: Effekte
var zaehler: Dictionary = {}          # Ereignisse für Tests und Bericht
var fokus: Dictionary = {}            # Fokusstrahl: Turm -> [{"g": Gegner, "ladung": 0..1}, …]
var netz: Dictionary = {}             # Fabriknetz: Fabrik -> [Funktürme, an denen eine ihrer Truppen sitzt]
var antennen: Dictionary = {}         # Fabriknetz: Funkturm -> [Stellungen der Antennen-Truppen]
var takt_bonus: Dictionary = {}       # Wiederaufbereiter mit Instandsetzung: Turm -> [Kampfsekunde bis, Faktor]
var _speicher: Array[Vector2i] = []   # Kältespeicher und …
var _munition: Array[Vector2i] = []   # … Heiltürme mit Heilmunition, die gerade laufen
var _schock_ab: Dictionary = {}       # Kältespeicher -> Kampfsekunde, ab der der nächste Treffer wieder einfriert
var _treffer: Dictionary = {}         # Truppe (Instanz-ID) -> Treffer seit der letzten Heilung
var _geheilt: Dictionary = {}         # Truppe (Instanz-ID) oder Turm -> Kampfsekunde, ab der Heilmunition wieder wirkt
var _salve_in: Dictionary = {}        # Salvenführer -> Sekunden bis zur nächsten Salve
var _salve_sperre: Dictionary = {}    # Bauwerk -> Kampfsekunde, ab der es wieder mitschießen darf
var _zusatz := false                  # ein Zusatzschuss der Salve trifft gerade: löst nichts aus
var _pflege_in := 0.0
var _spuren: Array = []               # {"von", "nach", "t", "art"}: Salve, Frost- und Heilspur
var _zeit := 0.0
var _aktiv := false


func richte_ein(s: Node) -> void:
	spiel = s
	karte = s.karte
	effekte = s.effekte


func _zaehle(was: String) -> void:
	zaehler[was] = int(zaehler.get(was, 0)) + 1


func _w(z: Vector2i, schluessel: String, sonst: Variant = 0.0) -> float:
	return float(karte.turm_wert(z, schluessel, sonst))


func runde_ende() -> void:
	for d: Dictionary in [fokus, takt_bonus, _schock_ab, _treffer, _geheilt, _salve_in, _salve_sperre]:
		d.clear()
	_spuren.clear()
	pflege()


## Wer gerade läuft und wer vernetzt ist. Im Kampf alle 0,1 s, in der Bauphase alle 0,2 s.
func pflege() -> void:
	_speicher.clear()
	_munition.clear()
	netz.clear()
	antennen.clear()
	karte.netz_weite.clear()
	for z: Vector2i in karte.turm_stufe4:
		if not karte.turm_aktiv(z) or int(karte.turm_stufe.get(z, 1)) < 4:
			continue
		match str(karte.turm_stufe4[z]):
			"speicher":
				_speicher.append(z)
			"munition":
				_munition.append(z)
			"netz":
				_netz_aufbauen(z)
	if netz.is_empty():
		return
	for s: Vector2i in karte.posten.keys():
		var plus := 0.0
		for t: Vector2i in netz_tuerme(s):
			plus = maxf(plus, _w(t, "posten_weite"))
		if plus > 0.0:
			karte.netz_weite[s] = plus


func uebernimmt(z: Vector2i, wahl: String, delta: float) -> bool:
	match wahl:
		"fokus":
			_fokus(z, delta)
			return true
		"speicher":
			return true   # pulst nicht mehr: die Waffen ringsum tragen den Frost
	return false


## Aus turm_stufe4.tick, nur im Kampf.
func tick(delta: float) -> void:
	_pflege_in -= delta
	if _pflege_in <= 0.0:
		_pflege_in = 0.1
		pflege()
	for z: Vector2i in fokus.keys():
		if str(karte.turm_stufe4.get(z, "")) != "fokus" or not karte.turm_aktiv(z):
			fokus.erase(z)
	for z: Vector2i in karte.turm_stufe4:
		if str(karte.turm_stufe4[z]) == "salve" and karte.turm_aktiv(z) and not spiel.elitewellen.turm_still(z):
			_salvenfuehrer(z, delta)


func turm_takt(z: Vector2i) -> float:
	var b: Array = takt_bonus.get(z, [])
	return float(b[1]) if not b.is_empty() and float(b[0]) > float(spiel._kampf_sek) else 1.0


# ---------------------------------------------------------------- Fokusstrahl

func _fokus(z: Vector2i, delta: float) -> void:
	var bm: Dictionary = spiel.stufenwerk.turm_mod(z) if spiel.stufenwerk != null else {}
	var von := karte.mitte(z) + Vector2(0, -14)
	var weite := _w(z, "reichweite")
	if not bm.is_empty():
		weite = maxf(weite + float(bm["reichweite"]), float(bm["weite_min"]))
	weite *= Werte.ZELLE
	var durch := bool(karte.turm_wert(z, "durch_waelle", false))
	var mal := karte._kommando_mal() if karte.kommando_bonus.has(z) else 1.0
	mal *= float(bm["schaden"]) if not bm.is_empty() else 1.0
	var sek := delta * float(spiel.turm_takt(z)) / (float(bm["pause"]) if not bm.is_empty() else 1.0)
	var strahlen: Array = (fokus.get(z, []) as Array).filter(func(x: Dictionary) -> bool:
		return is_instance_valid(x["g"]) and _im_strahl(x["g"], z, von, weite, durch))
	while strahlen.size() < maxi(1, int(_w(z, "strahlen", 1))):
		var neu := _fokus_ziel(z, von, weite, durch, strahlen)
		if neu == null:
			break
		strahlen.append({"g": neu, "ladung": 0.0})
		Ton.am_ort(spiel, "lanze", von, "tc-arc")
	if strahlen.is_empty():
		fokus.erase(z)
		return
	fokus[z] = strahlen
	for x: Dictionary in strahlen:
		var g: Gegner = x["g"]
		if not is_instance_valid(g) or g._tot:
			continue   # der erste Strahl hat auch das zweite Ziel gesprengt
		var kalt := g.gefroren > 0.0 or g.gebremst > 0.0 or g.eingefroren > 0.0
		var thermo := _w(z, "thermo_bremse") > 0.0
		_quelle(z, von)
		g.nimm_schaden(_w(z, "fokus_dps") * mal * sek, true)
		if not is_instance_valid(g) or g._tot:
			continue
		x["ladung"] = float(x["ladung"]) + sek / maxf(0.1, _w(z, "fokus_lade")) * (2.0 if thermo and kalt else 1.0)
		if float(x["ladung"]) < 1.0:
			continue
		x["ladung"] = 0.0
		_fokus_knall(z, g, _w(z, "fokus_knall") * mal, bm)
		if thermo and kalt and is_instance_valid(g) and not g._tot:
			spiel.turm_pfade.thermo_verbraucht(g)
	_puls(z)


## Pulsbilder des Turms, sobald die letzten durch sind.
func _puls(z: Vector2i) -> void:
	if spiel.turmbilder.has(z) and (spiel.turmbilder[z] as TurmBild).schuss < 0.0:
		(spiel.turmbilder[z] as TurmBild).puls()


func _im_strahl(g: Gegner, z: Vector2i, von: Vector2, weite: float, durch: bool) -> bool:
	return not g._tot and not spiel._geschuetzt(g) and von.distance_to(g.position) <= weite \
		and (durch or karte.sicht_von_wall(z, von, g.position))


## Der vorderste Gegner, auf dem noch kein Strahl dieses Turms liegt.
func _fokus_ziel(z: Vector2i, von: Vector2, weite: float, durch: bool, belegt: Array) -> Gegner:
	var bester: Gegner = null
	var beste := INF
	for g: Gegner in spiel.gegner:
		if not is_instance_valid(g) or float(g.rest_weg()) >= beste or belegt.any(func(x: Dictionary) -> bool: return x["g"] == g):
			continue
		if _im_strahl(g, z, von, weite, durch):
			bester = g
			beste = float(g.rest_weg())
	return bester


func _fokus_knall(z: Vector2i, g: Gegner, schaden: float, bm: Dictionary) -> void:
	var ort := g.position
	var r := _w(z, "fokus_radius") * Werte.ZELLE
	_quelle(z, Vector2.INF)
	if not bm.is_empty():
		spiel.stufenwerk.beginne_turm(z, bm, false)
	spiel.flaechenschaden(ort, r, schaden, F_GLUT, 1.0, false)
	if not bm.is_empty():
		spiel.stufenwerk.beende()
	Ton.am_ort(spiel, "hit-boom", ort)
	effekte.welle(ort, r, F_GLUT, "druckring", 0.5)
	effekte.flaeche(ort, r * 0.7, F_KERN)
	effekte.fx("spreng", ort, 0.55)
	_zaehle("fokus_knall")


func _quelle(z: Vector2i, herkunft: Vector2) -> void:
	spiel.schadensquelle = "turm:" + str(karte.turm_art.get(z, "geschuetz"))
	spiel.schuetze = null
	spiel.schadensobjekt = z
	spiel.schuss_herkunft = herkunft


# ---------------------------------------------------------------- Salvenführer

func _salvenfuehrer(z: Vector2i, delta: float) -> void:
	var rest := float(_salve_in.get(z, _w(z, "salve_alle"))) - delta * float(spiel.turm_takt(z))
	if rest <= 0.0:
		rest = _w(z, "salve_alle") if _salve(z) else 0.25
	_salve_in[z] = rest


## Alle Türme und Stellungen im Umkreis geben einen Zusatzschuss ab: auf das Ziel des Salvenführers oder, wenn sie es
## nicht sehen, auf ihr eigenes. Er trägt weder Karten noch Turmfähigkeiten, je Bauwerk höchstens einer alle paar Sekunden.
func _salve(z: Vector2i) -> bool:
	var von := karte.mitte(z) + Vector2(0, -14)
	var erstes: Gegner = spiel.gegner_in_reichweite(von, _w(z, "reichweite") * Werte.ZELLE, false, z)
	if erstes == null:
		return false
	var ziele: Array[Gegner] = [erstes]
	if int(_w(z, "ziele", 1)) >= 2:   # Doppelschuss: die Salve teilt sich auf zwei Ziele auf
		var zweites := _fokus_ziel(z, von, _w(z, "reichweite") * Werte.ZELLE, false, [{"g": erstes}])
		if zweites != null:
			ziele.append(zweites)
	if _w(z, "bresche_jeder") > 0.0:
		for g in ziele:
			spiel.turm_pfade.reisse_auf(g)
	var jetzt := float(spiel._kampf_sek)
	var nr := 0
	var felder: Array[Vector2i] = [z]
	for c: Vector2i in karte.ausbau:
		if c != z and karte.ausbau[c] in [Karte.TURM, Karte.STELLUNG] and Vector2(c - z).length() <= _w(z, "salve_felder"):
			felder.append(c)
	_zusatz = true
	for c in felder:
		if float(_salve_sperre.get(c, -1.0)) > jetzt:
			continue
		var ziel: Gegner = ziele[nr % ziele.size()]
		if not is_instance_valid(ziel) or ziel._tot:
			ziel = null
		var ok := _salve_stellung(c, ziel) if karte.ausbau[c] == Karte.STELLUNG else _salve_turm(c, ziel, c == z)
		if ok:
			nr += 1
			_salve_sperre[c] = jetzt + _w(z, "salve_sperre")
			_zaehle("salve_schuss")
	_zusatz = false
	if is_instance_valid(erstes):
		if spiel.turmbilder.has(z):
			(spiel.turmbilder[z] as TurmBild).feuert(erstes.position)
		_spur(von, erstes.position, "salve")
	effekte.welle(karte.mitte(z), Werte.ZELLE * 0.8, F_SALVE, "druckring", 0.4)
	Ton.am_ort(spiel, "funkspruch", karte.mitte(z), "funk")
	_zaehle("salve")
	return true


func _salve_ziel(c: Vector2i, von: Vector2, weite: float, ziel: Gegner, durch: bool = false) -> Gegner:
	if ziel != null and _im_strahl(ziel, c, von, weite, durch):
		return ziel
	return spiel.gegner_in_reichweite(von, weite, false, Karte.KEINE if durch else c)


func _salve_stellung(c: Vector2i, ziel: Gegner) -> bool:
	var e: Variant = karte.posten.get(c)
	if e == null or not is_instance_valid(e) or not (e as Einheit).in_stellung():
		return false
	var wer: Einheit = e
	if spiel.im_rauch(wer.position) and not wer.daten.get("klarsicht", false) and not spiel.peilung(c):
		return false
	ziel = _salve_ziel(c, wer.position, wer.reichweite_jetzt() * Werte.ZELLE, ziel)
	if ziel == null:
		return false
	var schaden := float(wer.daten["schaden"])
	if Werte.mg_stellung():
		schaden = float(spiel.mg_stellung.werte(c)["schaden"]) * float(spiel.mg_stellung.nest_mod(c)["schaden"]) * Werte.mod_faktor("truppen_schaden")
	spiel.schadensquelle = "fabrik:%d,%d" % [wer.fabrik_zelle.x, wer.fabrik_zelle.y]
	spiel.schuetze = wer
	spiel.schuss_herkunft = wer.position
	spiel.schuss(wer.position + Vector2(0, -10), ziel.position, Color(str(wer.daten["schussfarbe"])))
	if float(wer.daten.get("flaeche", 0.0)) > 0.0 and not Werte.mg_stellung():
		spiel.flaechenschaden(ziel.position, float(wer.daten["flaeche"]) * Werte.ZELLE, schaden, Color(str(wer.daten["schussfarbe"])))
	else:
		ziel.nimm_schaden(schaden)
	return true


func _salve_turm(c: Vector2i, ziel: Gegner, selbst: bool) -> bool:
	if not karte.turm_aktiv(c) or spiel.elitewellen.turm_still(c):
		return false
	var art := str(karte.turm_art.get(c, "geschuetz"))
	var form := str(karte.turm_stufe4.get(c, ""))
	if form in ["gatling", "krater", "fokus", "laserzaun", "gletscher", "speicher"]:
		return false   # feuern nach eigenen Regeln
	var von := karte.mitte(c) + Vector2(0, -14)
	var durch := bool(karte.turm_wert(c, "durch_waelle", false))
	var weite := _w(c, "reichweite") * Werte.ZELLE
	if not art in ["geschuetz", "lanze", "frost", "truppen"]:
		return false
	ziel = _salve_ziel(c, von, weite, ziel, durch)
	if ziel == null:
		return false
	_quelle(c, von)
	match art:
		"frost":
			spiel.turmfeuer.abkling[c] = 0.0   # pulst sofort
		"lanze":
			var ende := von + (ziel.position - von).normalized() * weite
			spiel.turmfeuer._lanzenstrahl(von, ende, F_GLUT, _w(c, "breite") * Werte.ZELLE, _w(c, "schaden"))
		"truppen":
			var laeufe := int(karte.werkschutz_zahl.get(c, 0))
			if laeufe <= 0:
				return false
			spiel.schuss(von, ziel.position, Color(Werte.TURMARTEN[art]["farbe"]))
			ziel.nimm_schaden(float(Werte.einheit_daten("technogunner", 0)["schaden"]) * laeufe)
		_:
			spiel.turmfeuer._turm_schuss(c, von, ziel.position, Color(Werte.TURMARTEN[art]["farbe"]))
			ziel.nimm_schaden(_w(c, "schaden") * (_w(c, "salve_eigen", 1.0) if selbst else 1.0))
	return true


# ---------------------------------------------------------------- Treffer: Kältespeicher und Heilmunition

## Gegner.nimm_schaden: `g` wurde gerade getroffen (`dauer` = Dauerschaden).
func treffer(g: Gegner, dauer: bool) -> void:
	if _zusatz or (_speicher.is_empty() and _munition.is_empty()):
		return
	var quelle: String = spiel.schadensquelle
	var wer: Einheit = spiel.schuetze if quelle.begins_with("fabrik:") and quelle != "fabrik:-1,-1" and is_instance_valid(spiel.schuetze) else null
	if not _speicher.is_empty():
		_frost_treffer(g, quelle, wer)
	if wer != null and not _munition.is_empty():
		_heil_treffer(g, wer, dauer)


func _frost_treffer(g: Gegner, quelle: String, wer: Einheit) -> void:
	var feld := Karte.KEINE
	if wer != null:
		if wer.in_stellung() or wer.im_turm():
			feld = wer.posten_zelle
	elif quelle.begins_with("turm:"):
		feld = spiel.schadensobjekt
	elif quelle.begins_with("batterie:"):
		var teile := quelle.get_slice(":", 1).split(",")
		feld = Vector2i(int(teile[0]), int(teile[1]))
	if feld == Karte.KEINE:
		return
	var jetzt := float(spiel._kampf_sek)
	for z in _speicher:
		if Vector2(feld - z).length() > _w(z, "reichweite") and Vector2(karte.paar.get(feld, feld) - z).length() > _w(z, "reichweite"):
			continue
		if g.gefroren <= 0.0:
			spiel.objekt_zaehle(z, "gebremst", 1.0)
			_spur(karte.mitte(feld) + Vector2(0, -14), g.position, "frost")
			_puls(z)
		spiel.turm_pfade.bremse(z, g)
		if _w(z, "schock_alle") > 0.0 and float(_schock_ab.get(z, 0.0)) <= jetzt:
			_schock_ab[z] = jetzt + _w(z, "schock_alle")
			g.eingefroren = maxf(g.eingefroren, spiel.turm_pfade.stillstand(g, _w(z, "schock_sek")))
			effekte.schockfrost(g.position, Werte.ZELLE * 0.6, [g], _w(z, "schock_sek"))
			_zaehle("speicher_schock")
		_zaehle("frosttreffer")
		return


func _heil_treffer(g: Gegner, wer: Einheit, dauer: bool) -> void:
	var turm := Karte.KEINE
	for z in _munition:
		if karte.mitte(z).distance_to(wer.position) <= _w(z, "reichweite") * Werte.ZELLE:
			turm = z
			break
	if turm == Karte.KEINE:
		return
	# Der Dauerstrahl zählt nach Pausen-Takten, sonst wäre jedes Bild ein Treffer
	var id := wer.get_instance_id()
	var n := float(_treffer.get(id, 0.0)) + (Werte.sim_schritt() / maxf(0.05, float(wer.daten["abklingzeit"])) if dauer else 1.0)
	if n < _w(turm, "muni_jeder", 4) - 0.001:
		_treffer[id] = n
		return
	_treffer[id] = 0.0
	_spur(wer.position + Vector2(0, -10), g.position, "heil")
	heile_um(turm, g.position)


## Heilmunition schlägt bei `ort` ein: heilt die eigenen Truppen (mit Instandsetzung auch Türme) ringsum.
func heile_um(z: Vector2i, ort: Vector2) -> void:
	var r := _w(z, "muni_felder") * Werte.ZELLE
	var menge := _w(z, "muni_heilung")
	var jetzt := float(spiel._kampf_sek)
	var sperre := _w(z, "muni_sperre", 1.0)
	effekte.welle(ort, r, F_HEIL, "heilfuss", 0.6)
	_puls(z)
	_zaehle("muni")
	for e: Variant in spiel.einheiten:
		if not is_instance_valid(e) or not e is Einheit or e is Kommandant or (e as Einheit).in_batterie() or ort.distance_to((e as Einheit).position) > r:
			continue
		var t: Einheit = e
		if float(_geheilt.get(t.get_instance_id(), -1.0)) > jetzt or t.leben <= 0.0:
			continue
		var vorher := t.leben
		var gibt: float = spiel.turm_pfade.heilmenge(z, menge, t.leben / maxf(1.0, t.max_leben))
		t.leben = minf(t.max_leben, t.leben + gibt)
		var schild: bool = spiel.turm_pfade.schutzpuls(z, t, vorher + gibt - t.max_leben)
		if t.leben <= vorher and not schild:
			continue
		_geheilt[t.get_instance_id()] = jetzt + sperre
		spiel.objekt_zaehle(z, "heilung", t.leben - vorher)
		effekte.heilplus(t.position, F_HEIL)
		t.queue_redraw()
		_zaehle("muni_geheilt")
	if _w(z, "turm_heilung") > 0.0:
		spiel.turm_pfade.heile_tuerme(z, menge, ort, r, _geheilt, sperre)


# ---------------------------------------------------------------- Fabriknetz

func _netz_aufbauen(t: Vector2i) -> void:
	var sitze: Array[Vector2i] = []
	for s: Vector2i in karte.posten:
		if Vector2(s - t).length() > _w(t, "reichweite"):
			continue
		for e: Einheit in _besatzung(s):
			var tuerme: Array = netz.get_or_add(e.fabrik_zelle, [])
			if not tuerme.has(t):
				tuerme.append(t)
			if not sitze.has(s):
				sitze.append(s)
	antennen[t] = sitze


func _besatzung(s: Vector2i) -> Array[Einheit]:
	var aus: Array[Einheit] = []
	var e: Variant = karte.posten.get(s)
	for x: Variant in [e, karte.zweiter_posten(s)]:
		if x != null and is_instance_valid(x) and x is Einheit and (x as Einheit).in_stellung() and spiel.fabriken.has((x as Einheit).fabrik_zelle):
			aus.append(x)
	return aus


## Funktürme, deren Fabriknetz die Stellung `s` erreicht (egal wie weit weg).
func netz_tuerme(s: Vector2i) -> Array[Vector2i]:
	var aus: Array[Vector2i] = []
	if netz.is_empty():
		return aus
	for e in _besatzung(s):
		for t: Vector2i in netz.get(e.fabrik_zelle, []):
			if not aus.has(t):
				aus.append(t)
	return aus


## Faktor auf die Pause der Truppe in `s` (1.0 = nicht vernetzt); der stärkste Funkturm gilt.
func netz_faktor(s: Vector2i) -> float:
	var bester := 1.0
	for t in netz_tuerme(s):
		bester = minf(bester, _w(t, "feuer_faktor", 1.0))
	return bester


func netz_peilt(s: Vector2i) -> bool:
	return netz_tuerme(s).any(func(t: Vector2i) -> bool: return bool(karte.turm_wert(t, "peilung", false)))


func vernetzt(fabrik: Vector2i) -> bool:
	return netz.has(fabrik)


# ---------------------------------------------------------------- Zeichnen

func _spur(von: Vector2, nach: Vector2, art: String) -> void:
	if not Werte.grafik_neu or DisplayServer.get_name() == "headless":
		return
	if _spuren.size() >= SPUREN_HOECHST:
		_spuren.pop_front()
	_spuren.append({"von": von, "nach": nach, "t": 0.0, "art": art})


func _process(delta: float) -> void:
	_zeit += delta
	if spiel == null:
		return
	if spiel.phase != 1:
		_pflege_in -= delta
		if _pflege_in <= 0.0:
			_pflege_in = 0.2
			if not karte.turm_stufe4.is_empty() or not netz.is_empty():
				pflege()
	for s: Dictionary in _spuren.duplicate():
		s["t"] = float(s["t"]) + delta
		if float(s["t"]) >= 0.35:
			_spuren.erase(s)
	var aktiv := not fokus.is_empty() or not _spuren.is_empty()
	if aktiv or _aktiv:
		queue_redraw()
	_aktiv = aktiv


func _draw() -> void:
	for z: Vector2i in fokus:
		var i := 0
		for x: Dictionary in fokus[z]:
			if is_instance_valid(x["g"]):
				_zeichne_fokus(z, i, x["g"], float(x["ladung"]))
			i += 1
	for s: Dictionary in _spuren:
		_zeichne_spur(s)


## Der Strahl wird mit der Ladung dicker und heller, um das Ziel schließt sich der Ladering aus Pixeln.
func _zeichne_fokus(z: Vector2i, nr: int, g: Gegner, k: float) -> void:
	var von: Vector2 = TurmBild.kristall_punkt(karte, z, nr)
	var nach := g.position + Vector2(0, -6)
	var b := 2.0 + roundf(k * 4.0) * 2.0
	var fl := 0.85 + 0.15 * sin(_zeit * 40.0)
	draw_line(von, nach, Color(F_ROT, (0.35 + 0.3 * k) * fl), b + 6.0)
	draw_line(von, nach, Color(F_ROT.lerp(F_GLUT, k), 0.9 * fl), b + 2.0)
	draw_line(von, nach, Color(F_GLUT.lerp(F_KERN, 0.3 + 0.7 * k), fl), maxf(2.0, b - 2.0))
	var r := Werte.ZELLE * (0.62 - 0.14 * k)
	for i in 20:
		var an := float(i) / 20.0 < k
		var p := (g.position + Vector2.UP.rotated(TAU * i / 20.0) * r).round()
		draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), F_KERN.lerp(F_GLUT, 1.0 - k) if an else Color(F_ROT, 0.35))
	draw_rect(Rect2(nach - Vector2(3, 3) * (1.0 + k), Vector2(6, 6) * (1.0 + k)), Color(F_KERN, fl))


func _zeichne_spur(s: Dictionary) -> void:
	var von: Vector2 = s["von"]
	var nach: Vector2 = s["nach"]
	var k := 1.0 - float(s["t"]) / 0.35
	if str(s["art"]) == "salve":
		draw_line(von, nach, Color(F_SALVE, 0.8 * k), 2.0)
		return
	var hell := F_EIS if str(s["art"]) == "frost" else F_HEIL
	var dunkel := F_EIS_KANTE if str(s["art"]) == "frost" else Color("257c4e")
	var n := maxi(1, int(von.distance_to(nach) / 12.0))
	for i in n + 1:   # Pixelspur, die vom Schützen her verblasst
		var t := float(i) / n
		var a := clampf(k * 1.6 - (1.0 - t) * 0.6, 0.0, 1.0)
		var p := (von.lerp(nach, t) + Vector2(0, float(i % 3 - 1) * 2.0)).round()
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(4, 4)), Color(dunkel, a * 0.8))
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(hell, a))
