class_name Turmfeuer
extends Node
## Feuer der Türme (27.11., Knoten-Umbau Schritt 3 – vorher in main.gd): Geschütz, Lanze, Frost, Funk (Optik), Heilturm,
## Truppenturm mit Werkschutz, Magnete, Batterien und PliPlop 3cK. Regeln unverändert. Kindknoten von main.gd (`spiel.turmfeuer`),
## main ruft je Takt `tick`, `magnete`, `batterien`. Karte, Effekte, Figuren, Gegner- und Einheitenlisten sind dieselben
## Objekte wie in main (werden dort nie neu zugewiesen); Schadensquelle/Schütze/Herkunft bleiben in main, weil
## Einheiten, Gegner und Schadensliste sie lesen.

const KAMPF := 1   # wie main.gd Phase.KAMPF

var spiel: Node
var karte: Karte
var effekte: Effekte
var figuren: Node2D
var turmbilder: Dictionary
var gegner: Array[Gegner]
var einheiten: Array[Einheit]
var fabriken: Dictionary

var abkling: Dictionary = {}     # Turm-Zelle -> Sekunden bis zum nächsten Schuss (auch PliPlop und Magnete)
var funk_welle: Dictionary = {}  # Funkturm -> Sekunden bis zur nächsten Funkwelle (nur Optik)
var schock_takt: Dictionary = {} # Frost mit Schockfrost: Turm-Zelle -> Sekunden bis zum nächsten Einfrieren
var nachschuss: Dictionary = {}  # Lanze mit Doppelstrahl: Turm-Zelle -> [Sekunden, Strahlende]


func richte_ein(s: Node) -> void:
	spiel = s
	karte = s.karte
	effekte = s.effekte
	figuren = s.figuren
	turmbilder = s.turmbilder
	gegner = s.gegner
	einheiten = s.einheiten
	fabriken = s.fabriken
	karussell = Karussell.new()
	karussell.richte_ein(self)
	s.add_child(karussell)


var werkschutz: Dictionary = {}   # Turm-Zelle -> {"timer", "einheiten" (draußen), "drin", "ruhe", "schuss"}

func _truppenturm_ziel(z: Vector2i) -> Vector2i:
	var weit := float(karte.turm_wert(z, "ausfall_felder", 4.0))
	var bestes := Karte.KEINE
	var beste := INF
	for i in karte.checkpoints.size():
		var c: Vector2i = karte.checkpoints[i]
		var d := Vector2(c - z).length()
		if d > weit or d >= beste:
			continue
		var bedroht: bool = karte.cp_feind[i]
		if not bedroht:
			for g in gegner:
				if is_instance_valid(g) and karte.zelle_bei(g.position) == c:
					bedroht = true
					break
		if bedroht:
			beste = d
			bestes = c
	return bestes


func _truppenturm(z: Vector2i, delta: float) -> void:
	var neu_w := not werkschutz.has(z)
	var w: Dictionary = werkschutz.get(z, {"timer": 0.0, "einheiten": [], "drin": 0, "ruhe": 0.0, "schuss": 0.0})
	if not w.has("drin"):
		w["drin"] = 0
		w["ruhe"] = 0.0
		w["schuss"] = 0.0
	var liste: Array = (w["einheiten"] as Array).filter(func(e: Variant) -> bool: return is_instance_valid(e) and not (e as Node).is_queued_for_deletion() and (e as Einheit).leben > 0.0)
	w["einheiten"] = liste
	werkschutz[z] = w
	var hoechst := int(karte.turm_wert(z, "werkschutz", 2))
	if neu_w:
		w["drin"] = hoechst   # frisch gebaut: voll besetzt
	var drin := mini(int(w["drin"]), hoechst)
	# Nachschub: Gefallene kommen im Turm nach
	if drin + liste.size() >= hoechst:
		w["timer"] = 0.0
	else:
		w["timer"] = float(w["timer"]) + delta * float(karte.turm_wert(z, "nachschub", 1.0))
		if float(w["timer"]) >= Werte.PRODUKTION_SEK:
			w["timer"] = 0.0
			drin += 1
			effekte.flaeche(karte.mitte(z), Werte.ZELLE * 0.5, Color(Werte.TURMARTEN["truppen"]["farbe"]))
	var stufe := 2 if int(karte.turm_stufe.get(z, 1)) >= 2 else 0   # Truppenstufe 2 = Wertepaket
	# Ausfall oder Rückweg
	var cp := _truppenturm_ziel(z)
	if cp != Karte.KEINE:
		w["ruhe"] = 0.0
		var raus := karte.freier_nachbar(z)
		while drin > 0 and raus != Karte.KEINE:
			drin -= 1
			var e := Einheit.new()
			e.wach_turm = z
			e.wach_ziel = cp
			figuren.add_child(e)
			e.start(spiel, karte, "technogunner", z, stufe, "")
			e._schutz_rest = 0.0   # rückt nur aus dem Turm aus, ist nicht frisch produziert
			e.daten["name"] = "Werkschutz"   # sprache: fest (Kennung in den Einheitendaten, wie in truppenturm.gd)
			e.max_leben *= float(karte.turm_wert(z, "leben_mal", 1.0))
			e.leben = e.max_leben
			e.position = karte.mitte(raus)
			e._punkte.clear()
			effekte.flaeche(e.position, Werte.ZELLE * 0.5, Color(Werte.TURMARTEN["truppen"]["farbe"]))
			einheiten.append(e)
			liste.append(e)
		for e: Einheit in liste:
			e.wach_ziel = cp
			e.wach_heim = false
	elif not liste.is_empty():
		w["ruhe"] = float(w["ruhe"]) + delta
		if float(w["ruhe"]) >= float(karte.turm_wert(z, "ausfall_ruhe", 3.0)):
			var heim := karte.freier_nachbar(z)
			for e: Einheit in liste.duplicate():
				e.wach_heim = true
				e.wach_ziel = heim
				var da := karte.zelle_bei(e.position)
				if heim == Karte.KEINE or da == heim or Vector2(da - z).length() <= 1.5 or float(w["ruhe"]) > 20.0:
					liste.erase(e)
					einheiten.erase(e)
					e.queue_free()
					drin = mini(hoechst, drin + 1)
	w["drin"] = drin
	karte.werkschutz_zahl[z] = drin
	# Die Besatzung schießt aus dem Turm
	if drin <= 0:
		return
	var rest := float(w["schuss"]) - delta * float(spiel.turm_takt(z))
	if rest > 0.0:
		w["schuss"] = rest
		return
	var d: Dictionary = Werte.einheit_daten("technogunner", stufe, "")
	var von := karte.mitte(z) + Vector2(0, -14)
	var weite := float(karte.turm_wert(z, "reichweite")) * Werte.ZELLE
	spiel.schadensquelle = "turm:truppen"
	spiel.schuetze = null
	spiel.schadensobjekt = z
	spiel.schuss_herkunft = von
	var ziel: Gegner = spiel.gegner_in_reichweite(von, weite, false, z)
	if ziel == null:
		w["schuss"] = 0.0
		return
	if turmbilder.has(z):
		(turmbilder[z] as TurmBild).feuert(ziel.position)
	Ton.am_ort(spiel, "turm_geschuetz", von, "tc-heavy")   # neuer Geschützklang
	spiel.schuss(von, ziel.position, Color(Werte.TURMARTEN["truppen"]["farbe"]))
	ziel.nimm_schaden(float(d["schaden"]))
	w["schuss"] = float(d["abklingzeit"]) / float(drin * maxi(1, (d.get("schuss_bilder", [0]) as Array).size()))   # jeder Mann schießt für sich: mehr Besatzung = dichteres Feuer


