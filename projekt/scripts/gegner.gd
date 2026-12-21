class_name Gegner
extends Node2D
## Angreifer einer Welle. Nimmt den billigsten Weg zur Basis und reißt ein, was den Weg versperrt.
## Nahkämpfer beißen Bodentruppen in Reichweite. Fernkämpfer beschießen im Laufen
## Truppen in Stellungen und sichtbare Bodentruppen.
##
## Sonderregeln je nach daten["rolle"]:
##   "fahne"      – geht dem Trupp voran und macht ihn 30 % schneller, kämpft nicht, nimmt Checkpoints schneller ein
##   "sprenger"   – läuft zum Erdwall mit der größten Abkürzung und sprengt ihn
##   "rauch"      – wirft Rauch auf Stellungen
##   "belagerung" – fährt zum nächsten Erdwall nach der Zone mit Stellung/Turm in der Nähe, dockt an, setzt Myr-Drohnen ab
##   "enterer"    – Myr-Drohne: läuft auf den Wällen und greift Stellungen im Nahkampf an

var _ziel_ist_fabrik := false       # Sprenger ohne lohnenden Erdwall: sein Ziel ist eine Fabrik
var spiel: Node
var karte: Karte
var typ := ""
## Sprenger und Myr-Drohne schauen in ihren Blättern nach links (alle anderen nach rechts): Spiegelung umdrehen (16.11.).
const BLICKT_LINKS := ["sprenger", "enterer"]
var _blickt_links := false
var rolle := ""
var daten: Dictionary
var leben := 1.0
var max_leben := 1.0
var heilsperre_bis := 0            # Brakk-Mode, Zeitlupe mit Brandring – bis dahin (ms) heilt kein Sanitäter
var leben_faktor := 1.0

var trupp: Array = []               # alle Mitglieder des eigenen Trupps (gemeinsame Liste)
var form_tempo := 0.0              # in Aufstellung (formation.gd): gemeinsames Tempo des Trupps bis zum ersten Treffer, 0 = frei
var form_quer := 0.0               # … Platz quer zur Laufrichtung (Pixel)
var locker := false                 # lockere Formation – hält mehr Abstand zu anderen Gegnern

var _ziel := 0                      # nächstes Ziel auf der Route: Checkpoint Nummer _ziel, danach die Basis
var _weg: Array[Vector2i] = []
var _index := 0
var _abkling := 0.0
var _versatz := Vector2.ZERO
var _sprite: Figur
var _treffer := 0.0
var _tot := false

# Sonderregeln
var _zuendung := -1.0               # Sprenger: Sekunden, die er schon an seinem Ziel zündet (-1 = noch nicht angekommen)
var _sonderziel := Karte.KEINE      # Sprenger / Belagerungsturm: der angepeilte Erdwall
var _sonderweg: Array[Vector2i] = []
var _sonder_index := 0
var _sonder_plan_in := 0.0
var _angedockt := -1.0              # Belagerungsturm: Sekunden seit dem Andocken (-1 = noch unterwegs)
var _abgesetzt := 0
var _auf_wall := false              # Myr-Drohne: läuft noch oben auf den Wällen
var _wall_zelle := Karte.KEINE
var _leerlauf := 0.0                # Myr-Drohne: Sekunden ohne Ziel auf dem Wall
var _brut: Array = []               # Belagerungsturm: seine abgesetzten Myr-Drohnen
var vorstoss := false               # Belagerungsturm in Phase 2 – ausgebrannt, rückt im Nahkampf vor
var _war_angedockt := false         # hat schon einmal angedockt (fällt dann sein Wall ohne neues Dock: Vorstoß)
var geworfen := false               # von der Wurf-Schleuder hinter die vordere Front geworfen
var markiert := 0.0                 # Sekunden: von einem Scharfschützen markiert, nimmt mehr Schaden
var markier_faktor := Werte.MARKIERUNG_FAKTOR   # so viel mehr Schaden nimmt er markiert (Brakks Zielring: weniger)
var pfand := 1.0   # Pauls Pfändung (PaulMisch): so viel mehr Schaden nimmt er im Siegel-Feld, von allem
var markiert_brakk := false          # die Markierung kommt von Brakks Zielring – Brakks eigene Treffer zählen dann nicht mit
var gebremst := 0.0                 # Sekunden: von Plasmagel verlangsamt
var furche := 0.0                   # Sekunden – steht in der Furche einer Feuerwalze (Batterie), langsamer
var sondenblick_bis := 0            # Brakk-Mode – von Sonde 7s Sondenblick gesehen bis dahin (ms): Truppen +25 %
var frost_tempo := 1.0              # wie stark der letzte Frostpuls bremst (Stufe 2 stärker)
var gefroren := 0.0                 # Sekunden: vom Frostturm verlangsamt (schwächer als Plasmagel)
var eingefroren := 0.0              # Sekunden: Schockfrost – steht ganz still
var sproede := 0.0                  # Sekunden: Sprödes Eis – nimmt mehr Schaden
# Stufen v2 (stufen_v2.gd) – ohne Experimente bleibt alles leer
var betaeubt := 0.0:   # Sekunden: Späher – steht still und tut nichts
	set(v):
		betaeubt = _cc(betaeubt, v)
var angehalten := 0.0:   # Sekunden: Lafette – bleibt stehen, kämpft weiter
	set(v):
		angehalten = _cc(angehalten, v)
var offen := 0.0                    # Sekunden: Bresche – kein Frontschild, Panzer um offen_panzer kleiner (INF = ganz weg)
var offen_panzer := INF
var gelaehmt := 0.0                 # Sekunden: Frostlähmung – greift langsamer an, hält Checkpoints langsamer, heilt schlechter
var still_konto: Array = []         # Deckel für Stillstand (TurmPfade.stillstand): [Kampfsekunde, Sekunden]
var v2z := {}                       # Panzer-Splitter, Ionen und Sperrfristen
var klon := false                   # aus der Klonmaschine: keine Prämie, wird nicht noch einmal geklont
var _panzer_blitz := 0.0   # Panzerung: Aufblitzen nach einem Treffer
var wartet := false                 # gebündelt: wartet in der Zone, bis sein Trupp vollständig ist
var warte_noch := 0.0               # gestaffelt: so viele Sekunden nach dem Losgehen der Schildträger
var _im_gefecht := 0.0              # Fernkämpfer: schießt gerade -> läuft langsamer
var _eingekeilt := 0.0             # so lange kommt er gerade an keiner Mauerkante vorbei
var _letzte_frei := Karte.KEINE    # letztes freie Feld, auf dem er stand (Rettung, falls er doch in eine Mauer gerät)
var ohne_treffer := 0.0           # Sekunden seit dem letzten Treffer (Aufräumen: niemand erreicht ihn mehr)
var draussen := 0.0               # Sekunden außerhalb der Zone (16.11.: frisch Gestartete zählen beim Aufräumen nicht)
var blick := Vector2.RIGHT          # Laufrichtung (Schildträger: dorthin zeigt sein Schild)
var ohne_cp := -1                   # diesen Checkpoint läuft er nicht an (-1 = alle)
var alle_checkpoints := false       # Gegenangriff in Befehl 24: läuft auch über schon eingenommene Checkpoints
# Brakk-Mode (19.11.): Elite-Trupp, Durchbrechen, Sprung der Hunde
var elite := false
var rueckwaerts := 0.0:   # Sekunden – Störsender (Funkturm Stufe 4): läuft auf seinem Weg zurück
	set(v):
		rueckwaerts = _cc(rueckwaerts, v)
var _rueck_weg: Array[Vector2i] = []   # Weg zurück (zum vorigen Checkpoint bzw. Startfeld)
var _rueck_i := 1
var _start_zelle := Vector2i.ZERO
var faehigkeit := ""                 # Myriaden-Elite im Normalmodus – "springer", "rammbock", "feldlazarett", "bohrer"
var _f_phase := 0                    # 0 ruhig, 1 Ankündigung, 2 Ausführung
var _f_t := 0.0
var _f_abkling := 0.0
var _f_genutzt := false              # Rammbock und Feldlazarett: einmal je Leben
var _f_von := Vector2.ZERO
var _f_ziel := Vector2.ZERO
var _f_basis := Vector2.ONE
var _f_y0 := 0.0
var boss := false                   # Boss eines Akts – kommt er durch, ist die Partie verloren
var galopp_rest := 0                # so viele Sprünge über Erdwälle bleiben noch
var _boss_takt := 0.0               # Sekunden bis zum nächsten Ruf des Spawner-Hunds
var _boss_brut: Array = []          # die Hunde, die er gerufen hat (Obergrenze lebender)
var _f_modus := ""                  # Chefarzt – "lazarett" oder "beleben" in der laufenden Ansage
var _bohr_wall := Karte.KEINE       # Bohrmeister – Wall, den er gerade anbohrt
var _beleben_liste: Array = []      # Chefarzt – wen er gerade zurückholt ({typ, pos, ziel})
var rausch := 0.0                   # Sekunden schneller (Sprint hinter dem Wall; E3: Kriegsbanner)
var rausch_faktor := 1.0:   # Elite-Bosse höchstens ELITE_BOSS_RAUSCH_MAX
	set(v):
		rausch_faktor = minf(v, Werte.ELITE_BOSS_RAUSCH_MAX) if boss else v
var pi_ladungen := 0                # Pionier – Ladungen übrig
var _pi_abkling := 0.0
var _pi_fabrik := false             # hat schon eine Fabrik lahmgelegt
var _pi_zurueck := Vector2.INF      # weicht nach der Ladung hierhin zurück
var fa_schild := 0.0                # Feldarzt – Schild übrig
var granate := ""                   # Rauchwerfer – seine Granatsorte (Grenadier: wechselt)
var _granate_nr := 0
var _emp_ziel := Vector2.INF        # Grenadier – wohin die EMP-Granate fliegt
var teilt := 0                      # Drohne der Schwarmmutter – zerfällt beim Tod in so viele kleine
var _gedockt: Dictionary = {}       # Festung – Wallstücke, an denen sie schon angedockt hat
var _dock_wall := Karte.KEINE
var _fa_ruhe := 0.0                 # Sekunden ohne Treffer
var elite_bild := false             # eigenes Elite-Blatt statt Tönung und Krönchen (BrakkElitebild)
const SPRENGER_TICK := 0.5          # Sekunden zwischen zwei Ticks des Sprengers am Ziel
var _aufgehalten := 0.0             # so lange kämpft er schon gegen dieselbe Bodentruppe
var _durchbruch := 0.0              # Sekunden: nach dem Durchbrechen stärker
var _boden_frei := 0.0              # Sekunden: Bodentruppen halten ihn nicht auf (nach Sprung oder Durchbruch)
var _sprung_abkling := 0.0


func start(p_spiel: Node, p_karte: Karte, p_typ: String, p_leben_faktor: float, start_zelle: Vector2i, erstes_ziel: int) -> void:
	spiel = p_spiel
	karte = p_karte
	typ = p_typ
	_blickt_links = typ in BLICKT_LINKS
	daten = Werte.gegner_daten(typ)   # mit den Werte-Mods einer eigenen Karte
	rolle = daten["rolle"]
	leben_faktor = p_leben_faktor
	var grund := Werte.GEGNER_GRUND_LEBEN if Werte.plan_runde(int(spiel.welle)) >= Werte.GRUND_LEBEN_AB_RUNDE else 0.0   # Grund-Leben erst ab Runde 6
	max_leben = (float(daten["leben"]) + grund) * leben_faktor
	leben = max_leben
	var v := Werte.VERSATZ * Werte.ZELLE
	_versatz = Vector2(Zufall.von_bis(-v, v), Zufall.von_bis(-v, v))
	_ziel = erstes_ziel
	_start_zelle = start_zelle
	position = karte.mitte(start_zelle) + _versatz
	_sprite = Figur.new()
	add_child(_sprite)
	_sprite.einrichten(daten)
	if rolle == "enterer":
		# Myr-Drohnen beginnen oben auf dem Wall
		_auf_wall = true
		_wall_zelle = start_zelle
		position = karte.mitte(start_zelle) + Vector2(0, -12)
	plane_neu()


## Ein Trupp bleibt zusammen: alle laufen so schnell wie das langsamste lebende Mitglied.
## Führt ein Fahnenträger den Trupp an, stürmen alle in seinem Tempo.
func tempo() -> float:
	var t := _tempo_ungebremst()
	if eingefroren > 0.0 or betaeubt > 0.0 or angehalten > 0.0:
		return 0.0
	if form_tempo > 0.0:
		pass   # in Aufstellung: alle gleich schnell, niemand eilt vor oder bleibt zurück
	elif _im_gefecht > 0.0 and daten["fernkampf"]:
		t *= Werte.FERNKAMPF_GEFECHT_TEMPO
	elif rolle == "schild":
		t *= _schild_gleichschritt()
	elif rolle == "sani":
		t *= _sani_bremse()   # hält sich hinter der Spitze seines Trupps
	var r := t
	if gebremst > 0.0:
		r = t * Werte.PLASMAGEL_TEMPO
	elif gefroren > 0.0:
		r = t * (frost_tempo if frost_tempo < 1.0 else float(Werte.TURMARTEN["frost"]["bremse_tempo"]))
	if furche > 0.0:
		r *= float(Werte.BATTERIE_WERTE["f3_furche_tempo"])   # Feuerwalze – zerwühlter Boden
	# Sumpf bremst zusätzlich, zusammen aber nie unter SUMPF_MIN_TEMPO (schon Langsameres bleibt);
	# Eis beschleunigt
	var s: float = karte.boden_tempo(position) if not _auf_wall else 1.0
	if s < 1.0:
		r = minf(r, maxf(r * s, t * Werte.SUMPF_MIN_TEMPO))
	elif s > 1.0:
		r *= s
	if rausch > 0.0:
		r *= rausch_faktor   # Sprint hinter dem Wall; E3: Banner, Schlachtruf, Aufputsch
		r = minf(r, float(daten["tempo"]) * Werte.TEMPO_DECKEL)   # E3: Tempo-Deckel
	return r


## Ein Schildträger mit Battlesphären im Trupp läuft knapp vor ihnen: Ist er weiter als SCHILD_VORSPRUNG vor
## der hintersten Sphäre, passt er sich ihrem (beim Schießen langsamen) Tempo an oder wartet. Hinter ihnen holt er auf.
## Brakk-Mode: Elite-Trupp – eingefärbt, größer, mehr Leben und Schaden, Treffer streifen Truppen in der Nähe.
func mache_elite() -> void:
	elite = true
	max_leben *= Werte.BRAKK_ELITE_LEBEN
	leben = max_leben
	scale = Vector2.ONE * 1.25
	elite_bild = BrakkElitebild.anziehen(_sprite)
	queue_redraw()


