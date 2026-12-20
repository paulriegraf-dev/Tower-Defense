class_name TurmStufe4
extends Node2D
## Turm-Stufe 4 im Normalmodus – die Verwandlungen (Werte.TURM_STUFE_4_WAHL); die jeweils dritte steht in turm_formen.gd.
## Kindknoten von main.gd (`spiel.turm_stufe4`). Gewählt wird beim Kauf (main.werte_turm_auf), gespeichert in
## Karte.turm_stufe4. Nur dort, wo ein Turm eine Verwandlung trägt, ändert sich etwas: Brakk-Mode, Tutorial und alte
## Stufe-4-Türme ohne Wahl laufen wie bisher.
## Anschluss: turmfeuer.tick fragt `uebernimmt` (Türme, die ganz anders feuern), main ruft je Takt `tick`, beim Tod eines
## Gegners `gegner_tot`, beim Fall einer Truppe `rettet`, am Rundenende `runde_ende`. Werte über turm_wert bzw. den Eintrag.
## Grafik nur aus Code (Platzhalter): oben dieser Knoten (Verwandlung, Orbitalsäule, Granaten), am Boden `boden`
## (Kind der Karte, unter den Figuren: Merkmal am Turm, Eisboden, Krater, Eisblöcke, Laserzaun).

const NACHBARN: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]
const GROSSE_ROLLEN := ["belagerung", "schwarm"]   # wie Bosse: Belagerungsturm, Schwarmgeist
# Platzhalter-Farben aus assets/neu/STIL.md (Palette)
const F_EIS := Color("e5e8e7")
const F_EIS_KANTE := Color("869cb4")
const F_EIS_DUNKEL := Color("74b3bb")
const F_KRATER := Color("1b1a28")
const F_KRATER_RAND := Color("464841")
const F_GLUT := Color("e8945a")
const F_WAFFENGLUT := Color("d0503a")
const F_HELL := Color("eed7d1")
const F_SCHILD := Color("70d0da")
const F_STOER := Color("856391")
const F_HEIL := Color("257c4e")

var spiel: Node
var karte: Karte
var effekte: Effekte
var boden: Node2D
var _oben_aktiv := true

var abkling: Dictionary = {}      # Turm -> Sekunden bis zur nächsten Aktion
var orbital_takt: Dictionary = {} # Orbitallanze: Turm -> Sekunden bis zum nächsten Schlag
var granaten: Array = []          # Kratermacher: {"von", "nach", "t", "dauer", "z", "schaden", "r"}
var schlaege: Array = []          # Orbitallanze: {"g", "ort", "t", "z"}
var zaeune2: Dictionary = {}      # Laserzaun mit Doppelstrahl: der zweite Zaun in Gegenrichtung, gleich aufgebaut
var zaeune: Dictionary = {}       # Laserzaun: Turm -> [Anfang, Ende (Weltkoordinaten), Erdwall-Feld]
var zaun: ZaunAusrichten          # Laserzaun ausrichten (scripts/zaun_ausrichten.gd)
var zaun_sorgen: Array[Vector2i] = []   # Türme mit Hinweiszeichen (Bauphase)
var eis: Dictionary = {}          # Gletscher: Zelle -> Turm (Restzeit in karte.hindernis)
var krater: Dictionary = {}       # Kratermacher: Zelle -> true (Restzeit in karte.hindernis)
var kryo_sperre: Dictionary = {}  # Gegner (Instanz-ID) -> Kampfsekunde, ab der ihn der Kryo-Kern wieder einfrieren darf
var stoer_sperre: Dictionary = {} # Störsender: Gegner (Instanz-ID) -> Kampfsekunde, ab der er wieder rückwärtslaufen darf
var orbital_sperre: Dictionary = {}   # Orbitallanze: dasselbe je Ziel
var aufbereitet: Dictionary = {}  # Wiederaufbereiter: Truppe (Instanz-ID) -> Kampfsekunde, ab der sie wieder aufstehen darf
var verwandlung: Array = []       # Freischalt-Moment: {"z", "t"} (echte Sekunden)
var zaehler: Dictionary = {}      # Ereignisse für Tests und Bericht (krater, krater_abgelehnt, eis, orbital, kryo, …)
var spitze_ms := 0.0              # längste Neuberechnung nach einem Hindernis (Wegsuche + alle Gegner neu planen)
const ZAUN_PAKET := 0.25
var _zaun_in := 0.0
var _zaun_zeit := {}   # Laserzaun-Turm -> {Gegner-ID: Sekunden im Strahl, noch nicht abgerechnet}
var _kommando_in := 0.0
var _zeit := 0.0
var _zl_vorher := -1.0
var _zl_bis := 0


func richte_ein(s: Node) -> void:
	spiel = s
	karte = s.karte
	effekte = s.effekte
	boden = Node2D.new()
	boden.draw.connect(_zeichne_boden)
	karte.add_child(boden)
	zaun = ZaunAusrichten.new()
	zaun.richte_ein(self)
	add_child(zaun)


# ---------------------------------------------------------------- Abfragen

## Schlüssel der Verwandlung des Turms auf `z` ("" = keine).
func wahl(z: Vector2i) -> String:
	if int(karte.turm_stufe.get(z, 1)) < 4:
		return ""
	return str(karte.turm_stufe4.get(z, ""))


func eintrag(z: Vector2i) -> Dictionary:
	return Werte.stufe4_eintrag(str(karte.turm_art.get(z, "")), wahl(z))


func _w(z: Vector2i, schluessel: String) -> float:
	return float(karte.turm_wert(z, schluessel, 0.0))   # samt Stufe-2-Wahl und „mit“


## Bosse, Myriaden-Eliten, Belagerungsturm und Schwarmgeist: Deckel und Sonderregeln.
static func gross(g: Gegner) -> bool:
	return g.elite or GROSSE_ROLLEN.has(g.rolle) or g.has_meta("boss")