func tick(delta: float) -> void:
	_neustarts(delta)
	for z: Vector2i in karte.ausbau:
		if not karte.turm_aktiv(z) or spiel.elitewellen.turm_still(z):
			continue   # kein Turm, lahmgelegt oder ohne Stützen; 9.12. (E3): EMP
		if spiel.turm_stufe4 != null and spiel.turm_stufe4.uebernimmt(z, delta):
			continue   # Stufe-4-Verwandlung, die ganz anders feuert (turm_stufe4.gd)
		var art_name: String = karte.turm_art.get(z, "geschuetz")
		if art_name == "funk":
			# schießt nicht selbst (siehe funk_faktor in main.gd) – sendet nur sichtbar Funkwellen
			var fw: float = funk_welle.get(z, 0.0) - delta
			if fw <= 0.0:
				fw = Werte.FUNK_PULS_SEK   # seltener und leiser als vorher (0,9 s)
				Ton.am_ort(spiel, "funk", karte.mitte(z))
				# neue Grafik violetter Pixelring, der die Stellungen im Umkreis aufleuchten lässt
				var reich := float(karte.turm_wert(z, "reichweite"))
				var stellungen: Array = []
				if Werte.grafik_neu:
					for s: Vector2i in karte.ausbau:
						if karte.ausbau[s] == Karte.STELLUNG and Vector2(s - z).length() <= reich:
							stellungen.append(karte.mitte(s))
				var wahl: String = karte.turm_faehigkeit.get(z, "")
				effekte.funkpuls(karte.mitte(z), reich * Werte.ZELLE, Color(Werte.TURMARTEN["funk"]["farbe"]), stellungen, wahl == "peilsender", wahl == "verstaerker")
			funk_welle[z] = fw
			continue
		if art_name == "heil":
			_heilturm(z, delta)
			continue
		if art_name == "truppen":
			if spiel.truppenturm != null and spiel.truppenturm.an():
				continue   # Normalmodus – truppenturm.gd (Läufe, Werkstatt-Pilot, Wandelturm)
			_truppenturm(z, delta)   # Besatzung schießt aus dem Turm, Ausfall nur zum Checkpoint
			continue
		if art_name == "pliplop":
			_pliplop_turm(z, delta)   # PliPlop 3cK (Irrtürmer)
			continue
		var art: Dictionary = Werte.TURMARTEN[art_name]
		spiel.schadensquelle = "turm:" + art_name
		spiel.schuetze = null
		spiel.schadensobjekt = z
		# Besatzung – ihre Truppenart, Stufe-2-Karte und ihr Grundpaket gehen auf den Turm über
		var bm: Dictionary = spiel.stufenwerk.turm_mod(z) if spiel.stufenwerk != null else {}
		var weite_felder := float(karte.turm_wert(z, "reichweite"))
		if not bm.is_empty():
			weite_felder = maxf(weite_felder + float(bm["reichweite"]), float(bm["weite_min"]))
		var weite: float = weite_felder * Werte.ZELLE
		if spiel.order24 != null:
			weite += spiel.order24.turm_bonus() * Werte.ZELLE   # Befehl 24 – Brakk auf den Erdwällen wird weiter beschossen
		var farbe := Color(art["farbe"])
		var von := karte.mitte(z) + Vector2(0, -14)
		spiel.schuss_herkunft = von
		var schaden := float(karte.turm_wert(z, "schaden"))
		var breite := float(karte.turm_wert(z, "breite", 0.0)) * Werte.ZELLE
		if not bm.is_empty():
			schaden *= float(bm["schaden"])
			if float(bm["breite"]) > 0.0:
				breite = maxf(float(bm["breite"]), float(karte.turm_wert(z, "breite", 0.0)) + 0.2 if karte.turm_wahl2.get(z, "") == "breit" else 0.0) * Werte.ZELLE   # Breitstrahl und Plasmawerfer zusammen
		# Lanze mit Doppelstrahl: der zweite Strahl folgt kurz nach dem ersten auf derselben Linie
		if nachschuss.has(z):
			var n: Array = nachschuss[z]
			n[0] = float(n[0]) - delta
			if float(n[0]) <= 0.0:
				nachschuss.erase(z)
				Ton.am_ort(spiel, "lanze", von)
				if not bm.is_empty():
					spiel.stufenwerk.beginne_turm(z, bm, false)
				_lanzenstrahl(von, n[1], farbe, breite, schaden, z, 1)
				if not bm.is_empty():
					spiel.stufenwerk.beende()
				if n.size() > 2 and int(n[2]) > 1:
					nachschuss[z] = [0.35, n[1], int(n[2]) - 1]   # Doppelstrahl und Rhythmus zugleich
				if turmbilder.has(z): (turmbilder[z] as TurmBild).puls()
		# Frost mit Schockfrost: eigener Takt, friert alle Gegner im Umkreis kurz ganz ein
		var schock := float(karte.turm_wert(z, "schock_alle", 0.0))
		if schock > 0.0:
			var t: float = float(schock_takt.get(z, schock)) - delta
			if t <= 0.0:
				var getroffen: Array = []
				for g in gegner:
					if is_instance_valid(g) and not spiel._geschuetzt(g) and von.distance_to(g.position) <= weite and karte.sicht_von_wall(z, von, g.position):
						g.eingefroren = maxf(g.eingefroren, spiel.turm_pfade.stillstand(g, float(karte.turm_wert(z, "schock_sek"))))
						getroffen.append(g)
				if not getroffen.is_empty():
					Ton.am_ort(spiel, "frost", von)
					effekte.schockfrost(karte.mitte(z), weite, getroffen, float(karte.turm_wert(z, "schock_sek")))   # Blitz + Eisplatten
					if turmbilder.has(z): (turmbilder[z] as TurmBild).puls()   # Pulsbilder des Turms
					t = schock
				else:
					t = 0.25
			schock_takt[z] = t
		var rest: float = abkling.get(z, 0.0) - delta * float(spiel.turm_takt(z))   # Überladen (Irrtürmer)
		if rest <= 0.0:
			var durch: bool = karte.turm_wert(z, "durch_waelle", false)
			var ziel: Gegner = spiel.held_aura.turm_ziel(z, von, weite)   # „Turmflüsterer“ des Helden Irrtürmer
			if ziel == null:
				ziel = spiel.gegner_in_reichweite(von, weite, false, Karte.KEINE if durch else z)   # Türme folgen derselben Sichtregel wie Stellungen
			# Stufen v2: Feuerleitung bzw. Späher für den Turm – der Turm übernimmt das Ziel seines Partners
			var v2 := Werte.stufen_aktiv()
			var fern: Gegner = null          # Ziel außerhalb der eigenen Reichweite oder Sicht (der Späher sieht es)
			var strahl_weite := weite
			if v2:
				var geliehen: Dictionary = spiel.stufenwerk.turm_ziel(z, von, weite)
				if not geliehen.is_empty():
					ziel = geliehen["g"]
					strahl_weite = maxf(float(geliehen["weite"]), von.distance_to(ziel.position) + Werte.ZELLE * 0.5)
					if bool(geliehen["fern"]):
						fern = ziel
						spiel.stufenwerk._zaehle("spaeher_turm_fern")
			if ziel != null:
				var ziel_ort := ziel.position
				rest = float(karte.turm_wert(z, "abklingzeit"))
				var an := {"stun": false, "doppelt": false}   # Angriff des besetzten Turms (Späher, Rhythmus)
				if not bm.is_empty():
					rest *= float(bm["pause"])
					an = spiel.stufenwerk.turm_angriff(z, bm)
					spiel.stufenwerk.turm_ziele[z] = ziel
				match art_name:
					"frost":
						# Frostpuls: alle Gegner in Reichweite und Sicht werden verlangsamt
						Ton.am_ort(spiel, "frost", von)
						effekte.welle(karte.mitte(z), weite, farbe, "frostpuls", 0.8)   # Ring aus Eispixeln (klassisch wie bisher)
						if turmbilder.has(z): (turmbilder[z] as TurmBild).puls()   # Pulsbilder des Turms
						var sproede := float(karte.turm_wert(z, "sproede", 0.0))
						for g in gegner.duplicate():
							if is_instance_valid(g) and not spiel._geschuetzt(g) and ((von.distance_to(g.position) <= weite and karte.sicht_von_wall(z, von, g.position)) or (fern != null and g == fern)):
								var sek := float(karte.turm_wert(z, "bremse_sek"))
								var bt := float(karte.turm_wert(z, "bremse_tempo"))   # Stufe 2 bremst stärker
								if not bm.is_empty():
									# Besatzung im Frostturm – Bremsdauer (Grundpaket, Überladung, Rhythmus), Bremse und Kartenwirkung
									sek *= float(bm["bremse_sek"]) * (Werte.BESATZUNG_RHYTHMUS_FROST_SEK if bool(an["doppelt"]) else 1.0)
									if float(bm["bremse_tempo"]) >= 0.0:
										bt = float(bm["bremse_tempo"])
									bt = spiel.stufenwerk.puls_wirkung(z, bm, g, bt, bool(an["stun"]))
								if g.gefroren <= 0.0:
									spiel.objekt_zaehle(z, "gebremst", 1.0)
									g.frost_tempo = bt
								else:
									g.frost_tempo = minf(g.frost_tempo, bt)
								g.gefroren = maxf(g.gefroren, sek)
								if sproede > 0.0:
									g.sproede = maxf(g.sproede, sek)
								spiel.turm_pfade.frost_dazu(z, g, sek)   # Frostlähmung
								if schaden > 0.0:
									g.nimm_schaden(schaden)
								if not bm.is_empty() and float(bm["frostbrand"]) > 0.0 and is_instance_valid(g) and not g._tot:
									# Plasmawerfer im Frostturm – Frostbrand
									spiel.stufenwerk.beginne_turm(z, bm, false)
									g.nimm_schaden(float(bm["frostbrand"]))
									spiel.stufenwerk.beende()
									spiel.stufenwerk._zaehle("frostbrand")
						if v2:
							spiel.stufenwerk.turm_treffer(z, "frost", ziel_ort, schaden)
					"lanze" when spiel.brakk_geschosse != null and spiel.brakk_geschosse.ist_brakk(ziel):
						# erst Aufglühen, dann der Strahl auf Brakks Stelle von davor
						spiel.brakk_geschosse.turm(z, von, "lanze", schaden, weite, float(karte.turm_wert(z, "breite")) * Werte.ZELLE, int(karte.turm_wert(z, "strahlen", 1)), spiel.schadensquelle)
					"lanze":
						Ton.am_ort(spiel, "lanze", von, "tc-arc")
						# Strahl in gerader Linie bis zum Ende der Reichweite: trifft alles in der Linie (auch hinter Wällen)
						var ende := von + (ziel.position - von).normalized() * strahl_weite
						var mal := 1.0
						if not bm.is_empty():
							if str(bm["wahl2"]) == "sperrfeuer":
								mal = spiel.stufenwerk.lanze_sperrfeuer(z, ziel)   # dasselbe Hauptziel erneut getroffen
							spiel.stufenwerk.beginne_turm(z, bm, bool(an["stun"]))
						_lanzenstrahl(von, ende, farbe, breite, schaden * mal, z, 0)
						if not bm.is_empty():
							spiel.stufenwerk.beende()
						if turmbilder.has(z): (turmbilder[z] as TurmBild).puls()
						if v2:
							spiel.stufenwerk.lanzen_linie(z, von, ende, schaden)
						var weitere := (1 if int(karte.turm_wert(z, "strahlen", 1)) >= 2 else 0) + (1 if bool(an["doppelt"]) else 0)
						if weitere > 0:
							nachschuss[z] = [0.35, ende, weitere]
					_ when spiel.brakk_geschosse != null and spiel.brakk_geschosse.ist_brakk(ziel):
						spiel.brakk_geschosse.turm(z, von, art_name, schaden, weite, Werte.BRAKK_TURM_BREITE * Werte.ZELLE, 1, spiel.schadensquelle)
					_:
						Ton.am_ort(spiel, "turm_geschuetz", von, "tc-heavy")   # neuer Geschützklang
						var schussfarbe: Color = bm["farbe"] if not bm.is_empty() else farbe   # in der Farbe der Besatzung
						_turm_schuss(z, von, ziel.position, schussfarbe)
						if not bm.is_empty():
							spiel.stufenwerk.beginne_turm(z, bm, bool(an["stun"]))
						ziel.nimm_schaden(schaden)
						spiel.turm_pfade.bresche(z, ziel)
						_streifen(z, bm, ziel_ort, schaden, ziel)
						if spiel.ego != null and spiel.ego.kit != null and is_instance_valid(ziel):
							spiel.ego.kit.turm_treffer(z, ziel, schaden)   # Irrtürmer – Turm-Verbund am PliPlop
						if bool(an["doppelt"]):
							# Rhythmus – der zweite Schuss folgt sofort (aufs nächste Ziel, wenn das erste gefallen ist)
							var noch: Gegner = ziel if is_instance_valid(ziel) and not ziel._tot else spiel.gegner_in_reichweite(von, weite, false, z)
							if noch != null:
								var noch_ort := noch.position
								_turm_schuss(z, von, noch.position, schussfarbe, false)
								noch.nimm_schaden(schaden)
								spiel.turm_pfade.bresche(z, noch)
								_streifen(z, bm, noch_ort, schaden, noch)
						if not bm.is_empty():
							spiel.stufenwerk.beende()
						if v2:
							spiel.stufenwerk.turm_treffer(z, art_name, ziel_ort, schaden)
						if int(karte.turm_wert(z, "ziele", 1)) >= 2:
							# Doppelschuss: der nächste andere Gegner in Reichweite und Sicht
							var zweit: Gegner = null
							var nah := INF
							for g in gegner:
								if is_instance_valid(g) and g != ziel and not spiel._geschuetzt(g) and von.distance_to(g.position) <= weite and von.distance_to(g.position) < nah and karte.sicht_von_wall(z, von, g.position):
									zweit = g
									nah = von.distance_to(g.position)
							if zweit != null:
								var zweit_ort := zweit.position
								_turm_schuss(z, von, zweit.position, bm["farbe"] if not bm.is_empty() else farbe, false)
								if not bm.is_empty():
									spiel.stufenwerk.beginne_turm(z, bm, false)
								zweit.nimm_schaden(schaden)
								spiel.turm_pfade.bresche(z, zweit)
								_streifen(z, bm, zweit_ort, schaden, zweit)
								if not bm.is_empty():
									spiel.stufenwerk.beende()
								if v2:
									spiel.stufenwerk.turm_treffer(z, art_name, zweit_ort, schaden)
		abkling[z] = rest


