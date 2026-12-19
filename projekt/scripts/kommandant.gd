class_name Kommandant
extends Einheit
var touch_richtung := Vector2.ZERO   # Joystick am Handy, -1..1
var ego := false                     # Ego-Sicht – der Spieler steuert und schießt selbst (ego_modus.gd)
var fortschritt: BrakkFortschritt = null   # Brakk-Mode – Stufen, Ringe, Ulti (brakk_fortschritt.gd)
var unverwundbar := 0.0              # Brakk-Mode – Tumble: so lange (Sekunden) prallt alles ab
var luft := false                    # Brakk-Mode – Sonde 7 schwebt (setzt ego_sonde.gd); 7.12. (F1): auch FigurSonde
var kit: FigurKit = null             # Fähigkeiten der Figur im Normalmodus (null = Brakk-Modus)
var stufen: HeldStufen = null        # Stufen 1–10 im Normalmodus (held_stufen.gd, null = Brakk-Modus)
var marsch := false                  # Laufbefehl unterwegs (Ziel = anker)
var kletter_ziel := Karte.KEINE      # am Ende des Wegs auf diesen Erdwall steigen
## Normalmodus: gesteuert wird mit Klicks (held_steuerung.gd → befehl_lauf), Q/E/R stecken im Kit (figur_*.gd).
## Ohne Befehl handelt er selbst. Alles Weitere hier beschreibt den Brakk-Modus ohne Ego-Sicht.
## Kommandant Brakk: einmal pro Partie. Angeklickt mit WASD gesteuert, sonst handelt er selbst (16.11.):
##   im Kampf geht er auf Gegner nahe seinem Posten los, ohne Gegner kehrt er zum Posten zurück (wo man ihn zuletzt hingestellt hat).
## Schießt von selbst auf den vordersten Gegner.
##   [Q] Sammeln: Bodentruppen im Umkreis folgen ihm. Nochmal [Q]: Losschlagen auf das Feld unter der Maus (Werteschub).
##   [E] Klettern: auf einen angrenzenden Erdwall und wieder herunter. Oben schießt er weiter und sieht über sein Wallstück.
##   [R] Klonmaschine: auf ein freies Feld setzen, hält bis zum Rundenende. Wer hindurchgeht, wird einmal geklont – auch
##       Gegner. Danach Pause über Werte.KLON_ABKLINGZEIT_RUNDEN (im Brakk-Mode: einmal pro Runde).
## Auf einem verlorenen Checkpoint holt er ihn viel schneller zurück. Fällt er, steht er zur nächsten Runde wieder da.

var aufstellung := Karte.KEINE
var oben := false
var gefallen := false
var gesammelt: Array = []
var q_rest := 0.0
var e_rest := 0.0
var klon_rest := 0                  # Runden, bis die Klonmaschine wieder bereit ist (0 = bereit)
## Gesperrt? Setzen: true = gerade benutzt (volle Abklingzeit), false = sofort wieder bereit (Brakk-Tutorial).
var klon_genutzt: bool:
	get:
		return klon_rest > 0
	set(neu):
		klon_rest = Werte.KLON_ABKLINGZEIT_RUNDEN if neu else 0
var _angriff_t := -1.0             # läuft die Angriffsanimation: Sekunden seit Beginn (-1 = keine)
var _angriff_ziel: Node2D = null
var _schuesse := 0
var anker := Vector2.INF           # sein Posten: dorthin kehrt er zurück, wenn er selbst handelt
const JAGD_FELDER := 3.5           # so weit (Felder) vom Posten geht er selbst auf Gegner los