func _farbe(z: Vector2i) -> Color:
	return Color(Werte.TURMARTEN[str(karte.turm_art.get(z, "geschuetz"))]["farbe"])


func _weite(z: Vector2i, bm: Dictionary = {}) -> float:
	var f := float(karte.turm_wert(z, "reichweite"))
	if not bm.is_empty():
		f = maxf(f + float(bm["reichweite"]), float(bm["weite_min"]))
	return f * Werte.ZELLE


func _zaehle(art: String) -> void:
	zaehler[art] = int(zaehler.get(art, 0)) + 1


func _gueltig(g: Gegner) -> bool:
	return is_instance_valid(g) and not g._tot and not spiel._geschuetzt(g)


func _quelle(z: Vector2i) -> void:
	spiel.schadensquelle = "turm:" + str(karte.turm_art.get(z, "geschuetz"))
	spiel.schuetze = null
	spiel.schadensobjekt = z
	spiel.schuss_herkunft = karte.mitte(z) + Vector2(0, -14)


## Darf auf dieser Stufe-3-Stufe eine Verwandlung gekauft werden (Grenze je Turmart)? "" = ja, sonst der Grund.
func grenze_hindernis(z: Vector2i) -> String:
	if Werte.STUFE_4_JE_ART <= 0:
		return ""
	var art := str(karte.turm_art.get(z, ""))
	var n := 0
	for t: Vector2i in karte.turm_stufe:
		if t != z and int(karte.turm_stufe[t]) >= 4 and str(karte.turm_art.get(t, "")) == art and karte.ausbau.get(t, Karte.FREI) == Karte.TURM:
			n += 1
	if n >= Werte.STUFE_4_JE_ART:
		return tr("Höchstens %d Stufe-4-Türme je Turmart – hier schon erreicht.") % Werte.STUFE_4_JE_ART
	return ""


# ---------------------------------------------------------------- Feuer

## Aus turmfeuer.tick: Türme, die mit ihrer Verwandlung ganz anders feuern, übernimmt dieser Knoten (true).
func uebernimmt(z: Vector2i, delta: float) -> bool:
	match wahl(z):
		"gatling":
			_gatling(z, delta)
		"krater":
			_krater_schuss(z, delta)
		"gletscher":
			_gletscher(z, delta)
		"laserzaun":
			pass   # Dauerstrahl in tick()
		"stoersender":
			_stoersender(z, delta)
		"entzug":
			_entzug(z, delta)
		_:
			return spiel.turm_formen.uebernimmt(z, wahl(z), delta)
	return true


func _takt(z: Vector2i, delta: float) -> float:
	return float(abkling.get(z, 0.0)) - delta * float(spiel.turm_takt(z))


## Gatling-Kranz: auf jeden Gegner in Reichweite und Sicht zugleich.
func _gatling(z: Vector2i, delta: float) -> void:
	var rest := _takt(z, delta)
	if rest <= 0.0:
		var bm: Dictionary = spiel.stufenwerk.turm_mod(z) if spiel.stufenwerk != null else {}
		var von := karte.mitte(z) + Vector2(0, -14)
		var weite := _weite(z, bm)
		var ziele: Array = []
		for g in spiel.gegner:
			if _gueltig(g) and von.distance_to(g.position) <= weite and karte.sicht_von_wall(z, von, g.position):
				ziele.append(g)
		if ziele.is_empty():
			rest = 0.1
		else:
			rest = float(karte.turm_wert(z, "abklingzeit")) * (float(bm["pause"]) if not bm.is_empty() else 1.0)
			var schaden := float(karte.turm_wert(z, "schaden")) * (float(bm["schaden"]) if not bm.is_empty() else 1.0)
			_quelle(z)
			Ton.am_ort(spiel, "minigun", von, "tc-heavy")
			var farbe: Color = bm["farbe"] if not bm.is_empty() else _farbe(z)
			if spiel.turmbilder.has(z):
				(spiel.turmbilder[z] as TurmBild).feuert((ziele[0] as Gegner).position)
			var doppelt := 0
			if int(karte.turm_wert(z, "ziele", 1)) >= 2:   # Doppelschuss: die nächsten Ziele doppelt
				doppelt = int(_w(z, "doppelt_ziele"))
				ziele.sort_custom(func(a: Gegner, b: Gegner) -> bool: return von.distance_squared_to(a.position) < von.distance_squared_to(b.position))
			for i in ziele.size():
				var g: Gegner = ziele[i]
				if not is_instance_valid(g):
					continue
				spiel.schuss(von, g.position, farbe)
				g.nimm_schaden(schaden * (2.0 if i < doppelt else 1.0))
				spiel.turm_pfade.bresche(z, g)
			_zaehle("gatling_treffer")
	abkling[z] = rest


## Kratermacher: Mörser auf die dichteste Gruppe (ohne Sicht, wie der Ladeschuss der MG-Stellung).
func _krater_schuss(z: Vector2i, delta: float) -> void:
	var rest := _takt(z, delta)
	if rest <= 0.0:
		var von := karte.mitte(z) + Vector2(0, -14)
		var r := _w(z, "flaeche") * Werte.ZELLE
		var ziel := _dichteste(von, _weite(z), r)
		if ziel == null:
			rest = 0.25
		else:
			rest = float(karte.turm_wert(z, "abklingzeit"))
			var flug := clampf(von.distance_to(ziel.position) / (Werte.ZELLE * 12.0), 0.5, 1.2)
			granaten.append({"von": von, "nach": ziel.position, "t": 0.0, "dauer": flug, "z": z, "schaden": float(karte.turm_wert(z, "schaden")), "r": r})
			if int(karte.turm_wert(z, "ziele", 1)) >= 2:   # Doppelschuss: zweite Granate auf die nächste Gruppe, sonst hinterher
				var zweit := _dichteste(von, _weite(z), r, ziel.position)
				granaten.append({"von": von, "nach": (zweit if zweit != null else ziel).position, "t": -0.3, "dauer": flug, "z": z,
					"schaden": float(karte.turm_wert(z, "schaden")) * _w(z, "zweite_granate"), "r": r, "zweite": true})
			Ton.am_ort(spiel, "tc-grenade", von)
			if spiel.turmbilder.has(z):
				(spiel.turmbilder[z] as TurmBild).feuert(ziel.position)
	abkling[z] = rest