## Gefechtsturm (16.11.): dreht sich zum Ziel, das Leuchtgeschoss startet an der Mündung (mit Höhe) und schlägt mit
## einem kleinen Treffer am Ziel ein. Ohne Turmbild (klassische Grafik) wie bisher als Linie.
func _turm_schuss(z: Vector2i, von: Vector2, nach: Vector2, farbe: Color, drehen: bool = true) -> void:
	if not turmbilder.has(z) or not Werte.grafik_neu:
		spiel.schuss(von, nach, farbe)
		return
	var tb := turmbilder[z] as TurmBild
	if drehen:
		tb.feuert(nach)
	var m: Array = tb.muendung()
	var stufe := int(karte.turm_stufe.get(z, 1))
	effekte.leuchtschuss(m[0], m[1], nach, 14.0, farbe, 0.09 + (m[0] as Vector2).distance_to(nach) / 4200.0, 10.0 + 3.0 * stufe)   # Farbe vom Aufrufer (Geschütz 7fe0ff, mit Besatzung deren Schussfarbe)
	var art: String = karte.turm_art.get(z, "geschuetz")
	effekte.fx("treffer_c", nach, 0.45 + 0.08 * stufe, nach.x < von.x, "turm:" + art)   # Treffer in der Turmfarbe
	if art == "geschuetz":
		effekte.splitter(nach, art)   # kleiner Splitterring


## Plasmawerfer im Geschützturm – der Treffer streift alle anderen im Umkreis.
func _streifen(z: Vector2i, bm: Dictionary, ort: Vector2, schaden: float, ausser: Gegner) -> void:
	if bm.is_empty() or float(bm["splash"]) <= 0.0:
		return
	var r := float(bm["splash"]) * Werte.ZELLE
	effekte.welle(ort, r, bm["farbe"], "staub", 0.35)
	for g in gegner.duplicate():
		if is_instance_valid(g) and g != ausser and not g._tot and not spiel._geschuetzt(g) and g.position.distance_to(ort) <= r:
			g.nimm_schaden(schaden * Werte.BESATZUNG_PLASMA_ANTEIL)
			spiel.stufenwerk._zaehle("besatzung_streifen")


## `z`/`kristall`: der Strahl kommt im Bild aus diesem Laserkristall des Turms (9.12., Paul) – getroffen wird weiter
## entlang der Linie ab `von`.
func _lanzenstrahl(von: Vector2, ende: Vector2, farbe: Color, breite: float, schaden: float, z: Vector2i = Karte.KEINE, kristall: int = 0) -> void:
	var bild_von := von
	if z != Karte.KEINE and Werte.grafik_neu:
		bild_von = TurmBild.kristall_punkt(karte, z, kristall)
	if Werte.grafik_neu:
		effekte.lanzenstrahl(bild_von, ende, 6.0)   # Pixelstrahl in Waffenglut statt einer Linie
	else:
		spiel.strahl(von, ende, farbe, 6.0)
	var betroffen: Array = []
	for g in gegner:
		if is_instance_valid(g) and not spiel._geschuetzt(g):
			var p := Geometry2D.get_closest_point_to_segment(g.position, von, ende)
			if p.distance_to(g.position) <= breite:
				betroffen.append(g)
	var deckung: Dictionary = spiel.schild_deckung(von, betroffen)   # Schildabfangen: hinter einem Schildträger kommt der Strahl geschwächt an
	for g: Gegner in betroffen:
		if is_instance_valid(g):
			var hitze: float = spiel.turm_pfade.thermo(z, g)
			g.nimm_schaden(schaden * float(deckung.get(g, 1.0)) * hitze)
			if hitze > 1.0 and is_instance_valid(g) and not g._tot:
				spiel.turm_pfade.thermo_verbraucht(g)
	# Erfolg „Aufgespießt“ – vier Gegner mit einem Strahl
	var tote := 0
	for g: Gegner in betroffen:
		if is_instance_valid(g) and g._tot:
			tote += 1
	if tote >= 4:
		spiel.erfolg("aufgespiesst")


## Magnete: alle paar Sekunden die Gegner in ihrer Zuglinie heranziehen (höchstens bis vor den Magneten, nicht durch Wälle).



func magnete(delta: float) -> void:
	for z: Vector2i in karte.magnet_richtung:
		if karte.ausbau.get(z, Karte.FREI) != Karte.MAGNET:
			continue
		var rest: float = abkling.get(z, 0.0) - delta
		if rest <= 0.0:
			var r: Vector2i = karte.magnet_richtung[z]
			var linie := karte.magnet_linie(z, r)
			var gezogen := 0
			if not linie.is_empty():
				var vorne := karte.mitte(linie[0])
				var achse := Vector2(r)
				for g in gegner:
					if spiel._geschuetzt(g) or g.rolle == "belagerung" or not linie.has(karte.zelle_bei(g.position)):
						continue
					var ziel: Vector2 = g.position - achse * float(Werte.MAGNET["zug"]) * Werte.ZELLE
					if (ziel - vorne).dot(achse) < 0.0:
						ziel -= achse * (ziel - vorne).dot(achse)   # nicht weiter als bis vor den Magneten
					g.position = ziel
					g.plane_neu()
					gezogen += 1
				if gezogen > 0:
					var von := karte.mitte(z)
					effekte.linie(von, karte.mitte(linie[-1]), Color("ff7a6a"))
					effekte.linie(von + Vector2(-achse.y, achse.x) * 8.0, karte.mitte(linie[-1]) + Vector2(-achse.y, achse.x) * 8.0, Color("7aa8ff"))
			rest = float(Werte.MAGNET["abklingzeit"]) if gezogen > 0 else 0.25
		abkling[z] = rest


var lahm_zeit := {}   # Turm-Feld -> Sekunden lahm (Spielzeit)


## Lahmgelegte Türme starten nach TURM_LAHM_SEK von selbst wieder, mit TURM_NEUSTART_LEBEN ihres Lebens (Befehl 24 nicht).
func _neustarts(delta: float) -> void:
	if spiel.get("order24") != null:
		return
	for z: Vector2i in lahm_zeit.keys():
		if not karte.turm_lahm(z):
			lahm_zeit.erase(z)   # repariert, instand gesetzt oder abgerissen
	for z: Vector2i in karte.turm_schaden.keys():
		if not karte.turm_lahm(z):
			continue
		var t := float(lahm_zeit.get(z, 0.0)) + delta
		if OS.get_environment("TD_TURM_LOG") != "" and not lahm_zeit.has(z):
			print("TURM_LAHM R%d %s bei %.1f s" % [spiel.welle, z, spiel._kampf_sek])
		if t < Werte.TURM_LAHM_SEK:
			lahm_zeit[z] = t
			continue
		lahm_zeit.erase(z)
		karte.turm_schaden[z] = (1.0 - Werte.TURM_NEUSTART_LEBEN) * karte.turm_leben(z)
		effekte.funken(karte.mitte(z), 3.0)
		effekte.flaeche(karte.mitte(z), Werte.ZELLE * 0.8, Color("7fe0ff"))
		Ton.am_ort(spiel, "schild_auf", karte.mitte(z))
		karte.queue_redraw()
		if OS.get_environment("TD_TURM_LOG") != "":
			print("TURM_NEU R%d %s bei %.1f s" % [spiel.welle, z, spiel._kampf_sek])