func einrichten_kommandant(p_spiel: Node, p_karte: Karte, zelle: Vector2i, figur: String = "brakk") -> void:
	spiel = p_spiel
	karte = p_karte
	daten = Werte.KOMMANDANT.duplicate() if not Werte.FIGUREN.has(figur) else (Werte.FIGUREN[figur] as Dictionary).duplicate(true)
	if not spiel.brakk_modus:
		if not Werte.FIGUREN.has(figur):
			daten.merge(Werte.FIGUR_BRAKK, true)
		daten.merge(daten.get("normal", {}), true)
		stufen = HeldStufen.new(figur if Werte.HELD_AURA.has(figur) else "brakk")
		stufen.aufgestiegen.connect(_aufstieg)
	faehigkeit = ""
	max_leben = float(daten["leben"])
	leben = max_leben
	aufstellung = zelle
	position = karte.mitte(zelle)
	zustand = Zustand.BODEN
	_sprite = Figur.new()
	add_child(_sprite)
	_sprite.einrichten(daten)
	if figur == "sonde7":
		kit = FigurSonde.new(self, figur)
	elif figur == "irrtuermer":
		kit = FigurIrrtuermer.new(self, figur)
	elif figur == "paul":
		kit = FigurPaul.new(self, figur)
	elif stufen != null:
		kit = FigurBrakk.new(self, figur)
	if kit != null:
		_sprite.atmen = float(daten.get("atmen", 0.0))
		_sprite.stehen_sek = float(daten.get("stehen_sek", 0.0))


func _physics_process(_takt: float) -> void:
	var delta := Werte.sim_schritt()   # 9a: feste Schrittweite, unabhaengig von Tempo und Bildrate
	if fortschritt != null:
		fortschritt.wirke(spiel)   # Ringfelder auch, wenn Brakk gefallen ist
	if gefallen:
		return
	_abkling -= delta
	_treffer -= delta
	q_rest -= delta
	unverwundbar -= delta
	e_rest -= delta
	if kit != null:
		kit.weiter(delta)
	gesammelt = gesammelt.filter(func(e): return is_instance_valid(e) and e.folge == self)
	if oben and karte.inhalt(posten_zelle) != Karte.WALL:
		_runter(true)   # der Wall unter ihm ist gefallen
	# Bewegung mit WASD
	var r := Vector2.ZERO
	if spiel.kommandant_steuerbar():
		if Input.is_physical_key_pressed(KEY_A):
			r.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D):
			r.x += 1.0
		if Input.is_physical_key_pressed(KEY_W):
			r.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S):
			r.y += 1.0
		r += touch_richtung   # Joystick am Handy (touch.gd)
	if anker == Vector2.INF:
		anker = position
	if kit != null and kit.steht_still():
		r = Vector2.ZERO   # Irrtürmer lädt die Überladung auf
	var gesteuert := r != Vector2.ZERO
	if marsch:
		r = _marschiere() if kit == null or not kit.steht_still() else Vector2.ZERO
	elif not gesteuert and not ego and (stufen != null or not spiel.kommandant_gewaehlt()) and (am_boden() or (kit != null and luft)) and _angriff_t < 0.0:
		r = _selbst()
		if kit is FigurPaul and spiel.im_kampf():   # ohne Steuerung zur nächsten Münze
			var m: Vector2 = (kit as FigurPaul).ziel_selbst()
			if m != Vector2.INF and m.distance_to(position) > 3.0:
				r = (m - position).normalized()
	if not marsch and kit != null:   # Paul läuft selbst zu seinem Bauplatz (Pauls Laden), Sonde 7 fliegt den Bombenteppich
		var br := kit.eigene_richtung()
		if br != Vector2.INF:
			r = br
	if not ego:
		_sprite.bewegt(r != Vector2.ZERO)
	if r != Vector2.ZERO:
		var schritt := r.normalized() * float(daten["tempo"]) * Werte.ZELLE * delta * (kit.tempo_faktor() if kit != null else 1.0)
		if not oben:
			schritt *= karte.boden_tempo(position)   # Sumpf bremst, Eis beschleunigt (eigene Karten)
		if absf(r.x) > 0.0:
			_sprite.flip_h = r.x < 0.0
		_versuche(Vector2(schritt.x, 0.0))
		_versuche(Vector2(0.0, schritt.y))
		if gesteuert:
			anker = position   # gesteuert: der Posten wandert mit
	# Schießen: im Kampf auf den vordersten Gegner in Reichweite
	if spiel.im_kampf() and not ego:
		if kit != null:
			kit.feuern(delta)   # Normalwaffe der Figur
		else:
			_angriff(delta)
	queue_redraw()