func _dichteste(von: Vector2, weite: float, radius: float, nicht_um: Vector2 = Vector2.INF) -> Gegner:
	var bestes: Gegner = null
	var meiste := 0
	for g in spiel.gegner:
		if not _gueltig(g) or g._auf_wall or von.distance_to(g.position) > weite or g.position.distance_to(nicht_um) <= radius:
			continue
		var n := 0
		for h in spiel.gegner:
			if is_instance_valid(h) and not h._tot and g.position.distance_to(h.position) <= radius:
				n += 1
		if n > meiste:
			meiste = n
			bestes = g
	return bestes


func _granate_landet(gr: Dictionary) -> void:
	var z: Vector2i = gr["z"]
	var ort: Vector2 = gr["nach"]
	var r := float(gr["r"])
	_quelle(z)
	spiel.schuss_herkunft = Vector2.INF   # Mörser von oben: kein Schildwinkel
	Ton.am_ort(spiel, "hit-boom", ort)
	effekte.welle(ort, r, F_GLUT, "druckring", 0.6)
	effekte.flaeche(ort, r, F_GLUT)
	for g in spiel.gegner.duplicate():
		if _gueltig(g) and not g._auf_wall and g.position.distance_to(ort) <= r:
			if _w(z, "bresche_jeder") > 0.0:
				spiel.turm_pfade.reisse_auf(g)
			g.nimm_schaden(float(gr["schaden"]))
	if gr.has("zweite"):
		_zaehle("krater_zweite")
		return   # die zweite Granate hinterlässt keinen Krater
	_zaehle("krater_schuss")
	if karte.ausbau.get(z, Karte.FREI) != Karte.TURM:
		return
	if _versuche_hindernis(karte.zelle_bei(ort), _w(z, "krater_sek"), false):
		krater[karte.zelle_bei(ort)] = true
		_zaehle("krater")
	else:
		_zaehle("krater_abgelehnt")


## Gletscher: alle paar Sekunden ein Eisblock auf einer Wegzelle kurz vor der Spitze der Gegner.
func _gletscher(z: Vector2i, delta: float) -> void:
	var rest := _takt(z, delta)
	if rest <= 0.0:
		var eigene := 0
		for c: Vector2i in eis:
			if eis[c] == z:
				eigene += 1
		if eigene < int(_w(z, "eis_max")) and eis.size() < int(Werte.TURM_DECKEL["eis_gesamt"]) and _setze_eis(z):
			rest = _w(z, "eis_alle")
		else:
			rest = 1.0   # gleich wieder versuchen (kein Platz, Weg zu, kein Gegner)
	abkling[z] = rest


func _setze_eis(z: Vector2i) -> bool:
	var reich := float(karte.turm_wert(z, "reichweite"))
	var vorn: Array = []
	for g in spiel.gegner:
		if _gueltig(g) and not g._auf_wall and not g.wartet:
			vorn.append(g)
	vorn.sort_custom(func(a: Gegner, b: Gegner) -> bool: return a.rest_weg() < b.rest_weg())
	var geprueft := 0
	var gesehen := {}
	for g: Gegner in vorn:
		for i in range(g._index + 1, mini(g._index + 6, g._weg.size())):
			var c: Vector2i = g._weg[i]
			if gesehen.has(c) or Vector2(c - z).length() > reich or not _feld_passt(c, true):
				continue
			gesehen[c] = true
			geprueft += 1
			if _versuche_hindernis(c, _w(z, "eis_sek"), true):
				eis[c] = z
				_eis_schock(z, c)
				effekte.welle(karte.mitte(c), Werte.ZELLE * 0.7, F_EIS, "frostpuls", 0.6)
				Ton.am_ort(spiel, "frost", karte.mitte(c))
				_zaehle("eis")
				return true
			if geprueft >= 6:
				_zaehle("eis_abgelehnt")
				return false   # höchstens 6 Wegprüfungen je Versuch
	return false


## Gletscher mit Schockfrost: ein wachsender Block friert die Gegner auf den Nachbarfeldern kurz ein.
func _eis_schock(z: Vector2i, c: Vector2i) -> void:
	var sek := _w(z, "eis_schock")
	if sek <= 0.0:
		return
	var getroffen := _um_block(c)
	for g: Gegner in getroffen:
		g.eingefroren = maxf(g.eingefroren, spiel.turm_pfade.stillstand(g, sek))
	if not getroffen.is_empty():
		effekte.schockfrost(karte.mitte(c), Werte.ZELLE * 1.5, getroffen, sek)
		_zaehle("eis_schock")


func _um_block(c: Vector2i) -> Array:
	return spiel.gegner.filter(func(g: Gegner) -> bool:
		return _gueltig(g) and not g._auf_wall and g.position.distance_to(karte.mitte(c)) <= Werte.ZELLE * 1.5)


## Gletscher mit Sprödem Eis oder Frostlähmung: wirkt bis 1 Feld um jeden Block.
func _eis_wirkt() -> void:
	for c: Vector2i in eis:
		var z: Vector2i = eis[c]
		var sproede := _w(z, "eis_sproede") > 0.0
		if not sproede and _w(z, "laehm_tempo") <= 0.0:
			continue
		for g: Gegner in _um_block(c):
			if sproede:
				g.sproede = maxf(g.sproede, 0.6)
			spiel.turm_pfade.frost_dazu(z, g, 0.6)
			_zaehle("eis_wirkt")