## Spiegel: Ziel für eine Bodentruppe, das sie selbst nicht sieht, aber über einen Spiegel trifft.
## Ergebnis: {"ziel": Gegner, "spiegel": Punkt} oder {} – beide Strecken zusammen höchstens `weite`.



func _heilturm(z: Vector2i, delta: float) -> void:
	var art: Dictionary = Werte.TURMARTEN["heil"]
	var instand := float(karte.turm_wert(z, "instand_sek", 0.0))
	if instand > 0.0:
		for t: Vector2i in karte.turm_schaden.keys():
			if karte.turm_lahm(t) and Vector2(t - z).length() <= float(karte.turm_wert(z, "reichweite")):
				var vorher := float(spiel._instand_zeit.get(t, 0.0))
				spiel._instand_zeit[t] = vorher + delta
				if floorf(vorher / 0.35) != floorf(float(spiel._instand_zeit[t]) / 0.35):
					effekte.funken(karte.mitte(t))   # Schweißfunken während der Instandsetzung (nur neue Grafik)
				if float(spiel._instand_zeit[t]) >= instand:
					effekte.funken(karte.mitte(t), 3.0)
					spiel.objekt_zaehle(z, "instand", 1.0)
					karte.turm_schaden.erase(t)
					spiel._instand_zeit.erase(t)
					effekte.flaeche(karte.mitte(t), Werte.ZELLE * 0.8, Color(art["farbe"]))
					karte.queue_redraw()
	var rest: float = abkling.get(z, 0.0) - delta * float(spiel.turm_takt(z))   # Überladen (Irrtürmer)
	if rest <= 0.0:
		rest = float(karte.turm_wert(z, "abklingzeit"))
		var m := karte.mitte(z)
		var weite := float(karte.turm_wert(z, "reichweite")) * Werte.ZELLE
		var heilung := float(karte.turm_wert(z, "heilung"))
		var geheilt := false
		for e in einheiten:
			if is_instance_valid(e) and not e.in_batterie() and (e.leben < e.max_leben or float(karte.turm_wert(z, "schild_puls", 0.0)) > 0.0) and m.distance_to(e.position) <= weite:
				if Time.get_ticks_msec() < int(e.get_meta("heilsperre_bis", 0)):
					continue   # Befehl 24 – brennt in Brakks Brandfeld (Brandring St. 3) bzw. Zeitlupe mit Brandring
				var vorher_leben: float = e.leben
				var menge: float = spiel.turm_pfade.heilmenge(z, heilung, e.leben / maxf(1.0, e.max_leben))
				e.leben = minf(e.max_leben, e.leben + menge)
				spiel.objekt_zaehle(z, "heilung", e.leben - vorher_leben)
				if not spiel.turm_pfade.schutzpuls(z, e, vorher_leben + menge - e.max_leben) and e.leben <= vorher_leben:
					continue
				effekte.heilplus(e.position, Color(art["farbe"]))   # neue Grafik als 3×5-Glyphe
				effekte.welle(e.position, Werte.ZELLE * 0.45, Color(art["farbe"]), "heilfuss", 0.7)   # Aura direkt an der Truppe
				e.queue_redraw()
				geheilt = true
		if float(karte.turm_wert(z, "turm_heilung", 0.0)) > 0.0:
			spiel.turm_pfade.heile_tuerme(z, heilung, m, weite)
		if geheilt:
			Ton.am_ort(spiel, "heil", m)   # die große Heilwolke um den Turm ist weg – geheilt wird sichtbar an den Truppen
		if turmbilder.has(z): (turmbilder[z] as TurmBild).puls()   # Pulsbilder des Turms
	abkling[z] = rest


## Schildkuppel: Faktor auf den Schaden, den eine eigene Truppe an `punkt` nimmt (1.0 = keine Kuppel).



# Batterie-Pfade (Werte.BATTERIE_PFADE) – Kaliber, Feuerfolge, Bodenpersonal.
var bat_ladung: Dictionary = {}    # Ladesystem: Batterie -> vorgeladene Schüsse
var bat_drohne: Dictionary = {}    # Spähdrohne: Batterie -> Bodenpunkt unter der Drohne
var bat_furchen: Array = []        # Feuerwalze: [Punkt, Restsekunden, Radius]
var _bat_ein: Dictionary = {}      # Batterie -> [Ort des letzten Einschlags, Schüsse in Folge auf dieselbe Stelle]
var _bat_welle := -1
var _bat_uhr := 0.0                # Spielzeit für die Betäubungssperre (Schwerstes Kaliber)


func _bw(n: String) -> float:
	return float(Werte.BATTERIE_WERTE[n])


## Einschlag-Radius (Pixel) und Schaden der Batterie `z` nach ihren Pfaden.
func batterie_radius(z: Vector2i) -> float:
	var k: int = spiel.batterie_im(z, "kaliber")
	var r := float(Werte.BATTERIE["flaeche"]) + (_bw("k1_flaeche") if k >= 1 else 0.0) + (_bw("k3_flaeche") if k >= 3 else 0.0)
	return r * Werte.ZELLE


func batterie_schaden(z: Vector2i) -> float:
	var k: int = spiel.batterie_im(z, "kaliber")
	return float(Werte.BATTERIE["schaden"]) * (_bw("k1_schaden") if k >= 1 else 1.0) * (_bw("k3_schaden") if k >= 3 else 1.0)


func batterie_takt(z: Vector2i) -> float:
	var f: int = spiel.batterie_im(z, "feuerfolge")
	return float(Werte.BATTERIE["abklingzeit"]) * (_bw("f1_takt") if f >= 1 else 1.0) * (_bw("f2_takt") if f >= 2 else 1.0)


func batterien(delta: float) -> void:
	spiel.schuss_herkunft = Vector2.INF
	_bat_uhr += delta
	var neue_welle := _bat_welle != int(spiel.welle)
	_bat_welle = int(spiel.welle)
	_furchen_weiter(delta)
	var drohnen: Array = []
	for z: Vector2i in karte.feld:
		if karte.feld[z] != Karte.BATTERIE:
			continue
		var k: int = spiel.batterie_im(z, "kaliber")
		var f: int = spiel.batterie_im(z, "feuerfolge")
		var c: int = spiel.batterie_im(z, "bodenpersonal")
		karte.batterie_stufe_neu[z] = spiel.batterie_bild(z)
		if f >= 2 and neue_welle:
			bat_ladung[z] = int(_bw("f2_ladungen"))   # Ladesystem: zu Beginn jeder Welle voll
		if karte.ausgefallen.has(z):
			bat_drohne.erase(z)
			continue
		var radius := batterie_radius(z)
		var weite: float = spiel.batterie_reichweite(z)
		var voll := karte.besatzung_drin(z) >= int(Werte.BATTERIE["plaetze"])
		var von := karte.mitte(z) + Vector2(0, -20)
		if k >= 1 and voll:
			# Schwere Ladung: nebenbei Rauch in Reichweite wegblasen
			spiel._rauch_abkling[z] = float(spiel._rauch_abkling.get(z, 0.0)) - delta
			if spiel._rauch_abkling[z] <= 0.0:
				var wolke: Variant = effekte.blase_rauch_weg(karte.mitte(z), weite)
				if wolke != null:
					spiel._rauch_abkling[z] = Werte.BATTERIE_RAUCH_SEK
					spiel.schuss(karte.mitte(z) + karte.batterie_versatz(z) + Vector2(0, -20), wolke, Color("d8f6ff"))
		var drohne := Vector2.INF
		if c >= 2:
			drohne = _drohne_weiter(z, von, weite, delta, voll)
			drohnen.append([drohne, z.x * 1.7 + z.y])
		else:
			bat_drohne.erase(z)
		var takt := batterie_takt(z)
		var rest: float = abkling.get(z, takt * 0.5) - delta * float(spiel.turm_takt(z))   # Überladen (Irrtürmer)
		if rest <= 0.0 and voll:
			var bestes := _batterie_ziel(z, von, weite, radius, drohne)
			if bestes != null:
				rest = takt
				if f >= 2 and int(bat_ladung.get(z, 0)) > 0:
					bat_ladung[z] = int(bat_ladung[z]) - 1
					rest = _bw("f2_abstand")   # Ladesystem: der Vorrat geht kurz hintereinander raus
				karte.batterie_schuss[z] = 0.0
				karte.batterie_blick[z] = bestes.position.x < von.x
				var stil := ("k3" if k >= 3 else "k") if k >= 1 else ""
				# sichtbarer Bolzen mit Zielkreuz; der Schaden kommt mit dem Einschlag (Effekte.BOLZEN_FLUG)
				var muendung := karte.batterie_muendung(z) if Werte.grafik_neu and not Werte.grafik_hd else Vector2.INF   # Feuer an der Rohrspitze
				effekte.batterie_schuss(von + karte.batterie_versatz(z), bestes.position, radius, stil, muendung)   # vom Bild aus, gemessen wird am Hauptfeld
				Ton.am_ort(spiel, "batterie", von, "tc-arc")
				var kette: Array = _walzen_punkte(bestes) if f >= 3 else []
				get_tree().create_timer(Effekte.BOLZEN_FLUG, false, true).timeout.connect(
					_batterie_einschlag.bind(z, von, bestes.position, radius, batterie_schaden(z), kette))
			elif f >= 2 and int(bat_ladung.get(z, 0)) < int(_bw("f2_ladungen")):
				bat_ladung[z] = int(bat_ladung.get(z, 0)) + 1   # Ladesystem: ohne Ziel wird vorgeladen
				rest = takt
		abkling[z] = maxf(rest, 0.0) if rest <= 0.0 else rest
	effekte.bat_drohnen = drohnen