## Selbst handeln: Richtung, in die er gehen will (oder Null). Gegner nahe dem Posten außerhalb der Schussweite → hin,
## sonst zurück zum Posten. Gegangen wird über den Wegesucher der Truppen (um Wälle herum).
func _selbst() -> Vector2:
	var ziel := Vector2.INF
	if spiel.im_kampf():
		var g: Node2D = spiel.gegner_in_reichweite(anker, JAGD_FELDER * Werte.ZELLE, false, Karte.KEINE, "erste", false)
		if g != null:
			if position.distance_to(g.position) <= reichweite_jetzt() * Werte.ZELLE * 0.8:
				return Vector2.ZERO
			ziel = g.position
	if ziel == Vector2.INF:
		if position.distance_to(anker) <= 6.0:
			return Vector2.ZERO
		ziel = anker
	var hier := karte.zelle_bei(position)
	var dort := karte.zelle_bei(ziel)
	if hier != dort and not (kit != null and luft):   # schwebend geradewegs über die Wälle
		var weg := karte.einheiten_weg(hier, dort)
		if weg.size() >= 2:
			ziel = karte.mitte(weg[1])
		elif weg.is_empty():
			return Vector2.ZERO   # kein Weg (z. B. Gegner hinter Wällen): stehen bleiben
	return (ziel - position).normalized() if position.distance_to(ziel) > 2.0 else Vector2.ZERO


## Laufbefehl (Normalmodus): freies Feld = hinlaufen, reiner Erdwall = hinlaufen und hochklettern (wer klettern kann).
## Der neue Posten ist das Ziel. Rückgabe: Meldung ("" = verstanden).
func befehl_lauf(punkt: Vector2) -> String:
	if gefallen or kit == null:
		return ""
	var z := karte.zelle_bei(punkt)
	var hier := karte.zelle_bei(position) if not oben else _fuss_feld(posten_zelle, position)
	var ziel := punkt
	var wall := Karte.KEINE
	if klettert_auf(z):
		if oben and z == posten_zelle:
			return ""
		wall = z
		ziel = karte.mitte(_fuss_feld(z, karte.mitte(hier)))
	elif not karte.in_karte(z) or not karte.ist_begehbar(z):
		ziel = kit.freies_feld(punkt)
	var dort := karte.zelle_bei(ziel)
	if not luft and hier != dort and karte.einheiten_weg(hier, dort).is_empty():
		return tr("Dort kommt er nicht hin.") if stufen.held != "sonde7" else tr("Dort kommt sie nicht hin.")
	kit.befehl()
	anker = ziel
	kletter_ziel = wall
	marsch = true
	kit.notiere("lauf", punkt)
	return ""


## Laufbefehl verwerfen (er bleibt, wo er ist).
func befehl_ende() -> void:
	marsch = false
	kletter_ziel = Karte.KEINE


## Kann er auf dieses Feld klettern? Nur reine Erdwälle mit freiem Feld daneben.
func klettert_auf(z: Vector2i) -> bool:
	return float(daten["wall_bonus"]) > 0.0 and not luft and karte.inhalt(z) == Karte.WALL and not karte.ausbau.has(z) \
		and not karte.stuetze_von.has(z) and _fuss_feld(z, position) != Karte.KEINE


## Freies Feld neben dem Wall `z`, das `von` am nächsten liegt.
func _fuss_feld(z: Vector2i, von: Vector2) -> Vector2i:
	var beste := Karte.KEINE
	for n in Karte.NACHBARN:
		var f: Vector2i = z + n
		if karte.in_karte(f) and karte.ist_begehbar(f) and (beste == Karte.KEINE or von.distance_to(karte.mitte(f)) < von.distance_to(karte.mitte(beste))):
			beste = f
	return beste


## Richtung auf dem Weg zum befohlenen Ziel; am Ziel klettert er bzw. bleibt stehen.
func _marschiere() -> Vector2:
	if oben:
		var ab := _fuss_feld(posten_zelle, anker)
		if ab == Karte.KEINE:
			marsch = false
			return Vector2.ZERO
		oben = false
		posten_zelle = Karte.KEINE
		zustand = Zustand.BODEN
		position = karte.mitte(ab)
	if position.distance_to(anker) <= 4.0:
		marsch = false
		if kletter_ziel != Karte.KEINE and klettert_auf(kletter_ziel):
			oben = true
			posten_zelle = kletter_ziel
			zustand = Zustand.AUF_POSTEN
			position = karte.mitte(kletter_ziel) + Vector2(0, -12)
		kletter_ziel = Karte.KEINE
		return Vector2.ZERO
	var ziel := anker
	var hier := karte.zelle_bei(position)
	var dort := karte.zelle_bei(anker)
	if hier != dort and not luft:
		var weg := karte.einheiten_weg(hier, dort)
		if weg.size() >= 2:
			ziel = karte.mitte(weg[1])
		elif weg.is_empty():   # der Weg ist inzwischen verbaut
			marsch = false
			anker = position
			return Vector2.ZERO
	return (ziel - position).normalized()