## Feld für Krater oder Eisblock: frei von Bauwerken und Gelände, nicht Zone, Basis oder Checkpoint, (Eis) kein Gegner darauf.
func _feld_passt(c: Vector2i, ohne_gegner: bool) -> bool:
	if not karte.in_karte(c) or not karte.ist_frei(c) or karte.hindernis.has(c) or karte.ist_basis(c) or c.x < Werte.ZONE_SPALTEN or karte.checkpoints.has(c):
		return false
	if ohne_gegner:
		for g in spiel.gegner:
			if is_instance_valid(g) and not g._tot and not g._auf_wall and karte.zelle_bei(g.position) == c:
				return false
	return true


## Hindernis setzen, wenn der Weg zum HQ offen bleibt – dieselbe Prüfung wie die Warnung beim Erdwallbau
## (karte.weg_bricht_durch auf dem Weg mit einem Wall auf `c`). Danach einmal Weg und Gegnerpläne neu.
func _versuche_hindernis(c: Vector2i, sek: float, ohne_gegner: bool) -> bool:
	if sek <= 0.0 or not _feld_passt(c, ohne_gegner):
		return false
	var weg := karte.gegner_weg_mit("hund", c, Karte.WALL)
	if weg.is_empty() or karte.weg_bricht_durch(weg, c):
		return false
	karte.hindernis[c] = sek
	_hindernis_neu(c)
	return true