## Ziel der Batterie: die dichteste Gruppe (Standard) oder wie bei Truppen Erste/Letzte/Stärkste – in Reichweite oder,
## mit Spähdrohne, im Sichtkreis der Drohne.
func _batterie_ziel(z: Vector2i, von: Vector2, weite: float, radius: float, drohne: Vector2) -> Gegner:
	var sicht := _bw("c2_sicht") * Werte.ZELLE
	var modus := str(fabriken.get(karte.paar.get(z, z), {}).get("ziel", "dichteste"))
	if modus != "dichteste":
		var g: Gegner = spiel.gegner_in_reichweite(von, weite, false, Karte.KEINE, modus)
		if g == null and drohne != Vector2.INF:
			g = spiel.gegner_in_reichweite(drohne, sicht, false, Karte.KEINE, modus)
		return g
	var bestes: Gegner = null
	var meiste := 0
	for g in gegner:
		if spiel._geschuetzt(g):
			continue
		if von.distance_to(g.position) > weite and (drohne == Vector2.INF or drohne.distance_to(g.position) > sicht):
			continue
		var n := 0
		for h in gegner:
			if g.position.distance_to(h.position) <= radius:
				n += 1
		if g.rolle == "schild":
			n += 1000   # Provokation: ein Schildträger in Reichweite geht vor
		if n > meiste:
			meiste = n
			bestes = g
	return bestes


## Spähdrohne: fliegt über den vordersten Gegner bis c2_weite Felder vor die Reichweite, sonst zurück zur Batterie.
func _drohne_weiter(z: Vector2i, von: Vector2, weite: float, delta: float, voll: bool) -> Vector2:
	var pos: Vector2 = bat_drohne.get(z, karte.mitte(z))
	var ziel := karte.mitte(z)
	if voll and spiel.phase == KAMPF:
		var grenze := weite + _bw("c2_weite") * Werte.ZELLE
		var spitze: Gegner = null
		var kleinster := 1 << 20
		for g in gegner:
			if spiel._geschuetzt(g) or von.distance_to(g.position) > grenze:
				continue
			var r: int = g.rest_weg()
			if r < kleinster:
				kleinster = r
				spitze = g
		if spitze != null:
			ziel = spitze.position
	pos = pos.move_toward(ziel, _bw("c2_tempo") * Werte.ZELLE * delta)
	bat_drohne[z] = pos
	return pos


## Feuerwalze: Punkte den Weg des Ziels entlang zurück (ein Feld Abstand, auch um Ecken); ohne Weg geradeaus nach hinten.
func _walzen_punkte(g: Gegner) -> Array:
	var aus: Array = []
	var n := int(_bw("f3_nach"))
	var weg: Array = g._weg
	var i: int = g._index - 1
	var letzt := g.position
	while aus.size() < n and i >= 0 and i < weg.size():
		var p := karte.mitte(weg[i])
		if p.distance_to(letzt) >= Werte.ZELLE * 0.7:
			aus.append(p)
			letzt = p
		i -= 1
	var rueck := -g.blick.normalized() if g.blick != Vector2.ZERO else Vector2.LEFT
	while aus.size() < n:
		letzt += rueck * Werte.ZELLE
		aus.append(letzt)
	return aus


func _batterie_einschlag(z: Vector2i, von: Vector2, punkt: Vector2, radius: float, schaden: float, kette: Array = [], _nachschlag := false) -> void:
	if spiel.phase != KAMPF:
		return
	var k: int = spiel.batterie_im(z, "kaliber")
	var f: int = spiel.batterie_im(z, "feuerfolge")
	var c: int = spiel.batterie_im(z, "bodenpersonal")
	Ton.am_ort(spiel, "hit-pboom", punkt)
	spiel.schadensquelle = "batterie:%d,%d" % [z.x, z.y]
	spiel.schuetze = null
	# der Frontschild fängt auch die Batterie ab, wenn sie von vorn kommt – außer mit „Von oben“ (10.12.)
	spiel.schuss_herkunft = Vector2.INF if k >= 2 else von
	spiel.panzer_durch = k >= 2
	var pfade: TurmPfade = spiel.turm_pfade
	var ein := pfade.kreuz("batterie", z, "kaliber+feuerfolge")
	if not ein.is_empty() and not _nachschlag:   # eingeschossen: weitere Schüsse auf dieselbe Stelle werden stärker
		var zuletzt: Array = _bat_ein.get(z, [Vector2.INF, 0])
		var serie := int(zuletzt[1]) + 1 if (zuletzt[0] as Vector2).distance_to(punkt) <= float(ein["weite"]) * Werte.ZELLE else 0
		_bat_ein[z] = [punkt, serie]
		schaden *= 1.0 + minf(float(ein["hoechst"]), float(ein["je"]) * serie)
	var getroffen: Array = []
	var markierte := false
	for g in gegner:
		markierte = markierte or (is_instance_valid(g) and g.markiert > 0.0 and punkt.distance_to(g.position) <= radius)
		if is_instance_valid(g) and not spiel._geschuetzt(g) and punkt.distance_to(g.position) <= radius:
			getroffen.append(g)
	spiel.flaechenschaden(punkt, radius, schaden, Color("7fe0ff"), _bw("k2_rand") if k >= 2 else Werte.BATTERIE_RAND_FAKTOR, false)
	spiel.schuss_herkunft = Vector2.INF
	spiel.panzer_durch = false
	var laden := pfade.kreuz("batterie", z, "feuerfolge+bodenpersonal")
	if markierte and not _nachschlag and not laden.is_empty():
		abkling[z] = float(abkling.get(z, 0.0)) - batterie_takt(z) * float(laden["nachladen"])
	var mark := float(pfade.kreuz("batterie", z, "kaliber+bodenpersonal").get("mark", _bw("c1_mark")))
	for g: Gegner in getroffen:
		if not is_instance_valid(g) or g.leben <= 0.0:
			continue
		if c >= 1:   # Funker: markiert
			var vorher := g.markier_faktor if g.markiert > 0.0 else 1.0
			g.markier_faktor = maxf(vorher, mark)
			g.markiert = maxf(g.markiert, _bw("c1_mark_sek"))
		if k >= 3 and float(g.get_meta("bat_sperre", -1.0)) <= _bat_uhr:   # Schwerstes Kaliber: kurz betäubt
			var gross := bool(g.daten.get("gross", false)) or g.boss or g.elite
			g.betaeubt = maxf(g.betaeubt, spiel.turm_pfade.stillstand(g, _bw("k3_betaeubt") * (0.5 if gross else 1.0)))
			g.set_meta("bat_sperre", _bat_uhr + _bw("k3_sperre"))
	if f >= 3:   # Feuerwalze: Furche und Nachschläge den Weg entlang
		_furche(punkt, radius)
		for i in kette.size():
			var p: Vector2 = kette[i]
			var t := _bw("f3_takt") * float(i + 1)
			get_tree().create_timer(t, false, true).timeout.connect(effekte.bat_nachschlag.bind(p, radius * _bw("f3_radius")))
			get_tree().create_timer(t + Effekte.NACHSCHLAG_FLUG, false, true).timeout.connect(
				_batterie_einschlag.bind(z, von, p, radius * _bw("f3_radius"), schaden * _bw("f3_anteil"), [], true))


func _furche(punkt: Vector2, radius: float) -> void:
	if bat_furchen.size() >= 40:
		bat_furchen.pop_front()
	bat_furchen.append([punkt, _bw("f3_furche_sek"), maxf(radius * 0.7, _bw("f3_furche_radius") * Werte.ZELLE)])


func _furchen_weiter(delta: float) -> void:
	var bild: Array = []
	for fu: Array in bat_furchen:
		fu[1] = float(fu[1]) - delta
		if float(fu[1]) <= 0.0:
			continue
		for g in gegner:
			if (fu[0] as Vector2).distance_to(g.position) <= float(fu[2]):
				g.furche = maxf(g.furche, 0.15)
		bild.append([fu[0], float(fu[1]) / _bw("f3_furche_sek"), fu[2]])
	bat_furchen = bat_furchen.filter(func(fu: Array) -> bool: return float(fu[1]) > 0.0)
	effekte.bat_furchen = bild


## Schaden an allen Gegnern im Umkreis, mit einem kurzen Ring als Zeichen.


# ------------------------------------------------------------------ 20.11. (Paul): PliPlop 3cK als Turm (Irrtürmer)
# aus main.gd hierher.
# rollender Kleinturm mit drei Pfaden (Werte.PLIPLOP_TURM): Kampfgestell (Doppellauf, Rammsporn,
# Raketenkapsel), Karussell (Holo-Reiter kopiert die nächste eigene Truppe), Breitwalze (hält Nahkämpfer, Zahnräder,
# Kanone; eigenes Leben, fällt er, bis Rundenende K.o.). Umsetzen mit [E] der Figur: er rollt über freie Felder (Gegnerweg
# nur, wenn es nicht anders geht) und schießt dabei nicht; erst bei Ankunft zieht er in den Daten um.