## Aufgezeichneten Befehl ausführen (Nachspielen): Laufbefehl, Ausbilden, Meisterwahl, Q/E/R.
func fuehre_aus(a: Dictionary) -> String:
	if kit == null:
		return ""
	var punkt := Vector2(float(a["px"]), float(a["py"]))
	match str(a["taste"]):
		"lauf":
			return befehl_lauf(punkt)
		"stufe":
			return ausbilden()
		"meister":
			return "" if waehle_meister(str(a["platz"]), str(a["id"])) else "Karte nicht frei"   # sprache: fest (Protokoll)
		"gold":
			return (kit as FigurPaul).starte_goldene_runde() if kit is FigurPaul else ""
	return kit.taste(str(a["taste"]), punkt)


# ------------------------------------------------------------ Stufen (Normalmodus)

## „Ausbilden“: nächste Stufe sofort für Budget. Rückgabe: Meldung.
func ausbilden() -> String:
	if stufen == null or stufen.stufe >= HeldStufen.hoechste():
		return ""
	if gefallen:
		return kit.gesperrt("n")
	var preis := stufen.preis()
	if not spiel.sandbox:
		if int(spiel.budget) < preis:
			return tr("Nicht genug Budget: Ausbilden kostet %d.") % preis
		spiel.budget -= preis
	kit.notiere("stufe", position)
	stufen.steige()
	return ""


## Was ein Spielstand vom Helden merkt (Stufe, EXP, Meister-Karten, Pausen über Runden).
func stand() -> Dictionary:
	if stufen == null:
		return {}
	var aus := {"stufen": stufen.speichern(), "posten": [anker.x, anker.y] if anker != Vector2.INF else []}
	aus["pausen"] = [snappedf(kit.q_rest, 0.1), snappedf(kit.e_rest, 0.1)]   # Pausen von Q und E gehen in die nächste Runde mit
	if kit is FigurPaul:
		aus["shift_rest"] = (kit as FigurPaul).shift_rest
		aus["gold_welle"] = (kit as FigurPaul).gold_welle
	return aus


func lade_stand(d: Dictionary) -> void:
	if stufen == null or d.is_empty():
		return
	stufen.lade(d.get("stufen", {}))
	stufe_anwenden()
	var pausen: Array = d.get("pausen", [0.0, 0.0])
	kit.q_rest = float(pausen[0])
	kit.e_rest = float(pausen[1])
	var p: Array = d.get("posten", [])
	if p.size() == 2:
		anker = Vector2(float(p[0]), float(p[1]))
	if kit is FigurPaul:
		(kit as FigurPaul).shift_rest = int(d.get("shift_rest", 0))
		(kit as FigurPaul).gold_welle = int(d.get("gold_welle", 0))


func waehle_meister(platz: String, id: String) -> bool:
	if stufen == null or not stufen.waehle(platz, id):
		return false
	spiel._notiere({"a": "figur", "taste": "meister", "x": 0, "y": 0, "px": 0.0, "py": 0.0, "platz": platz, "id": id})
	return true


## Mehr Leben aus der Stufe; das aktuelle Leben wächst um denselben Betrag mit.
func stufe_anwenden() -> void:
	var neu := roundf(float(daten["leben"]) * stufen.leben_faktor())
	leben = clampf(leben + neu - max_leben, 1.0, neu) if not gefallen else leben
	max_leben = neu