## Boss eines Akts – viel Leben, Panzerung, langsam, groß; eigene Fähigkeit "boss_<typ>".
## `beute`: Prämie (Grundbetrag wie daten["praemie"]; Anführer- und Geld-Faktoren kommen wie bei jedem Gegner dazu).
func mache_boss(t: String, beute: int) -> void:
	boss = true
	daten = daten.duplicate()   # nicht die gemeinsamen Werte der Art ändern
	daten["praemie"] = beute
	daten["panzerung"] = float(Werte.ELITE_BOSS_PANZER.get(t, 0.0))
	daten["tempo"] = float(daten["tempo"]) * float(Werte.ELITE_BOSS_TEMPO.get(t, 1.0))
	max_leben *= float(Werte.ELITE_BOSS_LEBEN.get(t, 10.0)) * (float(Werte.ELITE_BOSS_HELDEN.get(t, Werte.ELITE_BOSS_HELDEN_SONST)) if str(spiel.phantom_modus) == "" else 1.0)
	leben = max_leben
	scale = Vector2.ONE * Werte.ELITE_BOSS_GROESSE
	elite_bild = BrakkElitebild.anziehen(_sprite)
	faehigkeit = "boss_" + t
	galopp_rest = 0
	# Startzeiten der Fähigkeiten: erst die allgemeinen, die Typen darunter setzen ihre eigenen
	_boss_takt = Werte.SPAWNER_TAKT if t == "hund" else Werte.CHEFARZT_BELEBEN_TAKT
	_f_abkling = 1.0
	if t == "sprenger":
		rolle = "bohrmeister"   # läuft wie ein normaler Gegner, sprengt nur mit seiner Fähigkeit (stirbt nicht daran)
	if t == "sphaere":
		daten["reichweite"] = Werte.BELAGERER_WEIT   # E3: Belagerer – nur Gebäude, weiter
		_f_abkling = 6.0
	if t == "rauch":
		daten["reichweite"] = Werte.GRENADIER_WEIT   # E3: Grenadier
		daten["abklingzeit"] = Werte.GRENADIER_TAKT
		_f_abkling = Werte.EMP_TAKT
	if t == "fahne":
		_f_abkling = Werte.SCHLACHTRUF_TAKT
	if t == "belagerung":
		# E4: Festung – läuft den Gegnerweg (kein Andocken wie der Belagerungsturm), schlägt im Nahkampf
		rolle = "festung"
		daten["schaden"] = float(daten.get("vorstoss_schaden", 20.0))
		daten["abklingzeit"] = float(daten.get("vorstoss_abklingzeit", 1.5))
		daten["reichweite"] = float(daten.get("vorstoss_reichweite", 0.9))
		_boss_takt = Werte.FESTUNG_NACH_TAKT
		_f_abkling = 0.5
	if t == "schwarm":
		_boss_takt = Werte.MUTTER_PULS_TAKT
	queue_redraw()


## Nahkampf gegen Bodentruppen? Bosse laufen an ihnen vorbei (Werte.ELITE_BOSS_KAEMPFT, z. B. der Spawner-Hund kämpft).
func kaempft_gegen_truppen() -> bool:
	return not boss or bool(Werte.ELITE_BOSS_KAEMPFT.get(typ, false))


## Ruf des Spawner-Hunds – neue Hunde an seiner Stelle (ohne Beute), höchstens SPAWNER_MAX_LEBEND zugleich.
func _boss_tick(delta: float) -> void:
	_boss_takt -= delta
	if _tot:
		return
	if faehigkeit == "boss_belagerung" and _boss_takt <= 0.0:
		_boss_takt = Werte.FESTUNG_NACH_TAKT   # E4: solange sie lebt, alle 20 s zwei Drohnen auf den nächsten Wall
		var w := _naechster_wall(3)
		if w != Karte.KEINE:
			for i in Werte.FESTUNG_NACH_DROHNEN:
				spiel.setze_enterer_ab(w, leben_faktor, _ziel)
		return
	if faehigkeit == "boss_schwarm" and _boss_takt <= 0.0:
		_boss_takt = Werte.MUTTER_PULS_TAKT   # E4: Pulsschlag – zwei Drohnen nach vorn geworfen
		spiel.elitewellen.drohnen_werfen(position, _ziel, Werte.MUTTER_PULS, true, 0)
		spiel.effekte.welle(position, Werte.ZELLE * 1.2, Color("ff7ad9"), "staub", 0.4)
		return
	if faehigkeit != "boss_hund":
		return
	if _boss_takt > 0.0:
		return
	_boss_takt = Werte.SPAWNER_TAKT
	_boss_brut = _boss_brut.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not (g as Gegner)._tot)
	var hier := karte.zelle_bei(position)
	if not karte.ist_frei(hier):
		hier = karte.freier_nachbar(hier)
	if hier == Karte.KEINE:
		return
	var neu: Array = []
	for i in mini(Werte.SPAWNER_ANZAHL, Werte.SPAWNER_MAX_LEBEND - _boss_brut.size()):
		var g: Gegner = spiel._neuer_gegner("hund", hier, _ziel)
		g.klon = true   # keine Beute
		g.trupp = neu
		neu.append(g)
		_boss_brut.append(g)
	if not neu.is_empty():
		spiel.effekte.welle(position, Werte.ZELLE * 1.2, Color("ff4d6d"), "staub", 0.5)
		Ton.am_ort(spiel, "hund_bellen", position, "hit-thud")


## Der Boss ist gefallen – das Special des Akts erlischt (eine laufende Ausführung endet noch).
func special_aus() -> void:
	match faehigkeit:
		"galopp":
			galopp_rest = 0
		"rammbock_l":
			_f_genutzt = true
		"pionier":
			if _f_phase == 0 and _zuendung < 0.0:
				faehigkeit = ""   # wieder ein gewöhnlicher Sprenger
				pi_ladungen = 0
				_pi_zurueck = Vector2.INF
		"feldarzt":
			faehigkeit = ""
			fa_schild = 0.0
		"splitter":
			faehigkeit = ""
		"banner":
			_f_genutzt = true
		"granate":
			if _f_phase == 0:
				faehigkeit = ""
				granate = ""
	queue_redraw()


## Der Pionier hat seine Ladung gezündet – er lebt weiter, weicht zurück und braucht eine Weile für die nächste.
func pionier_gezuendet(ziel: Vector2i, an_fabrik: bool) -> void:
	pi_ladungen -= 1
	_pi_fabrik = _pi_fabrik or an_fabrik
	_pi_abkling = Werte.PIONIER_ABKLING
	_zuendung = -1.0
	_sonderziel = Karte.KEINE
	_tot = false
	var weg := (position - karte.mitte(ziel)).normalized()
	if weg == Vector2.ZERO:
		weg = Vector2.LEFT
	_pi_zurueck = Vector2.INF
	for i in range(4, 0, -1):
		var p := position + weg * Werte.ZELLE * Werte.PIONIER_RUECKZUG * (i / 4.0)
		var z := karte.zelle_bei(p)
		if karte.in_karte(z) and karte.ist_frei(z):
			_pi_zurueck = p
			break
	if pi_ladungen <= 0:
		faehigkeit = ""
		rolle = "pionier_leer"   # ohne Ladungen ein gewöhnlicher Läufer zur Basis (kämpft nicht)
	queue_redraw()


## Biss des Spawner-Hunds – Bodentruppen (nicht in Stellung) im Umkreis.
func _boss_biss_opfer() -> Array:
	var aus: Array = []
	var r := Werte.SPAWNER_BISS_RADIUS * Werte.ZELLE
	for e in spiel.einheiten:
		if is_instance_valid(e) and e.am_boden() and not e.in_stellung() and e.position.distance_to(position) <= r:
			aus.append(e)
	return aus


func _boss_biss() -> void:
	var r := Werte.SPAWNER_BISS_RADIUS * Werte.ZELLE
	for e in _boss_biss_opfer():
		e.nimm_schaden(Werte.SPAWNER_BISS_SCHADEN)
	spiel.effekte.welle(position, r, Color("ff4d6d"), "staub", 0.35)
	_sprite.angriff(float(daten.get("angriff_dauer", 1.0)))
	Ton.am_ort(spiel, "hit-thud", position)


## Sturmstoß des Walls – alles am Boden (nicht in Stellung) im Umkreis fliegt zurück, Hunde dahinter sprinten.
func _wall_stoss() -> void:
	var r := Werte.WALL_STOSS_WEIT * Werte.ZELLE
	var n := 0
	for e in spiel.einheiten:
		if not is_instance_valid(e) or not e.am_boden() or e.in_stellung() or e.position.distance_to(position) > r:
			continue
		var richtung: Vector2 = (e.position - position).normalized()
		if richtung == Vector2.ZERO:
			richtung = blick
		var ziel: Vector2 = e.position
		for i in range(1, 5):
			var p: Vector2 = e.position + richtung * Werte.WALL_STOSS_WEG * Werte.ZELLE * (i / 4.0)
			var z := karte.zelle_bei(p)
			if not karte.in_karte(z) or not karte.ist_frei(z) or z.x < Werte.ZONE_SPALTEN:
				break
			ziel = p
		if ziel != e.position:
			spiel.effekte.linie(e.position, ziel, Color("ffb347"))
			e.position = ziel
			e._punkte.clear()
			e._plan_in = 0.0
			n += 1
	for g in spiel.gegner:
		if is_instance_valid(g) and g.typ == "hund" and not g._tot and g.position.distance_to(position) <= Werte.WALL_SPRINT_WEIT * Werte.ZELLE:
			g.rausch = maxf(g.rausch, Werte.WALL_SPRINT_SEK)
			g.rausch_faktor = maxf(g.rausch_faktor if g.rausch > 0.0 else 1.0, Werte.WALL_SPRINT_TEMPO)
	spiel.effekte.welle(position, r, Color("ff8a3a"), "staub", 0.45)
	Ton.spiele(spiel, "hit-boom")
	if n > 0:
		spiel.melde(tr("Sturmstoß: %d Truppen zurückgeworfen!") % n, 3.0)


## Bohrmeister – ein Wall neben ihm, hinter dem sein Weg kürzer wird (wie der Galopp-Sprung, aber bis zu
## BOHR_TIEFE Wälle tief). Liefert den ersten Wall oder KEINE.
func _bohr_ziel() -> Vector2i:
	var hier := karte.zelle_bei(position)
	if hier.x < Werte.ZONE_SPALTEN or _weg.is_empty():
		return Karte.KEINE
	var rest := _weg.size() - _index
	var ziel_zelle: Vector2i = _weg[_weg.size() - 1]
	var bestes := Karte.KEINE
	var beste := rest - 2
	for n: Vector2i in [Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT]:
		var w := hier + n
		if not karte.in_karte(w) or karte.inhalt(w) != Karte.WALL:
			continue
		var l := w + n
		var tiefe := 1
		while tiefe < Werte.BOHR_TIEFE and karte.in_karte(l) and karte.inhalt(l) == Karte.WALL:
			l += n
			tiefe += 1
		if not karte.in_karte(l) or not karte.ist_frei(l) or karte.ist_basis(l) or l.x < Werte.ZONE_SPALTEN:
			continue
		var weg := karte.gegner_weg(typ, l, ziel_zelle)
		if weg.is_empty():
			continue
		if weg.size() + tiefe < beste:
			beste = weg.size() + tiefe
			bestes = w
	return bestes


func _bohr_sprengen() -> void:
	var w := _bohr_wall
	_bohr_wall = Karte.KEINE
	if w == Karte.KEINE or karte.inhalt(w) != Karte.WALL:
		return
	var n := w - karte.zelle_bei(position)
	if n.length_squared() != 1:
		n = Vector2i(clampi(n.x, -1, 1), 0) if absi(n.x) >= absi(n.y) else Vector2i(0, clampi(n.y, -1, 1))
	var felder: Array[Vector2i] = []
	var z := w
	while felder.size() < Werte.BOHR_TIEFE and karte.in_karte(z) and karte.inhalt(z) == Karte.WALL:
		felder.append(z)
		z += n
	for f: Vector2i in felder:
		karte.panzer.erase(f)   # reißt den Wallpanzer mit
		var m := karte.mitte(f)
		for i in 8:
			spiel.effekte.linie(m, m + Vector2.RIGHT.rotated(TAU * i / 8.0) * 44.0, Color("ffb347"))
		karte.schade(f, 100000.0)
		karte.truemmer[f] = Werte.TRUEMMER_SEK
	if Werte.grafik_neu:
		spiel.effekte.fx("spreng", karte.mitte(w) + Vector2(0, 20), 0.6)
	Ton.spiele(spiel, "hit-boom")
	karte.queue_redraw()
	plane_neu()
	spiel.melde(tr("Der Bohrmeister hat %d Erdwälle gesprengt!") % felder.size(), 3.0)


## Chefarzt – wen holt er zurück? Die letzten Gefallenen in seiner Nähe, die vor ihm zuerst.
func _beleben_wahl() -> Array:
	var vor := _laufrichtung()
	if vor == Vector2.ZERO:
		vor = Vector2.RIGHT
	var kandidaten: Array = spiel.elitewellen.gefallene(position, Werte.CHEFARZT_BELEBEN_WEIT * Werte.ZELLE)
	kandidaten.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va: bool = (a["pos"] - position).dot(vor) > 0.0
		var vb: bool = (b["pos"] - position).dot(vor) > 0.0
		if va != vb:
			return va
		return float(a["zeit"]) > float(b["zeit"]))
	return kandidaten.slice(0, Werte.CHEFARZT_BELEBEN_ANZAHL)


func _beleben() -> void:
	var n := 0
	for k: Dictionary in _beleben_liste:
		var z := karte.zelle_bei(k["pos"])
		if not karte.ist_frei(z):
			z = karte.freier_nachbar(z)
		if z == Karte.KEINE:
			continue
		spiel.elitewellen.gefallen_entfernen(k)
		var g: Gegner = spiel._neuer_gegner(str(k["typ"]), z, int(k["ziel"]))
		g.klon = true   # Zurückgeholte geben keine Beute
		g.leben = g.max_leben * 0.5
		g.trupp = [g]
		spiel.effekte.flaeche(g.position, Werte.ZELLE * 0.6, Color("fff3a0"))
		n += 1
	_beleben_liste = []
	if n > 0:
		spiel.melde(tr("Der Chefarzt holt %d Gefallene zurück!") % n, 3.0)