var _pp_neben: Dictionary = {}   # Turm -> {"sporn": s, "raketen": s, "r2": s} – eigene Takte neben dem Hauptschuss
var pp_leben: Dictionary = {}    # Breitwalze: Turm -> Leben
var pp_ankunft: Dictionary = {}  # Zelle -> Fahrtrichtung beim Ankommen (TurmBild federt einmal nach und räumt sie weg)
var pp_rollt: Dictionary = {}    # Turm (alte Zelle) -> {"neu", "punkte": Array[Vector2], "s": zurückgelegt, "laenge"}
var karussell: Karussell     # Holo-Reiter: Bindung an Truppen in Stellungen und was sie bringen (karussell.gd)
var pp_reiter: Dictionary = {}   # Karussell: Turm -> Array[Einheit] (die gebundenen Truppen, fürs Bild)
var pp_treffer_ms: Dictionary = {}   # Turm -> Zeitpunkt des letzten Treffers (Gesicht blinzelt)
var _walzen: Array[Vector2i] = []    # Breitwalzen, die gerade halten (für Gegner.gd)


## Stufe 1 -> 2 wählt den Pfad, Stufe 3 und 4 verstärken ihn. Alte Pfadnamen (Protokolle) werden umgedeutet.
## „neben:<pfad>“ kauft eine Stufe im Nebenpfad (bis PLIPLOP_NEBEN_MAX, nicht der Hauptpfad, erst wenn
## der Hauptpfad gewählt ist; der dritte Pfad bleibt zu).
func werte_pliplop_auf(z: Vector2i, pfad: String) -> bool:
	if pfad.begins_with("neben:"):
		return _pp_neben_auf(z, Werte.pp_pfad(pfad.substr(6)))
	pfad = Werte.pp_pfad(pfad)
	var stufe := int(karte.turm_stufe.get(z, 1))
	if stufe >= 4:
		return false
	if stufe == 1 and not Werte.PLIPLOP_TURM.has(pfad):
		return false
	if stufe == 1 and pp_neben_pfad(z) == pfad:
		return false
	var preis: int = Werte.kosten_pliplop_stufen()[stufe - 1]
	if spiel.budget < preis:
		spiel.melde(tr("Nicht genug Budget."))
		return false
	spiel._merke_bezahlt(z, "stufen", preis)
	spiel.budget -= preis
	karte.turm_stufe[z] = stufe + 1
	var eintrag := {"a": "upgrade", "x": z.x, "y": z.y, "stufe": stufe + 1}
	if stufe == 1:
		karte.turm_faehigkeit[z] = pfad
		eintrag["faehigkeit"] = pfad
	Auftraege.zaehle(spiel.auftrag, "upgrade")
	var p: Dictionary = Werte.PLIPLOP_TURM[pp_pfad(z)]
	pp_leben[z] = pp_leben_max(z)
	spiel.melde(tr("PliPlop 3cK %s %d: %s") % [tr(str(p["name"])), stufe, tr(str(p["stufen"][stufe - 1]["text"]))], 5.0)
	spiel._notiere(eintrag)
	karte.queue_redraw()
	return true


func _pp_neben_auf(z: Vector2i, pfad: String) -> bool:
	var haupt := pp_pfad(z)
	if int(karte.turm_stufe.get(z, 1)) < 2 or haupt == "" or pfad == haupt or not Werte.PLIPLOP_TURM.has(pfad):
		return false
	var jetzt := pp_neben_stufe(z)
	if (jetzt > 0 and pp_neben_pfad(z) != pfad) or jetzt >= Werte.PLIPLOP_NEBEN_MAX:
		spiel.melde(tr("Nur ein Nebenpfad, höchstens bis Stufe %d.") % Werte.PLIPLOP_NEBEN_MAX)
		return false
	var preis: int = Werte.kosten_pliplop_neben()[jetzt]
	if spiel.budget < preis:
		spiel.melde(tr("Nicht genug Budget."))
		return false
	spiel._merke_bezahlt(z, "neben", preis)
	spiel.budget -= preis
	var leben_vorher := pp_leben_max(z)
	karte.pp_neben[z] = {"pfad": pfad, "stufe": jetzt + 1}
	Auftraege.zaehle(spiel.auftrag, "upgrade")
	pp_leben[z] = float(pp_leben.get(z, leben_vorher)) + pp_leben_max(z) - leben_vorher
	var e: Dictionary = Werte.PLIPLOP_TURM[pfad]
	spiel.melde(tr("PliPlop 3cK Nebenpfad %s %d: %s") % [tr(str(e["name"])), jetzt + 1, tr(str(e["neben"][jetzt]["text"]))], 5.0)
	spiel._notiere({"a": "upgrade", "x": z.x, "y": z.y, "stufe": int(karte.turm_stufe.get(z, 1)), "neben": pfad, "neben_stufe": jetzt + 1,
		"faehigkeit_neben": "neben:" + pfad})
	karte.queue_redraw()
	return true


func pp_pfad(z: Vector2i) -> String:
	return Werte.pp_pfad(str(karte.turm_faehigkeit.get(z, "")))


func pp_neben_pfad(z: Vector2i) -> String:
	return str((karte.pp_neben.get(z, {}) as Dictionary).get("pfad", ""))


func pp_neben_stufe(z: Vector2i) -> int:
	return int((karte.pp_neben.get(z, {}) as Dictionary).get("stufe", 0))


## Stufe des PliPlop im Pfad `pfad` (0 = nicht gewählt; Hauptpfad 1..3, Nebenpfad 1..2).
func pp_stufe_im(z: Vector2i, pfad: String) -> int:
	if pfad != "" and pfad == pp_pfad(z):
		return clampi(int(karte.turm_stufe.get(z, 1)) - 1, 0, 3)
	if pfad != "" and pfad == pp_neben_pfad(z):
		return pp_neben_stufe(z)
	return 0


## Werte der aktuellen Stufe ({} = Grundform). 8.12. (Paul): der Nebenpfad legt seine Fähigkeiten darüber (Doppellauf,
## Rammsporn, Holo-Reiter, Projektor-Ring, Halten, Leben, Zahnräder) – Grundwerte bleiben die des Hauptpfads.
func pp_werte(z: Vector2i) -> Dictionary:
	var pfad := pp_pfad(z)
	var stufe := int(karte.turm_stufe.get(z, 1))
	if stufe < 2 or not Werte.PLIPLOP_TURM.has(pfad):
		return {}
	var w: Dictionary = Werte.PLIPLOP_TURM[pfad]["stufen"][clampi(stufe - 2, 0, 2)]
	var np := pp_neben_pfad(z)
	if np == "" or not Werte.PLIPLOP_TURM.has(np):
		return w
	w = w.duplicate()
	var nw: Dictionary = Werte.PLIPLOP_TURM[np]["neben"][clampi(pp_neben_stufe(z) - 1, 0, 1)]
	for key: String in nw:
		if key == "text":
			continue
		if key == "leben":
			w["leben"] = maxf(float(w.get("leben", 0.0)), float(nw["leben"]))
		else:
			w[key] = nw[key]
	var x: Dictionary = spiel.turm_pfade.kreuz("pliplop", z, "kampfgestell+karussell")
	if not x.is_empty():
		w["reiter"] = int(w["reiter"]) + int(x["reiter"])
	return w


func pp_leben_max(z: Vector2i) -> float:
	return float(pp_werte(z).get("leben", 0.0))


## Breitwalze in Reichweite eines Nahkämpfers bei `pos` (KEINE = keine): sie hält ihn fest wie eine Truppe.
func walze_bei(pos: Vector2, reichweite: float) -> Vector2i:
	var weite := maxf(reichweite, Werte.ZELLE * 1.15)
	for z in _walzen:
		if pos.distance_to(karte.mitte(z)) <= weite:
			return z
	return Karte.KEINE


## Ein Nahkämpfer schlägt auf die Breitwalze `z`. Fällt sie, ist sie bis Rundenende K.o.
func pp_treffer(z: Vector2i, menge: float) -> void:
	if karte.pp_ko.has(z):
		return
	var x: Dictionary = spiel.turm_pfade.kreuz("pliplop", z, "breitwalze+karussell")
	if not x.is_empty():   # die Holo-Reiter schirmen die Walze ab
		menge *= 1.0 - minf(float(x["schutz_max"]), float(x["schutz"]) * float(karussell.gebunden(z).size()))
	var rest := float(pp_leben.get(z, pp_leben_max(z))) - menge
	pp_treffer_ms[z] = Time.get_ticks_msec()
	if rest > 0.0:
		pp_leben[z] = rest
		return
	pp_leben[z] = 0.0
	karte.pp_ko[z] = true
	_walzen.erase(z)
	effekte.welle(karte.mitte(z), Werte.ZELLE * 0.8, Color("8a949f"), "staub", 0.5)
	Ton.am_ort(spiel, "tc-heavy", karte.mitte(z))
	spiel.melde(tr("Breitwalze K.o. – bis zum Ende der Runde."), 3.0)


## Rundenende: K.o. vorbei, Leben voll.
func pp_runde_ende() -> void:
	karte.pp_ko.clear()
	pp_leben.clear()
	_pp_neben.clear()
	for z: Vector2i in karte.turm_art:
		if str(karte.turm_art[z]) == "pliplop":
			pp_leben[z] = pp_leben_max(z)