func _aufstieg(stufe: int) -> void:
	stufe_anwenden()
	if gefallen:
		return
	var farbe := Color(str(Werte.HELD_AURA[stufen.held]["farbe"]))
	HeldFx.zeige(spiel, "aufstieg", position, farbe.lightened(0.3))
	if _sprite._angriff_sek <= 0.0 and not oben:
		_sprite.einmal_name("aufstieg", 0.9)
	Ton.am_ort(spiel, "ui-achievement", position)
	if stufe >= HeldStufen.hoechste():
		spiel.melde(tr("%s ist Stufe %d: In der Bauphase wartet das Meisterstück.") % [tr(str(daten["name"])), stufe], 5.0)
	elif stufe in (Werte.HELD_STUFEN["karte"] as Dictionary).values():
		spiel.melde(tr("%s ist Stufe %d: In der Bauphase wartet eine neue Helden-Karte.") % [tr(str(daten["name"])), stufe], 4.0)


## Angriff im Takt der Animation: Sie läuft einmal durch, und in den Bildern mit dem Laserblitz fällt je ein Schuss.
func _angriff(delta: float) -> void:
	var weite := reichweite_jetzt() * Werte.ZELLE
	var dauer := float(daten["angriff_dauer"])
	if _angriff_t < 0.0:
		if _abkling > 0.0 or spiel.im_rauch(position):
			return
		_angriff_ziel = spiel.gegner_in_reichweite(position, weite, not oben, posten_zelle if oben else Karte.KEINE, "erste", false)
		if _angriff_ziel == null:
			return
		_angriff_t = 0.0
		_schuesse = 0
		_abkling = dauer
		_sprite.flip_h = _angriff_ziel.position.x < position.x
		_sprite.angriff(dauer)
		return
	_angriff_t += delta
	var bilder: Array = daten["schuss_bilder"]
	var bild := int(_angriff_t / dauer * float(daten["bilder"][2]))
	if _schuesse < bilder.size() and bild >= int(bilder[_schuesse]):
		_schuesse += 1
		if not is_instance_valid(_angriff_ziel) or _angriff_ziel._tot or position.distance_to(_angriff_ziel.position) > weite:
			_angriff_ziel = spiel.gegner_in_reichweite(position, weite, not oben, posten_zelle if oben else Karte.KEINE, "erste", false)
		if _angriff_ziel != null:
			var m: Vector2 = daten["muendung"]
			if _sprite.flip_h:
				m.x = -m.x
			spiel.schadensquelle = "fabrik:-1,-1"
			spiel.schuetze = null   # Brakk zählt nicht als Wachposten-Truppe
			spiel.schuss_herkunft = position
			Ton.am_ort(spiel, "tc-pistol", position)
			spiel.strahl(position + m, _angriff_ziel.position, Color(daten["schussfarbe"]), 3.0)
			_angriff_ziel.nimm_schaden(float(daten["schaden"]))
	if _angriff_t >= dauer:
		_angriff_t = -1.0


## Ein Stück gehen, wenn das Zielfeld passt: unten freie Felder, oben nur Erdwälle.
func _versuche(schritt: Vector2) -> void:
	if schritt == Vector2.ZERO:
		return
	var neu := position + schritt
	var fuss := neu - (Vector2(0, -12) if oben else Vector2.ZERO)
	var z := karte.zelle_bei(fuss)
	var ok := karte.inhalt(z) == Karte.WALL if oben else karte.ist_begehbar(z)
	if not ok and kit != null and luft:
		ok = karte.inhalt(z) == Karte.WALL   # Sonde 7 schwebt über Erdwälle
	if ok and karte.in_karte(z):
		position = neu
		if oben and z != posten_zelle:
			posten_zelle = z


func reichweite_jetzt() -> float:
	return float(daten["reichweite"]) + (float(daten["wall_bonus"]) if oben else 0.0) + _hoehe() + (kit.weite_plus() if kit != null else 0.0)   # Anhöhe


func am_boden() -> bool:
	return not gefallen and not oben and not luft


func bodentruppe() -> bool:
	return am_boden()


## in der Luft (Sonde 7 schwebt) zielen Fernkämpfer auf sie wie auf eine Stellung – Nahkämpfer erreichen sie nicht.
func in_stellung() -> bool:
	return not gefallen and (oben or luft)


# ------------------------------------------------------------ Fähigkeiten