## Splitter der Sphäre – andere Bodentruppen (nicht in Stellung) um die getroffene.
func _splitter(um: Vector2, menge: float, ausser: Einheit) -> void:
	var r := Werte.SPLITTER_RADIUS * Werte.ZELLE
	for e in spiel.einheiten:
		if e != ausser and is_instance_valid(e) and e.am_boden() and not e.in_stellung() and e.position.distance_to(um) <= r:
			e.nimm_fernschaden(menge * Werte.SPLITTER_ANTEIL)
	spiel.effekte.welle(um, r, Color("ff7ad9"), "staub", 0.25)


## Splitter des Belagerers – Fabriken und Batterien neben dem getroffenen Gebäude.
func _splitter_bau(bau: Vector2i, menge: float) -> void:
	for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		karte.beschiesse(bau + n, menge * Werte.SPLITTER_ANTEIL)
	spiel.effekte.welle(karte.mitte(bau), Werte.ZELLE * 1.2, Color("ff7ad9"), "staub", 0.3)


## Kontakt für das Kriegsbanner – Truppen nah dran, oder er steht vor einem versperrenden Wall.
func _banner_kontakt() -> bool:
	var hier := karte.zelle_bei(position)
	if hier.x < Werte.ZONE_SPALTEN:
		return false
	for e in spiel.einheiten:
		if is_instance_valid(e) and e.position.distance_to(position) <= 2.5 * Werte.ZELLE:
			return true
	if _index < _weg.size() and karte.inhalt(_weg[_index]) == Karte.WALL:
		return true
	return steht() and draussen > 3.0


## Belagerer – Ziel der Marke: ein Turm in Reichweite, sonst eine Fabrik oder Batterie.
func _marke_ziel() -> Vector2i:
	var weit := Werte.BELAGERER_WEIT * Werte.ZELLE
	var bestes := Karte.KEINE
	var beste := INF
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == Karte.TURM and not karte.turm_lahm(z):
			var d := position.distance_to(karte.mitte(z))
			if d <= weit and d < beste:
				beste = d
				bestes = z
	if bestes != Karte.KEINE:
		return bestes
	return karte.gebaeude_in_reichweite(position, weit)


## Festung – ein Wall neben ihr, dessen Stück eine Stellung oder einen Turm trägt und an dem sie noch nicht war.
func _dock_ziel() -> Vector2i:
	var hier := karte.zelle_bei(position)
	if hier.x < Werte.ZONE_SPALTEN:
		return Karte.KEINE
	for n: Vector2i in [Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT]:
		var w := hier + n
		if not karte.in_karte(w) or karte.inhalt(w) != Karte.WALL or _gedockt.has(karte.stueck_nr(w)):
			continue
		for z: Vector2i in karte.ausbau:
			if karte.ausbau[z] in [Karte.STELLUNG, Karte.TURM] and Vector2(z - w).length() <= 2.0 and karte.stueck_nr(z) == karte.stueck_nr(w):
				return w
	return Karte.KEINE


## nächster Erdwall in `felder` Umkreis (Nachschub-Drohnen der Festung).
func _naechster_wall(felder: int) -> Vector2i:
	var hier := karte.zelle_bei(position)
	var bestes := Karte.KEINE
	var beste := INF
	for dx in range(-felder, felder + 1):
		for dy in range(-felder, felder + 1):
			var z := hier + Vector2i(dx, dy)
			if karte.in_karte(z) and karte.inhalt(z) == Karte.WALL:
				var d := Vector2(dx, dy).length()
				if d < beste:
					beste = d
					bestes = z
	return bestes


## Schaden dieses Gegners gegen eine Truppe (Brakk-Mode: am Boden mehr, Elite mehr, nach dem Durchbrechen mehr).
func schaden_gegen(e: Einheit, grund: float) -> float:
	var s := grund
	if spiel.elitewellen.wirkt("aufputsch", position):
		s *= Werte.AUFPUTSCH_SCHADEN   # Aufputsch-Granate
	if spiel.brakk_modus:
		if not (e is Kommandant) and e.am_boden():
			s *= Werte.BRAKK_BODEN_SCHADEN
		if elite:
			s *= Werte.BRAKK_ELITE_SCHADEN
		if _durchbruch > 0.0:
			s *= Werte.BRAKK_DURCHBRUCH_STARK
	return s


## Elite: Treffer streift andere Bodentruppen im Umkreis.
func _elite_streif(um: Vector2, menge: float, ausser: Einheit) -> void:
	if not elite:
		return
	var r := Werte.BRAKK_ELITE_FLAECHE * Werte.ZELLE
	spiel.effekte.welle(um, r, Color("ff8a3a"), "staub", 0.35)
	for e in spiel.einheiten:
		if e != ausser and is_instance_valid(e) and e.am_boden() and e.position.distance_to(um) <= r:
			e.nimm_schaden(menge * Werte.BRAKK_ELITE_FLAECHE_ANTEIL)


## Brakk-Mode: aufgehalten von einer Bodentruppe – Hunde springen nach kurzer Zeit darüber, alle anderen Nahkämpfer
## brechen nach BRAKK_DURCHBRUCH_SEK durch (stoßen sie zur Seite und schlagen eine Weile stärker zu). true = er ist weg.
func _durchkommen(opfer: Einheit, delta: float) -> bool:
	_aufgehalten += delta
	var vor := blick
	if _index < _weg.size():
		vor = (karte.mitte(_weg[_index]) - position).normalized()
	if vor == Vector2.ZERO:
		vor = Vector2.RIGHT
	if typ == "hund":
		if _aufgehalten < Werte.BRAKK_SPRUNG_SEK or _sprung_abkling > 0.0:
			return false
		var ziel := opfer.position + vor * Werte.ZELLE * 0.9
		if not karte.ist_frei(karte.zelle_bei(ziel)):
			return false
		_aufgehalten = 0.0
		_sprung_start(opfer, ziel, vor)
		return false   # in diesem Bild noch einmal wie bisher; ab dem nächsten läuft _sprung_weiter
	if _aufgehalten < Werte.BRAKK_DURCHBRUCH_SEK or opfer is Kommandant:
		return false
	_aufgehalten = 0.0
	_durchbruch = Werte.BRAKK_DURCHBRUCH_DAUER
	_boden_frei = 1.5
	var seite := Vector2(-vor.y, vor.x)
	if (opfer.position - position).dot(seite) < 0.0:
		seite = -seite
	var neu := opfer.position + seite * Werte.ZELLE * Werte.BRAKK_DURCHBRUCH_SCHUB
	if karte.ist_frei(karte.zelle_bei(neu)):
		var tw := opfer.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)   # 9a: im Simulationstakt
		tw.tween_property(opfer, "position", neu, 0.2)
	spiel.effekte.welle(position, Werte.ZELLE * 0.8, Color("ff5a3a"), "staub", 0.4)
	return true


# ------------------------------------------------------------------ Hunde-Sprung (22.11., Paul)
# Phasen: 1 Anlauf (ducken, abbrechbar) – 2 Flug (Parabel, gleichmäßig nach vorn) – 3 Erholung (Landung, kein Angriff).
var _sp_phase := 0
var _sp_t := 0.0                    # Sekunden in der Phase
var _sp_gesamt := 0.0               # Sekunden seit dem Anlauf
var _sp_von := Vector2.ZERO
var _sp_ziel := Vector2.ZERO
var _sp_opfer: Einheit = null
var _sp_basis := Vector2.ONE        # Maßstab der Figur vor dem Sprung
var _sp_y0 := 0.0
var sprung_hoch := 0.0              # 0..1: Höhe im Bogen (Schatten schrumpft, Ego-Billboard hebt ab)
var sprung_log := {}                # Phase -> Sekunden seit dem Anlauf (Prüfung: werkzeuge/hundetest.gd)


func springt() -> bool:
	return _sp_phase != 0


func _sprung_start(opfer: Einheit, ziel: Vector2, vor: Vector2) -> void:
	_sp_phase = 1
	_sp_t = 0.0
	_sp_gesamt = 0.0
	_sp_opfer = opfer
	_sp_ziel = ziel
	_sp_basis = _sprite.scale
	_sp_y0 = _sprite.position.y
	sprung_log = {"anlauf": 0.0}
	_sprite.flip_h = (vor.x < 0.0) != _blickt_links   # Blick nach vorn in Sprungrichtung


func _sprung_ende() -> void:
	_sp_phase = 0
	sprung_hoch = 0.0
	_sp_opfer = null
	_sprite.scale = _sp_basis
	_sprite.position.y = _sp_y0


## Ein Bild des Sprungs. true = dieses Bild gehört ganz dem Sprung (kein Laufen, kein Angriff).
func _sprung_weiter(delta: float) -> bool:
	_sp_t += delta
	_sp_gesamt += delta
	_sprite.bewegt(false)
	match _sp_phase:
		1:
			# Anlauf: auf 90 % Höhe und 108 % Breite ducken, Position bleibt stehen. Stirbt die Truppe davor, fällt der Sprung aus.
			var reichweite: float = float(daten["reichweite"]) * Werte.ZELLE * 1.5
			if not is_instance_valid(_sp_opfer) or _sp_opfer.leben <= 0.0 or _sp_opfer.position.distance_to(position) > reichweite:
				_sprung_ende()
				_aufgehalten = 0.0
				return false
			var f := clampf(_sp_t / minf(0.1, Werte.BRAKK_SPRUNG_ANLAUF), 0.0, 1.0)
			_sprite.scale = _sp_basis * Vector2(lerpf(1.0, 1.08, f), lerpf(1.0, 0.9, f))
			if _sp_t >= Werte.BRAKK_SPRUNG_ANLAUF:
				_sp_phase = 2
				_sp_t = 0.0
				_sp_von = position
				_sprung_abkling = Werte.BRAKK_SPRUNG_ABKLING
				_boden_frei = 1.2
				sprung_log["flug"] = _sp_gesamt
			return true
		2:
			# Flug: horizontal gleichmäßig, Höhe als Parabel; im Flug 110 % Höhe und 92 % Breite
			var s := clampf(_sp_t / Werte.BRAKK_SPRUNG_FLUG, 0.0, 1.0)
			position = _sp_von.lerp(_sp_ziel, s)
			sprung_hoch = 4.0 * s * (1.0 - s)
			_sprite.position.y = _sp_y0 - Werte.BRAKK_SPRUNG_HOEHE_PX * sprung_hoch
			_sprite.scale = _sp_basis * Vector2(0.92, 1.10)
			if _sp_t >= Werte.BRAKK_SPRUNG_FLUG:
				position = _sp_ziel
				sprung_hoch = 0.0
				_sprite.position.y = _sp_y0
				_sp_phase = 3
				_sp_t = 0.0
				sprung_log["landung"] = _sp_gesamt
				sprung_log["landepunkt"] = position
				spiel.effekte.welle(position, Werte.ZELLE * 0.5, Color("c9b48a"), "staub", 0.3)   # Staubkringel wie beim Durchbruch
				Ton.spiele(spiel, "tf-earth", -16.0)
			return true
		3:
			# Erholung: kurz gestaucht (88 % Höhe, 112 % Breite), dann zurück
			var st := Werte.BRAKK_SPRUNG_LANDESTAUCH
			var back := clampf((_sp_t - st) / maxf(0.01, Werte.BRAKK_SPRUNG_ERHOLUNG - st), 0.0, 1.0)
			_sprite.scale = _sp_basis * Vector2(lerpf(1.12, 1.0, back), lerpf(0.88, 1.0, back))
			if _sp_t >= Werte.BRAKK_SPRUNG_ERHOLUNG:
				sprung_log["ende"] = _sp_gesamt
				_sprung_ende()
				return false
			return true
	return false


func _schild_gleichschritt() -> float:
	var hinterste: Gegner = null
	for g: Gegner in trupp:
		if g != self and is_instance_valid(g) and g.typ == "sphaere" and g.leben > 0.0:
			if hinterste == null or g.rest_weg() > hinterste.rest_weg():
				hinterste = g
	if hinterste == null or rest_weg() >= hinterste.rest_weg() or warte_noch > 0.0:
		return 1.0   # keine Sphäre dabei, oder er ist (noch) nicht vor ihr
	var abstand := position.distance_to(hinterste.position) / float(Werte.ZELLE)
	if abstand <= Werte.SCHILD_VORSPRUNG:
		return 1.0
	var faktor := Werte.FERNKAMPF_GEFECHT_TEMPO if hinterste._im_gefecht > 0.0 else 1.0
	if abstand > Werte.SCHILD_VORSPRUNG + 0.8:
		faktor *= 0.3   # zu weit vorn: fast stehen bleiben, bis sie aufgeschlossen hat
	return faktor


## Der Sanitäter sprintete vor und starb als Erster. Jetzt bleibt er mindestens ein Feld hinter dem
## vordersten Kämpfer seines Trupps; ist er gleichauf oder vorn, wartet er fast ganz (0 = er steht). Ohne Trupp läuft er frei.
func _sani_bremse() -> float:
	if warte_noch > 0.0:
		return 1.0
	var vorn := 1 << 30
	for g: Gegner in trupp:
		if g != self and is_instance_valid(g) and not g._tot and g.rolle != "sani" and not g._auf_wall:
			vorn = mini(vorn, g.rest_weg())
	if vorn == 1 << 30:
		return 1.0
	var mein := rest_weg()
	if mein <= vorn:
		return 0.0        # gleichauf oder vorn: stehen bleiben, bis die anderen vorbei sind
	if mein <= vorn + 1:
		return 0.35       # dicht dahinter: langsam, damit der Abstand bleibt
	return 1.0


## Einschießen der Battlesphären (19.11.): Feld -> [Treffer, Zeit des letzten Treffers] (Spielzeit).
static var _einschuss := {}

func _einschuss_bonus(z: Vector2i) -> float:
	var jetzt: float = spiel._kampf_sek
	var e: Array = _einschuss.get(z, [0, -999.0])
	if jetzt < float(e[1]) or jetzt - float(e[1]) > Werte.EINSCHUSS_SEK:
		e = [0, jetzt]
	e[0] = int(e[0]) + 1
	e[1] = jetzt
	_einschuss[z] = e
	return minf(Werte.EINSCHUSS_MAX, Werte.EINSCHUSS_JE_TREFFER * float(int(e[0]) - 1))