func _pliplop_turm(z: Vector2i, delta: float) -> void:
	if pp_rollt.has(z) or karte.pp_ko.has(z):
		return   # rollt gerade (schießt nicht) oder liegt K.o.
	var plop: bool = spiel.held_aura.plop(z)   # Großer Plop des Irrtürmers – schneller und weiter
	var form: Vector2i = spiel.held_aura.plop_form(z) if plop else Karte.KEINE   # „Formwandel“: feuert wie der nächste Turm
	var riese: Dictionary = spiel.held_aura.plop_riese() if plop else {}
	var takt := float(spiel.turm_takt(z)) * (float(Werte.FIGUR_IRRTUERMER["r"]["takt"]) if plop else 1.0)
	var pfad := pp_pfad(z)
	var werte := pp_werte(z)
	spiel.schadensquelle = "turm:pliplop"
	spiel.schuetze = null
	spiel.schadensobjekt = z
	var weite := float(karte.turm_wert(z, "reichweite")) * Werte.ZELLE * (float(Werte.FIGUR_IRRTUERMER["r"]["weite"]) if plop else 1.0)
	var von := karte.mitte(z) + Vector2(0, -12)
	spiel.schuss_herkunft = von
	_pp_nebenwirkung(z, pfad, werte, von, weite, delta * takt)
	var m := karussell.mod(z, werte) if werte.has("reiter") else {}   # Eigenart und Karte der gebundenen Truppen
	if not m.is_empty():
		weite = maxf(weite + float(m["reichweite"]) * Werte.ZELLE, float(m["weite_min"]) * Werte.ZELLE)
	var rest: float = abkling.get(z, 0.0) - delta * takt
	if rest > 0.0:
		abkling[z] = rest
		return
	var ziel: Gegner = spiel.gegner_in_reichweite(von, weite, false, z)
	if ziel == null:
		abkling[z] = 0.0
		return
	var schaden := float(karte.turm_wert(z, "schaden"))
	rest = float(karte.turm_wert(z, "abklingzeit"))
	if form != Karte.KEINE:
		rest = minf(rest, float(karte.turm_wert(form, "abklingzeit", rest)))
		schaden = maxf(schaden, float(karte.turm_wert(form, "schaden", schaden)))
	if turmbilder.has(z):
		(turmbilder[z] as TurmBild).feuert(ziel.position)
	Ton.am_ort(spiel, "tc-heavy", von)
	if m.is_empty():
		_pp_schuss(z, werte, {}, von, weite, ziel, schaden, form, riese)
	else:
		rest *= float(m["pause"])
		schaden *= float(m["schaden"])
		var doppelt := karussell.beginne(z, m, ziel)
		_pp_schuss(z, werte, m, von, weite, ziel, schaden, form, riese)
		if doppelt:   # Rhythmus – der zweite Schuss folgt sofort
			var noch: Gegner = ziel if is_instance_valid(ziel) and not ziel._tot else spiel.gegner_in_reichweite(von, weite, false, z)
			if noch != null:
				_pp_schuss(z, werte, m, von, weite, noch, schaden, form, riese)
		spiel.stufenwerk.beende()
	abkling[z] = rest


## Ein Schuss des PliPlop. `m` = was das Karussell übernommen hat ({} = nichts, Karussell.mod).
func _pp_schuss(z: Vector2i, werte: Dictionary, m: Dictionary, von: Vector2, weite: float, ziel: Gegner, schaden: float, form: Vector2i, riese: Dictionary) -> void:
	var ort := ziel.position
	if form != Karte.KEINE:
		spiel.schuss(von, ort, Color(Werte.TURMARTEN[str(karte.turm_art.get(form, "geschuetz"))]["farbe"]))
		ziel.nimm_schaden(schaden)
		karussell.treffer(z, m, ort, schaden, ziel)
	elif not riese.is_empty():
		effekte.leuchtschuss(von + Vector2(0, -20), 30.0, ort, 10.0, Color("ffd34d"), 0.12 + von.distance_to(ort) / 3000.0, 14.0)
		spiel.flaechenschaden(ort, float(riese["radius"]) * Werte.ZELLE, schaden * float(riese["mal"]), Color("ffe9a0"))
		karussell.treffer(z, m, ort, schaden * float(riese["mal"]), ziel, float(riese["radius"]))
	elif int(werte.get("schuesse", 1)) >= 2 and not werte.has("flaeche"):
		# Doppellauf: zwei Schüsse – der zweite aufs nächste andere Ziel, sonst wieder aufs erste
		var zweites := _pp_anderes_ziel(von, weite, [ziel])
		for i in int(werte.get("schuesse", 2)):
			var g: Gegner = ziel if i == 0 or zweites == null else zweites
			if not is_instance_valid(g) or g._tot:
				continue
			var seite := Vector2(-5.0 if i == 0 else 5.0, 0)
			var da := g.position
			effekte.leuchtschuss(von + seite, 14.0, da, 12.0, m.get("farbe", Color("7fe0ff")), 0.07 + von.distance_to(da) / 4200.0, 6.0)
			g.nimm_schaden(schaden)
			karussell.treffer(z, m, da, schaden, g)
	elif werte.has("flaeche"):
		# schwere Kanone oben
		effekte.leuchtschuss(von + Vector2(0, -8), 22.0, ort, 10.0, Color("ffd34d"), 0.12 + von.distance_to(ort) / 3000.0, 10.0)
		spiel.flaechenschaden(ort, float(werte["flaeche"]) * Werte.ZELLE, schaden, Color("ffe9a0"))
		karussell.treffer(z, m, ort, schaden, ziel, float(werte["flaeche"]))
	elif werte.has("reiter"):
		effekte.leuchtschuss(von + Vector2(0, -10.0), 16.0, ort, 12.0, m.get("farbe", Color("c9a7ff")), 0.08 + von.distance_to(ort) / 4200.0, 6.0)
		ziel.nimm_schaden(schaden)
		karussell.treffer(z, m, ort, schaden, ziel)
	else:
		spiel.schuss(von, ort, Color(Werte.TURMARTEN["pliplop"]["farbe"]))
		ziel.nimm_schaden(schaden)


## Nächster anderer Gegner in Reichweite, der nicht in `ausser` steht (null = keiner).
func _pp_anderes_ziel(von: Vector2, weite: float, ausser: Array) -> Gegner:
	var bester: Gegner = null
	var beste := INF
	for g in gegner:
		if not is_instance_valid(g) or g._tot or ausser.has(g) or spiel._geschuetzt(g):
			continue
		var d := von.distance_to(g.position)
		if d <= weite and d < beste:
			beste = d
			bester = g
	return bester


## Rammsporn, Raketenkapsel (Kampfgestell) und Zahnräder (Breitwalze) – eigene Takte neben dem Hauptschuss.
func _pp_nebenwirkung(z: Vector2i, pfad: String, werte: Dictionary, von: Vector2, weite: float, dt: float) -> void:
	var n: Dictionary = _pp_neben.get(z, {})
	_pp_neben[z] = n
	var mitte := karte.mitte(z)
	if werte.has("sporn_takt"):
		n["sporn"] = float(n.get("sporn", 0.0)) - dt
		if float(n["sporn"]) <= 0.0:
			var getroffen := false
			var x: Dictionary = spiel.turm_pfade.kreuz("pliplop", z, "breitwalze+kampfgestell")
			for g in gegner.duplicate():
				if not is_instance_valid(g) or g._tot or spiel._geschuetzt(g) or bool(g.daten.get("fernkampf", false)):
					continue
				if mitte.distance_to(g.position) > Werte.ZELLE * 1.15:
					continue
				g.nimm_schaden(float(werte["sporn_schaden"]) * float(x.get("sporn_mal", 1.0)))
				if x.is_empty() and is_instance_valid(g) and not g._tot and not BrakkFortschritt.gross(g):
					_pp_stoss(g, mitte, float(werte["sporn_stoss"]) * Werte.ZELLE)
				getroffen = true
			if getroffen:
				n["sporn"] = float(werte["sporn_takt"])
				effekte.welle(mitte, Werte.ZELLE * 0.7, Color("7fe0ff"), "funk", 0.3)
				Ton.am_ort(spiel, "tc-heavy", mitte)
			else:
				n["sporn"] = 0.0
	if werte.has("raketen_takt"):
		n["raketen"] = float(n.get("raketen", 0.0)) - dt
		if float(n["raketen"]) <= 0.0:
			var ziele: Array = []
			while ziele.size() < int(werte["raketen"]):
				var g := _pp_anderes_ziel(von, weite + Werte.ZELLE, ziele)
				if g == null:
					break
				ziele.append(g)
			if ziele.is_empty():
				n["raketen"] = 0.0
			else:
				n["raketen"] = float(werte["raketen_takt"])
				Ton.am_ort(spiel, "tc-arc", von)
				for i in ziele.size():
					var g: Gegner = ziele[i]
					var start := von + Vector2(-6.0 + 4.0 * i, -14.0)
					effekte.leuchtschuss(start, 26.0, g.position, 8.0, Color("e8fdff"), 0.25 + 0.05 * i, 4.0)   # Spitzen cyan/weiß
					spiel.flaechenschaden(g.position, float(werte["raketen_flaeche"]) * Werte.ZELLE, float(werte["raketen_schaden"]), Color("7fe0ff"))
	if werte.has("zahn_dps"):
		for g in gegner.duplicate():
			if not is_instance_valid(g) or g._tot or spiel._geschuetzt(g):
				continue
			if mitte.distance_to(g.position) <= Werte.ZELLE * 1.15:
				g.nimm_schaden(float(werte["zahn_dps"]) * dt, true)