func _hindernis_neu(c: Vector2i) -> void:
	var t0 := Time.get_ticks_usec()
	karte._gewichte_fuer(c)
	karte.aktualisiere_pfad()
	for g in spiel.gegner:
		if is_instance_valid(g) and not g._tot and not g._auf_wall:
			g.plane_neu()
	spitze_ms = maxf(spitze_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	_zaehle("neuberechnung")


## Störsender: alle 9 s laufen die Gegner im Umkreis 2 s rückwärts; Große werden stattdessen gebremst.
func _stoersender(z: Vector2i, delta: float) -> void:
	var rest := _takt(z, delta)
	if rest <= 0.0:
		var m := karte.mitte(z)
		var weite := _weite(z)
		var getroffen := 0
		for g in spiel.gegner:
			if not _gueltig(g) or g._auf_wall or m.distance_to(g.position) > weite:
				continue
			if float(stoer_sperre.get(g.get_instance_id(), -1.0)) > float(spiel._kampf_sek):
				continue   # auch von einem zweiten Störsender nicht gleich wieder
			stoer_sperre[g.get_instance_id()] = float(spiel._kampf_sek) + float(Werte.TURM_DECKEL["stoer_sperre"])
			getroffen += 1
			if _w(z, "stoer_sicht") > 0.0:   # Peilsender: auch aus dem Rauch heraus zu sehen
				if g.markiert <= 0.0:
					g.markier_faktor = 1.0
				g.markiert = maxf(g.markiert, _w(z, "stoer_sek"))
			if gross(g):
				if g.gefroren <= 0.0:
					g.frost_tempo = _w(z, "stoer_bremse")
				else:
					g.frost_tempo = minf(g.frost_tempo, _w(z, "stoer_bremse"))
				g.gefroren = maxf(g.gefroren, _w(z, "stoer_sek"))
			else:
				g.stoeren(_w(z, "stoer_sek"))
		if getroffen > 0:
			rest = _w(z, "stoer_alle")
			Ton.am_ort(spiel, "funkspruch", m, "funk")
			effekte.welle(m, weite, F_STOER, "druckring", 0.9)
			if spiel.turmbilder.has(z):
				(spiel.turmbilder[z] as TurmBild).puls()
			_zaehle("stoer")
		else:
			rest = 0.25
	abkling[z] = rest


## Entzugspuls: nimmt den Gegnern im Umkreis Leben und verteilt es als Schild auf Truppen und Türme im Umkreis.
func _entzug(z: Vector2i, delta: float) -> void:
	var rest := _takt(z, delta)
	if rest <= 0.0:
		rest = float(karte.turm_wert(z, "abklingzeit"))
		var m := karte.mitte(z)
		var weite := _weite(z)
		var summe := 0.0
		_quelle(z)
		spiel.schuss_herkunft = Vector2.INF
		for g in spiel.gegner.duplicate():
			if not _gueltig(g) or m.distance_to(g.position) > weite:
				continue
			var menge := _w(z, "entzug")
			if gross(g):
				menge = minf(menge, g.max_leben * _w(z, "entzug_deckel"))
			var vorher: float = g.leben
			g.nimm_schaden(menge, true)
			var weg: float = vorher - maxf(g.leben, 0.0) if is_instance_valid(g) else menge
			summe += maxf(0.0, minf(weg, menge))
			effekte.linie(g.position, m, F_GLUT)
		if summe > 0.0:
			var ziele: Array = []
			for e in spiel.einheiten:
				if is_instance_valid(e) and not e.in_batterie() and m.distance_to(e.position) <= weite:
					ziele.append(e)
			for t: Vector2i in karte.ausbau:
				if karte.ausbau[t] == Karte.TURM and m.distance_to(karte.mitte(t)) <= weite:
					ziele.append(t)
			var max_schild := _w(z, "schild_max")
			var anteil := summe / maxf(1.0, float(ziele.size()))
			var turm_mal := float(karte.turm_wert(z, "turm_schild_mal", 1.0))   # Instandsetzung
			for ziel in ziele:
				if ziel is Vector2i:
					karte.turm_schild[ziel] = minf(max_schild * turm_mal, float(karte.turm_schild.get(ziel, 0.0)) + anteil * turm_mal)
				else:
					var e: Einheit = ziel
					var mehr: float = spiel.turm_pfade.heilmenge(z, anteil, e.leben / maxf(1.0, e.max_leben))   # Erste Hilfe
					e.entzug_schild = maxf(e.entzug_schild, minf(minf(max_schild, 60.0 - e.puls_schild), e.entzug_schild + mehr))
					(ziel as Einheit).queue_redraw()
			Ton.am_ort(spiel, "heil", m)
			effekte.welle(m, weite, F_SCHILD, "heilaura", 0.7)
			spiel.objekt_zaehle(z, "abgefangen", summe)
			_zaehle("entzug")
		if spiel.turmbilder.has(z):
			(spiel.turmbilder[z] as TurmBild).puls()
	abkling[z] = rest


# ---------------------------------------------------------------- je Takt

## Aus main._physics_process (nur im Kampf), nach turmfeuer.tick.
func tick(delta: float) -> void:
	_granaten_weiter(delta)
	_schlaege_weiter(delta)
	_hindernisse_weiter(delta)
	if karte.turm_stufe4.is_empty():
		return
	_zaun_in -= delta
	if _zaun_in <= 0.0:
		_zaun_in = 0.5
		_zaeune_berechnen()
		_eis_wirkt()
	spiel.turm_formen.tick(delta)
	for z: Vector2i in karte.turm_stufe4:
		if not karte.turm_aktiv(z) or spiel.elitewellen.turm_still(z):
			continue   # lahmgelegt oder EMP
		match wahl(z):
			"orbital":
				_orbital(z, delta)
			"laserzaun":
				_zaun_schaden(z, delta * float(spiel.turm_takt(z)))
			"wiederaufbereiter":
				_instand_sofort(z)


func _granaten_weiter(delta: float) -> void:
	for gr: Dictionary in granaten.duplicate():
		gr["t"] = float(gr["t"]) + delta
		if float(gr["t"]) >= float(gr["dauer"]):
			granaten.erase(gr)
			_granate_landet(gr)


func _hindernisse_weiter(delta: float) -> void:
	for c: Vector2i in karte.hindernis.keys():
		karte.hindernis[c] = float(karte.hindernis[c]) - delta
		if float(karte.hindernis[c]) <= 0.0:
			karte.hindernis.erase(c)
			if eis.has(c):
				effekte.welle(karte.mitte(c), Werte.ZELLE * 0.5, F_EIS_DUNKEL, "staub", 0.4)   # schmilzt
			eis.erase(c)
			krater.erase(c)
			_hindernis_neu(c)


## Orbitallanze: Schlag von oben auf den Gegner mit dem meisten Leben – erst Ansage (Säule), dann Treffer.
func _orbital(z: Vector2i, delta: float) -> void:
	var rest := float(orbital_takt.get(z, _w(z, "orbital_alle"))) - delta * float(spiel.turm_takt(z))
	if rest <= 0.0:
		var ziel: Gegner = null
		for g in spiel.gegner:
			if _gueltig(g) and (ziel == null or g.leben > ziel.leben) and float(orbital_sperre.get(g.get_instance_id(), -1.0)) <= float(spiel._kampf_sek):
				ziel = g
		if ziel == null:
			rest = 0.5
		else:
			rest = _w(z, "orbital_alle")
			orbital_sperre[ziel.get_instance_id()] = float(spiel._kampf_sek) + float(Werte.TURM_DECKEL["orbital_sperre"])
			schlaege.append({"g": ziel, "ort": ziel.position, "t": 0.0, "z": z, "schaden": _w(z, "orbital_schaden")})
			Ton.am_ort(spiel, "saeule", ziel.position, "lanze")
	orbital_takt[z] = rest


func _schlaege_weiter(delta: float) -> void:
	for s: Dictionary in schlaege.duplicate():
		var g: Gegner = s["g"] if is_instance_valid(s["g"]) else null
		if g != null and not g._tot:
			s["ort"] = g.position
		s["t"] = float(s["t"]) + delta
		var z: Vector2i = s["z"]
		var e := Werte.stufe4_eintrag("lanze", "orbital")
		if float(s["t"]) < float(e["orbital_ansage"]):
			continue
		schlaege.erase(s)
		effekte.flaeche(s["ort"], Werte.ZELLE * 0.6, F_WAFFENGLUT)
		effekte.welle(s["ort"], Werte.ZELLE * 0.9, F_GLUT, "druckring", 0.5)
		Ton.am_ort(spiel, "hit-pboom", s["ort"])
		if g == null or g._tot:
			continue
		var schaden: float = float(s["schaden"]) * spiel.turm_pfade.thermo(z, g)
		if gross(g):
			schaden = minf(schaden, g.max_leben * float(e["orbital_deckel"]))
		_quelle(z)
		spiel.schuss_herkunft = Vector2.INF   # von oben
		var kalt: bool = spiel.turm_pfade.thermo(z, g) > 1.0
		g.nimm_schaden(schaden, true)
		if kalt and is_instance_valid(g) and not g._tot:
			spiel.turm_pfade.thermo_verbraucht(g)
		_zaehle("orbital")


## Laserzaun: wohin jeder Turm spannt – das gewählte Ziel (Karte.zaun_ziel), sonst der längste Strahl über den Gegnerweg.
func _zaeune_berechnen() -> void:
	if not karte.turm_stufe4.values().has("laserzaun"):
		zaeune = {}
		zaeune2 = {}
		zaun_sorgen = []
		return
	var weg := zaun.wegfelder()
	var neu := {}
	var neu2 := {}
	for z: Vector2i in karte.turm_stufe4:
		if wahl(z) != "laserzaun":
			continue
		var moeglich := zaun.ziele(z, weg)
		var c := zaun.ziel(z, moeglich)
		if c == Karte.KEINE:
			continue
		neu[z] = _zaun_linie(z, c)
		if int(karte.turm_wert(z, "strahlen", 1)) >= 2:   # Doppelstrahl: in Gegenrichtung, wenn dort ein Erdwall steht
			for d: Vector2i in moeglich:
				if (d - z).sign() == -(c - z).sign():
					neu2[z] = _zaun_linie(z, d)
	zaeune = neu
	zaeune2 = neu2
	zaun_sorgen = zaun.sorgen()


func _zaun_linie(z: Vector2i, c: Vector2i) -> Array:
	var halb := Vector2((c - z).sign()) * Werte.ZELLE * 0.5
	return [karte.mitte(z) + halb, karte.mitte(c) - halb, c]


## Schaden nach der Zeit, die ein Gegner wirklich im Strahl steht. Abgerechnet wird in Paketen von ZAUN_PAKET Sekunden,
## der Rest, sobald er den Strahl verlässt.
func _zaun_schaden(z: Vector2i, sek: float) -> void:
	if not zaeune.has(z):
		_zaun_zeit.erase(z)
		return
	var offen: Dictionary = _zaun_zeit.get_or_add(z, {})
	var linien: Array = [zaeune[z]] + ([zaeune2[z]] if zaeune2.has(z) else [])
	var breite := _w(z, "zaun_breite") * Werte.ZELLE
	var dps := _w(z, "zaun_dps") * (karte._kommando_mal() if karte.kommando_bonus.has(z) else 1.0)
	if linien.size() > 1:
		dps *= _w(z, "zaun_zweiter")
	var kalt_mal := _w(z, "zaun_kalt") if _w(z, "thermo_bremse") > 0.0 else 1.0
	_quelle(z)
	for g in spiel.gegner.duplicate():
		if not _gueltig(g):
			continue
		var id: int = g.get_instance_id()
		var drin: bool = not g._auf_wall and linien.any(func(l: Array) -> bool:
			return Geometry2D.get_closest_point_to_segment(g.position, l[0], l[1]).distance_to(g.position) <= breite)
		var zeit := float(offen.get(id, 0.0)) + (sek if drin else 0.0)
		if zeit > 0.0 and (not drin or zeit >= ZAUN_PAKET):
			offen.erase(id)
			g.nimm_schaden(dps * zeit * (kalt_mal if g.gefroren > 0.0 or g.gebremst > 0.0 or g.eingefroren > 0.0 else 1.0), true)
			_zaehle("zaun_treffer")
		elif zeit > 0.0:
			offen[id] = zeit


## Wiederaufbereiter: lahmgelegte Türme im Umkreis laufen sofort wieder.
func _instand_sofort(z: Vector2i) -> void:
	var weite := float(karte.turm_wert(z, "reichweite"))
	for t: Vector2i in karte.turm_schaden.keys():
		if karte.turm_lahm(t) and Vector2(t - z).length() <= weite:
			karte.turm_schaden.erase(t)
			if _w(z, "neustart_sek") > 0.0:   # Instandsetzung: nach dem Neustart kurz schneller
				spiel.turm_formen.takt_bonus[t] = [float(spiel._kampf_sek) + _w(z, "neustart_sek"), _w(z, "neustart_takt")]
			effekte.funken(karte.mitte(t), 3.0)
			spiel.objekt_zaehle(z, "instand", 1.0)
			karte.queue_redraw()
			_zaehle("instand")


# ---------------------------------------------------------------- Anschlüsse aus main

## Ein Gegner wurde besiegt (main.gegner_besiegt): Kryo-Kern friert die Nachbarn eines gebremsten Gegners ein.
func gegner_tot(g: Gegner) -> void:
	if karte.turm_stufe4.is_empty() or (g.gefroren <= 0.0 and g.eingefroren <= 0.0):
		return
	for z: Vector2i in karte.turm_stufe4:
		if wahl(z) != "kryo" or not karte.turm_aktiv(z) or karte.mitte(z).distance_to(g.position) > _weite(z):
			continue
		var r := _w(z, "kryo_radius") * Werte.ZELLE
		var jetzt := float(spiel._kampf_sek)
		var getroffen: Array = []
		for h in spiel.gegner:
			if h == g or not _gueltig(h) or h._auf_wall or h.position.distance_to(g.position) > r:
				continue
			if float(kryo_sperre.get(h.get_instance_id(), -1.0)) > jetzt:
				continue   # höchstens alle kryo_sperre Sekunden – kein Endlos-Einfrieren
			h.eingefroren = maxf(h.eingefroren, spiel.turm_pfade.stillstand(h, _w(z, "kryo_sek")))
			spiel.turm_pfade.frost_dazu(z, h, _w(z, "kryo_sek") + _w(z, "bremse_sek"))   # Frostlähmung
			kryo_sperre[h.get_instance_id()] = jetzt + _w(z, "kryo_sperre")
			getroffen.append(h)
		if not getroffen.is_empty():
			Ton.am_ort(spiel, "frost", g.position)
			effekte.schockfrost(g.position, r, getroffen, _w(z, "kryo_sek"))
			_zaehle("kryo")
		return


## Eine Truppe fällt (main.lazarett_rettet): der Wiederaufbereiter holt sie sofort zurück (je Truppe mit Sperre).
func rettet(e: Einheit) -> bool:
	if karte.turm_stufe4.is_empty():
		return false
	var jetzt := float(spiel._kampf_sek)
	if float(aufbereitet.get(e.get_instance_id(), -1.0)) > jetzt:
		return false
	for z: Vector2i in karte.turm_stufe4:
		if wahl(z) != "wiederaufbereiter" or not karte.turm_aktiv(z) or karte.mitte(z).distance_to(e.position) > _weite(z):
			continue
		aufbereitet[e.get_instance_id()] = jetzt + _w(z, "auf_sperre")
		e.leben = e.max_leben * _w(z, "auf_leben")
		e.schutz_geben()
		spiel.turm_pfade.schutzpuls(z, e, _w(z, "schild_puls"))   # Schutzpuls: steht mit Schild auf
		effekte.aufstehen(e.position, _farbe(z))
		Ton.am_ort(spiel, "medkit", e.position, "heil")
		spiel.objekt_zaehle(z, "gerettet", 1.0)
		spiel.erfolg("feldlazarett")
		_zaehle("aufgestanden")
		return true
	return false


## Rundenende (zurück in die Bauphase) und neuer Stand: Krater und Eis weg, Schilde verfallen.
func runde_ende() -> void:
	granaten.clear()
	schlaege.clear()
	abkling.clear()
	orbital_takt.clear()
	kryo_sperre.clear()
	stoer_sperre.clear()
	orbital_sperre.clear()
	_zaun_zeit.clear()
	aufbereitet.clear()
	karte.turm_schild.clear()
	spiel.turm_formen.runde_ende()
	if not karte.hindernis.is_empty():
		var alte: Array = karte.hindernis.keys()
		karte.hindernis.clear()
		for c: Vector2i in alte:
			karte._gewichte_fuer(c)
		karte.aktualisiere_pfad()
	eis.clear()
	krater.clear()


## Kauf einer Verwandlung (main.werte_turm_auf): Animation, kurze Zeitlupe, Banner, Klang.
func freischalten(z: Vector2i) -> void:
	var e := eintrag(z)
	verwandlung.append({"z": z, "t": 0.0})
	if wahl(z) == "laserzaun":
		_zaeune_berechnen()
		if not zaeune.has(z):
			spiel.melde(zaun.fehlt_text(), 6.0)
		if DisplayServer.get_name() != "headless" and not spiel.ohne_spuren:
			zaun.beginne(z)   # gleich nach dem Kauf ausrichten; Abbrechen lässt die Automatik stehen
	Ton.am_ort(spiel, "ringwechsel", karte.mitte(z), "modus_frei")
	if spiel._einblendung != null:
		spiel._einblendung.banner(tr(str(e.get("name", ""))).to_upper(), tr("Stufe 4 – %s") % tr(str(Werte.TURMARTEN[karte.turm_art[z]]["name"])), _farbe(z))
	_zeitlupe()


func _zeitlupe() -> void:
	if DisplayServer.get_name() == "headless" or spiel.ohne_spuren:
		return   # nicht im Labor und nicht ohne Bild
	if _zl_vorher < 0.0:
		_zl_vorher = Engine.time_scale
		Engine.time_scale = _zl_vorher * Werte.STUFE_4_ZEITLUPE_TEMPO
		Ton.spiele(spiel, "zeitlupe", -6.0)
	_zl_bis = Time.get_ticks_msec() + int(Werte.STUFE_4_ZEITLUPE_SEK * 1000.0)


func _process(delta: float) -> void:
	var echt := delta / maxf(Engine.time_scale, 0.01)
	_zeit += echt
	if _zl_vorher >= 0.0 and Time.get_ticks_msec() >= _zl_bis:
		if is_equal_approx(Engine.time_scale, _zl_vorher * Werte.STUFE_4_ZEITLUPE_TEMPO):
			Engine.time_scale = _zl_vorher   # nur zurück, wenn niemand das Tempo inzwischen umgestellt hat
		_zl_vorher = -1.0
	for v: Dictionary in verwandlung.duplicate():
		v["t"] = float(v["t"]) + echt
		if float(v["t"]) >= Werte.STUFE_4_ANIM_SEK:
			verwandlung.erase(v)
	_kommando_in -= echt
	if _kommando_in <= 0.0:
		_kommando_in = 0.2
		_kommando_pflegen()
		_zaeune_berechnen()   # auch in der Bauphase: man sieht sofort, ob er spannt
	# Obere Ebene nur neu zeichnen, solange Verwandlung, Granate oder Orbitalschlag läuft (und einmal danach zum Leeren)
	var aktiv := not verwandlung.is_empty() or not granaten.is_empty() or not schlaege.is_empty() or not zaun_sorgen.is_empty() or zaun.an()
	if aktiv or _oben_aktiv:
		queue_redraw()
	_oben_aktiv = aktiv
	if not karte.turm_stufe4.is_empty() or not karte.hindernis.is_empty():
		boden.queue_redraw()


## Kommandozentrale: welche Türme gerade eine Stufe höher zählen (karte.turm_wert liest karte.kommando_bonus).
func _kommando_pflegen() -> void:
	var neu := {}
	for z: Vector2i in karte.turm_stufe4:
		if wahl(z) != "kommando" or not karte.turm_aktiv(z):
			continue
		var reich := float(karte.turm_wert(z, "reichweite"))
		for t: Vector2i in karte.turm_art:
			if t != z and karte.ausbau.get(t, Karte.FREI) == Karte.TURM and Vector2(t - z).length() <= reich:
				neu[t] = true
	if neu != karte.kommando_bonus:
		karte.kommando_bonus = neu


# ---------------------------------------------------------------- Zeichnen

func _draw() -> void:
	zaun.zeichne_oben(self, zaun_sorgen, _zeit)
	for v: Dictionary in verwandlung:
		_zeichne_verwandlung(v["z"], float(v["t"]) / Werte.STUFE_4_ANIM_SEK)
	for gr: Dictionary in granaten:
		var k := float(gr["t"]) / float(gr["dauer"])
		if k <= 0.0:
			continue   # die zweite Granate kommt kurz danach
		var p: Vector2 = (gr["von"] as Vector2).lerp(gr["nach"], k) + Vector2(0, -sin(k * PI) * Werte.ZELLE * 2.5)
		draw_circle(p, 5.0, F_KRATER_RAND)
		draw_circle(p, 3.0, F_GLUT)
	var ansage := float(Werte.stufe4_eintrag("lanze", "orbital")["orbital_ansage"])
	for s: Dictionary in schlaege:
		var o: Vector2 = s["ort"]
		var k := clampf(float(s["t"]) / ansage, 0.0, 1.0)
		var flacker := 0.6 + 0.4 * sin(_zeit * 40.0)
		var b := 3.0 + 9.0 * k
		draw_rect(Rect2(o.x - b * 0.5, o.y - 900.0, b, 900.0), Color(F_WAFFENGLUT, 0.35 * flacker + 0.3 * k))
		draw_rect(Rect2(o.x - b * 0.2, o.y - 900.0, b * 0.4, 900.0), Color(F_HELL, 0.5 * k))
		draw_arc(o, Werte.ZELLE * (0.9 - 0.5 * k), 0.0, TAU, 24, Color(F_GLUT, 0.8), 2.0)


func _zeichne_verwandlung(z: Vector2i, k: float) -> void:
	var m := karte.mitte(z) + Vector2(0, -10)
	var f := _farbe(z)
	var auf := sin(clampf(k, 0.0, 1.0) * PI)
	draw_circle(m, Werte.ZELLE * (0.4 + 0.5 * auf), Color(f, 0.25 * auf))
	draw_arc(m, Werte.ZELLE * (0.3 + 1.4 * k), 0.0, TAU, 32, Color(f, 1.0 - k), 3.0)
	draw_arc(m, Werte.ZELLE * (0.2 + 0.9 * k), 0.0, TAU, 32, Color(F_HELL, (1.0 - k) * 0.8), 2.0)
	for i in 14:   # Funken steigen in der Turmfarbe auf
		var w := TAU * i / 14.0 + k * 2.0
		var r := Werte.ZELLE * (0.3 + 0.8 * k)
		var p := m + Vector2(cos(w), sin(w) * 0.5) * r + Vector2(0, -Werte.ZELLE * 1.2 * k)
		draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(f if i % 2 == 0 else F_HELL, 1.0 - k))