func _tempo_ungebremst() -> float:
	if form_tempo > 0.0:
		return form_tempo
	# Tempo des Trupps = langsamstes Mitglied, den Fahnenträger nicht mitgezählt (er wartet auf seinen Trupp).
	var t: float = INF if rolle == "fahne" else float(daten["tempo"])
	var fahne_dabei := false
	for g: Gegner in trupp:
		if g.rolle == "fahne":
			fahne_dabei = true
		else:
			t = minf(t, g.daten["tempo"])
	if t == INF:
		return daten["tempo"]   # Fahnenträger ohne Trupp: eigenes Tempo
	if rolle == "fahne":
		return minf(float(daten["tempo"]), t)   # der Bonus gilt nur für die anderen: er selbst läuft ohne
	if spiel.brakk_modus and float(daten["tempo"]) > t and not _an_der_leine(t):
		t = float(daten["tempo"])   # H7b (1.12., Paul): Brakk-Modus – schnelle Mitglieder laufen in ihrem Tempo (Leine siehe unten)
	# Ein Fahnenträger im Trupp oder seine Spur am Boden treibt an (den Belagerungsturm nicht).
	if fahne_dabei or (rolle != "belagerung" and spiel.auf_fahnenspur(position)):
		return t * Werte.FAHNE_BONUS
	return t


## Erster Kontakt: Die Aufstellung löst sich, ab jetzt läuft der Trupp wie jeder andere.
func form_loesen() -> void:
	for g: Variant in trupp:
		if is_instance_valid(g):
			(g as Gegner).form_tempo = 0.0


## H7b (1.12., Paul): nur im Brakk-Modus – liegt dieses Mitglied schon BRAKK_TRUPP_LEINE Felder vor dem langsamsten
## (Tempo `langsam`), hält es dessen Tempo; sonst läuft es in seinem eigenen. Dahinter holt es immer auf.
func _an_der_leine(langsam: float) -> bool:
	for g: Gegner in trupp:
		if not is_instance_valid(g) or g == self or g.rolle == "fahne" or float(g.daten["tempo"]) > langsam:
			continue
		var vorn := _index > g._index or (_index == g._index and _weg.size() > _index and \
			position.distance_to(karte.mitte(_weg[_index])) < g.position.distance_to(karte.mitte(_weg[_index])))
		return vorn and position.distance_to(g.position) >= Werte.BRAKK_TRUPP_LEINE * Werte.ZELLE
	return false


## Bekommt dieser Gegner gerade den Fahnen-Bonus? Dieselbe Bedingung wie in _tempo_ungebremst,
## nur für die Optik (Kupfer-Schweif in effekte.gd).
func im_fahnenbonus() -> bool:
	if rolle == "fahne":
		return false
	for g: Gegner in trupp:
		if g.rolle == "fahne":
			return true
	return rolle != "belagerung" and spiel.auf_fahnenspur(position)


var _stand := 0.0
var _stand_pos := Vector2.INF

func steht() -> bool:
	return _stand >= 0.7


## Die nächsten Felder, über die dieser Gegner laufen wird (ab seinem jetzigen Feld), auch über das nächste Ziel hinaus.
func kommender_weg(hoechstens: int) -> Array[Vector2i]:
	var felder: Array[Vector2i] = []
	if _auf_wall:
		return felder
	for i in range(maxi(_index - 1, 0), _weg.size()):
		felder.append(_weg[i])
		if felder.size() >= hoechstens:
			return felder
	var von: Vector2i = felder[-1] if not felder.is_empty() else karte.zelle_bei(position)
	for k in range(_ziel + 1, karte.checkpoints.size() + 1):
		if k == ohne_cp:
			continue
		var stueck: Array[Vector2i] = karte.gegner_weg("hund", von, karte.ziel_zelle(k))
		for i in range(1, stueck.size()):
			felder.append(stueck[i])
			if felder.size() >= hoechstens:
				return felder
		von = karte.ziel_zelle(k)
	return felder


## Wie weit ist dieser Gegner noch von der Basis entfernt? Kleiner = weiter vorn auf der Hauptlinie.
## (Erst zählt, wie viele Checkpoints noch vor ihm liegen, dann die Felder bis zum nächsten Ziel.)
func rest_weg() -> int:
	if _auf_wall:
		return 1 << 20
	return maxi(karte.checkpoints.size() - _ziel, 0) * 1000 + (_weg.size() - _index)


## Weg ab dem aktuellen Feld neu berechnen (z. B. nachdem ein Wall gefallen ist).
func plane_neu() -> void:
	# Schon eingenommene Checkpoints muss niemand mehr ablaufen: direkt zum nächsten offenen.
	# Der letzte Checkpoint ist Pflicht (14.11.): Zur Basis geht es immer über ihn, auch wenn er schon eingenommen ist.
	if _ziel == ohne_cp:
		_ziel += 1   # Checkpoint der anderen Hälfte auslassen
	if karte.cp_aktiv and not alle_checkpoints:
		while _ziel < karte.checkpoints.size() - 1 and (karte.cp_feind[_ziel] or _ziel == ohne_cp):
			_ziel += 1
	_weg = karte.gegner_weg(typ, karte.zelle_bei(position), karte.ziel_zelle(_ziel))
	_index = 1
	_sonder_plan_in = 0.0   # Sprenger und Belagerungsturm wählen ihr Ziel neu


func _physics_process(_takt: float) -> void:
	var delta := Werte.sim_schritt()   # 9a: feste Schrittweite, unabhaengig von Tempo und Bildrate
	if _tot or not spiel.im_kampf():
		return
	_abkling -= delta * (rausch_faktor if rausch > 0.0 else 1.0) * (_laehmung("laehm_tempo") if gelaehmt > 0.0 else 1.0)   # Rausch – auch schneller zuschlagen
	if offen > 0.0 or gelaehmt > 0.0:
		offen -= delta
		gelaehmt -= delta
		queue_redraw()
	_treffer -= delta
	if _panzer_blitz > 0.0:
		_panzer_blitz -= delta
		if _panzer_blitz <= 0.0:
			queue_redraw()
	if wartet or warte_noch > 0.0 or karte.zelle_bei(position).x < Werte.ZONE_SPALTEN:
		ohne_treffer = 0.0   # in der Zone oder noch wartend: niemand konnte ihn treffen, das zählt nicht
	else:
		ohne_treffer += delta
		draussen += delta
	# Sicherung (17.11.): Ein Gegner am Boden darf nie in einer Mauer oder einem Gebäude stehen – dort sähe und träfe ihn niemand.
	if not _auf_wall:
		var hier := karte.zelle_bei(position)
		if karte.ist_frei(hier) or not karte.in_karte(hier):
			_letzte_frei = hier
		elif _letzte_frei != Karte.KEINE and karte.ist_frei(_letzte_frei):
			position = karte.mitte(_letzte_frei) + _versatz
			plane_neu()
	if wartet:
		_sprite.bewegt(false)
		return
	if warte_noch > 0.0:
		warte_noch -= delta
		_sprite.bewegt(false)
		return
	if rausch > 0.0:
		rausch -= delta
		if rausch <= 0.0:
			rausch_faktor = 1.0
	if faehigkeit == "feldarzt":
		_fa_ruhe += delta   # Schild erneuert sich nach FELDARZT_ERNEUERN s ohne Treffer
		if _fa_ruhe >= Werte.FELDARZT_ERNEUERN and fa_schild < Werte.FELDARZT_SCHILD:
			fa_schild = Werte.FELDARZT_SCHILD
			queue_redraw()
	if faehigkeit != "" and _faehigkeit_weiter(delta):
		return   # Elite-Fähigkeit läuft (Ankündigung oder Ausführung)
	if rueckwaerts > 0.0 and not _auf_wall:
		rueckwaerts -= delta   # Störsender
		_rueckwaerts_schritt(delta)
		if rueckwaerts <= 0.0:
			plane_neu()   # wieder vorwärts, ab dem Feld, auf dem er jetzt steht
		return
	_im_gefecht -= delta
	_durchbruch -= delta
	_boden_frei -= delta
	_sprung_abkling -= delta
	# Steht er (nimmt einen Checkpoint ein, kämpft)? Dann warten Abfänger nicht am Treffpunkt, sondern kommen zu ihm.
	if position.distance_to(_stand_pos) < 2.0:
		_stand += delta
	else:
		_stand = 0.0
		_stand_pos = position
	if rolle == "sprenger":
		queue_redraw()   # Warnzeichen blinkt
	furche -= delta
	if markiert > 0.0 or gebremst > 0.0 or gefroren > 0.0 or eingefroren > 0.0 or sproede > 0.0:
		markiert -= delta
		gebremst -= delta
		gefroren -= delta
		eingefroren -= delta
		sproede -= delta
		queue_redraw()
	_sprite.modulate = (Color(1, 0.86, 0.84) if Werte.grafik_neu else Color(1, 0.55, 0.55)) if _treffer > 0.0 else (Color(0.6, 1.0, 0.75) if gebremst > 0.0 else (Color(0.75, 0.92, 1.0) if gefroren > 0.0 or eingefroren > 0.0 else Color.WHITE))
	if elite:
		if not elite_bild:
			_sprite.modulate *= Color(1.25, 0.72, 0.45)   # Brakk-Mode: Elite – glühend rot-orange (Rückfall ohne Elite-Blatt)
		queue_redraw()
	if vorstoss:
		# Vorstoß – pulsierend rot getönt (Werte bis 1, damit es auch HD-2D zeigt), Lauflicht in _draw
		var p := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 180.0)
		_sprite.modulate *= Color(1.0, 0.5 + 0.2 * p, 0.45 + 0.2 * p)
		queue_redraw()
	if _sp_phase != 0 and _sprung_weiter(delta):
		return   # Hunde-Sprung läuft (Ducken, Flug, Erholung)
	if not v2z.is_empty() or betaeubt > 0.0 or angehalten > 0.0:
		StufenV2.gegner_tick(self, delta)
		if betaeubt > 0.0:
			_sprite.bewegt(false)
			return
	var reichweite: float = daten["reichweite"] * Werte.ZELLE
	if reichweite > 0.0:
		reichweite += karte.anhoehe_bonus(karte.zelle_bei(position)) * Werte.ZELLE   # Anhöhe gilt auch für Gegner

	# Energieschild einer Batterie im Weg: stehen bleiben und draufschlagen, bis er bricht.
	if not _auf_wall:
		var schild: Vector2i = spiel.schild_bei(position)
		if schild != Karte.KEINE:
			_sprite.bewegt(false)
			if _abkling <= 0.0:
				_abkling = daten["abklingzeit"] if daten["schaden"] > 0.0 else Werte.SCHILD_SCHLAG_SEK
				if daten["schaden"] > 0.0:
					_sprite.angriff(_abkling)
				spiel.schade_schild(schild, maxf(float(daten["schaden"]), Werte.SCHILD_MIN_SCHADEN))
			return

	# 0) Sonderregeln. Geben sie true zurück, ist dieser Schritt damit erledigt.
	match rolle:
		"sprenger", "belagerung":
			if not vorstoss and _zum_wall(delta):
				return
		"enterer":
			if _auf_wall:
				_auf_dem_wall(delta, reichweite)
				return
		"rauch":
			_wirf_rauch(reichweite)
		"sani":
			_heile(reichweite)

	# 1) Ziel in Reichweite? Nahkämpfer bleiben stehen und kämpfen.
	if daten["fernkampf"]:
		# Fernkämpfer schießen im Laufen und halten dafür nicht an.
		# Ziele der Reihe nach: Truppen in Stellungen, dann Fabriken und Batterien, dann Bodentruppen
		var nur_bau := faehigkeit == "boss_sphaere"   # der Belagerer schießt nur auf Gebäude
		var ziel: Einheit = null if nur_bau else spiel.fernziel(position, reichweite, 1)
		var bau := Karte.KEINE
		if ziel == null:
			bau = karte.gebaeude_in_reichweite(position, reichweite)
			if bau == Karte.KEINE and not nur_bau:
				ziel = spiel.fernziel(position, reichweite, 2)
		if ziel != null or bau != Karte.KEINE:
			_im_gefecht = 0.4   # beim Schießen läuft sie nur langsam weiter
		if _abkling <= 0.0 and (ziel != null or bau != Karte.KEINE):
			_abkling = daten["abklingzeit"]
			if typ == "sphaere":
				# eingeschossenes Feld: schneller feuern (bis +50 % Schüsse je Sekunde)
				var zf: Vector2i = karte.zelle_bei(ziel.position) if ziel != null else bau
				_abkling = float(daten["abklingzeit"]) / (1.0 + _einschuss_bonus(zf))
			_sprite.angriff(_abkling)
			if typ == "sphaere":
				Ton.am_ort(spiel, "sphaere", position)
			if ziel != null and spiel.brakk_geschosse != null and spiel.brakk_geschosse.ist_brakk(ziel):
				# auf Brakk fliegt ein echtes Geschoss (ausweichbar)
				spiel.brakk_geschosse.schiesse_vorblitz(self, "sph", position + Vector2(0, -6), 0.5, schaden_gegen(ziel, float(daten.get("schaden_einheit", daten["schaden"]))), typ, "")   # mit Aufblitzen vorher
			elif ziel != null:
				spiel.schuss(position + Vector2(0, -6), ziel.position, Color("ff7ad9"))
				var s := schaden_gegen(ziel, float(daten.get("schaden_einheit", daten["schaden"])))
				ziel.nimm_fernschaden(s)   # Fernschuss (Ruine deckt)
				_elite_streif(ziel.position, s, ziel)
				if faehigkeit == "splitter" and ziel.am_boden() and not ziel.in_stellung():
					_splitter(ziel.position, s, ziel)
			else:
				spiel.schuss(position + Vector2(0, -6), karte.mitte(bau), Color("ff7ad9"))
				karte.beschiesse(bau, daten["schaden"])
				if faehigkeit == "boss_sphaere":
					_splitter_bau(bau, float(daten["schaden"]))   # Belagerer – Splitter nur gegen Gebäude
	elif daten["schaden"] > 0.0 and kaempft_gegen_truppen():
		var opfer: Einheit = null if _boden_frei > 0.0 else spiel.naechste_bodeneinheit(position, reichweite)
		if opfer != null and spiel.brakk_modus and _durchkommen(opfer, delta):
			opfer = null   # gesprungen oder durchgebrochen: weiter auf dem Weg
		if opfer == null and _boden_frei <= 0.0 and spiel.turmfeuer != null and not spiel.turmfeuer._walzen.is_empty():
			# Breitwalze des Irrtürmers – Nahkämpfer bleiben an ihr hängen wie an einer Truppe
			var walze: Vector2i = spiel.turmfeuer.walze_bei(position, reichweite)
			if walze != Karte.KEINE:
				_sprite.bewegt(false)
				_sprite.flip_h = (karte.mitte(walze).x < position.x) != _blickt_links
				if _abkling <= 0.0:
					_abkling = daten["abklingzeit"]
					_sprite.angriff(daten["abklingzeit"])
					spiel.schuss(position, karte.mitte(walze) + Vector2(0, -10), Color("ff7ad9"))
					spiel.turmfeuer.pp_treffer(walze, float(daten["schaden"]))
				return
		if opfer != null:
			_sprite.bewegt(false)
			_sprite.flip_h = (opfer.position.x < position.x) != _blickt_links
			if ohne_treffer >= Werte.PATT_SEK:
				# An der Mauerkante sieht ihn keine Truppe (karte.sicht_frei), sein Nahkampf braucht aber keine Sicht:
				# beim Kämpfen zur Feldmitte rücken, sonst endet die Welle nicht
				position = position.move_toward(karte.mitte(karte.zelle_bei(position)), Werte.ZELLE * delta)
			if _abkling <= 0.0:
				_abkling = daten["abklingzeit"]
				_sprite.angriff(daten["abklingzeit"])
				spiel.schuss(position, opfer.position, Color("ff7ad9"))
				if typ == "hund":
					Ton.am_ort(spiel, "hund_biss", position)
				var s := schaden_gegen(opfer, float(daten["schaden"]))
				opfer.nimm_schaden(s)
				_elite_streif(opfer.position, s, opfer)
			return
		_aufgehalten = 0.0

	# 2) Am Ziel?
	if _index >= _weg.size():
		if _ziel < karte.checkpoints.size():
			# Auf dem Checkpoint: stehen bleiben und halten, bis er eingenommen ist – dann weiter zum nächsten Ziel.
			# Vor der Runde, ab der Checkpoints zählen, läuft er nur hindurch (Sandbox: Checkpoint-Route ab Runde 1).
			if karte.cp_feind[_ziel] or not karte.cp_aktiv:
				_ziel += 1
				plane_neu()
			else:
				_sprite.bewegt(false)
				var faktor := Werte.FAHNE_EINNAHME_FAKTOR if rolle == "fahne" else 1.0
				if gelaehmt > 0.0:
					faktor *= _laehmung("laehm_tempo")
				karte.cp_tempo[_ziel] = maxf(karte.cp_tempo[_ziel], faktor)
			return
		_tot = true
		spiel.gegner_am_ziel(self)
		return

	# 3) Versperrt ein Wall oder eine Fabrik das nächste Feld? Einreißen.
	var naechstes := _weg[_index]
	if not karte.ist_frei(naechstes):
		var eigenes := karte.mitte(_weg[_index - 1]) + _versatz
		_sprite.flip_h = (naechstes.x < _weg[_index - 1].x) != _blickt_links
		if not _angekommen(eigenes):
			_sprite.bewegt(true)
			position = position.move_toward(eigenes, tempo() * Werte.ZELLE * delta)
		else:
			_sprite.bewegt(false)
			if _abkling <= 0.0:
				_abkling = daten["abklingzeit"]
				_sprite.angriff(daten["abklingzeit"])
				spiel.schuss(position, karte.mitte(naechstes), Color("ff7ad9"))
				# der vorrückende Belagerungsturm ist kein zweiter Sprenger – gegen Wälle so schwach wie vorher
				karte.schade(naechstes, maxf(0.0 if vorstoss else float(daten["schaden"]), 6.0))
		return

	# 4) Sonst weiterlaufen.
	if form_quer != 0.0 and _index > 0:
		_versatz = Vector2(naechstes - _weg[_index - 1]).normalized().orthogonal() * form_quer   # Platz in der Reihe
	_laufe_zu(karte.mitte(naechstes) + _versatz, delta)
	if _angekommen(karte.mitte(naechstes) + _versatz):
		_index += 1