## [Q]: sammeln – oder, wenn schon gesammelt, losschlagen auf `punkt`.
func taste_q(punkt: Vector2) -> String:
	if kit != null:
		return kit.taste("q", punkt)
	if gefallen:
		return ""
	if not gesammelt.is_empty():
		var ziel := karte.zelle_bei(punkt)
		for e in gesammelt:
			e.folge = null
			e.sturm_bis = float(daten["sturm_sek"])
			e.sturm_ziel = ziel
		var n := gesammelt.size()
		gesammelt.clear()
		q_rest = float(daten["sturm_abklingzeit"])
		spiel.effekte.linie(position, punkt, Color("c9a6ff"))
		return tr("Losschlagen! %d Truppen stürmen %d Sekunden lang schneller und feuern rascher.") % [n, int(daten["sturm_sek"])]
	if q_rest > 0.0:
		return tr("Sammeln wieder in %.0f s.") % ceilf(q_rest)
	var radius := float(daten["sammel_radius"]) * Werte.ZELLE
	for e in spiel.einheiten:
		if e == self or e is Kommandant or not is_instance_valid(e) or e.ist_pilot or not e.am_boden():
			continue
		if position.distance_to(e.position) <= radius:
			e.folge_kommandant(self)
			gesammelt.append(e)
	q_rest = float(daten["sammel_abklingzeit"])
	spiel.effekte.flaeche(position, radius, Color("c9a6ff"))
	if gesammelt.is_empty():
		return tr("Keine Bodentruppen in der Nähe.")
	return tr("Sammeln: %d Truppen folgen Brakk. [Q] nochmal = Losschlagen auf das Feld unter der Maus.") % gesammelt.size()


## [E]: auf einen angrenzenden Erdwall klettern oder herunter.
func taste_e(punkt: Vector2) -> String:
	if kit != null:
		return kit.taste("e", punkt)
	if gefallen:
		return ""
	if e_rest > 0.0:
		return tr("Klettern wieder in %.0f s.") % ceilf(e_rest)
	if oben:
		return "" if _runter(false) else tr("Kein freies Feld neben dem Wall.")
	var hier := karte.zelle_bei(position)
	var bester := Karte.KEINE
	var beste := INF
	for n in Karte.NACHBARN:
		var w: Vector2i = hier + n
		if karte.inhalt(w) == Karte.WALL and punkt.distance_to(karte.mitte(w)) < beste:
			beste = punkt.distance_to(karte.mitte(w))
			bester = w
	if bester == Karte.KEINE:
		return tr("Kein Erdwall direkt daneben.")
	oben = true
	posten_zelle = bester
	zustand = Zustand.AUF_POSTEN
	position = karte.mitte(bester) + Vector2(0, -12)
	e_rest = float(daten["kletter_abklingzeit"])
	return tr("Brakk steht auf dem Wall: +%s Reichweite, Sicht über sein Wallstück.") % str(daten["wall_bonus"])


func _runter(gestuerzt: bool) -> bool:
	var hier := posten_zelle
	for n in Karte.NACHBARN:
		var f: Vector2i = hier + n
		if karte.ist_begehbar(f):
			oben = false
			posten_zelle = Karte.KEINE
			zustand = Zustand.BODEN
			position = karte.mitte(f)
			if not gestuerzt:
				e_rest = float(daten["kletter_abklingzeit"])
			return true
	if gestuerzt:
		oben = false
		posten_zelle = Karte.KEINE
		zustand = Zustand.BODEN
		position = karte.mitte(hier)
	return false


func nimm_schaden(menge: float) -> void:
	if gefallen or unverwundbar > 0.0:
		return
	if fortschritt != null:
		menge *= 1.0 - float(fortschritt.brakk_wert("schutz", 0.0))   # Wallring
		if spiel.ego != null and spiel.ego.kit != null:
			menge *= 1.0 - spiel.ego.kit.schutz()   # Ring-Wirkung an einem Spell (Wallring)
		if spiel.ego != null:
			menge *= 1.0 - spiel.ego.syn_schutz()   # Paar „Blitzschild“
			menge *= spiel.ego.wall.schaden_faktor(position)   # Lichtkuppel des Wallrings, Notschild (brakk_wall.gd)
			if menge <= 0.0:
				return
	var f: float = spiel.schild_faktor(position)
	if f < 1.0:
		spiel.kuppel_abgefangen(position, menge * (1.0 - f))
	menge *= f
	leben -= menge
	_treffer = 0.08
	if fortschritt != null and spiel.ego != null:
		spiel.ego.wall.nach_treffer(self)   # Wallring St. 3 – unter 30 % Leben der Notschild
	if leben <= 0.0:
		faellt()