## Breitwalzen-Liste für die Gegner und das Rollen – einmal je Takt (main._physics_process, auch in der Bauphase).
func pp_takt(delta: float) -> void:
	_walzen.clear()
	karussell.tick(delta)   # auch in der Bauphase: der Spieler sieht, an wen sich die Reiter binden
	for z: Vector2i in karte.turm_art:
		if str(karte.turm_art[z]) != "pliplop" or karte.ausbau.get(z, Karte.FREI) != Karte.TURM:
			continue
		var w := pp_werte(z)
		if bool(w.get("halten", false)) and not karte.pp_ko.has(z) and not pp_rollt.has(z):
			_walzen.append(z)
			if not pp_leben.has(z):
				pp_leben[z] = pp_leben_max(z)
	for alt: Vector2i in pp_rollt.keys():
		_pp_roll_weiter(alt, delta)


## [E] der Figur: PliPlop von `alt` nach `neu` rollen lassen. false = kein Weg/nicht erlaubt.
## `flug` > 0: er fliegt in so vielen Sekunden geradewegs hin („Schleuderplop“).
func pp_rolle_los(alt: Vector2i, neu: Vector2i, flug: float = 0.0) -> bool:
	if pp_rollt.has(alt) or FigurIrrtuermer.pp_grund_auf(karte, alt, neu) != "":
		return false
	var weg := _pp_rollweg(alt, neu)
	var punkte: Array[Vector2] = []
	for c: Vector2i in weg:
		punkte.append(karte.mitte(c))
	var laenge := 0.0
	for i in range(1, punkte.size()):
		laenge += punkte[i - 1].distance_to(punkte[i])
	if flug > 0.0:
		punkte = [karte.mitte(alt), karte.mitte(neu)]
		laenge = punkte[0].distance_to(punkte[1])
	pp_rollt[alt] = {"neu": neu, "punkte": punkte, "s": 0.0, "laenge": laenge, "flug": flug}
	effekte.welle(karte.mitte(alt), Werte.ZELLE * 0.6, Color("8a949f"), "staub", 0.4)
	return true


func _pp_roll_weiter(alt: Vector2i, delta: float) -> void:
	var r: Dictionary = pp_rollt[alt]
	if not FigurIrrtuermer.ist_pliplop_auf(karte, alt):
		pp_rollt.erase(alt)   # unterwegs zerstört oder abgerissen
		return
	r["s"] = float(r["s"]) + (Werte.PLIPLOP_ROLL_TEMPO * Werte.ZELLE if float(r["flug"]) <= 0.0 else float(r["laenge"]) / float(r["flug"])) * delta
	if float(r["s"]) < float(r["laenge"]):
		return
	pp_rollt.erase(alt)
	var neu: Vector2i = r["neu"]
	var punkte: Array = r["punkte"]
	pp_ankunft[neu] = (punkte[-1] - punkte[-2]).normalized()
	if not pp_umsetzen(alt, neu):
		pp_ankunft.erase(neu)
		spiel.melde(tr("PliPlop kommt nicht an – das Feld ist inzwischen belegt. Er rollt zurück."), 3.0)
	elif float(r["flug"]) > 0.0 and spiel.kommandant != null and spiel.kommandant.kit is FigurIrrtuermer:
		(spiel.kommandant.kit as FigurIrrtuermer).pp_gelandet(neu)


## Wie hoch der geschleuderte PliPlop gerade fliegt (Bildpunkte, 0 = er rollt).
func pp_flughoehe(alt: Vector2i) -> float:
	if not pp_rollt.has(alt) or float(pp_rollt[alt]["flug"]) <= 0.0:
		return 0.0
	return sin(PI * clampf(float(pp_rollt[alt]["s"]) / maxf(1.0, float(pp_rollt[alt]["laenge"])), 0.0, 1.0)) * 90.0


## Wo der rollende PliPlop von `alt` gerade ist (INF = er rollt nicht) und wohin er fährt.
func pp_roll_punkt(alt: Vector2i) -> Array:
	if not pp_rollt.has(alt):
		return [Vector2.INF, Vector2.ZERO]
	var r: Dictionary = pp_rollt[alt]
	var punkte: Array = r["punkte"]
	var rest := float(r["s"])
	for i in range(1, punkte.size()):
		var a: Vector2 = punkte[i - 1]
		var b: Vector2 = punkte[i]
		var l := a.distance_to(b)
		if rest <= l:
			return [a.lerp(b, rest / maxf(l, 0.001)), (b - a).normalized()]
		rest -= l
	return [punkte[-1], Vector2.DOWN]


## Rollweg über freie Felder (4er-Nachbarschaft); Felder auf dem Gegnerweg kosten PLIPLOP_ROLL_WEG_STRAFE. Ohne Weg:
## gerade Linie (er rollt dann über alles hinweg).
func _pp_rollweg(alt: Vector2i, neu: Vector2i) -> Array[Vector2i]:
	var gegnerweg := {}
	for c: Vector2i in karte.pfad:
		gegnerweg[c] = true
	for r: Dictionary in karte.routen:
		for c: Vector2i in r.get("weg", []):
			gegnerweg[c] = true
	var kosten := {alt: 0}
	var vorher := {}
	var offen: Array = [[0, alt]]
	while not offen.is_empty():
		offen.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var jetzt: Array = offen.pop_front()
		var c: Vector2i = jetzt[1]
		if c == neu:
			break
		if int(jetzt[0]) > int(kosten.get(c, 1 << 30)):
			continue
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if n != neu and not karte.ist_begehbar(n):
				continue
			var k := int(kosten[c]) + (Werte.PLIPLOP_ROLL_WEG_STRAFE if gegnerweg.has(n) else 1)
			if k < int(kosten.get(n, 1 << 30)):
				kosten[n] = k
				vorher[n] = c
				offen.append([k, n])
	var weg: Array[Vector2i] = []
	if not vorher.has(neu):
		return [alt, neu]
	var c := neu
	while c != alt:
		weg.push_front(c)
		c = vorher[c]
	weg.push_front(alt)
	return weg


## PliPlop von `alt` nach `neu` setzen (Daten). Stufe, Pfad, Preis, Leben und Takt ziehen mit. Auf ein freies Feld nimmt er
## seinen Erdwall mit; auf einen einzelnen Erdwall bleibt sein alter Wall leer stehen.
func pp_umsetzen(alt: Vector2i, neu: Vector2i) -> bool:
	if not FigurIrrtuermer.ist_pliplop_auf(karte, alt) or FigurIrrtuermer.pp_grund_auf(karte, alt, neu) != "":
		return false
	var stufe: Variant = karte.turm_stufe.get(alt)
	var pfad: Variant = karte.turm_faehigkeit.get(alt)
	var preis: Variant = karte.pp_preis.get(alt)
	var neben: Variant = karte.pp_neben.get(alt)
	var ko := karte.pp_ko.has(alt)
	var leben_alt: float = karte.leben.get(alt, 0.0)
	var gepanzert := karte.panzer.has(alt)
	var takt: Variant = abkling.get(alt)
	var schild: Variant = karte.turm_schild.get(alt)   # Schild aus dem Entzugspuls (I1) zieht mit
	var pl: Variant = pp_leben.get(alt)
	if karte.inhalt(neu) == Karte.FREI:
		var bezahlt: Variant = spiel._bezahlt.get(alt)
		var gratis: bool = spiel._gratis.has(alt)
		karte.entferne(alt)
		spiel._bezahlt.erase(alt)
		spiel._gratis.erase(alt)
		karte.setze(neu, Karte.WALL)
		karte.leben[neu] = leben_alt
		if gepanzert:
			karte.panzer[neu] = true
		if bezahlt != null:
			spiel._bezahlt[neu] = bezahlt
		if gratis:
			spiel._gratis[neu] = true
	else:
		karte.ausbau.erase(alt)
		karte.turm_art.erase(alt)
		karte.turm_stufe.erase(alt)
		karte.turm_faehigkeit.erase(alt)
		karte.pp_preis.erase(alt)
		karte.pp_ko.erase(alt)
		karte.pp_neben.erase(alt)
		karte.stuetzen.erase(alt)
		karte.pruefe_stuetzen()
	karte.baue_aus(neu, Karte.TURM, "pliplop")
	if stufe != null:
		karte.turm_stufe[neu] = stufe
	if pfad != null:
		karte.turm_faehigkeit[neu] = pfad
	if preis != null:
		karte.pp_preis[neu] = preis
	if neben != null:
		karte.pp_neben[neu] = neben
	if ko:
		karte.pp_ko[neu] = true
	abkling.erase(alt)
	if takt != null:
		abkling[neu] = takt
	pp_leben.erase(alt)
	if pl != null:
		pp_leben[neu] = pl
	_pp_neben.erase(alt)
	karussell.loese(alt)
	karte.turm_schild.erase(alt)
	if schild != null:
		karte.turm_schild[neu] = schild
	effekte.welle(karte.mitte(neu), Werte.ZELLE * 0.7, Color("8a949f"), "staub", 0.45)
	karte.queue_redraw()
	return true


## Schockwelle: Gegner vom Turm wegstoßen, höchstens bis vor ein Hindernis.
func _pp_stoss(g: Gegner, von: Vector2, weite: float) -> void:
	var richtung := (g.position - von).normalized()
	if richtung == Vector2.ZERO:
		richtung = Vector2.LEFT
	var ziel := g.position
	var s := 0.0
	while s < weite:
		s = minf(weite, s + 4.0)
		var neu := g.position + richtung * s
		if not karte.ist_begehbar(karte.zelle_bei(neu)):
			break
		ziel = neu
	if ziel != g.position:
		effekte.strahl(g.position, ziel, Color("9be37b"), 2.0)
		g.position = ziel
		g.plane_neu()