## Störsender – ein Schritt zurück auf dem eigenen Weg (bis zum Feld, von dem er kam). Danach geht
## es von dort normal weiter. Steht dort inzwischen ein Bauwerk, wartet er.
## Störsender – `sek` Sekunden zurück Richtung vorigen Checkpoint (bzw. Startfeld).
## Eine Wegsuche je Treffer; danach plant er mit plane_neu() wieder vorwärts.
## Elite-Bosse: Betäubung, Halten und Rückwärts-Stören wirken nur ELITE_BOSS_CC so lang (Frost und Schleim nicht).
## Nur das Mehr gegenüber dem jetzigen Wert wird gedämpft – Ablaufen bleibt unverändert.
func _cc(alt: float, neu: float) -> float:
	return alt + (neu - alt) * Werte.ELITE_BOSS_CC if boss and neu > alt else neu


## Bresche: der Frontschild fängt gerade nichts ab (Bosse und Eliten behalten ihn).
func front_offen() -> bool:
	return offen > 0.0 and offen_panzer == INF


func _laehmung(schluessel: String) -> float:
	return float(Werte.TURM_STUFE_3_NEU["frost"]["laehmung"][schluessel])


func stoeren(sek: float) -> void:
	if rueckwaerts <= 0.0:
		var ziel := karte.ziel_zelle(_ziel - 1) if _ziel > 0 else _start_zelle
		_rueck_weg = karte.gegner_weg(typ, karte.zelle_bei(position), ziel)
		_rueck_i = 1
	rueckwaerts = maxf(rueckwaerts, sek)


func _rueckwaerts_schritt(delta: float) -> void:
	if _rueck_i >= _rueck_weg.size() or not karte.ist_frei(_rueck_weg[_rueck_i]):
		_sprite.bewegt(false)
		return
	var punkt := karte.mitte(_rueck_weg[_rueck_i]) + _versatz
	_laufe_zu(punkt, delta)
	if _angekommen(punkt):
		_rueck_i += 1


## Platz auf dem Feld: Radius dieses Gegners in Pixeln (Abstand halten, siehe main.gd _abstand_halten).
func radius() -> float:
	return float(Werte.GEGNER_RADIUS.get(typ, Werte.RADIUS_KLEIN)) * Werte.ZELLE


## Nah genug am Wegpunkt? Andere Gegner schieben ihn ein wenig – genau treffen muss er ihn nicht.
func _angekommen(punkt: Vector2) -> bool:
	var d := position.distance_to(punkt)
	# Drängeln mehrere um denselben Punkt, schieben sie sich gegenseitig weg und kämen nie an. Wer nahe dran
	# feststeckt, gilt nach einer halben Sekunde als angekommen.
	return d <= Werte.ANKUNFT * Werte.ZELLE or (d <= 0.6 * Werte.ZELLE and _stand > 0.5)


## Geht einen Schritt auf `punkt` zu und richtet die Figur aus.
func _laufe_zu(punkt: Vector2, delta: float) -> void:
	_sprite.bewegt(true)
	if absf(punkt.x - position.x) > 1.0:
		_sprite.flip_h = (punkt.x < position.x) != _blickt_links
	if position.distance_to(punkt) > 0.5:
		blick = (punkt - position).normalized()
	var schritt := tempo() * Werte.ZELLE * delta
	var neu := position.move_toward(punkt, schritt)
	# Am Boden nie quer durch eine Mauer schneiden (Innenecken): sonst an der Kante entlanggleiten.
	if not _auf_wall:
		var hier := karte.zelle_bei(position)
		var dort := karte.zelle_bei(neu)
		if dort != hier and karte.in_karte(dort) and not karte.ist_frei(dort):
			var nx := Vector2(neu.x, position.y)
			var ny := Vector2(position.x, neu.y)
			if karte.zelle_bei(nx) == hier or karte.ist_frei(karte.zelle_bei(nx)):
				neu = nx
			elif karte.zelle_bei(ny) == hier or karte.ist_frei(karte.zelle_bei(ny)):
				neu = ny
			else:
				neu = position
			# ganz eingekeilt (vom Abstandhalten auf ein Nebenfeld geschoben, Ziel schräg hinter Mauern):
			# kurz warten, dann den Weg vom eigenen Feld aus neu berechnen. Auch Gleiten, das kaum vorankommt, zählt
			# (Ziel gerade hinter der Mauer: der Schritt entlang der Kante ist 0).
			if neu.distance_to(position) < schritt * 0.2:
				_eingekeilt += delta
				if _eingekeilt > 0.3:
					_eingekeilt = 0.0
					plane_neu()
					if rolle == "sprenger":
						_sonderziel = Karte.KEINE   # sonst behielte er seinen alten Weg zum Ziel
	position = neu


## Sanitäter: alle paar Sekunden die Gegner im Umkreis heilen (sich selbst nicht).
## Mehrere auf demselben Ziel stapeln abnehmend (Werte.SANITAETER_STAPEL), die nächsten zählen voll.
func _heile(reichweite: float) -> void:
	if _abkling > 0.0:
		return
	if faehigkeit == "feldarzt":
		reichweite = Werte.FELDARZT_WEIT * Werte.ZELLE
	_abkling = float(daten["abklingzeit"])
	var geheilt := false
	var helfer: Array = spiel.gegner.filter(func(s) -> bool: return is_instance_valid(s) and s.rolle == "sani" and s.kann_heilen())
	for g in spiel.gegner:
		if g != self and is_instance_valid(g) and not g._tot and g.leben < g.max_leben and position.distance_to(g.position) <= reichweite and Time.get_ticks_msec() >= g.heilsperre_bis:
			var anteil := _stapel_anteil(g, helfer)
			if anteil <= 0.0:
				continue
			var menge := float(daten["heilung"]) * leben_faktor * anteil
			if not boss:
				menge = minf(menge, g.sani_topf(spiel._kampf_sek))   # Deckel je Ziel aus allen Sanitätern (Chefarzt nicht)
				g._sani_topf -= menge
			if menge <= 0.0:
				continue
			if g.gelaehmt > 0.0:
				menge *= _laehmung("laehm_heilung")
			g.leben = minf(g.max_leben, g.leben + menge)
			g.queue_redraw()
			geheilt = true
	if geheilt:
		_sprite.angriff(float(daten["angriff_dauer"]))
		# neue Grafik: nur ein leichter grüner Ring (der große Heil-Effekt schwebte in HD-2D in der Luft und war zu laut)
		spiel.effekte.flaeche(position, reichweite, Color("5dfc8a", 0.35) if Werte.grafik_neu else Color("5dfc8a"))


var _sani_topf := -1.0   # Heilung, die Sanitäter diesem Gegner gerade noch geben dürfen …
var _sani_zeit := 0.0     # … füllt sich mit SANI_HEIL_DECKEL × Maxleben je Sekunde, höchstens bis zu einer Sekunde


## Topf für die Sanitäter-Heilung an diesem Gegner (aufgefüllt bis `jetzt`).
func sani_topf(jetzt: float) -> float:
	var voll := Werte.SANI_HEIL_DECKEL * max_leben
	if _sani_topf < 0.0 or jetzt < _sani_zeit:
		_sani_topf = voll
	else:
		_sani_topf = minf(voll, _sani_topf + (jetzt - _sani_zeit) * voll)
	_sani_zeit = jetzt
	return _sani_topf


## Heilt dieser Sanitäter gerade mit? Nicht, wenn er noch wartet oder an einem Energieschild hängt.
func kann_heilen() -> bool:
	return not _tot and not wartet and warte_noch <= 0.0 and (_auf_wall or spiel.schild_bei(position) == Karte.KEINE)


## Reichweite in Pixeln samt Anhöhe.
func reichweite_px() -> float:
	var r: float = (Werte.FELDARZT_WEIT if faehigkeit == "feldarzt" else float(daten["reichweite"])) * Werte.ZELLE
	if r > 0.0:
		r += karte.anhoehe_bonus(karte.zelle_bei(position)) * Werte.ZELLE
	return r


## Anteil dieses Sanitäters an `g`: Rang nach Abstand unter allen, die `g` gerade erreichen.
func _stapel_anteil(g, helfer: Array) -> float:
	var meiner := position.distance_to(g.position)
	var rang := 0
	for s in helfer:
		if s == self or s == g:
			continue
		var seiner: float = s.position.distance_to(g.position)
		if seiner <= s.reichweite_px() and (seiner < meiner or (seiner == meiner and s.get_instance_id() < get_instance_id())):
			rang += 1
	return float(Werte.SANITAETER_STAPEL[mini(rang, Werte.SANITAETER_STAPEL.size() - 1)])


# ------------------------------------------------- Sprenger und Belagerungsturm