## [R] der Figur (Brakks Klonmaschine bleibt in main.stelle_klonmaschine).
func taste_r(punkt: Vector2) -> String:
	return kit.taste("r", punkt) if kit != null else ""


func faellt() -> void:
	gefallen = true
	marsch = false
	if kit != null:
		kit.faellt()
	if spiel.has_method("brakk_ereignis"):
		spiel.brakk_ereignis("brakk_tod")   # Run-Protokoll
	if stufen != null:
		_sterben()
	else:
		visible = false
	for e in gesammelt:
		if is_instance_valid(e):
			e.folge = null
	gesammelt.clear()
	if kit != null:
		spiel.melde(tr("%s ist gefallen – zur nächsten Runde wieder bereit.") % tr(str(daten["name"])), 4.0)
	elif not spiel.brakk_modus:
		spiel.melde(tr("Brakk ist gefallen – zur nächsten Runde steht er wieder bereit."), 4.0)   # im Brakk-Mode meldet die Ego-Sicht den Respawn


## Normalmodus: Sterbebewegung am Ort, danach steht dort bis zur nächsten Runde eine kleine Holo-Marke.
const TOD_SEK := 1.1
var _marke: HeldFx = null

func _sterben() -> void:
	ausgewaehlt = false
	oben = false
	posten_zelle = Karte.KEINE
	luft = false
	zustand = Zustand.BODEN
	_sprite.hoehe = 0.0
	_sprite.stirb(TOD_SEK)
	Ton.am_ort(spiel, "death-tc", position)
	kit.tod_bild()
	queue_redraw()
	var tw := create_tween()
	tw.tween_interval(TOD_SEK + 0.5)
	tw.tween_callback(func() -> void:
		if gefallen:
			_sprite.visible = false
			_marke = HeldFx.zeige(spiel, "marke", position, Color(str(Werte.HELD_AURA[stufen.held]["farbe"])).lightened(0.2), 100000.0))


## Zurück auf dem Feld: an der Basis hereingebeamt; von dort läuft er selbst zu seinem Posten. Blockiert nichts.
func _zurueckkommen() -> void:
	if is_instance_valid(_marke):
		_marke.queue_free()
	_marke = null
	position = kit.freies_feld(karte.mitte(karte.basis) + Vector2(0, Werte.ZELLE * 1.5))   # davor, nicht hinter dem Gebäude
	if anker == Vector2.INF:
		anker = position
	if karte.zelle_bei(position) != karte.zelle_bei(anker) and karte.einheiten_weg(karte.zelle_bei(position), karte.zelle_bei(anker)).is_empty():
		anker = position   # der alte Posten ist zugebaut
	_sprite.visible = true
	_sprite.steh_auf()
	_sprite.modulate.a = 0.0
	HeldFx.zeige(spiel, "beam", position, Color(str(Werte.HELD_AURA[stufen.held]["farbe"])).lightened(0.35))
	Ton.am_ort(spiel, "beamen", position)
	var tw := create_tween()
	tw.tween_interval(0.3)
	tw.tween_property(_sprite, "modulate:a", 1.0, 0.3)


## Brakk-Mode – nach dem Respawn-Timer an der Basis wieder aufstehen, voll geheilt.
func aufstehen(z: Vector2i) -> void:
	gefallen = false
	visible = true
	oben = false
	posten_zelle = Karte.KEINE
	zustand = Zustand.BODEN
	position = karte.mitte(z)
	anker = position
	leben = max_leben


## Brakks Fähigkeiten wie bei den Figuren von Sonde 7 und Irrtürmer: [Taste, Rest ("" = bereit)].
func _brakk_anzeige() -> Array:
	var r := tr("%d R.") % klon_rest if klon_rest > 0 else ""   # Runden, bis die Klonmaschine wieder bereit ist
	return [["Q", "" if q_rest <= 0.0 else "%d" % ceili(q_rest)], ["E", "" if e_rest <= 0.0 else "%d" % ceili(e_rest)], ["R", r]]


## "" = Klonmaschine bereit (oder Brakk-Mode: dort bleibt die Anzeige wie bisher), sonst der Rest.
func klon_anzeige() -> String:
	if spiel.brakk_modus or klon_rest <= 0:
		return ""
	return tr_n("R · in %d Runde", "R · in %d Runden", klon_rest) % klon_rest