## Bodenebene (Kind der Karte – Koordinaten ohne karte.position).
func _zeichne_boden() -> void:
	var o := karte.position
	var puls := 0.5 + 0.5 * sin(_zeit * 3.0)
	for z: Vector2i in karte.turm_stufe4:
		var w := wahl(z)
		if w == "" or karte.ausbau.get(z, Karte.FREI) != Karte.TURM:
			continue
		var m := karte.mitte(z) - o
		var f := _farbe(z)
		var gewaehlt := karte.auswahl == z
		if w == "kryo":
			var r := _weite(z)
			boden.draw_circle(m, r, Color(F_EIS, 0.10 + (0.06 if gewaehlt else 0.0)))
			for i in 18:   # Eiskristalle am Rand des vereisten Bodens
				var a := TAU * i / 18.0
				var p := m + Vector2(cos(a), sin(a)) * r * (0.55 + 0.4 * float((i * 7) % 5) / 4.0)
				boden.draw_line(p - Vector2(3, 0), p + Vector2(3, 0), Color(F_EIS_KANTE, 0.6), 1.0)
				boden.draw_line(p - Vector2(0, 3), p + Vector2(0, 3), Color(F_EIS_KANTE, 0.6), 1.0)
		# dauerhaftes Merkmal: doppelter Ring in der Turmfarbe, sanft pulsierend
		boden.draw_arc(m, Werte.ZELLE * (0.62 + 0.04 * puls), 0.0, TAU, 28, Color(f, 0.55 + 0.35 * puls), 2.0)
		boden.draw_arc(m, Werte.ZELLE * 0.74, 0.0, TAU, 28, Color(F_HELL, 0.25), 1.0)
		for i in 4:
			var a := _zeit * 0.8 + TAU * i / 4.0
			boden.draw_rect(Rect2(m + Vector2(cos(a), sin(a)) * Werte.ZELLE * 0.68 - Vector2(2, 2), Vector2(4, 4)), f)
		if gewaehlt and w == "kommando":
			for t: Vector2i in karte.kommando_bonus:
				var p := karte.mitte(t) - o + Vector2(0, -Werte.ZELLE * 0.55)
				boden.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 3), p + Vector2(0, -3), p + Vector2(6, 3)]), Color(f, 0.9))
	zaun.zeichne_boden(boden, _zeit)
	for c: Vector2i in karte.hindernis:
		var m := karte.mitte(c) - o
		var h := Werte.ZELLE * 0.42
		var rest := clampf(float(karte.hindernis[c]) / 2.0, 0.0, 1.0)   # die letzten 2 s blasser
		if eis.has(c):
			boden.draw_rect(Rect2(m - Vector2(h, h), Vector2(h, h) * 2.0), Color(F_EIS, 0.55 + 0.4 * rest))
			boden.draw_rect(Rect2(m - Vector2(h, h), Vector2(h, h) * 2.0), Color(F_EIS_KANTE, 0.9), false, 2.0)
			boden.draw_line(m + Vector2(-h * 0.6, -h * 0.2), m + Vector2(h * 0.1, -h * 0.7), Color(Color.WHITE, 0.8), 2.0)
		else:
			boden.draw_circle(m, h * 1.05, Color(F_KRATER_RAND, 0.6 + 0.3 * rest))
			boden.draw_circle(m, h * 0.75, Color(F_KRATER, 0.7 + 0.3 * rest))
			boden.draw_arc(m, h * 0.75, PI * 1.1, PI * 1.9, 10, Color(F_GLUT, 0.5 * rest), 2.0)