## Beide laufen über freie Felder neben ihren Zielwall. true = diese Regel hat den Schritt übernommen.
func _zum_wall(delta: float) -> bool:
	if _angedockt >= 0.0:
		_setze_truppen_ab(delta)
		return true
	if faehigkeit == "pionier":
		# Pionier – nach der Ladung zurückweichen, dann eine Weile wie ein normaler Gegner laufen
		_pi_abkling -= delta
		if _pi_zurueck != Vector2.INF:
			_laufe_zu(_pi_zurueck, delta)
			if _angekommen(_pi_zurueck):
				_pi_zurueck = Vector2.INF
				plane_neu()
			return true
		if _pi_abkling > 0.0:
			return false
		if not _pi_fabrik and _sonderziel == Karte.KEINE:
			var fz := karte.fabrikziel(karte.zelle_bei(position))
			if not fz.is_empty() and karte.mitte(fz["wall"]).distance_to(position) <= Werte.PIONIER_FABRIK_WEIT * Werte.ZELLE:
				_sonderziel = fz["wall"]
				_sonderweg = fz["weg"]
				_sonder_index = 0
				_ziel_ist_fabrik = true
				_sonder_plan_in = 2.0
				_zuendung = -1.0
	# Ziel wählen (neu, sobald sich die Karte ändert oder das Ziel verschwunden ist)
	_sonder_plan_in -= delta
	var ziel_weg := _sonderziel != Karte.KEINE and karte.inhalt(_sonderziel) != (Karte.FABRIK if _ziel_ist_fabrik else Karte.WALL)
	if _ziel_ist_fabrik and karte.ausgefallen.has(_sonderziel):
		ziel_weg = true
	# Ein Sprenger bleibt bei seinem Ziel, solange der Wall steht; der Belagerungsturm plant laufend neu.
	if ziel_weg or (_sonder_plan_in <= 0.0 and (rolle != "sprenger" or _sonderziel == Karte.KEINE)):
		_sonder_plan_in = 2.0
		_zuendung = -1.0   # neues Ziel: die Zündung beginnt von vorn
		var hier := karte.zelle_bei(position)
		# Ein geworfener Sprenger steht schon hinter der Front: für ihn gilt kein Mindestanmarsch.
		var fund: Dictionary = karte.sprengziel(hier, spiel.sprenger_stuecke(self), 0 if geworfen else Werte.SPRENGER_MIN_WEG) if rolle == "sprenger" else karte.andockziel(hier)
		_ziel_ist_fabrik = false
		if fund.is_empty() and rolle == "sprenger" and not (faehigkeit == "pionier" and _pi_fabrik):
			fund = karte.fabrikziel(hier)   # kein lohnender Erdwall: dann eine Fabrik (9.12.: der Pionier nur eine)
			_ziel_ist_fabrik = not fund.is_empty()
		if fund.is_empty():
			_sonderziel = Karte.KEINE
		else:
			_sonderziel = fund["wall"]
			_sonderweg = fund["weg"]
			_sonder_index = 1 if _sonderweg.size() > 0 and _sonderweg[0] == hier else 0
	if _sonderziel == Karte.KEINE:
		if rolle == "belagerung" and _war_angedockt and not spiel.brakk_modus:
			_vorstoss_beginnen()   # sein Wall ist gefallen und kein neues Dock erreichbar
		return false   # nichts Lohnendes: wie ein normaler Gegner zur Basis
	if _sonder_index < _sonderweg.size():
		var punkt := karte.mitte(_sonderweg[_sonder_index]) + _versatz
		_laufe_zu(punkt, delta)
		if _angekommen(punkt):
			_sonder_index += 1
		return true
	# angekommen
	_sprite.bewegt(false)
	_sprite.flip_h = (karte.mitte(_sonderziel).x < position.x) != _blickt_links
	if rolle == "sprenger":
		# Zündzeit: Er steht still am Ziel und ist leicht zu treffen. Fällt er vorher, gibt es keine Sprengung.
		if fmod(maxf(_zuendung, 0.0), SPRENGER_TICK) < delta:
			Ton.am_ort(spiel, "sprenger_ticken", position)
		_zuendung = maxf(_zuendung, 0.0) + delta
		if _zuendung < zuendzeit():
			queue_redraw()
			return true
		var pionier := faehigkeit == "pionier"   # überlebt seine Ladung
		var ziel := _sonderziel
		var an_fabrik := _ziel_ist_fabrik
		_tot = not pionier
		if _ziel_ist_fabrik:
			spiel.sprengung_fabrik(self, _sonderziel, pionier)
		else:
			spiel.sprengung(self, _sonderziel, pionier)
		if pionier:
			pionier_gezuendet(ziel, an_fabrik)
	else:
		_angedockt = 0.0
		_war_angedockt = true
		spiel.belagerung_dockt(self)
		Ton.am_ort(spiel, "belagerung", position)
		if OS.get_environment("TD_WURF_LOG") != "":
			print("DOCK R%d an %s %s" % [spiel.welle, karte.zelle_bei(position), _dock_wall_text()])
	return true


## Zündzeit des Sprengers – Pionier mit eigener Zündschnur (an einer Fabrik länger).
func zuendzeit() -> float:
	if faehigkeit == "pionier":
		return Werte.PIONIER_ZUENDUNG_FABRIK if _ziel_ist_fabrik else Werte.PIONIER_ZUENDUNG
	return Werte.SPRENGER_ZUENDZEIT


## Angedockter Belagerungsturm: nach einer Wartezeit springt alle paar Sekunden eine Myr-Drohne auf den Wall.
func _setze_truppen_ab(delta: float) -> void:
	if karte.inhalt(_sonderziel) != Karte.WALL:
		# Der Wall ist weg: neues Ziel suchen
		_angedockt = -1.0
		_sonderziel = Karte.KEINE
		_sonder_plan_in = 0.0
		return
	_angedockt += delta
	if _angedockt >= Werte.BELAGERUNG_SEK:
		if not spiel.brakk_modus:
			_vorstoss_beginnen()   # ausgebrannt rückt er selbst vor
			return
		# ausgebrannt: der Turm zerfällt (Brakk-Mode wie bisher)
		_tot = true
		spiel.gegner_entfernt(self)
		return
	# Solange der Turm steht, kommen Myr-Drohnen nach – aber nie mehr als ENTERER_GLEICHZEITIG auf einmal.
	_brut = _brut.filter(func(g): return is_instance_valid(g) and not g._tot)
	var faellig := int((_angedockt - Werte.ANDOCK_SEK) / Werte.ENTERER_ABSTAND) + 1
	if _angedockt < Werte.ANDOCK_SEK or _abgesetzt >= faellig or _brut.size() >= Werte.ENTERER_GLEICHZEITIG:
		return
	_abgesetzt = faellig
	_sprite.angriff(1.0)
	_brut.append(spiel.setze_enterer_ab(_sonderziel, leben_faktor, _ziel))
	spiel.turmtruppe_abgesetzt(self)


## Phase 2 „Vorstoß“ – der Belagerungsturm dockt ab und läuft den normalen Gegnerweg: nimmt
## Checkpoints ein, schlägt eigene Truppen im Nahkampf, setzt keine Drohnen mehr ab. Leben: Rest + BELAGERUNG_VORSTOSS_BONUS
## seines Maximums, höchstens (1 + Bonus) × Maximum. Panzerung, Tempo und Prämie bleiben. Nicht im Brakk-Mode.
func _vorstoss_beginnen() -> void:
	if vorstoss:
		return
	vorstoss = true
	_angedockt = -1.0
	_sonderziel = Karte.KEINE
	var bonus := max_leben * Werte.BELAGERUNG_VORSTOSS_BONUS
	max_leben += bonus
	leben = minf(leben + bonus, max_leben)
	daten = daten.duplicate()   # gegner_daten() gibt ohne Mods das gemeinsame Wörterbuch zurück
	daten["schaden"] = float(daten["vorstoss_schaden"])
	daten["abklingzeit"] = float(daten["vorstoss_abklingzeit"])
	daten["reichweite"] = float(daten["vorstoss_reichweite"])
	_abkling = 0.0
	spiel.effekte.fx("spreng", position + Vector2(0, 10), 1.0)   # Abdocken: Staub und Trümmer
	plane_neu()
	queue_redraw()


# ------------------------------------------------------------- Myr-Drohne

func _auf_dem_wall(delta: float, reichweite: float) -> void:
	if karte.inhalt(_wall_zelle) != Karte.WALL:
		_springe_ab(_wall_zelle)   # der Wall unter ihr wurde eingerissen
		return
	# Ziel: die nächste Stellung, in der jemand steht, oder der nächste laufende Turm auf diesem Wallstück
	var weg: Array[Vector2i] = [_wall_zelle]   # liegt das Ziel genau hier, ist der Weg schon zu Ende
	if not karte.enterziel(_wall_zelle):
		weg = karte.wall_weg_zur_stellung(_wall_zelle)
	if weg.is_empty():
		# nichts mehr zu holen: kurz warten, dann abspringen und wie die anderen zur Basis laufen
		_leerlauf += delta
		_sprite.bewegt(false)
		if _leerlauf >= Werte.ENTERER_LEERLAUF_SEK:
			var feld := karte.absprung(_wall_zelle)
			if feld == Karte.KEINE:
				_tot = true
				spiel.gegner_entfernt(self)   # eingeschlossen: gibt auf
			else:
				_springe_ab(feld)
		return
	_leerlauf = 0.0
	var ziel_zelle := weg[weg.size() - 1]
	var ziel_punkt := karte.mitte(ziel_zelle) + Vector2(0, -12)
	if position.distance_to(ziel_punkt) <= reichweite:
		_sprite.bewegt(false)
		_sprite.flip_h = (ziel_punkt.x < position.x) != _blickt_links
		if _abkling <= 0.0:
			_abkling = daten["abklingzeit"]
			_sprite.angriff(daten["abklingzeit"])
			spiel.schuss(position, ziel_punkt, Color("ff7ad9"))
			var opfer: Variant = karte.posten.get(ziel_zelle)
			if is_instance_valid(opfer) and (opfer as Einheit).in_stellung():
				(opfer as Einheit).nimm_schaden(daten["schaden"])
			else:
				karte.schade_turm(ziel_zelle, daten["schaden"])
				if karte.turm_lahm(ziel_zelle):
					spiel.melde(tr("Myr-Drohnen haben einen Turm lahmgelegt – er schweigt bis zum Ende der Runde."), 4.0)
		return
	if weg.size() < 2:
		return
	# zum nächsten Wallfeld auf dem Weg zur Stellung
	var punkt := karte.mitte(weg[1]) + Vector2(0, -12)
	_laufe_zu(punkt, delta)
	if position.distance_to(punkt) <= 2.0:   # oben auf dem Wall gibt es keinen Abstand: genau treffen
		_wall_zelle = weg[1]


func _springe_ab(feld: Vector2i) -> void:
	_auf_wall = false
	if feld != Karte.KEINE:
		position = karte.mitte(feld) + _versatz
	plane_neu()


# ------------------------------------------------------------ Rauchwerfer

func _wirf_rauch(reichweite: float) -> void:
	if _abkling > 0.0:
		return
	if granate != "" or faehigkeit == "boss_rauch":
		# Granatgürtel – Sorte des Werfers (Grenadier: alle im Wechsel)
		var sorte := granate
		var guertel := faehigkeit != "boss_rauch"   # Elite mit Granatgürtel: weiter und öfter
		if not guertel:
			sorte = ["rauch", "gas", "kleber", "schall", "aufputsch"][_granate_nr % 5]
		else:
			reichweite = maxf(reichweite, Werte.ELITE_GRANATE_WEITE * Werte.ZELLE)
		var ziel: Variant = spiel.elitewellen.granatziel(self, sorte, reichweite)
		if ziel == null and guertel and sorte != "rauch":
			ziel = spiel.elitewellen.granatziel_ersatz(self, reichweite)   # nicht warten: aufs nächstbeste Ziel
		if ziel == null:
			_abkling = 0.5
			return
		if not guertel:
			_granate_nr += 1
		_abkling = minf(float(daten["abklingzeit"]), Werte.ELITE_GRANATE_ABKLING) if guertel else float(daten["abklingzeit"])
		_sprite.angriff(daten["angriff_dauer"])
		spiel.elitewellen.wirf_granate(position, ziel, sorte, Werte.GRENADIER_RADIUS if faehigkeit == "boss_rauch" else Werte.GRANATE_RADIUS)
		Ton.am_ort(spiel, "rauchwerfer", position)
		return
	var punkt: Variant = spiel.rauchziel(position, reichweite)
	if punkt == null:
		return
	_abkling = daten["abklingzeit"]
	_sprite.angriff(daten["angriff_dauer"])
	spiel.lege_rauch(position, punkt)
	Ton.am_ort(spiel, "rauchwerfer", position)


## Nach dem Wurf über die Mauer: geduckt landen und aufrichten (nur Optik, 16.11.).
func aufrappeln() -> void:
	if _sprite == null:
		return
	var grund := _sprite.scale
	_sprite.scale = grund * Vector2(1.3, 0.6)
	var tw := create_tween()
	tw.tween_property(_sprite, "scale", grund * Vector2(0.9, 1.12), 0.14)
	tw.tween_property(_sprite, "scale", grund, 0.16)


func nimm_schaden(menge: float, dauer: bool = false) -> void:
	if _tot:
		return
	# Panzerung (17.11.): je Treffer weniger Schaden, höchstens die Hälfte – nicht bei Dauerschaden
	var panzer := float(daten.get("panzerung", 0.0))
	if v2z.has("panzer"):
		panzer = maxf(0.0, panzer - float(v2z["panzer"]))   # Panzerknacker
	if offen > 0.0:
		panzer = maxf(0.0, panzer - offen_panzer)
	if panzer > 0.0:
		panzer = maxf(0.0, panzer - spiel.held_aura.panzer_weg(self))
	if panzer > 0.0 and not dauer and spiel.get("panzer_durch") != true:   # Batterie „Von oben“
		menge = maxf(menge - panzer, menge * Werte.PANZERUNG_MIN_ANTEIL)
		_panzer_blitz = 0.12
	var v2_an := Werte.stufen_aktiv()
	if v2_an:
		menge *= spiel.stufenwerk.faktor(self)   # Ionisierung, Sperrfeuer, Feuerleitung
	if spiel.get("paul") != null:
		menge *= float(spiel.paul.faktor())   # Goldene Munition
	menge *= spiel.held_aura.schaden_faktor(self)   # Stufe des Helden
	if markiert > 0.0 and not (markiert_brakk and spiel.schadensquelle == "fabrik:-1,-1" and not spiel.brakk_mark_selbst):   # Zeitlupe mit Zielring – auch für Brakk
		menge *= markier_faktor
	if sproede > 0.0:
		menge *= float(Werte.TURM_STUFE_3["frost"]["sproede"]["sproede"])
	menge *= pfand
	if sondenblick_bis > 0 and spiel.schadensquelle.begins_with("fabrik:") and spiel.schadensquelle != "fabrik:-1,-1" and Time.get_ticks_msec() < sondenblick_bis:
		menge *= float(Werte.SONDE7["sondenblick_bonus"])   # Brakk-Mode – Sondenblick von Sonde 7: Truppen treffen härter
	var von_hinten := false   # Erfolg „Von hinten“
	if rolle == "schild" and spiel.schuss_herkunft != Vector2.INF and not front_offen():
		var zu: Vector2 = spiel.schuss_herkunft - position
		if zu.length() > 4.0 and absf(blick.angle_to(zu)) <= deg_to_rad(Werte.SCHILD_FRONT_WINKEL):
			menge *= Werte.SCHILD_FRONT_FAKTOR
		elif zu.length() > 4.0:
			von_hinten = true
	if spiel.schuss_herkunft != Vector2.INF and spiel.elitewellen.wirkt("schall", spiel.schuss_herkunft):
		menge *= Werte.SCHALL_SCHADEN   # der Schütze steht in einer Schall-Wolke
	ohne_treffer = 0.0
	if faehigkeit == "feldarzt":
		_fa_ruhe = 0.0
		if fa_schild > 0.0:
			var weg := minf(fa_schild, menge)   # der Schild des Feldarztes schluckt zuerst
			fa_schild -= weg
			menge -= weg
			queue_redraw()
			if menge <= 0.0:
				_treffer = 0.08
				return
	if form_tempo > 0.0:
		form_loesen()
	var wirksam := minf(menge, maxf(leben, 0.0))
	leben -= menge
	_treffer = 0.08
	queue_redraw()
	if v2_an:
		spiel.stufenwerk.gebucht(wirksam)
	if spiel.schaden_horcher.is_valid():
		spiel.schaden_horcher.call(self, wirksam)   # Balance-Labor hört mit; im Spiel leer
	spiel.zaehle_schaden(wirksam, leben <= 0.0)   # für die Schadensliste [Tab]
	spiel.turm_formen.treffer(self, dauer)   # Frost- und Heilmunition
	if leben <= 0.0:
		_tot = true
		# Erfolge – Sprenger während der Zündung, Schildträger von hinten (Klone zählen nicht)
		if rolle == "sprenger" and _zuendung >= 0.0 and not klon:
			spiel.erfolg("letzter_moment")
		if von_hinten and not klon:
			spiel.erfolg("von_hinten")
		if Werte.grafik_neu:
			spiel.effekte.fx("g_tod", position + Vector2(0, 22), 1.0 if rolle == "belagerung" else 0.6)
		if rolle == "schwarm":
			spiel.zerfall(self)
		if teilt > 0:
			spiel.elitewellen.teilen(self)   # Drohne der Schwarmmutter zerfällt in kleine
		spiel.gegner_besiegt(self)
	elif v2_an and not dauer:
		spiel.stufenwerk.nach_treffer(self)   # die Stufe-2-Wirkung des Schützen