## Zwischen den Runden: wieder aufstehen, voll geheilt; die Abklingzeit der Klonmaschine läuft eine Runde weiter.
func neue_runde() -> void:
	if stufen != null:
		stufen.kill_bonus = 0.0
	if stufen != null and not gefallen and spiel.welle > 1:
		stufen.gib(HeldStufen.runden_exp(spiel.welle - 1))   # überlebte Runde
	if gefallen:
		gefallen = false
		visible = true
		oben = false
		posten_zelle = Karte.KEINE
		position = karte.mitte(aufstellung)
		if stufen != null:
			_zurueckkommen()
	zustand = Zustand.AUF_POSTEN if oben else Zustand.BODEN
	if fortschritt != null:
		fortschritt.gib(BrakkFortschritt.XP_WELLE, self)   # Brakk-Mode – Erfahrung für die abgewehrte Welle
		spiel.freie_waelle += BrakkFortschritt.FREIE_WAELLE   # jede Runde Erdwälle gratis (8.12.: 3)
		spiel.freie_stellungen += BrakkFortschritt.FREIE_STELLUNGEN   # und eine Stellung
	leben = max_leben
	gesammelt.clear()
	klon_rest = 0 if spiel.brakk_modus else maxi(0, klon_rest - 1)   # Brakk-Mode wie bisher jede Runde frei
	q_rest = 0.0
	e_rest = 0.0
	if kit != null:
		kit.neue_runde()


func _draw() -> void:
	if gefallen:
		return
	if stufen != null:
		kit.zeichne(self)   # Ring, Reichweite und Aura zeichnen held_steuerung.gd und held_aura.gd, Fähigkeiten stehen am Emblem
		if leben < max_leben:
			draw_rect(Rect2(-18, -70, 36, 6), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(-16, -68, 32.0 * clampf(leben / max_leben, 0.0, 1.0), 2), Color("ffd34d"))
		return
	# goldener Ring am Boden, damit man ihn im Gewühl findet
	if not spiel.brakk_modus:   # dort steht man selbst in ihm; der Ring liefe versetzt neben den Füßen her
		draw_arc(Vector2(0, 14 if not oben else 26), 17.0, 0.0, TAU, 24, Color("ffd34d"), 2.0)
	if not gesammelt.is_empty():
		draw_arc(Vector2.ZERO, float(daten["sammel_radius"]) * Werte.ZELLE, 0.0, TAU, 64, Color(0.79, 0.65, 1.0, 0.35), 1.5)
	if kit != null:
		kit.zeichne(self)
	if ausgewaehlt and spiel.ego == null:
		_zeichne_faehigkeiten()   # auch Brakk (Q Sammeln/Losschlagen, E Klettern, R Klonmaschine)
	if leben < max_leben:
		draw_rect(Rect2(-18, -64, 36, 6), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-16, -62, 32.0 * clampf(leben / max_leben, 0.0, 1.0), 2), Color("ffd34d"))


## Fähigkeitsanzeige der Figur über dem Kopf, solange sie angeklickt ist: Q/E/R mit Restzeit, grau = lädt.
func _zeichne_faehigkeiten() -> void:
	var schrift := ThemeDB.fallback_font
	var liste: Array = kit.anzeige() if kit != null else _brakk_anzeige()
	for i in liste.size():
		var e: Array = liste[i]
		var bereit := str(e[1]) == ""
		var m := Vector2(-30 + i * 30, -80)
		draw_rect(Rect2(m - Vector2(13, 9), Vector2(26, 18)), Color(0.03, 0.05, 0.08, 0.7))
		draw_rect(Rect2(m - Vector2(13, 9), Vector2(26, 18)), Color("ffd34d") if bereit else Color("6b6b75"), false, 1.5)
		var text := str(e[0]) if bereit else "%s %s" % [e[0], e[1]]
		if str(e[0]) == "R" and not bereit and kit != null:
			text = "R –"   # sprache: fest
		draw_string(schrift, m + Vector2(-13, 5), text, HORIZONTAL_ALIGNMENT_CENTER, 26, 11, Color.WHITE if bereit else Color("a8a8b4"))