## Der Erdwall, den dieser Sprenger gerade anpeilt (KEINE, wenn er keinen hat).
func sprengt() -> Vector2i:
	return _sonderziel if rolle == "sprenger" else Karte.KEINE


# ------------------------------------------------------------------ 3.12. (Paul, Wellen v2): Myriaden-Eliten im Normalmodus
## Muster wie die Benannten in Befehl 24: Ankündigung (Bild, Ton), dann die Wirkung; jede hat einen Konter.
## true = dieses Bild gehört der Fähigkeit (kein Laufen, kein Angriff).
func _faehigkeit_weiter(delta: float) -> bool:
	_f_abkling -= delta
	if boss:
		_boss_tick(delta)   # der Ruf läuft unabhängig von Biss und Laufen
	if _f_phase == 0:
		if _tot or _auf_wall or _f_abkling > 0.0 or betaeubt > 0.0 or eingefroren > 0.0:
			return false
		match faehigkeit:
			"galopp":
				# wie der Springer, aber über jeden Erdwall (auch mit Stellung/Turm), höchstens GALOPP_SPRUENGE-mal
				if galopp_rest <= 0:
					return false
				var gz := _sprung_ziel(true)
				if gz == Karte.KEINE:
					_f_abkling = 0.25
					return false
				_f_ziel = karte.mitte(gz) + _versatz
				_f_start(Werte.GALOPP_DUCKEN)
				return true
			"banner":
				# Kriegsbanner – beim ersten Kontakt einmal pflanzen
				if _f_genutzt or not _banner_kontakt():
					_f_abkling = 0.25
					return false
				_f_start(Werte.BANNER_HALT)
				return true
			"boss_fahne":
				_f_start(Werte.SCHLACHTRUF_ANSAGE)
				spiel.effekte.welle(position, Werte.AURA_WEIT * Werte.ZELLE, Color("ff5ad0"), "staub", Werte.SCHLACHTRUF_ANSAGE)
				return true
			"boss_sphaere":
				var mz := _marke_ziel()
				_f_abkling = Werte.BELAGERER_MARKE_TAKT if mz != Karte.KEINE else 1.0
				if mz != Karte.KEINE:
					spiel.elitewellen.marke_setzen(mz)
				return false
			"boss_rauch":
				_emp_ziel = spiel.elitewellen.emp_ziel(position, Werte.GRENADIER_WEIT * Werte.ZELLE)
				if _emp_ziel == Vector2.INF:
					_f_abkling = 1.0
					return false
				_f_start(Werte.EMP_ANSAGE)
				spiel.effekte.warnung(_emp_ziel, Werte.EMP_ANSAGE)
				return true
			"boss_belagerung":
				# E4: Festung – an jedem Wallstück mit Stellung/Turm einmal andocken; Truppen nah: Schlag
				var dw := _dock_ziel()
				if dw != Karte.KEINE:
					_dock_wall = dw
					_gedockt[karte.stueck_nr(dw)] = true
					_f_modus = "dock"
					_f_start(Werte.FESTUNG_DOCK_SEK)
					spiel.effekte.warnung(karte.mitte(dw), Werte.FESTUNG_DOCK_SEK)
					Ton.am_ort(spiel, "belagerung", position)
					return true
				var nah := false
				for e in spiel.einheiten:
					if is_instance_valid(e) and e.am_boden() and not e.in_stellung() and e.position.distance_to(position) <= Werte.FESTUNG_SCHLAG_WEIT * Werte.ZELLE:
						nah = true
						break
				if not nah:
					_f_abkling = 0.3
					return false
				_f_modus = "schlag"
				_f_start(Werte.FESTUNG_SCHLAG_ANSAGE)
				spiel.effekte.welle(position, Werte.FESTUNG_SCHLAG_WEIT * Werte.ZELLE, Color("ff8a3a"), "staub", Werte.FESTUNG_SCHLAG_ANSAGE)
				return true
			"rammbock_l":
				if _f_genutzt or _rammbock_opfer().size() < Werte.RAMMBOCK_TRUPPEN:
					_f_abkling = 0.3
					return false
				_f_start(Werte.RAMMBOCK_ANSAGE)
				spiel.effekte.welle(position, Werte.RAMMBOCK_WEIT * Werte.ZELLE, Color("ffb347"), "staub", Werte.RAMMBOCK_ANSAGE)
				return true
			"boss_schild":
				var nah := false
				for e in spiel.einheiten:
					if is_instance_valid(e) and e.am_boden() and not e.in_stellung() and e.position.distance_to(position) <= Werte.WALL_STOSS_WEIT * Werte.ZELLE:
						nah = true
						break
				if not nah:
					_f_abkling = 0.3
					return false
				_f_start(Werte.WALL_STOSS_ANSAGE)
				spiel.effekte.welle(position, Werte.WALL_STOSS_WEIT * Werte.ZELLE, Color("ff8a3a"), "staub", Werte.WALL_STOSS_ANSAGE)
				return true
			"boss_sprenger":
				_bohr_wall = _bohr_ziel()
				if _bohr_wall == Karte.KEINE:
					_f_abkling = 0.3
					return false
				_f_start(Werte.BOHR_ANSAGE)
				spiel.effekte.warnung(karte.mitte(_bohr_wall), Werte.BOHR_ANSAGE)
				Ton.am_ort(spiel, "sprenger_ticken", position)
				return true
			"boss_sani":
				if _boss_takt <= 0.0:
					_beleben_liste = _beleben_wahl()
					if not _beleben_liste.is_empty():
						_f_modus = "beleben"
						_f_start(Werte.CHEFARZT_BELEBEN_ANSAGE)
						for k: Dictionary in _beleben_liste:
							spiel.effekte.warnung(k["pos"], Werte.CHEFARZT_BELEBEN_ANSAGE)   # Lichtsäule: hier steht gleich einer auf
						return true
					_boss_takt = 1.0   # niemand zum Zurückholen: bald wieder schauen
				var verwundet := 0
				for g in spiel.gegner:
					if g != self and is_instance_valid(g) and not g._tot and g.leben < g.max_leben * 0.8 and position.distance_to(g.position) <= Werte.FELDLAZARETT_WEIT * Werte.ZELLE:
						verwundet += 1
				if verwundet < 1:
					_f_abkling = 0.3
					return false
				_f_modus = "lazarett"
				_f_start(Werte.FELDLAZARETT_ANSAGE)
				spiel.effekte.welle(position, Werte.FELDLAZARETT_WEIT * Werte.ZELLE, Color("5dfc8a"), "staub", Werte.FELDLAZARETT_ANSAGE)
				return true
			"boss_hund":
				if _boss_biss_opfer().is_empty():
					_f_abkling = 0.2
					return false
				_f_start(Werte.SPAWNER_BISS_ANSAGE)
				spiel.effekte.welle(position, Werte.SPAWNER_BISS_RADIUS * Werte.ZELLE, Color("ff9a3a"), "staub", Werte.SPAWNER_BISS_ANSAGE)   # Ansage: Ring zieht sich auf
				return true
			"springer":
				var ziel := _sprung_ziel()
				if ziel == Karte.KEINE:
					_f_abkling = 0.25   # nicht jedes Bild suchen
					return false
				_f_ziel = karte.mitte(ziel) + _versatz
				_f_start(Werte.SPRINGER_DUCKEN)
				return true
			"rammbock":
				if _f_genutzt or _rammbock_opfer().size() < Werte.RAMMBOCK_TRUPPEN:
					_f_abkling = 0.3
					return false
				_f_start(Werte.RAMMBOCK_ANSAGE)
				Ton.am_ort(spiel, "hit-thud", position)
				spiel.effekte.welle(position, Werte.RAMMBOCK_WEIT * Werte.ZELLE, Color("ffb347"), "staub", Werte.RAMMBOCK_ANSAGE)
				return true
			"feldlazarett":
				if _f_genutzt:
					return false
				var verwundet := 0
				for g in spiel.gegner:
					if g != self and is_instance_valid(g) and not g._tot and g.leben < g.max_leben * 0.7 and position.distance_to(g.position) <= Werte.FELDLAZARETT_WEIT * Werte.ZELLE:
						verwundet += 1
				if verwundet < 2:
					_f_abkling = 0.3
					return false
				_f_start(Werte.FELDLAZARETT_ANSAGE)
				spiel.effekte.welle(position, Werte.FELDLAZARETT_WEIT * Werte.ZELLE, Color("5dfc8a"), "staub", Werte.FELDLAZARETT_ANSAGE)
				return true
		return false
	_f_t += delta
	_sprite.bewegt(false)
	if _f_phase == 1:
		var dauer := _f_dauer()
		var f := clampf(_f_t / dauer, 0.0, 1.0)
		_sprite.scale = _f_basis * Vector2(lerpf(1.0, 1.1, f), lerpf(1.0, 0.86, f))   # ducken / Anspannung
		modulate = Color(1.0, 1.0 - 0.3 * f, 1.0 - 0.4 * f)
		if _f_t >= dauer:
			_f_phase = 2
			_f_t = 0.0
			_f_von = position
			modulate = Color.WHITE
			match faehigkeit:
				"rammbock", "rammbock_l":
					_rammbock_stoss()
					_f_ende()
					return false
				"boss_schild":
					_wall_stoss()
					_f_ende()
					_f_abkling = Werte.WALL_STOSS_TAKT
					return false
				"banner":
					_f_genutzt = true
					spiel.elitewellen.banner_setzen(position, Werte.BANNER_SEK, 1.0 + Werte.BANNER_PLUS, Werte.BANNER_WEIT)
					Ton.am_ort(spiel, "fahne_signal", position)
					_f_ende()
					return false
				"boss_fahne":
					spiel.elitewellen.banner_setzen(position, Werte.SCHLACHTRUF_SEK, Werte.SCHLACHTRUF_MAL, Werte.AURA_WEIT, self)
					Ton.spiele(spiel, "boss_auftritt", -8.0, 0.0, "alert")
					_f_ende()
					_f_abkling = Werte.SCHLACHTRUF_TAKT
					return false
				"boss_rauch":
					spiel.elitewellen.wirf_granate(position, _emp_ziel, "emp", Werte.EMP_RADIUS)
					_f_ende()
					_f_abkling = Werte.EMP_TAKT
					return false
				"boss_belagerung":
					if _f_modus == "dock":
						if _dock_wall != Karte.KEINE and karte.inhalt(_dock_wall) == Karte.WALL:
							for i in Werte.FESTUNG_DOCK_DROHNEN:
								spiel.setze_enterer_ab(_dock_wall, leben_faktor, _ziel)
							spiel.turmtruppe_abgesetzt(self)
							spiel.melde(tr("Die Festung dockt an und setzt %d Drohnen ab!") % Werte.FESTUNG_DOCK_DROHNEN, 3.0)
						_dock_wall = Karte.KEINE
					else:
						var r := Werte.FESTUNG_SCHLAG_WEIT * Werte.ZELLE
						for e in spiel.einheiten:
							if is_instance_valid(e) and e.am_boden() and not e.in_stellung() and e.position.distance_to(position) <= r:
								e.nimm_schaden(Werte.FESTUNG_SCHLAG_SCHADEN)
						spiel.effekte.welle(position, r, Color("ff5a3a"), "staub", 0.35)
						Ton.spiele(spiel, "hit-boom")
						_f_abkling = Werte.FESTUNG_SCHLAG_TAKT
					_f_modus = ""
					_f_ende()
					return false
				"boss_sprenger":
					_bohr_sprengen()
					_f_ende()
					_f_abkling = Werte.BOHR_TAKT
					return false
				"boss_sani":
					if _f_modus == "beleben":
						_beleben()
						_boss_takt = Werte.CHEFARZT_BELEBEN_TAKT
					else:
						_feldlazarett()
						_f_abkling = Werte.CHEFARZT_LAZARETT_TAKT
					_f_modus = ""
					_f_ende()
					return false
				"feldlazarett":
					_feldlazarett()
					_f_ende()
					return false
				"boss_hund":
					_boss_biss()
					_f_ende()
					_f_abkling = Werte.SPAWNER_BISS_ABKLING
					return false
		return true
	# Phase 2: Flug des Springers (9.12.: und des Galopps)
	var flug := Werte.GALOPP_FLUG if faehigkeit == "galopp" else Werte.SPRINGER_FLUG
	var s := clampf(_f_t / flug, 0.0, 1.0)
	position = _f_von.lerp(_f_ziel, s)
	_sprite.position.y = _f_y0 - 34.0 * 4.0 * s * (1.0 - s)
	_sprite.scale = _f_basis * Vector2(0.92, 1.10)
	if s >= 1.0:
		position = _f_ziel
		_f_ende()
		_f_abkling = Werte.SPRINGER_ABKLING
		if faehigkeit == "galopp":
			_f_abkling = Werte.GALOPP_ABKLING
			galopp_rest -= 1
		plane_neu()
		spiel.effekte.welle(position, Werte.ZELLE * 0.5, Color("c9b48a"), "staub", 0.3)
		Ton.spiele(spiel, "tf-earth", -16.0)
		return false
	return true


## Dauer der Ankündigung (Phase 1) der laufenden Fähigkeit.
func _f_dauer() -> float:
	match faehigkeit:
		"springer":
			return Werte.SPRINGER_DUCKEN
		"galopp":
			return Werte.GALOPP_DUCKEN
		"rammbock", "rammbock_l":
			return Werte.RAMMBOCK_ANSAGE
		"boss_hund":
			return Werte.SPAWNER_BISS_ANSAGE
		"boss_schild":
			return Werte.WALL_STOSS_ANSAGE
		"banner":
			return Werte.BANNER_HALT
		"boss_fahne":
			return Werte.SCHLACHTRUF_ANSAGE
		"boss_rauch":
			return Werte.EMP_ANSAGE
		"boss_belagerung":
			return Werte.FESTUNG_DOCK_SEK if _f_modus == "dock" else Werte.FESTUNG_SCHLAG_ANSAGE
		"boss_sprenger":
			return Werte.BOHR_ANSAGE
		"boss_sani":
			return Werte.CHEFARZT_BELEBEN_ANSAGE if _f_modus == "beleben" else Werte.FELDLAZARETT_ANSAGE
	return Werte.FELDLAZARETT_ANSAGE


func _f_start(_dauer: float) -> void:
	_f_phase = 1
	_f_t = 0.0
	_f_basis = _sprite.scale
	_f_y0 = _sprite.position.y
	queue_redraw()


func _f_ende() -> void:
	_f_phase = 0
	_sprite.scale = _f_basis
	_sprite.position.y = _f_y0
	modulate = Color.WHITE
	queue_redraw()


## Springer: ein Nachbarfeld ist ein blanker Erdwall (kein Ausbau, kein Turm) und dahinter ist frei – und von dort ist der
## Weg kürzer. Doppelwälle, Stellungen, Tore und Türme hält er nicht für überspringbar (das ist der Konter).
## `jeder_wall` – Galopp: auch über Erdwälle mit Ausbau (Stellung, Tor, Turm); Doppelwälle bleiben der Konter.
func _sprung_ziel(jeder_wall := false) -> Vector2i:
	var hier := karte.zelle_bei(position)
	if hier.x < Werte.ZONE_SPALTEN or _weg.is_empty():
		return Karte.KEINE
	var rest := _weg.size() - _index
	var ziel_zelle: Vector2i = _weg[_weg.size() - 1]
	var bestes := Karte.KEINE
	var beste := rest - 2   # mindestens zwei Schritte sparen
	for n: Vector2i in [Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT]:
		var w := hier + n
		var l := hier + n * 2
		if not karte.in_karte(l) or karte.inhalt(w) != Karte.WALL or (karte.ausbau.get(w, Karte.FREI) != Karte.FREI and not jeder_wall):
			continue
		if not karte.ist_frei(l) or karte.ist_basis(l) or l.x < Werte.ZONE_SPALTEN:
			continue
		var weg := karte.gegner_weg(typ, l, ziel_zelle)
		if weg.is_empty():
			continue
		if weg.size() < beste:
			beste = weg.size()
			bestes = l
	return bestes


## Rammbock: Bodentruppen (nicht in Stellung) dicht vor ihm in Laufrichtung.
func _rammbock_opfer() -> Array:
	var aus: Array = []
	var richtung := _laufrichtung()
	if richtung == Vector2.ZERO:
		return aus
	for e in spiel.einheiten:
		if not is_instance_valid(e) or not e.am_boden() or e.in_stellung():
			continue
		var d: Vector2 = e.position - position
		if d.length() <= Werte.RAMMBOCK_WEIT * Werte.ZELLE and d.dot(richtung) > 0.0:
			aus.append(e)
	return aus


func _laufrichtung() -> Vector2:
	if _weg.is_empty() or _index >= _weg.size():
		return Vector2.ZERO
	var naechste: Vector2 = karte.mitte(_weg[_index])
	if naechste.distance_to(position) < 2.0 and _index + 1 < _weg.size():
		naechste = karte.mitte(_weg[_index + 1])
	return (naechste - position).normalized()


## Rammbock: schiebt die Truppen vor sich RAMMBOCK_STOSS Felder in Laufrichtung – nur über freie Felder, nie in die Zone.
func _rammbock_stoss() -> void:
	_f_genutzt = true
	var richtung := _laufrichtung()
	var n := 0
	for e in _rammbock_opfer():
		var ziel: Vector2 = e.position
		for i in range(1, 5):
			var p: Vector2 = e.position + richtung * (Werte.RAMMBOCK_L_STOSS if faehigkeit == "rammbock_l" else Werte.RAMMBOCK_STOSS) * Werte.ZELLE * (i / 4.0)
			var z := karte.zelle_bei(p)
			if not karte.in_karte(z) or not karte.ist_frei(z) or z.x < Werte.ZONE_SPALTEN:
				break
			ziel = p
		if ziel != e.position:
			spiel.effekte.linie(e.position, ziel, Color("ffb347"))
			e.position = ziel
			e._punkte.clear()
			e._plan_in = 0.0
			n += 1
	spiel.effekte.welle(position, Werte.RAMMBOCK_WEIT * Werte.ZELLE, Color("ff8a3a"), "staub", 0.4)
	Ton.spiele(spiel, "hit-boom")
	if n > 0:
		spiel.melde(tr("Der Rammbock hat %d Truppen zurückgestoßen!") % n, 3.0)


## Feldlazarett: einmal alle Gegner im Umkreis kräftig heilen.
func _feldlazarett() -> void:
	_f_genutzt = true
	var n := 0
	for g in spiel.gegner:
		if g != self and is_instance_valid(g) and not g._tot and position.distance_to(g.position) <= Werte.FELDLAZARETT_WEIT * Werte.ZELLE:
			g.leben = minf(g.max_leben, g.leben + g.max_leben * Werte.FELDLAZARETT_ANTEIL * (_laehmung("laehm_heilung") if g.gelaehmt > 0.0 else 1.0))
			g.queue_redraw()
			n += 1
	spiel.effekte.flaeche(position, Werte.FELDLAZARETT_WEIT * Werte.ZELLE, Color("5dfc8a"))
	_sprite.angriff(float(daten.get("angriff_dauer", 1.0)))
	if n > 0:
		spiel.melde(tr("Feldlazarett: %d Gegner geheilt!") % n, 3.0)


func _draw() -> void:
	if boss:
		# Boss – Name über dem Kopf, doppelter roter Ring am Fuß
		var fb := ThemeDB.fallback_font
		var bn := tr(str(Werte.ELITE_AKTE.get(typ, {}).get("boss", "Boss"))).to_upper()
		var bb := fb.get_string_size(bn, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x
		draw_rect(Rect2(-bb * 0.5 - 4.0, -106, bb + 8.0, 17), Color(0, 0, 0, 0.6))   # über dem Kopf, nicht hinter der Figur
		draw_string(fb, Vector2(-bb * 0.5, -93), bn, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("ff8090") if _f_phase == 0 else Color.WHITE)
		var pb := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 200.0)
		draw_arc(Vector2(0, 8), 24.0, 0.0, TAU, 32, Color(1.0, 0.3, 0.4, 0.85 * pb), 3.0)
		draw_arc(Vector2(0, 8), 30.0, 0.0, TAU, 32, Color(1.0, 0.55, 0.3, 0.4 * pb), 2.0)
	if faehigkeit == "pionier" and pi_ladungen > 0:
		# Restladungen als orange Punkte unter dem Warnzeichen
		for i in pi_ladungen:
			draw_circle(Vector2((i - (pi_ladungen - 1) * 0.5) * 7.0, -50), 2.5, Color("ff8a3a"))
	if faehigkeit == "feldarzt" and fa_schild > 0.0:
		# Schild des Feldarztes – grünliche Blase, dünner je weniger übrig ist
		draw_arc(Vector2(0, -14), 24.0, 0.0, TAU, 32, Color(0.5, 1.0, 0.7, 0.55), 1.0 + 2.0 * fa_schild / Werte.FELDARZT_SCHILD)
	if granate != "":
		# Granatsorte als farbiger Punkt über dem Kopf
		draw_circle(Vector2(0, -52), 4.0, Color(0, 0, 0, 0.6))
		draw_circle(Vector2(0, -52), 3.0, Werte.GRANATE_FARBEN.get(granate, Color.WHITE))
	if faehigkeit == "banner" and not _f_genutzt:
		# Banner noch nicht gepflanzt – Wimpel an der Fahne leuchtet
		draw_rect(Rect2(2, -84, 22, 14), Color(1.0, 0.85, 0.3, 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0)), false, 2.0)
	if faehigkeit == "rammbock_l" and not _f_genutzt:
		# Rammbock bereit – kleiner Keil über dem Kopf
		draw_colored_polygon(PackedVector2Array([Vector2(-5, -54), Vector2(5, -54), Vector2(0, -47)]), Color("ffb347"))
	if faehigkeit == "galopp" and galopp_rest > 0:
		# verbleibende Galopp-Sprünge als Punkte über dem Kopf
		for i in galopp_rest:
			draw_circle(Vector2((i - (galopp_rest - 1) * 0.5) * 7.0, -50), 2.5, Color("ffd27a"))
	if elite and faehigkeit != "":
		# Name der Myriaden-Elite über dem Kopf, während der Ankündigung heller
		var f := ThemeDB.fallback_font
		var nm := tr(str(Werte.ELITE_NAMEN.get(faehigkeit, "")))
		var farbe := Color("ffd27a") if _f_phase == 0 else Color("ffffff")
		var breite := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x
		draw_string(f, Vector2(-breite * 0.5, -62), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, farbe)
	if elite:
		# Brakk-Mode: Elite – pulsierender Glutring am Fuß, Krönchen über dem Kopf
		var p := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 160.0)
		draw_arc(Vector2(0, 8), 22.0, 0.0, TAU, 28, Color(1.0, 0.45, 0.15, 0.85 * p), 3.0)
		draw_arc(Vector2(0, 8), 28.0, 0.0, TAU, 28, Color(1.0, 0.7, 0.2, 0.35 * p), 2.0)
		var k := Vector2(0, -56)
		if not elite_bild:   # mit Elite-Blatt ohne Krönchen
			draw_colored_polygon(PackedVector2Array([k + Vector2(-9, 4), k + Vector2(-9, -4), k + Vector2(-4, 0), k + Vector2(0, -7), k + Vector2(4, 0), k + Vector2(9, -4), k + Vector2(9, 4)]), Color("ffb347"))
	if vorstoss:
		# Vorstoß – rotes Lauflicht am Fuß
		var t := Time.get_ticks_msec() / 1000.0
		for i in 8:
			var a := t * 3.0 + i * TAU / 8.0
			draw_arc(Vector2(0, 10), 30.0, a, a + 0.35, 6, Color(1.0, 0.25, 0.2, 0.9), 3.0)
	if float(daten.get("panzerung", 0.0)) > 0.0:
		# Panzerung: kleine Stahlplakette am Fuß, blitzt bei jedem Treffer auf
		var pm := Vector2(15, 10) if Werte.grafik_neu else Vector2(15, 4)
		var hell := _panzer_blitz > 0.0
		var form := PackedVector2Array([pm + Vector2(-5, -5), pm + Vector2(5, -5), pm + Vector2(5, 1), pm + Vector2(0, 6), pm + Vector2(-5, 1)])
		draw_colored_polygon(form, Color("e8f0ff") if hell else Color("8a95a8"))
		form.append(form[0])
		draw_polyline(form, Color("1a1f2a"), 1.5)
	if markiert > 0.0:
		# Zielmarkierung: Fadenkreuz
		# neue Grafik: kleiner und leiser (Lesbarkeit), am Fuß der Figur
		var k := 0.65 if Werte.grafik_neu else 1.0
		var m := Vector2(0, 6) if Werte.grafik_neu else Vector2(0, -8)
		var rot := Color(1.0, 0.25, 0.3, 0.6 if Werte.grafik_neu else 0.9)
		draw_arc(m, 20.0 * k, 0.0, TAU, 24, rot, 2.0)
		draw_line(m + Vector2(-26, 0) * k, m + Vector2(-12, 0) * k, rot, 2.0)
		draw_line(m + Vector2(12, 0) * k, m + Vector2(26, 0) * k, rot, 2.0)
		draw_line(m + Vector2(0, -26) * k, m + Vector2(0, -12) * k, rot, 2.0)
		draw_line(m + Vector2(0, 12) * k, m + Vector2(0, 26) * k, rot, 2.0)
	if rolle == "sprenger":
		# Warnzeichen über dem Kopf, blinkend
		var an := fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.4
		var farbe := Color("ffb347") if an else Color("ff5a1f")
		draw_colored_polygon(PackedVector2Array([Vector2(0, -78), Vector2(-13, -56), Vector2(13, -56)]), farbe)
		draw_rect(Rect2(-2, -72, 4, 9), Color("2a1608"))
		draw_rect(Rect2(-2, -61, 4, 3), Color("2a1608"))
		if _zuendung >= 0.0:
			# Zündung läuft: Ring um das Warnzeichen füllt sich, bis es knallt
			var anteil := clampf(_zuendung / zuendzeit(), 0.0, 1.0)
			draw_arc(Vector2(0, -64), 19.0, 0.0, TAU, 32, Color(0, 0, 0, 0.55), 5.0)
			draw_arc(Vector2(0, -64), 19.0, -PI / 2.0, -PI / 2.0 + TAU * anteil, 32, Color("ff5a1f"), 4.0)
	if rolle == "fahne":
		draw_rect(Rect2(-2, -84, 4, 40), Color("3a2a1c"))
		draw_rect(Rect2(2, -84, 22, 14), Color("ff5ad0"))
	if leben < max_leben and not Werte.grafik_hd:   # HD-2D: Balken als 3D-Bild über der Figur (hd_ansicht.gd)
		var y := -92.0 if rolle == "fahne" else (-66.0 if rolle == "belagerung" else -46.0)
		draw_rect(Rect2(-16, y, 32, 6), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-14, y + 2, 28.0 * clampf(leben / max_leben, 0.0, 1.0), 2), Color("ff5a4d"))


## Nur für das Testprotokoll: wie viele Stellungen liegen auf dem Wallstück neben dem Andockpunkt, und wie viele nah dran?
func _dock_wall_text() -> String:
	var hier := karte.zelle_bei(position)
	var nah := 0
	for z: Vector2i in karte.ausbau:
		if karte.ausbau[z] == Karte.STELLUNG and Vector2(z - hier).length() <= 2.5:
			nah += 1
	return "(Stellungen in 2,5 Feldern: %d)" % nah   # sprache: fest
