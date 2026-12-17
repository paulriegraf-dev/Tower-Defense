class_name EgoIrrtuermer
extends EgoKit
## Kit des Irrtürmers im Brakk-Mode: Mauern und Gefährte. Alle Zahlen in Werte.IRRTUERMER und
## Werte.PLIPLOP_PFADE. Belegung in Werte.ANFUEHRER_EGO (Linksklick Prellbolzen, Rechtsklick halten Hack, Q Überladen,
## X Hierher!, V Holotor (9.12., HoloTore), R Cockpit; Shift Rolle, Leertaste Sprung, E Lichttreppe, C Ringfeld wie bei Brakk).
## Ring-Signatur: zwei Ringslots (Hand und PliPlop) und der Verbund – trifft denselben Gegner innerhalb des Fensters je ein
## Effekt beider getragenen Ringe (aus Hand, PliPlop oder Hack), nimmt er mehr Schaden. Eine Regel, keine Paar-Tabelle.
## Ego-Bilder aus `assets/neu/ego/irrtuermer/` über HeldWaffenbild (`hbild`): Fingerpistole
## (0 Ruhe, 1 Schuss, 2–4 Rückstoß, 5–7 Hack, 5–8 Aufladen von [Q]), danach beide Finger einzeln für die Dauer der
## Überladung, Schnipp bei [X]. Der Rückfall ohne Bild bleibt Platzhalter aus Code.
## [R] Cockpit statt Aufsatz – Irrtürmer steigt in einen Zufallsturm (EgoCockpit, ego_cockpit.gd);
## der PliPlop bleibt draußen und kämpft weiter.
## Rechter Arm und linke Hand getrennt – die Fingerpistole kommt von rechts unten, die linke Hand (Armband
## mit vier Fassungen = Held-Satz) hebt sich beim Ringwechsel (Mausrad, [V]) mit Holo-Ring und beim Hack (der Hack-Strahl
## kommt dann aus ihrer Handfläche). Prellbolzen als Energie-Nadel mit Schweif, härterer Schuss, langsamerer Takt.

const Stil := preload("res://scripts/ui/ui_stil.gd")
const HACK_FARBE := Color("ffd34d")
const VERBUND_FARBE := Color("fff6c8")

var pp: PliPlop = null
var _bolzen: Array = []          # fliegende Prellbolzen: {p: Vector3, v: Vector3, weg, prall, knoten}
var _hack := false               # Rechtsklick gehalten
var _hack_ziel := {}             # {"art": "turm"/"batterie"/"pliplop", "zelle": Vector2i}
var _hack_takt := 0.0
var _hack_strahl: Node3D = null      # Datenfaden, Pakete, Holo-Ring am Ziel
var _ueberladen_rest := 0.0      # Cooldown von [Q]
var _welle := -1
var _blitz := 0.0
var _rueck := 0.0
var _tex_werfer: Texture2D
# Ring-Wirkung je Spell (Werte.RING_SPELLS)
var _hack_seit := 0.0            # so lange wird schon gehackt (Anlauf)
var _echo_ms := 0                # Echo des letzten Hack-Schusses fällig (ms)
var _echo_mal := 0.0
var _durch_an := false           # gerade ein Durchschlag-Treffer (keine Kette)
var _ueb_ende := []              # [bis ms, Punkt, Hitzestoß-Schaden] – Überladen endet
var _hier_angekommen := true
var _hier_ring := ""             # Ring beim Befehl „Hierher“ (wirkt am Haltepunkt)
var _hier_st := 1
var tor: HoloTore                 # [V] Holotor statt Ringtausch
var cockpit: EgoCockpit           # [R] Cockpit mit Zufallsturm
var hbild: HeldWaffenbild         # Fingerbilder
var _lade_ms := -100000           # ms: [Q] lädt auf (Bilder 5–8)
var _doppel_bis := 0              # ms: so lange zeigt die Hand beide Finger (Überladung)
var _finger_i := 0                # Überladung: welcher Finger zuletzt schoss
var _schnipp_ms := -100000        # ms: Schnipp bei [X]
const LADE_SEK := 0.4             # Aufladen von [Q] im Bild
var hlinks: HeldWaffenbild        # linke Hand
var hfinger_l: HeldWaffenbild     # zweite Fingerpistole links (gespiegelt) während [Q]
var _salve_n := 0                 # Bolzen der laufenden Dreischuss-Salve
var _taste_l := false             # Linksklick gehalten
var _taste_r := false             # Rechtsklick lädt den Fingerstrahl (kein Hack-Ziel im Blick)
var _halten_s := 0.0              # so lange schon Salve um Salve (Wirbelring: Anlauf)
var _druck_s := 0.0               # so lange gehalten
var _laden_s := -1.0              # Fingerstrahl lädt (Sekunden, -1 = nicht)
var _strahl_rest := 0.0           # Abklingzeit des Fingerstrahls
var _treppe_ms := -1              # Lichttreppe – Beginn der Handgeste (ms, -1 = keine)
var _links_finger := 0.0          # 0..1: linke Fingerpistole kommt ins Bild (Überladen)
const AUSLOESE_SEK := 0.45        # [Q]: so lange die Auslöse-Geste (Finger zusammen)
var _links := 0.0                 # 0..1: linke Hand oben
const HOLO_SEK := 1.6             # so lange steht der Holo-Ring nach einem Wechsel
# Ringsynergien (Werte.RING_GRUND, RING_SYNERGIE)
var _sig_t := 0.0                 # Signatur „Plasmapfütze“: bis zur nächsten Pfütze
var _sig_gel := true              # abwechselnd Gel und Brand
var _wache_t := 0.0               # Paar „Wachturm“: bis zur nächsten Markier-Runde
var _hack_zelle := Karte.KEINE    # zuletzt gehacktes Ziel (Paar „Werkstatt-Rhythmus“)
var _hack_art_alt := ""


## alle Ringe des Held-Satzes verändern Dreischuss und Fingerstrahl (Werte.RING_GRUND).
func grund_ringe() -> Array:
	var aus: Array = []
	for r: String in f().satz_ringe("held"):
		if not aus.has(r):
			aus.append(r)
	return aus


## Spells färbt der aktive Ring des Helden.
func spell_ring() -> String:
	return hand_ring()


func spell_ring_stufe() -> int:
	return maxi(1, f().satz_aktiv_stufe("held"))


## Wirkung eines beim Auslösen gemerkten Rings (Hierher, Cockpit wirken länger als der Ring aktiv sein muss).
func _gemerkt_w(spell: String, art: String, ring: String, st: int) -> float:
	var e := Werte.ring_spell("irrtuermer", spell, ring)
	return Werte.ring_spell_wert(e, st) if str(e.get("art", "")) == art else 0.0


func schutz() -> float:
	var s := super()
	if _hack:
		s = maxf(s, spell_w("hack", "schutz") / 100.0)
	if cockpit.an():
		# im Cockpit 50 % weniger Schaden, dazu der Schutz-Ring (beides wirkt zusammen)
		var ring_s := _gemerkt_w("cockpit", "schutz", cockpit.ring, cockpit.st) / 100.0
		s = 1.0 - (1.0 - s) * (1.0 - float(Werte.IRRTUERMER["cockpit"]["schutz"]) / 100.0) * (1.0 - ring_s)
	return s


## Takt-Faktor aus einem Feuerteam-Holotor (Irrtürmer durchgelaufen).
func _tausch_faktor() -> float:
	return tor.takt_faktor("held")


func _init(p_ego: EgoModus) -> void:
	super(p_ego)
	hbild = HeldWaffenbild.new(p_ego, "irrtuermer")
	hlinks = HeldWaffenbild.new(p_ego, "irrtuermer")
	hfinger_l = HeldWaffenbild.new(p_ego, "irrtuermer")
	cockpit = EgoCockpit.new(self)
	tor = HoloTore.new(self)
	_tex_werfer = ImageTexture.create_from_image(_male_werfer())
	pp = PliPlop.new()
	ego.spiel.figuren.add_child(pp)
	pp.einrichten(ego.spiel, self, ego._fuss2d() + Vector2(-Werte.ZELLE, Werte.ZELLE * 0.5), ego.brakk.max_leben * float(Werte.IRRTUERMER["pliplop"]["leben"]))


func f() -> BrakkFortschritt:
	return ego.brakk.fortschritt


## Ring in der Hand / am PliPlop ("" = keiner).
func hand_ring() -> String:
	return f().satz_aktiv("held")   # aktiver Ring des Held-Satzes


func pp_ring() -> String:
	return f().satz_aktiv("pp")


## Pfad des PliPlop (aus seinem Ring).
func pfad() -> Dictionary:
	return Werte.PLIPLOP_PFADE.get(pp_ring(), Werte.PLIPLOP_PFADE[""])


## "@held" / "@pp" = alle Ringe des Satzes zusammen (BrakkFortschritt.RING_STAPEL), sonst ein Ring.
func ring_wert(ring: String, schluessel: String, std: Variant) -> Variant:
	if ring == "@held":
		return f().satz_wert("held", schluessel, std)
	if ring == "@pp":
		return f().satz_wert("pp", schluessel, std)
	return super(ring, schluessel, std)


func pp_farbe() -> Color:
	return ego._ring_farbe(pp_ring()) if pp_ring() != "" else Color("9fe8ff")


func hand_farbe() -> Color:
	return ego._ring_farbe(hand_ring()) if hand_ring() != "" else Color("ffb070")


# ------------------------------------------------------------------ Aktionen

func aktion(was: String, gedrueckt: bool) -> bool:
	if cockpit.an():
		return cockpit.aktion(was, gedrueckt)
	match was:
		"prellbolzen":
			# Linksklick = Dreischuss, gehalten Salve um Salve (Wirbelring: läuft an)
			_taste_l = gedrueckt
			ego._feuer = gedrueckt
			if gedrueckt:
				_druck_s = 0.0
			return true
		"hack":
			# Vorgabe Paul: „Rechtsklick: Hack, wenn ein Turm in Reichweite im Blick ist, sonst der Ladestrahl“
			if gedrueckt:
				if not _hack_ziel_im_blick().is_empty() or cockpit.an():
					_hack_an()
				elif _strahl_rest <= 0.0:
					_taste_r = true
					_laden_s = 0.0
				else:
					ego.spiel.melde(tr("Fingerstrahl wieder in %.1f s.") % _strahl_rest, 0.8)
			else:
				if _taste_r and _laden_s >= float(Werte.IRRTUERMER["fingerstrahl"]["min_laden"]):
					_fingerstrahl()
				_taste_r = false
				_laden_s = -1.0
				_hack_aus()
			return true
	if not gedrueckt:
		return false
	match was:
		"ueberladen":
			_ueberladen()
		"hierher":
			_hierher()
		"holotor":
			_holotor()
		"cockpit":
			_cockpit()
		_:
			return false
	return true


func _hack_an() -> void:
	var ziel := _hack_ziel_im_blick()
	if ziel.is_empty():
		ego.spiel.melde(tr("Kein Formturm, keine Batterie und kein PliPlop im Blick (höchstens %s Felder).") % BrakkFortschritt._zahl(Werte.IRRTUERMER["hack"]["weite"]), 2.0)
		return
	_hack = true
	_hack_ziel = ziel
	_hack_takt = 0.0
	_hack_seit = 0.0
	ego._feuer = false
	if ego.schulter_an():
		ego.schulter.aktion("hack", 0.3, true, 0, 3)   # Hand hoch, hält Bild 3, solange gehackt wird
	if not Ton.da("irr_hack_schleife"):
		Ton.spiele(ego.spiel, "tc-arc", -8.0)   # Rückfall; sonst läuft die Hack-Schleife (weiter)


func _hack_aus() -> void:
	if _hack and ego.schulter_an():
		ego.schulter.aktion("hack", 0.25, false, 4, 6)   # Loslassen
	if _hack and syn("rhythmus"):
		# das Ziel feuert nach dem Loslassen noch kurz schneller
		var d := syn_d("rhythmus")
		var bis := Time.get_ticks_msec() + int(float(d["sek"]) * 1000.0)
		if str(_hack_ziel.get("art", "")) == "pliplop":
			pp.ueberladen_bis = maxi(pp.ueberladen_bis, bis)
		elif _hack_ziel.has("zelle"):
			var z: Vector2i = _hack_ziel["zelle"]
			var alt: Array = ego.spiel.turm_ueberladen.get(z, [])
			if alt.is_empty() or int(alt[0]) < bis:
				ego.spiel.turm_ueberladen[z] = [bis, float(d["mal"])]
		ego.spiel.effekte.welle(_hack_punkt(), Werte.ZELLE * 0.8, HACK_FARBE, "funk", 0.4)
	_hack = false
	Ton.halte(ego.spiel, "irr_hack_schleife", false)
	_hack_ziel = {}
	if _hack_strahl != null:
		_hack_strahl.visible = false   # Knoten mit Faden, Paketen und Ring


func _ueberladen() -> void:
	if _ueberladen_rest > 0.0:
		ego.spiel.melde(tr("Überladen wieder in %d s.") % ceili(_ueberladen_rest), 1.5)
		return
	var d: Dictionary = Werte.IRRTUERMER["ueberladen"]
	var sek := float(d["sek"]) * (1.0 + spell_w("ueberladen", "dauer") / 100.0)   # Wirbel-Ring
	var bis := Time.get_ticks_msec() + int(sek * 1000.0)
	var wo := Vector2.INF
	var turm := Karte.KEINE
	if _hack and str(_hack_ziel.get("art", "")) != "pliplop":
		var z: Vector2i = _hack_ziel["zelle"]
		ego.spiel.turm_ueberladen[z] = [bis, float(d["mal"])]
		ego.spiel.effekte.welle(ego.karte.mitte(z), Werte.ZELLE * 0.9, HACK_FARBE, "funk", 0.6)
		ego.spiel.melde(tr("Überladen: der gehackte Turm feuert %s s doppelt so schnell.") % BrakkFortschritt._zahl(sek), 2.0)
		wo = ego.karte.mitte(z)
		turm = z
	elif pp.einsatzbereit():
		pp.ueberladen_bis = bis
		ego.spiel.effekte.welle(pp.position, Werte.ZELLE * 0.9, HACK_FARBE, "funk", 0.6)
		ego.spiel.melde(tr("Überladen: Dauerfeuer aus beiden Fingern, PliPlop feuert %s s doppelt so schnell.") % BrakkFortschritt._zahl(sek), 2.0)
		wo = pp.position
	else:
		# [Q] ist immer auch ein eigener Spell des Helden – ohne PliPlop und Hack-Ziel nur das Dauerfeuer
		ego.spiel.melde(tr("Überladen: %s s Dauerfeuer aus beiden Fingern.") % BrakkFortschritt._zahl(sek), 2.0)
		wo = ego._fuss2d()
	_ueberladen_rest = float(d["abkling"]) * (1.0 - spell_w("ueberladen", "abkling") / 100.0)   # Takt-Ring
	_lade_ms = Time.get_ticks_msec()   # Aufladen, dann beide Finger bis zum Ende
	if ego.schulter_an():
		ego.schulter.aktion("ueberladen", AUSLOESE_SEK + 0.25)
	_doppel_bis = bis
	_ueberladen_spell(wo, turm, sek, bis)
	_zaehle("ueberladen")
	klang("irr_ueberladung", "alert", -8.0)


## Ring-Wirkung an „Überladen“ (Werte.RING_SPELLS) – am überladenen Turm bzw. PliPlop.
func _ueberladen_spell(wo: Vector2, turm: Vector2i, sek: float, bis: int) -> void:
	var w := spell_w("ueberladen", "truppenschild")
	if w > 0.0:
		var ende := Time.get_ticks_msec() + 8000
		for e: Einheit in ego.ringwerk._truppen_um(wo, 2.0):
			e.ring_schild = e.max_leben * w / 100.0
			e.ring_schild_bis = ende
			ego.spiel.effekte.welle(e.position, Werte.ZELLE * 0.55, hand_farbe(), "heil", 0.8)
	w = spell_w("ueberladen", "bremswelle")
	if w > 0.0:
		bremse_umkreis(wo, 2.0, w)
	w = spell_w("ueberladen", "markwelle")
	if w > 0.0:
		var bonus := float(BrakkFortschritt.RINGE["markierung"]["brakk_stufen"][clampi(spell_ring_stufe(), 1, 3) - 1]["mark_bonus"])
		for g: Gegner in _im_umkreis(wo, 2.5 * Werte.ZELLE):
			g.markiert = maxf(g.markiert, w)
			g.markier_faktor = bonus
			g.markiert_brakk = true
		ego.spiel.effekte.welle(wo, 2.5 * Werte.ZELLE, ego._ring_farbe("markierung"), "funk", 0.6)
	w = spell_w("ueberladen", "zweiter_turm")
	if w > 0.0 and turm != Karte.KEINE:
		var bester := Karte.KEINE
		var beste := 3.0 * Werte.ZELLE + 1.0
		for z: Vector2i in ego.karte.turm_art:
			if z != turm and ego.karte.ausbau.get(z, Karte.FREI) == Karte.TURM and ego.karte.mitte(z).distance_to(wo) < beste:
				beste = ego.karte.mitte(z).distance_to(wo)
				bester = z
		if bester != Karte.KEINE:
			ego.spiel.turm_ueberladen[bester] = [Time.get_ticks_msec() + int(sek * w / 100.0 * 1000.0), float(Werte.IRRTUERMER["ueberladen"]["mal"])]
			ego.spiel.effekte.strahl(wo, ego.karte.mitte(bester), HACK_FARBE, 2.0)
	w = spell_w("ueberladen", "hitzestoss")
	if w > 0.0:
		var d: Dictionary = Werte.IRRTUERMER["bolzen"]
		_ueb_ende = [bis, wo, float(d["schaden"]) * f().schaden_faktor() * w / 100.0]


## laufende Ring-Wirkungen (Ende des Überladens, Ankunft des PliPlop).
func _spells_weiter() -> void:
	if not _ueb_ende.is_empty() and Time.get_ticks_msec() >= int(_ueb_ende[0]):
		hitzestoss(_ueb_ende[1], 1.5, float(_ueb_ende[2]))
		_ueb_ende = []
	if pp.hier != Vector2.INF and not _hier_angekommen and pp.position.distance_to(pp.hier) <= Werte.ZELLE * 0.6:
		_hier_angekommen = true
		var w := _gemerkt_w("hierher", "ankunft_bremse", _hier_ring, _hier_st)
		if w > 0.0:
			bremse_umkreis(pp.position, 1.5, w)
		w = _gemerkt_w("hierher", "ankunft_brand", _hier_ring, _hier_st)
		if w > 0.0:
			brand_bei(pp.position, w, float(Werte.IRRTUERMER["bolzen"]["schaden"]) * f().schaden_faktor() * 0.3)


## Hack hält: Glut-Ring (der Turm selbst feuert schneller), Gel-Ring (der Strahl bremst).
func _hack_spell_weiter() -> void:
	var w := spell_w("hack", "turm_takt")
	if w > 0.0 and str(_hack_ziel.get("art", "")) != "pliplop":
		var z: Vector2i = _hack_ziel["zelle"]
		var alt: Array = ego.spiel.turm_ueberladen.get(z, [])
		if alt.is_empty() or int(alt[0]) < Time.get_ticks_msec() + 200 and float(alt[1]) <= 1.0 + w / 100.0:
			ego.spiel.turm_ueberladen[z] = [Time.get_ticks_msec() + 250, 1.0 + w / 100.0]
	w = spell_w("hack", "gelstrahl")
	if w > 0.0:
		var von := ego._fuss2d()
		var bis := _hack_punkt()
		var lang := von.distance_to(bis)
		for g: Gegner in _in_linie(von, (bis - von).normalized(), lang):
			g.gebremst = maxf(g.gebremst, w)


## Hierher: PliPlop pp-Wirkungen am Haltepunkt (Wall-, Takt-, Ziel-Ring).
func pp_hier_w(art: String) -> float:
	if pp.hier == Vector2.INF:
		return 0.0
	return _gemerkt_w("hierher", art, _hier_ring, _hier_st)


func _hierher() -> void:
	if not pp.einsatzbereit():
		ego.spiel.melde(tr("PliPlop ist nicht da."), 1.5)
		return
	if pp.hier != Vector2.INF:
		pp.hier = Vector2.INF
		_schnipp_ms = Time.get_ticks_msec()
		klang("irr_schnipp_plop")
		ego.spiel.melde(tr("PliPlop folgt wieder."), 1.5)
		return
	var p := ego.ziel_welt(true)
	var z := ego.karte.zelle_bei(p)
	if p.x < -9000.0 or not ego.karte.in_karte(z) or not ego.karte.ist_begehbar(z):
		ego.spiel.melde(tr("Dort kann PliPlop nicht hin."), 1.5)
		return
	pp.hier = p
	_schnipp_ms = Time.get_ticks_msec()   # Schnipp
	klang("irr_schnipp_plop")
	# Ring-Wirkung am Haltepunkt – der Ring beim Befehl zählt, solange PliPlop dort bleibt
	_hier_ring = spell_ring()
	_hier_st = spell_ring_stufe()
	_hier_angekommen = false
	if spell_hat("hierher", "springen"):
		ego.spiel.effekte.strahl(pp.position, p, pp_farbe(), 2.0)
		pp.position = pp._freier_platz(p)
	ego.spiel.effekte.flaeche(p, Werte.ZELLE * 0.5, pp_farbe())
	if ego.schulter_an():
		ego.schulter.aktion("geste", 0.7)
	ego.spiel.melde(tr("PliPlop rollt hin und bleibt dort – [X] nochmal: folgen."), 2.0)


## [V] Holotor zwischen zwei Erdwälle (HoloTore).
func _holotor() -> void:
	var grund := tor.setzen()
	if grund != "":
		ego.spiel.melde(grund, 2.0)
		return
	var t: Dictionary = tor.tore[tor.tore.size() - 1]
	var ziel := tr(str({"gegner": "Gegner", "geschoss": "Geschosse", "verbuendete": "Verbündete"}.get(HoloTore.ziel_von(str(t["ring"])), "")), "holotor")
	ego._ring_blitz = 0.3
	_schnipp_ms = Time.get_ticks_msec()
	if ego.schulter_an():
		ego.schulter.aktion("geste", 0.7)
	ego.spiel.melde(tr("Holotor (%s, wirkt auf %s) – %d/%d") % [_ring_name(str(t["ring"])), ziel, tor.tore.size(), int(Werte.HOLOTOR["max"])], 2.0)
	Ton.spiele(ego.spiel, "ui-klick", -4.0)


## [R] steigt in einen Zufallsturm (EgoCockpit); vorher endet ein laufender Hack.
func _cockpit() -> void:
	if cockpit.welle == int(ego.spiel.welle):
		ego.spiel.melde(tr("Das Cockpit geht einmal je Runde."), 1.5)
		return
	_hack_aus()
	cockpit.einsteigen()


# ------------------------------------------------------------------ Ablauf

func tempo_faktor() -> float:
	if cockpit.an():
		return 0.0   # im Cockpit steht er still
	if _hack:
		return float(Werte.IRRTUERMER["hack"]["tempo"])
	return 1.0


func weiter(echt: float, frei: bool) -> void:
	if int(ego.spiel.welle) != _welle:
		_welle = int(ego.spiel.welle)
		if not pp.gefallen:
			pp.leben = pp.max_leben   # neue Runde: PliPlop wie der Irrtürmer voll geheilt
	pp.max_leben = ego.brakk.max_leben * float(Werte.IRRTUERMER["pliplop"]["leben"])
	_ueberladen_rest = maxf(0.0, _ueberladen_rest - echt)
	_blitz = maxf(0.0, _blitz - echt)
	_rueck = maxf(0.0, _rueck - echt * 6.0)
	cockpit.weiter(echt, frei)
	var kam := ego._zu2d(ego.hd.kamera.global_position)
	pp.weiter(echt, ego._fuss2d(), _vorne2d(), kam)
	if pp.einsatzbereit() and not pp.leer() and pp.takt <= 0.0:
		_pp_schiesst()
	_bolzen_weiter(echt)
	var soll := 1.0 if (_hack or ego._hand_zeigen > 0.0 or _holo_an() or _treppe_geste()) else 0.0
	if _dauerfeuer() and not _hack:
		soll = 0.0   # die linke Hand ist jetzt die zweite Fingerpistole
	_links = move_toward(_links, soll, echt / (0.22 if soll > 0.0 else 0.4))
	_links_finger = move_toward(_links_finger, 1.0 if _dauerfeuer() and not _hack else 0.0, echt / 0.25)
	# Linksklick gehalten → nach der ersten Salve Fingerstrahl laden (nicht während [Q] und Hack)
	_strahl_rest = maxf(0.0, _strahl_rest - echt)
	if _dauerfeuer() or _ausloesung():
		_salve_n = 0
		var dt_soll := float(Werte.IRRTUERMER["ueberladen"]["dauerfeuer_takt"]) * float(ring_wert("@held", "takt", 1.0)) * _tausch_faktor()
		ego._takt = minf(ego._takt, dt_soll)   # Salvenpause nicht in das Dauerfeuer mitnehmen
		_laden_s = -1.0
	# Rechtsklick ohne Hack-Ziel lädt den Fingerstrahl (Linksklick bleibt frei für Salven)
	if _taste_r and frei and not _hack and not _dauerfeuer() and not _ausloesung():
		_laden_s = maxf(0.0, _laden_s) + echt * (1.0 + grund_w("strahl_laden") / 100.0)   # Wirbelring
	elif _laden_s >= 0.0 and (not frei or _hack):
		_laden_s = -1.0
		_taste_r = false
	_halten_s = _halten_s + echt if (_taste_l and frei and not _hack) else 0.0
	# angefangene Dreischuss-Salve zu Ende schießen, auch wenn die Taste schon los ist
	if _salve_n > 0 and not ego._feuer and frei and ego._takt <= 0.0 and not _hack:
		schuss()
	if _hack:
		if not frei or not _hack_gueltig():
			if frei:
				ego.spiel.melde(tr("Hack abgerissen."), 1.2)
			_hack_aus()
		else:
			_hack_takt -= echt
			_hack_seit += echt
			if _hack_takt <= 0.0:
				_hack_schuss()
				var echo := spell_w("hack", "echo")
				if echo > 0.0:
					_echo_ms = Time.get_ticks_msec() + 200   # Takt-Ring: Echo
					_echo_mal = echo / 100.0
			_hack_spell_weiter()
	if _echo_ms > 0 and Time.get_ticks_msec() >= _echo_ms:
		_echo_ms = 0
		if _hack:
			var t := _hack_takt
			_hack_schuss(_echo_mal)
			_hack_takt = t
	_spells_weiter()
	tor.weiter(echt)   # Holotore
	_synergie_weiter(echt)
	glut_weiter(echt)
	_hack_strahl_zeigen()
	Ton.halte(ego.spiel, "irr_hack_schleife", _hack)   # läuft, solange der Hack hält


## Signatur „Plasmapfütze“ und Paar „Wachturm“ – laufend am PliPlop.
func _synergie_weiter(echt: float) -> void:
	if not pp.einsatzbereit():
		return
	var weite := float(pfad().get("weite", 4.0)) * Werte.ZELLE
	if signatur():
		_sig_t -= echt
		if _sig_t <= 0.0:
			var d := RingSynergie.signatur_daten("irrtuermer")
			var ziel: Gegner = ego.spiel.gegner_in_reichweite(pp.position, weite, true)
			if ziel != null:
				_sig_t = float(d["sek"])
				var sch := float(Werte.IRRTUERMER["bolzen"]["schaden"]) * f().schaden_faktor()
				if _sig_gel:
					pfuetze(ziel.position, float(d["radius"]), 4.0, float(d["bremse"]), 0.0, ego._ring_farbe("plasmagel"))
				else:
					pfuetze(ziel.position, float(d["radius"]), 4.0, 0.0, sch * float(d["brand_anteil"]), ego._ring_farbe("brandfeld"))
				_sig_gel = not _sig_gel
				ego.spiel.effekte.strahl(pp.position, ziel.position, pp_farbe(), 2.0)
	if pp.hier != Vector2.INF and _hier_angekommen and syn("wachturm"):
		_wache_t -= echt
		if _wache_t <= 0.0:
			_wache_t = 1.0
			var sek := float(syn_d("wachturm")["mark_sek"])
			for g: Gegner in _im_umkreis(pp.position, weite):
				markiere(g, sek)
			ego.spiel.effekte.welle(pp.position, weite, ego._ring_farbe("markierung"), "funk", 0.3)


## Plasmawerfer feuern schneller.
func truppen_takt(e: Einheit) -> float:
	var hol := HoloTore.truppen_takt(e)   # Feuerteam-Holotor
	var d := RingSynergie.truppen("irrtuermer")
	if d.is_empty() or e.truppe_typ != str(d["typ"]):
		return hol
	return hol / (1.0 + float(d["takt"]))


## Türme bis 2 Felder um den PliPlop tragen die Wirkung seines aktiven Rings auf ihre Treffer.
func turm_treffer(z: Vector2i, g: Gegner, schaden: float) -> void:
	if pp_ring() == "" or not pp.einsatzbereit() or not is_instance_valid(g) or g._tot:
		return
	var d := RingSynergie.truppen("irrtuermer")
	if ego.karte.mitte(z).distance_to(pp.position) > float(d["turm_radius"]) * Werte.ZELLE:
		return
	ring_effekt(g, schaden, "@pp", "turm")


func _vorne2d() -> Vector2:
	return Vector2(ego._vorne().x, ego._vorne().z).normalized()


func gefallen() -> void:
	pp.faellt(true)   # der PliPlop fällt mit
	_hack_aus()
	cockpit.aussteigen()   # der Turm zerfällt


## Cockpit-Sicht (Blickhöhe, Visier-Zoom) und Treffer auf die Scheibe.
func kamera() -> Vector2:
	return cockpit.kamera()


func nach_treffer(_k: Kommandant, _verlust: float) -> void:
	if cockpit.an():
		cockpit.getroffen_bild()


func wieder_da() -> void:
	if pp.gefallen:
		pp.kommt_zurueck(ego._fuss2d() - _vorne2d() * Werte.ZELLE)


func beenden() -> void:
	Ton.halte(ego.spiel, "irr_hack_schleife", false)
	cockpit.beenden()
	tor.alle_weg()   # Holotore
	for b: Dictionary in _bolzen:
		(b["knoten"] as Node).queue_free()
	_bolzen.clear()
	if _hack_strahl != null:
		_hack_strahl.queue_free()
	if is_instance_valid(pp):
		pp.queue_free()


func _zaehle(was: String) -> void:
	f().zaehler[was] = int(f().zaehler.get(was, 0)) + 1


static func _ring_name(ring: String) -> String:
	return EgoModus.ring_kurz(ring) if ring != "" else "–"


# ------------------------------------------------------------------ Prellbolzen

## Linksklick: ein Bolzen fliegt durchs Fadenkreuz, prallt bis zu „abpraller“ Mal von Mauern ab und platzt am Gegner.
## Beim Hack schießt nur der gehackte Turm
## (außer beim Funkturm: dann fliegen die Bolzen schneller).
func schuss() -> void:
	var d: Dictionary = Werte.IRRTUERMER["bolzen"]
	var takt := float(d["takt"]) * float(ring_wert("@held", "takt", 1.0)) * _tausch_faktor()   # Feuerteam-Holotor
	if _hack:
		if _hack_art() != "funk":
			return
		takt *= float(Werte.TURMARTEN["funk"]["feuer_faktor"])
	# Dreischuss; mit [Q] Dauerfeuer aus beiden Fingern (während der Auslöse-Geste kein Schuss)
	if _laden_s >= 0.0:
		ego._takt = 0.05
		return   # die Hand lädt gerade den Fingerstrahl
	if _ausloesung():
		ego._takt = 0.05
		return
	if _dauerfeuer():
		ego._takt = float(Werte.IRRTUERMER["ueberladen"]["dauerfeuer_takt"]) * float(ring_wert("@held", "takt", 1.0)) * _tausch_faktor()
		_salve_n = 0
	else:
		_salve_n += 1
		if _salve_n >= int(d["salve"]) + int(grund_w("salve_plus")):   # Taktring – Vierschuss
			_salve_n = 0
			# Vorgabe Paul: „Takt-/Wirbelring beim Helden nicht über Hitze“ – Wirbel = gehalten werden die Pausen
			# zwischen den Salven kürzer (Anlauf bis ×anlauf nach 3 s); Takt kürzt Pause und Salventakt
			var anlauf := float(ring_wert("@held", "anlauf", 1.0))
			ego._takt = takt / lerpf(1.0, anlauf, clampf(_halten_s / 3.0, 0.0, 1.0))
		else:
			ego._takt = float(d["salve_takt"]) * float(ring_wert("@held", "takt", 1.0))
	var r := ego._schuss_blick()
	var knoten := _bolzen_knoten()   # Energie-Nadel statt Kugel
	if knoten.get_parent() == null:
		ego.hd.add_child(knoten)
	var p := _finger3d()
	if ego.schulter_an():
		var zu := ego.schulter.zielpunkt(float(d["weite"]), 0.3) - p   # von der Hand zum Punkt unter dem Fadenkreuz
		if zu.length() > 0.05:
			r = zu.normalized()
		ego.schulter.feuer("schuss")   # eine Wiedergabe je Salve, im Dauerfeuer ruhige Schleife
		ego.fx.muendung(p, Color("7fe0ff"), 0.8)   # Funke an der Fingerspitze: der Schuss kommt sichtbar aus dem Finger
	knoten.position = p
	knoten.look_at(p + r, Vector3.UP if absf(r.y) < 0.98 else Vector3.RIGHT)
	# Durchschlagring – der Bolzen platzt am Gegner und fliegt durch weitere (Anteile je Ringstufe)
	var durch: Array = (ring_wert("@held", "weitere", []) as Array).duplicate()
	var dauer := _dauerfeuer()
	var bz := {"p": p, "v": r * float(d["tempo"]), "weg": 0.0, "prall": 0, "knoten": knoten, "durch": durch, "mal": 1.0, "ohne": [],
		"gprall": 0, "glut": not dauer and _salve_n == 0 and grund_w("glut_anteil") > 0.0}   # letzter Bolzen der Salve glüht
	if dauer:
		# Brand- und Durchschlagring am Dauerfeuer von [Q]
		var du := spell_w("ueberladen", "durch_bolzen")
		if du > 0.0:
			(bz["durch"] as Array).append(du / 100.0)
		bz["brennt"] = spell_w("ueberladen", "brennende_bolzen")
	_bolzen.append(bz)
	if _links_finger > 0.6 and _finger_i == 1:
		hfinger_l.schuss()   # dieser Schuss kam aus dem linken Finger – dort Rückstoß und Mündungslicht
	else:
		hbild.schuss()
	_rueck = 1.0
	_blitz = 0.06
	ego._kick += 0.015
	klang("irr_fingerpistole", "brakk-schuss-b", -3.0)


## Prellbolzen als Energie-Nadel – weißer Kern, Hülle in der Farbe des Handrings, Schweif dahinter.
## Zeigt mit -Z in Flugrichtung (look_at).
## geladener Laser aus dem Zeigefinger – durch alle Gegner in der
## Linie bis zur ersten Mauer, am Ende eine Explosion; Bild wie Brakks Ladestrahl (fx.lanze) in der Farbe des Handrings.
func _fingerstrahl() -> void:
	var fs: Dictionary = Werte.IRRTUERMER["fingerstrahl"]
	var k := clampf(_laden_s / float(fs["voll"]), float(fs["min"]), 1.0)
	var start := _finger3d()
	var sv := ego._schuss_strahl(1, float(fs["weite"]), float(fs["breite"]))
	var von: Vector3 = start if ego.schulter_an() else sv[0]
	var r: Vector3 = sv[1]
	if ego.schulter_an():
		var zu := ego.schulter.zielpunkt(float(fs["weite"]), float(fs["breite"])) - start
		r = zu.normalized() if zu.length() > 0.05 else r
		ego.schulter.aktion("schuss", 0.45)   # geladener Strahl: einmal ganz
	var weite := float(fs["weite"]) if grund_hat("durchschuss") else ego._strahl_bis(von, r, float(fs["weite"]))   # Durchschlagring – durch Erdwälle
	var ende := von + r * weite
	var getroffen := 0
	var letzter: Gegner = null
	var mark_sek := float(ring_wert("markierung", "mark_sek", 3.0)) if grund_hat("markierung") else 0.0
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
			continue
		var c := ego._ziel_mitte(g)
		var t := (c - von).dot(r)
		if t > 0.0 and t <= weite and (von + r * t).distance_to(c) <= ego._ziel_radius(g, float(fs["breite"])):
			treffer(g, float(fs["schaden"]) * k * _sf(), "fingerstrahl", "hand")
			getroffen += 1
			if is_instance_valid(g) and not g._tot:
				letzter = g
				if mark_sek > 0.0:
					markiere(g, mark_sek)   # Zielring – markiert alle Getroffenen
				if grund_hat("plasmagel"):
					g.gebremst = maxf(g.gebremst, 2.0)   # Gelring – Gelspur
	# Vorgabe Paul: „Synergien PliPlop–Irrtürmer“ – geht der Fingerstrahl durch den PliPlop, lädt er ihn auf –
	# PliPlop feuert danach 3 s doppelt so schnell (wie Überladen)
	if pp.einsatzbereit():
		var c := ego._zu3d(pp.position, 0.45)
		var t := (c - von).dot(r)
		if t > 0.0 and t <= weite and (von + r * t).distance_to(c) <= 0.6:
			pp.ueberladen_bis = maxi(pp.ueberladen_bis, Time.get_ticks_msec() + int(3000.0 * k))
			ego.spiel.effekte.welle(pp.position, Werte.ZELLE * 0.9, hand_farbe(), "funk", 0.6)
			ego.spiel.melde(tr("PliPlop aufgeladen."), 1.2)
	var ende2 := ego._zu2d(ende)
	ego.spiel.flaechenschaden(ende2, float(fs["flaeche"]) * Werte.ZELLE * (0.6 + 0.4 * k), float(fs["flaeche_schaden"]) * k * _sf(), hand_farbe())
	_strahl_ring(von, r, weite, ende2, letzter, k)
	ego.fx.lanze(start, ende, hand_farbe().lightened(0.3), hand_farbe())
	hbild.schuss()
	_rueck = 1.0
	_blitz = 0.12
	ego._kick += 0.06 * k
	ego._fov_puls = maxf(ego._fov_puls, 6.0 * k)
	ego._trauma = minf(1.0, ego._trauma + 0.2 * k)
	_strahl_rest = float(fs["abkling"])
	ego._takt = 0.35
	_zaehle("fingerstrahl")
	klang("irr_ueberladung", "tc-rail", -4.0)


## was die Ringe des Held-Satzes am Fingerstrahl verändern (Werte.RING_GRUND irrtuermer).
func _strahl_ring(von: Vector3, r: Vector3, weite: float, ende2: Vector2, letzter: Gegner, k: float) -> void:
	var fs: Dictionary = Werte.IRRTUERMER["fingerstrahl"]
	var sch := float(fs["schaden"]) * k * _sf()
	if grund_hat("laser"):
		for i in 3:   # Glutlinie
			brand_bei(ego._zu2d(von + r * weite * (0.3 + 0.3 * i)), 0.4, sch * 0.15)
	if grund_hat("brandfeld"):
		brand_bei(ende2, 1.0, sch * 0.25)
	if grund_hat("plasmagel"):
		for i in 3:   # Gelspur
			pfuetze(ego._zu2d(von + r * weite * (0.3 + 0.3 * i)), 0.5, 3.0, 1.0, 0.0, ego._ring_farbe("plasmagel"))
	var vz := int(grund_w("verzweigt"))
	if vz > 0:
		var ab: Gegner = letzter if letzter != null and is_instance_valid(letzter) else ego.spiel.gegner_in_reichweite(ende2, 2.0 * Werte.ZELLE, true)
		if ab != null:
			kette(ab, vz, sch * 0.4)   # Sprungring – verzweigt sich am Ende


func _sf() -> float:
	return f().schaden_faktor()


## [Q] gerade ausgelöst: die Finger-zusammen-Geste läuft (AUSLOESE_SEK), danach Dauerfeuer.
func _ausloesung() -> bool:
	return Time.get_ticks_msec() < _doppel_bis and Time.get_ticks_msec() - _lade_ms <= int(AUSLOESE_SEK * 1000.0)


func _dauerfeuer() -> bool:
	return Time.get_ticks_msec() < _doppel_bis and Time.get_ticks_msec() - _lade_ms > int(AUSLOESE_SEK * 1000.0)


## Verflogene Nadeln bleiben versteckt liegen und werden beim nächsten Schuss neu gefärbt (Salven bauten je Schuss drei
## Kapseln mit eigenem Material).
const BOLZEN_VORRAT := 24
var _bolzen_frei: Array[Node3D] = []

func _bolzen_zurueck(k: Node3D) -> void:
	if _bolzen_frei.size() < BOLZEN_VORRAT and is_instance_valid(k) and k.is_inside_tree():
		k.visible = false
		_bolzen_frei.append(k)
	else:
		k.queue_free()


func _bolzen_knoten() -> Node3D:
	var farbe := hand_farbe()
	while not _bolzen_frei.is_empty():
		var alt: Node3D = _bolzen_frei.pop_back()
		if not is_instance_valid(alt) or alt.get_parent() != ego.hd:
			continue
		var kinder := alt.get_children()
		for i in kinder.size():
			var m := (kinder[i] as MeshInstance3D).material_override as StandardMaterial3D
			var c: Color = Color.WHITE if i == 0 else farbe
			m.albedo_color = Color(c, m.albedo_color.a)
			m.emission = c
		alt.visible = true
		return alt
	var k := Node3D.new()
	for teil: Array in [[0.022, 0.16, 0.0, Color.WHITE, 1.0, 5.0], [0.05, 0.3, 0.02, farbe, 0.6, 3.0], [0.03, 0.75, 0.38, farbe, 0.28, 2.0]]:
		var m := MeshInstance3D.new()
		var c := CapsuleMesh.new()
		c.radius = float(teil[0])
		c.height = maxf(float(teil[1]), 2.0 * float(teil[0]) + 0.01)
		c.radial_segments = 8
		c.rings = 2
		m.mesh = c
		m.material_override = ego._leucht(teil[3], float(teil[4]), float(teil[5]))
		m.rotation.x = PI / 2.0   # Kapsel liegt längs Z
		m.position.z = float(teil[2])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.add_child(m)
	return k


func _bolzen_weiter(dt: float) -> void:
	var d: Dictionary = Werte.IRRTUERMER["bolzen"]
	var noch: Array = []
	for b: Dictionary in _bolzen:
		var weg := (b["v"] as Vector3).length() * dt
		var schritte := maxi(1, ceili(weg / 0.08))
		var platzt := false
		for i in schritte:
			var alt: Vector3 = b["p"]
			var neu: Vector3 = alt + (b["v"] as Vector3) * dt / float(schritte)
			b["weg"] = float(b["weg"]) + weg / float(schritte)
			if neu.y <= 0.02 or float(b["weg"]) >= float(d["weite"]):
				b["p"] = neu
				platzt = true
				break
			if not ego.spiel.endkampf and neu.x < float(Werte.ZONE_SPALTEN):
				b["p"] = neu
				platzt = true   # der Schild vor der Gegnerzone fängt ihn ab
				break
			var z := Vector2i(floori(neu.x), floori(neu.z))
			var za := Vector2i(floori(alt.x), floori(alt.z))
			if z != za and ego.hd.ist_hoch(z) and neu.y <= ego.hd.H and not (ego.brakk.oben and z == ego.karte.zelle_bei(ego._fuss2d())):
				if int(b["prall"]) >= int(d["abpraller"]):
					b["p"] = alt
					platzt = true
					break
				b["prall"] = int(b["prall"]) + 1
				var v: Vector3 = b["v"]
				if z.x != za.x:
					v.x = -v.x
				if z.y != za.y:
					v.z = -v.z
				b["v"] = v
				ego._funke(alt, 0.08, hand_farbe())
				_abprall_ring(b, ego._zu2d(alt))   # Brand-, Gel-, Sprung+Durchschlag
				Ton.spiele(ego.spiel, "hit-thud", -14.0)
				continue
			b["p"] = neu
			if not tor.tore.is_empty() and neu.y <= HoloTore.HOEHE:
				_bolzen_tor(b, neu)   # Geschoss-Holotore
			if i == 0:
				_bolzen_lenken(b, dt)   # Zielring
			var gt := _gegner_bei(neu, b.get("ohne", []))
			if gt != null and int(b.get("gprall", 0)) < int(grund_w("prall_plus")) and (b.get("durch", []) as Array).is_empty():
				# der Bolzen platzt am Gegner und prallt zum nächsten weiter
				var naechster := _naechste(gt.position, 3.0 * Werte.ZELLE, 2)
				var weiter_zu: Gegner = null
				for kand: Gegner in naechster:
					if kand != gt and not (b["ohne"] as Array).has(kand):
						weiter_zu = kand
						break
				if weiter_zu != null:
					_bolzen_platzt(neu, float(b.get("mal", 1.0)), b)
					(b["ohne"] as Array).append(gt)
					b["gprall"] = int(b.get("gprall", 0)) + 1
					var ziel3 := ego._ziel_mitte(weiter_zu)
					b["v"] = (ziel3 - neu).normalized() * (b["v"] as Vector3).length()
					continue
			if gt != null:
				if bool(b.get("tor_durch_offen", false)):
					b["tor_durch_offen"] = false   # Durchschuss-Holotor – einmal durch einen Gegner mehr
					var dl: Array = b.get("durch", [])
					dl.append(tor.durch_anteil(b))
					b["durch"] = dl
				if not (b.get("durch", []) as Array).is_empty():
					_bolzen_platzt(neu, float(b.get("mal", 1.0)), b)
					(b["ohne"] as Array).append(gt)
					b["mal"] = float((b["durch"] as Array).pop_front())
					var vd: Vector3 = b["v"]
					vd.y = maxf(vd.y, 0.0)   # nach dem Durchschlag waagerecht weiter, nicht gleich in den Boden
					b["v"] = vd
					continue
				platzt = true
				break
		var kn := b["knoten"] as Node3D
		kn.position = b["p"]
		var v3: Vector3 = b["v"]
		if v3.length() > 0.01:
			kn.look_at(kn.position + v3, Vector3.UP if absf(v3.normalized().y) < 0.98 else Vector3.RIGHT)   # nach dem Abprallen neu ausrichten
		if platzt:
			_bolzen_platzt(b["p"], float(b.get("mal", 1.0)), b)
			_bolzen_zurueck(b["knoten"])
		else:
			noch.append(b)
	_bolzen = noch


## Bolzen fliegt durch ein Geschoss-Holotor (je Tor einmal).
func _bolzen_tor(b: Dictionary, p3: Vector3) -> void:
	var z := Vector2i(floori(p3.x), floori(p3.z))
	var schon: Dictionary = b.get("tore", {})
	for t: Dictionary in tor.tore:
		if HoloTore.ziel_von(str(t["ring"])) == "geschoss" and (t["zellen"] as Array).has(z) and not schon.values().has(int(t["id"])):
			tor.geschoss_durch(b, t)
			schon = b.get("tore", {})


func _gegner_bei(p: Vector3, ohne: Array = []) -> Gegner:
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot or ohne.has(g):
			continue
		var c := ego._ziel_mitte(g)
		if c.distance_to(p) <= ego._ziel_radius(g, 0.38):
			return g
	return null


## Abprall an einer Mauer – Brandfleck (Brandring), Gelpfütze (Gelring, mit „Teer“ brennend),
## Querschläger (Sprung + Durchschlag: der Bolzen geht durch einen Gegner mehr).
func _abprall_ring(b: Dictionary, p: Vector2) -> void:
	var sch := float(Werte.IRRTUERMER["bolzen"]["schaden"]) * f().schaden_faktor()
	var br := grund_w("brand_anteil")
	if br > 0.0:
		brand_bei(p, 0.4, sch * br / 100.0)
	var gel := grund_w("pfuetze")
	if gel > 0.0:
		var dps := 0.0
		var sek := 3.0
		if syn("teer"):
			var td := syn_d("teer")
			dps = sch * float(td["brand_anteil"])
			sek = maxf(sek, float(td["sek"]))
		pfuetze(p, 0.6, sek, gel, dps, Color("ff9a4d") if dps > 0.0 else ego._ring_farbe("plasmagel"))
	if syn("querschlaeger"):
		(b["durch"] as Array).append(float(syn_d("querschlaeger")["anteil"]))


## der Bolzen lenkt waagerecht leicht zum nächsten Gegner.
func _bolzen_lenken(b: Dictionary, dt: float) -> void:
	var w := grund_w("lenken")
	if w <= 0.0:
		return
	var p3: Vector3 = b["p"]
	var p := ego._zu2d(p3)
	var bester: Gegner = null
	var beste := w * Werte.ZELLE
	for g: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(g) and not g._tot and not (b["ohne"] as Array).has(g) and g.position.distance_to(p) < beste:
			beste = g.position.distance_to(p)
			bester = g
	if bester == null:
		return
	var v: Vector3 = b["v"]
	var soll := (ego._ziel_mitte(bester) - p3).normalized() * v.length()
	b["v"] = v.lerp(soll, clampf(dt * 6.0, 0.0, 1.0)).normalized() * v.length()


## Platzt: kleiner Flächenschaden; nahe am PliPlop stößt er Nahkämpfer von ihm weg.
func _bolzen_platzt(p3: Vector3, mal: float = 1.0, b: Dictionary = {}) -> void:
	var d: Dictionary = Werte.IRRTUERMER["bolzen"]
	var p := ego._zu2d(p3)
	var radius := float(d["flaeche"]) * Werte.ZELLE
	var schaden := float(d["schaden"]) * f().schaden_faktor() * float(ring_wert("@held", "schaden", 1.0)) * mal
	ego.spiel.effekte.flaeche(p, radius, hand_farbe())
	if bool(b.get("glut", false)):
		brand_bei(p, 0.5, float(d["schaden"]) * f().schaden_faktor() * grund_w("glut_anteil") / 100.0)   # Glutfläche
		b["glut"] = false
	if float(b.get("brennt", 0.0)) > 0.0:
		brand_bei(p, 0.35, schaden * float(b["brennt"]) / 100.0)   # brennende Dauerfeuer-Bolzen
	ego._funke(p3, 0.14, hand_farbe())
	var kill := false
	var getroffen := 0
	var erster: Gegner = null
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g) or g.position.distance_to(p) > radius:
			continue
		if erster == null:
			erster = g
		treffer(g, schaden * (tor.geschoss_mal(b, g) if b.has("tore") else 1.0), "prellbolzen", "hand")   # Holotor-Paar Zündung
		getroffen += 1
		kill = kill or g._tot
	if erster != null and b.has("tore"):
		tor.geschoss_sprung(b, erster, schaden)   # Abpraller-Holotor
	if getroffen > 0:
		ego._treffer_gefuehl(p3, kill)
	if pp.einsatzbereit() and p.distance_to(pp.position) <= float(d["stoss_naehe"]) * Werte.ZELLE:
		_stoss_vom_pliplop()


## Nahkämpfer um den PliPlop ein Stück wegschieben (nur über begehbare Felder, große Gegner nicht).
func _stoss_vom_pliplop() -> void:
	var d: Dictionary = Werte.IRRTUERMER["bolzen"]
	var r := float(d["stoss_radius"]) * Werte.ZELLE
	var weite := float(d["stoss"]) * Werte.ZELLE
	var n := 0
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot or bool(g.daten.get("fernkampf", false)) or BrakkFortschritt.gross(g):
			continue
		if g.position.distance_to(pp.position) > r:
			continue
		var richtung := (g.position - pp.position).normalized()
		if richtung == Vector2.ZERO:
			richtung = Vector2.LEFT
		var ziel := g.position
		var s := 0.0
		while s < weite:
			s = minf(weite, s + 4.0)
			var neu := g.position + richtung * s
			if not ego.karte.ist_begehbar(ego.karte.zelle_bei(neu)):
				break
			ziel = neu
		if ziel != g.position:
			ego.spiel.effekte.strahl(g.position, ziel, hand_farbe(), 2.0)
			g.position = ziel
			g.plane_neu()
			n += 1
	if n > 0:
		ego.spiel.effekte.welle(pp.position, r, hand_farbe(), "funk", 0.5)


# ------------------------------------------------------------------ Treffer, Ring-Effekte, Verbund

## Ein Treffer des Irrtürmers (Hand, PliPlop, Hack, Cockpit): Schaden mit Quelle, Ring-Effekt des Slots, Verbund.
## slot: "hand" oder "pp" – dessen Ring färbt den Treffer.
func treffer(g: Gegner, schaden: float, quelle: String, slot: String) -> void:
	if not is_instance_valid(g) or g._tot:
		return
	var ring := "@held" if slot == "hand" else "@pp"   # alle Ringe des Satzes wirken
	var hat_ring := (hand_ring() if slot == "hand" else pp_ring()) != ""
	var verbund := false
	if hat_ring:
		verbund = _stempel(g, slot)
	var sp := ego.spiel
	sp.schadensquelle = "fabrik:-1,-1"
	sp.brakk_quelle = quelle
	sp.schuss_herkunft = ego.brakk.position
	var s := schaden * ego._gel_bonus(g) * tor.treffer_mal(g, slot)   # Holotor-Paar Treibjagd
	g.nimm_schaden(s)
	ego.treffer_zahl += 1
	if verbund and not g._tot:
		sp.brakk_quelle = "verbund"   # der Zuschlag zählt als eigene Quelle
		var zuschlag := float(Werte.IRRTUERMER["verbund"]["bonus"]) - 1.0
		if RingSynergie.familie(hand_ring()) == RingSynergie.familie(pp_ring()):
			zuschlag *= float(Werte.RING_SYNERGIE["verbund_familie"])   # aktive Ringe derselben Familie – doppelter Verbund
		g.nimm_schaden(s * zuschlag)
	if hat_ring:
		ring_effekt(g, s, ring, slot)
	sp.schadensquelle = ""
	sp.brakk_quelle = ""
	sp.schuss_herkunft = Vector2.INF
	if not g._tot:
		tor.nach_treffer(g, slot)   # Holotor-Paar Stellung
	if g._tot:
		ego._kill(g)
	if quelle == "prellbolzen" and grund_w("pp_schild") > 0.0 and pp.einsatzbereit():
		pp.leben = minf(pp.max_leben, pp.leben + grund_w("pp_schild"))   # Wallring – Treffer stärken den PliPlop
	# Durchschlag-Ring an Hack und Cockpit – der nächste Gegner dahinter
	var durch := spell_w("hack", "durch") if quelle == "hack" else (_gemerkt_w("cockpit", "durch", cockpit.ring, cockpit.st) if quelle == "cockpit" else 0.0)
	if durch > 0.0 and not _durch_an and schaden > 0.0:
		var h := dahinter(g, ego._fuss2d()) if is_instance_valid(g) else null
		if h != null:
			_durch_an = true
			ego._strahl(ego._zu3d(g.position, 0.42), ego._zu3d(h.position, 0.42), hand_farbe())
			treffer(h, schaden * durch / 100.0, quelle, slot)
			_durch_an = false


## Merkt, welcher Slot den Gegner zuletzt mit seinem Ring-Effekt traf. true = Verbund (beide Slots im Fenster).
func _stempel(g: Gegner, slot: String) -> bool:
	if hand_ring() == "" or pp_ring() == "":
		return false
	var jetzt := Time.get_ticks_msec()
	var st: Dictionary = g.get_meta("verbund", {})
	st[slot] = jetzt
	g.set_meta("verbund", st)
	var fenster := int(float(Werte.IRRTUERMER["verbund"]["fenster"]) * 1000.0)
	var an := jetzt - int(st.get("hand", -100000)) <= fenster and jetzt - int(st.get("pp", -100000)) <= fenster
	if an and jetzt - int(g.get_meta("verbund_bild", -100000)) > fenster:
		g.set_meta("verbund_bild", jetzt)
		_verbund_bild(g)
	return an


## Eigenes Treffer-Bild des Verbunds: zwei Ringe in den Farben beider Slots und ein heller Funke.
func _verbund_bild(g: Gegner) -> void:
	var sp := ego.spiel
	sp.effekte.welle(g.position, Werte.ZELLE * 0.9, hand_farbe(), "funk", 0.5)
	sp.effekte.welle(g.position, Werte.ZELLE * 0.6, pp_farbe(), "funk", 0.5)
	sp.effekte.flaeche(g.position, Werte.ZELLE * 0.45, VERBUND_FARBE)
	ego._funke(ego._zu3d(g.position, 0.5), 0.3)
	# in der Ego-Sicht: zwei leuchtende Ringe um den Gegner (Handfarbe außen, PliPlop-Farbe innen)
	for e: Array in [[0.85, hand_farbe(), 0.45], [0.6, pp_farbe(), 0.65]]:
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = float(e[0]) - 0.09
		t.outer_radius = float(e[0])
		ring.mesh = t
		ring.material_override = ego._leucht(e[1], 0.9, 3.0)
		ego.hd.add_child(ring)
		ring.position = ego._zu3d(g.position, float(e[2]))
		ego._strahlen.append([ring, 0.35])
	_zaehle("verbund")
	Ton.spiele(sp, "ui-klick", -2.0)


# ------------------------------------------------------------------ PliPlop schießt (auch Hack)

func _pp_schiesst() -> void:
	var p := pfad()
	var weite := (float(p["weite"]) + pp_hier_w("pp_weite")) * Werte.ZELLE   # Ziel-Ring am Haltepunkt
	var ziel: Gegner = ego.spiel.gegner_in_reichweite(pp.position, weite, true)
	if ziel == null:
		pp.takt = 0.15
		return
	pp.schuss_ms = Time.get_ticks_msec()   # Schussbild
	pp.takt = float(p["takt"]) * tor.takt_faktor("pp") / (1.0 + pp_hier_w("pp_takt") / 100.0)   # Takt-Ring
	pp.blick = (ziel.position - pp.position).normalized()
	pfad_feuer(pp.position, ego._zu3d(pp.position, 0.55), ziel, pp_ring(), "pliplop", "pp")


## Einen Pfad-Schuss abfeuern (PliPlop, Hack auf den PliPlop) – von `von` auf `ziel`.
func pfad_feuer(von: Vector2, von3: Vector3, ziel: Gegner, ring: String, quelle: String, slot: String, mal: float = 1.0) -> void:
	var p: Dictionary = Werte.PLIPLOP_PFADE.get(ring, Werte.PLIPLOP_PFADE[""])
	var st := maxi(1, f().satz_aktiv_stufe("pp")) if ring == pp_ring() else ring_stufe(ring)   # Stufe des aktiven PliPlop-Rings
	var schaden := float(p["schaden"]) * f().schaden_faktor() * (1.0 + Werte.PLIPLOP_JE_STUFE * float(st - 1)) * mal
	var farbe := ego._ring_farbe(ring) if ring != "" else Color("9fe8ff")
	var sp := ego.spiel
	var ziele: Array = []
	match str(p["art"]):
		"einzel":
			ziele = [ziel]
		"mehr":
			ziele = _naechste(von, float(p["weite"]) * Werte.ZELLE, int(p.get("ziele", 2)))
		"welle":
			ziele = _im_umkreis(von, float(p["weite"]) * Werte.ZELLE)
			sp.effekte.welle(von, float(p["weite"]) * Werte.ZELLE, farbe, "funk", 0.5)
		"flaeche":
			var r := float(p.get("radius", 0.6)) * Werte.ZELLE
			ziele = _im_umkreis(ziel.position, r)
			sp.effekte.flaeche(ziel.position, r, farbe)
			if bool(p.get("brand", false)):
				sp.schadensquelle = "fabrik:-1,-1"
				sp.brakk_quelle = quelle
				sp.lege_brand(ziel.position, r, schaden * 0.4)
				sp.schadensquelle = ""
				sp.brakk_quelle = ""
		"linie":
			ziele = _in_linie(von, (ziel.position - von).normalized(), float(p["weite"]) * Werte.ZELLE)
		"sprung":
			ziele = _kette(ziel, int(p.get("spruenge", 2)))
	# Schuss durch Geschoss-Holotore (Linie zum Hauptziel; nicht die Schockwelle um den PliPlop)
	var mods := {}
	if not tor.tore.is_empty() and str(p["art"]) != "welle" and is_instance_valid(ziel):
		for t: Dictionary in tor.gekreuzt(von, ziel.position):
			tor.geschoss_durch(mods, t)
		schaden *= float(mods.get("mal", 1.0))
	var vorher := von3
	for g: Gegner in ziele:
		if not is_instance_valid(g) or g._tot:
			continue
		var c := ego._zu3d(g.position, 0.42)
		ego._strahl(vorher if str(p["art"]) == "sprung" else von3, c, farbe)
		if str(p["art"]) == "sprung":
			vorher = c
		var b := float(p.get("bremse", 0.0))
		if b > 0.0:
			g.gebremst = maxf(g.gebremst, b)
		treffer(g, schaden * (tor.geschoss_mal(mods, g) if mods.has("tore") else 1.0), quelle, slot)
	if mods.has("tore") and is_instance_valid(ziel):
		if bool(mods.get("tor_durch_offen", false)):
			var h := dahinter(ziel, von)
			if h != null:
				ego._strahl(ego._zu3d(ziel.position, 0.42), ego._zu3d(h.position, 0.42), farbe)
				treffer(h, schaden * tor.durch_anteil(mods), quelle, slot)
		tor.geschoss_sprung(mods, ziel, schaden)
	Ton.spiele(sp, "brakk-schuss-a", -12.0)


func _im_umkreis(p: Vector2, r: float) -> Array:
	var liste: Array = []
	for g: Gegner in ego.spiel.ego_gegner():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(p) <= r:
			liste.append(g)
	return liste


func _naechste(p: Vector2, r: float, n: int) -> Array:
	var liste := _im_umkreis(p, r)
	liste.sort_custom(func(a: Gegner, b: Gegner) -> bool: return a.position.distance_to(p) < b.position.distance_to(p))
	return liste.slice(0, n)


func _in_linie(von: Vector2, r: Vector2, weite: float) -> Array:
	var liste: Array = []
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
			continue
		var d := g.position - von
		var t := d.dot(r)
		if t > 0.0 and t <= weite and (von + r * t).distance_to(g.position) <= Werte.ZELLE * 0.4:
			liste.append(g)
	return liste


func _kette(erstes: Gegner, spruenge: int) -> Array:
	var liste: Array = [erstes]
	var punkt := erstes.position
	for i in spruenge:
		var bester: Gegner = null
		var beste := Werte.ABPRALLER_WEITE * Werte.ZELLE
		for g: Gegner in ego.spiel.ego_gegner():
			if is_instance_valid(g) and not g._tot and not liste.has(g) and not ego.spiel._geschuetzt(g) and punkt.distance_to(g.position) < beste:
				beste = punkt.distance_to(g.position)
				bester = g
		if bester == null:
			break
		liste.append(bester)
		punkt = bester.position
	return liste


## Gegner unter dem Fadenkreuz (Blicklinie), sonst der nächste am Zielpunkt.
func _ziel_im_blick(weite_felder: float) -> Gegner:
	if _hack and spell_hat("hack", "zielsuche"):
		# Ziel-Ring – der stärkste Gegner in Reichweite
		var staerkster: Gegner = null
		for g: Gegner in _im_umkreis(ego._fuss2d(), weite_felder * Werte.ZELLE):
			if staerkster == null or g.leben > staerkster.leben:
				staerkster = g
		if staerkster != null:
			return staerkster
	var von := ego.hd.kamera.global_position
	var r := ego._schuss_blick()
	var bis := ego._strahl_bis(von, r, weite_felder)
	var bester: Gegner = null
	var beste := INF
	for g: Gegner in ego.spiel.ego_gegner():
		if not is_instance_valid(g) or g._tot or ego.spiel._geschuetzt(g):
			continue
		var c := ego._ziel_mitte(g)
		var t := (c - von).dot(r)
		if t <= 0.0 or t >= bis + 0.3:
			continue
		var abw := (von + r * t).distance_to(c)
		if abw <= 0.6 and t < beste:
			beste = t
			bester = g
	if bester != null:
		return bester
	var p := ego.ziel_welt(true)
	if p.x < -9000.0:
		return null
	var nah := _naechste(p, Werte.ZELLE * 1.2, 1)
	return nah[0] if not nah.is_empty() else null


# ------------------------------------------------------------------ Hack

## Formturm, Batterie oder PliPlop unter dem Fadenkreuz in Hack-Reichweite ({} = nichts).
func _hack_ziel_im_blick() -> Dictionary:
	var weite := float(Werte.IRRTUERMER["hack"]["weite"])
	var von := ego.hd.kamera.global_position
	var r := ego._blick()
	if pp.einsatzbereit():
		var c := ego._zu3d(pp.position, 0.4)
		var t := (c - von).dot(r)
		if t > 0.0 and t <= weite + 1.0 and (von + r * t).distance_to(c) <= 0.6:
			return {"art": "pliplop", "zelle": Karte.KEINE}
	var t2 := 0.3
	while t2 <= weite + 1.0:
		var p := von + r * t2
		var z := ego.karte.haupt(ego.karte.zelle_bei(ego._zu2d(p)))
		if ego.karte.ausbau.get(z, Karte.FREI) == Karte.TURM:
			return {"art": "turm", "zelle": z}
		var inh: int = ego.karte.inhalt(z)
		if inh == Karte.BATTERIE:
			return {"art": "batterie", "zelle": z}
		if p.y < -0.05:
			break
		t2 += 0.1
	return {}


func _hack_art() -> String:
	match str(_hack_ziel.get("art", "")):
		"pliplop":
			return "pliplop"
		"batterie":
			return "batterie"
		"turm":
			return str(ego.karte.turm_art.get(_hack_ziel["zelle"], "geschuetz"))
	return ""


func _hack_punkt() -> Vector2:
	if str(_hack_ziel.get("art", "")) == "pliplop":
		return pp.position
	return ego.karte.mitte(_hack_ziel["zelle"])


func _hack_gueltig() -> bool:
	if _hack_ziel.is_empty():
		return false
	var art := str(_hack_ziel["art"])
	if art == "pliplop":
		if not pp.einsatzbereit():
			return false
	elif art == "turm":
		if ego.karte.ausbau.get(_hack_ziel["zelle"], Karte.FREI) != Karte.TURM:
			return false
	elif ego.karte.inhalt(_hack_ziel["zelle"]) != Karte.BATTERIE:
		return false
	return ego._fuss2d().distance_to(_hack_punkt()) <= (float(Werte.IRRTUERMER["hack"]["weite"]) + 1.0) * Werte.ZELLE


## Solange gehalten: der Irrtürmer schießt den Schuss des gehackten Ziels aus der Hand (der Turm feuert weiter).
func _hack_schuss(zusatz: float = 1.0) -> void:
	var art := _hack_art()
	var mal := float(Werte.IRRTUERMER["hack"]["mal"]) * zusatz
	mal *= 1.0 + spell_w("hack", "anlauf") / 100.0 * clampf(_hack_seit / 4.0, 0.0, 1.0)   # Wirbel-Ring
	var sp := ego.spiel
	match art:
		"pliplop":
			_hack_takt = float(pfad()["takt"]) / (float(Werte.IRRTUERMER["ueberladen"]["mal"]) if pp.ueberladen() else 1.0)
			var ziel := _ziel_im_blick(float(Werte.IRRTUERMER["bolzen"]["weite"]))
			if ziel != null:
				pfad_feuer(ego._fuss2d(), _hand3d(true), ziel, pp_ring(), "hack", "pp", mal)
			return
		"batterie":
			_hack_takt = float(Werte.BATTERIE["abklingzeit"]) / sp.turm_takt(_hack_ziel["zelle"])
			var ziel := _ziel_im_blick(float(Werte.BATTERIE["reichweite"]))
			if ziel != null:
				var r := float(Werte.BATTERIE["flaeche"]) * Werte.ZELLE
				sp.effekte.flaeche(ziel.position, r, HACK_FARBE)
				ego._strahl(_hand3d(true), ego._zu3d(ziel.position, 0.42), HACK_FARBE)
				for g: Gegner in _im_umkreis(ziel.position, r):
					treffer(g, float(Werte.BATTERIE["schaden"]) * mal, "hack", "hand")
				Ton.spiele(sp, "tc-rail", -8.0)
			return
		"funk":
			_hack_takt = 0.5   # der Funkturm schießt nicht – die Bolzen fliegen schneller (schuss())
			return
	var z: Vector2i = _hack_ziel["zelle"]
	var k := ego.karte
	_hack_takt = maxf(0.2, float(k.turm_wert(z, "abklingzeit", 1.0))) / sp.turm_takt(z)
	match art:
		"heil":
			var heil := float(k.turm_wert(z, "heilung", 8.0))
			ego.brakk.leben = minf(ego.brakk.max_leben, ego.brakk.leben + heil)
			if pp.einsatzbereit():
				pp.leben = minf(pp.max_leben, pp.leben + heil)
			sp.effekte.plus(ego.brakk.position + Vector2(0, -18), Color("7dff9a"))
		"frost":
			var p := ego.ziel_welt(true)
			if p.x > -9000.0:
				sp.effekte.welle(p, Werte.ZELLE * 1.2, Color("bfefff"), "frost", 0.5)
				for g: Gegner in _im_umkreis(p, Werte.ZELLE * 1.2):
					g.gebremst = maxf(g.gebremst, float(k.turm_wert(z, "bremse_sek", 1.6)))
					treffer(g, 0.0, "hack", "hand")
		"lanze":
			var ziel := _ziel_im_blick(float(k.turm_wert(z, "reichweite", 6.0)))
			if ziel != null:
				var von := ego._fuss2d()
				var r2 := (ziel.position - von).normalized()
				var ende := von + r2 * float(k.turm_wert(z, "reichweite", 6.0)) * Werte.ZELLE
				ego._strahl(_hand3d(true), ego._zu3d(ende, 0.42), Color("ff8a3d"))
				for g: Gegner in _in_linie(von, r2, float(k.turm_wert(z, "reichweite", 6.0)) * Werte.ZELLE):
					treffer(g, float(k.turm_wert(z, "schaden", 45.0)) * mal, "hack", "hand")
				Ton.spiele(sp, "tc-rail", -8.0)
		_:
			# Geschützturm (auch Rückfall): ein Schuss, mit Doppelschuss zwei Ziele
			var n := int(k.turm_wert(z, "ziele", 1))
			var erstes := _ziel_im_blick(float(k.turm_wert(z, "reichweite", 3.5)) + 3.0)
			if erstes == null:
				return
			var liste: Array = [erstes]
			if n > 1:
				for g: Gegner in _naechste(erstes.position, Werte.ZELLE * 2.0, n):
					if not liste.has(g) and liste.size() < n:
						liste.append(g)
			for g: Gegner in liste:
				ego._strahl(_hand3d(true), ego._zu3d(g.position, 0.42), Color("7fe0ff"))
				treffer(g, float(k.turm_wert(z, "schaden", 16.0)) * mal, "hack", "hand")
			Ton.spiele(sp, "brakk-schuss-a", -6.0)


## Hand (rechts) oder Hack-Handschuh (links) in 3D.
func _hand3d(links: bool = false) -> Vector3:
	if ego.schulter_an():
		return ego.schulter.hand3d(0 if links else 1)   # Schulter: Hand der Figur
	return ego.hd.kamera.global_position + ego._blick() * 0.5 + ego._rechts() * (-0.16 if links else 0.16) - Vector3(0, 0.14, 0)


## Start des Prellbolzens an der Fingerspitze im Bild (Überladung: die Finger abwechselnd); ohne
## Bild die alte Hand.
func _finger3d() -> Vector3:
	if ego.schulter_an():
		if _dauerfeuer():
			_finger_i = 1 - _finger_i   # Überladen: abwechselnd rechte und linke Hand
			return _hand3d(_finger_i == 1)
		return _hand3d()   # rechte Fingerspitze
	if _links_finger > 0.6 and hfinger_l.gezeichnet() == "finger_links":
		_finger_i = 1 - _finger_i   # Überladen – abwechselnd rechter und linker Finger
		return hfinger_l.welt("muendung", _hand3d(true)) if _finger_i == 1 else hbild.welt("muendung", _hand3d())
	match hbild.gezeichnet():
		"doppel":
			_finger_i = 1 - _finger_i
			return hbild.welt("muendung2" if _finger_i == 1 else "muendung", _hand3d())
		"finger":
			return hbild.welt("muendung", _hand3d())
	return _hand3d()


## Hack-Strahl vom Handschuh zum gehackten Ziel (ein Kasten, jedes Bild neu ausgerichtet).
## Vorgabe Paul: „Rechtsklick/Hack passend gestalten, nicht direkt aus der Hand“ – der Hack kommt aus dem Armband –
## ein dünner Datenfaden vom Armband zum Ziel, auf dem Datenpakete vom Ziel zu dir laufen, und um das gehackte Ziel
## dreht sich ein Holo-Ring (Farbe des Hacks).
func _hack_strahl_zeigen() -> void:
	if not _hack:
		return
	if _hack_strahl == null:
		_hack_strahl = Node3D.new()
		ego.hd.add_child(_hack_strahl)
		var faden := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.012, 0.012, 1.0)
		faden.mesh = box
		faden.material_override = ego._leucht(HACK_FARBE, 0.55, 2.0)
		_hack_strahl.add_child(faden)
		for i in 6:
			var paket := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.045, 0.045, 0.09)
			paket.mesh = pb
			paket.material_override = ego._leucht(HACK_FARBE.lightened(0.35), 0.95, 3.5)
			_hack_strahl.add_child(paket)
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.42
		tor.outer_radius = 0.47
		tor.rings = 6
		tor.ring_segments = 24
		ring.mesh = tor
		ring.material_override = ego._leucht(HACK_FARBE, 0.7, 2.5)
		_hack_strahl.add_child(ring)
	var a := _hand3d(true)
	if _links > 0.6 and hlinks.gezeichnet() == "hand_links" and not ego.schulter_an():
		a = hlinks.welt("s1", a)   # aus dem Armband, nicht aus der Hand
	var hoehe := 0.45 if str(_hack_ziel.get("art", "")) == "pliplop" else 1.1
	var b := ego._zu3d(_hack_punkt(), hoehe)
	var lang := maxf(0.05, a.distance_to(b))
	var jetzt := Time.get_ticks_msec() / 1000.0
	_hack_strahl.visible = true
	var faden := _hack_strahl.get_child(0) as MeshInstance3D
	faden.position = (a + b) / 2.0
	faden.scale = Vector3(1.0, 1.0, lang)
	faden.look_at_from_position(faden.position, b, Vector3.UP)
	for i in 6:
		var k := fmod(jetzt * 1.4 + i / 6.0, 1.0)   # vom Ziel zum Armband
		var paket := _hack_strahl.get_child(1 + i) as MeshInstance3D
		paket.position = b.lerp(a, k) + Vector3(0, 0.03 * sin(jetzt * 9.0 + i), 0)
		paket.look_at_from_position(paket.position, b, Vector3.UP)
		paket.scale = Vector3.ONE * (0.6 + 0.6 * sin(k * PI))
	var ring := _hack_strahl.get_child(7) as MeshInstance3D
	ring.position = b
	ring.rotation = Vector3(0.35 * sin(jetzt * 1.3), jetzt * 2.4, 0.0)


# ------------------------------------------------------------------ Oberfläche

func hinweis() -> String:
	if _hack:
		return tr("Hack: %s") % _hack_name()
	var z := _hack_ziel_im_blick()
	if cockpit.an():
		return ""
	if tor.hinweis() != "":
		return tor.hinweis()   # wie „[E] Lichttreppe“
	if not z.is_empty():
		return tr("Rechtsklick halten: %s hacken") % ("PliPlop" if str(z["art"]) == "pliplop" else (tr("Batterie") if str(z["art"]) == "batterie" else tr(str(Werte.TURMARTEN.get(ego.karte.turm_art.get(z["zelle"], "geschuetz"), {}).get("name", "Turm")))))
	return ""


## Vorgabe Paul: Treppe genau wie bei Brakk – Lichtgesten kommen aus der linken Handfläche im Bild.
func licht_hand3d(std: Vector3) -> Vector3:
	if ego.schulter_an():
		return ego.schulter.hand3d(0)   # Schulter: linke Hand der Figur
	if _links > 0.3 and hlinks.gezeichnet() == "hand_links":
		return hlinks.welt("handflaeche", std)
	return std


func _hack_name() -> String:
	match _hack_art():
		"pliplop":
			return "PliPlop (%s)" % tr(str(pfad()["name"]))   # sprache: fest (Eigenname)
		"batterie":
			return tr("Batterie")
		"":
			return "–"
	return tr(str(Werte.TURMARTEN.get(_hack_art(), {}).get("name", "Turm")))


func male_waffen(g: Vector2, wpx: float) -> void:
	if cockpit.an():
		cockpit.male(g, wpx)   # Sicht aus dem Cockpit
		return
	if HeldWaffenbild.da("finger"):
		_male_finger(g, wpx)
		return
	var bild := ego._bild
	var wipp := Vector2(cos(ego._gang * 0.5) * 3.0, absf(sin(ego._gang * 0.5)) * 4.0) if ego._geht else Vector2.ZERO
	var schwank := (ego._sway + Vector2(0, 7.0 * ego._delle) + ego.lebendig.hand()) * wpx
	# rechte Hand: Prellbolzenwerfer (Platzhalter aus Code), getönt in der Farbe des Handrings
	var ts := Vector2(_tex_werfer.get_size()) * wpx * 1.3
	var pos := Vector2(g.x * 0.80 - ts.x * 0.5, g.y - ts.y + 10.0 * wpx) + wipp + schwank + Vector2(_rueck * 2.0, _rueck * 6.0) * wpx
	bild.draw_texture_rect(_werferbild(), Rect2(pos.round(), ts), false)
	var mund := pos + Vector2(ts.x * 0.5, 4.0 * wpx)
	bild.draw_circle(mund, 3.0 * wpx, Color(hand_farbe(), 0.5 + 0.3 * sin(Time.get_ticks_msec() / 120.0)))
	if _blitz > 0.0:
		ego._muendungsblitz(mund, wpx, hand_farbe())
	# linke Hand: Hack-Handschuh (Brakks Ringhand), beim Hack leuchtet er gelb
	var rs := Vector2(ego._tex_ring.get_size()) * wpx
	var hoch := 0.0 if _hack else 0.55
	var rp := Vector2(g.x * 0.22 - rs.x * 0.5, g.y - rs.y + 4.0 * wpx + rs.y * hoch) + Vector2(-wipp.x, wipp.y) + schwank * 0.8
	bild.draw_texture_rect(ego._tex_ring, Rect2(rp.round(), rs), false, Color(1, 0.92, 0.75))
	var licht := rp + ego._ring_licht * wpx
	if _hack:
		var puls := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 50.0)
		bild.draw_circle(licht, 7.0 * wpx, Color(HACK_FARBE, 0.25 * puls))
		bild.draw_circle(licht, 3.0 * wpx, HACK_FARBE)
	elif hand_ring() != "":
		bild.draw_circle(licht, 2.5 * wpx, Color(hand_farbe(), 0.6))


## Fingerpistole beider Hände – Schnipp (0,4 s) · Aufladen 5–8 · Überladung: beide Finger · Hack 5–7
## im Wechsel · Schuss 1, Rückstoß 2–4 · Ruhe 0. Licht an der Fingerspitze aus Code (Handring, Hack gelb).
func _male_finger(g: Vector2, wpx: float) -> void:
	var p := hbild.px(wpx)
	var jetzt := Time.get_ticks_msec()
	var takt := float(Werte.IRRTUERMER["bolzen"]["takt"])
	if jetzt - _schnipp_ms < 400 and HeldWaffenbild.da("schnipp"):
		hbild.zeichne("schnipp", 0, g, p, clampf(1.0 - float(jetzt - _schnipp_ms) / 400.0, 0.0, 1.0) * 0.3)
		if jetzt - _schnipp_ms < 160:
			hbild.licht(hbild.punkt("muendung"), p, 1.0, pp_farbe())
		return
	if _laden_s >= 0.0:
		# Fingerstrahl lädt – Aufladebilder 5–8, an der Fingerspitze wächst eine Lichtkugel, Funken ziehen hinein
		var kf := clampf(_laden_s / float(Werte.IRRTUERMER["fingerstrahl"]["voll"]), 0.0, 1.0)
		hbild.zeichne("finger", 5 + mini(3, int(kf * 4.0)), g, p, 0.0, Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.5 * kf)
		var m := hbild.punkt("muendung")
		var farbe := hand_farbe()
		var flim := 0.85 + 0.15 * sin(jetzt / 30.0)
		for i in 4:
			ego._bild.draw_circle(m, (3.0 + 9.0 * kf) * p * (1.0 + i * 0.45) * flim, Color(farbe, (0.10 + 0.08 * kf) * (4 - i) / 4.0))
		ego._bild.draw_circle(m, (1.5 + 4.0 * kf) * p * flim, Color(farbe.lightened(0.6), 0.95))
		ego._bild.draw_circle(m, (0.8 + 2.0 * kf) * p, Color.WHITE)
		for i in 8:
			var w := TAU * i / 8.0 + jetzt / 120.0
			var weg := fmod(jetzt / 300.0 + i * 0.13, 1.0)
			var q := m + Vector2(cos(w), sin(w)) * (26.0 * (1.0 - weg)) * p
			ego._bild.draw_rect(Rect2(q.round(), Vector2(p, p)), Color(farbe.lightened(0.4), weg))
		if kf >= 1.0:
			Stil.schreibe_mittig(ego._bild, m + Vector2(0, -16.0 * p), tr("VOLL"), 13, Color.WHITE)
		_male_links(g, p)
		return
	var lade := float(jetzt - _lade_ms) / 1000.0
	# [Q] – die Finger-zusammen-Geste ist nur die Auslösung (AUSLOESE_SEK), danach kommt die linke Hand als
	# zweite Fingerpistole ganz normal von unten ins Bild und beide schießen abwechselnd (Dauerfeuer)
	if lade < AUSLOESE_SEK and jetzt < _doppel_bis and HeldWaffenbild.da("doppel"):
		var k := lade / AUSLOESE_SEK
		hbild.zeichne("doppel", 0, g, p, 0.0, Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.4 * k)
		hbild.licht(hbild.punkt("muendung2"), p, 0.4 + 0.6 * k, HACK_FARBE)   # nur der Handschuh glüht, nicht der Hautfinger
		return
	if _links_finger > 0.0:
		var wl := UiBewegung.weich(_links_finger)
		# links die reguläre Hand (Hautfinger mit Armband) wie in der Auslöse-Geste, nicht gespiegelt
		# links als Gegenstück zur rechten Hand: gleiche Größe (96er Bild ×1,3), auf der linken Bildseite
		hfinger_l.zeichne("finger_links", 0, g, p * 1.3, hfinger_l.rueck(0.13) * 0.6, Vector2(-10.0, 80.0) * (1.0 - wl))
		# Vorgabe Paul: „bei Q muss der linke Finger nicht orange leuchten“ – kein Licht am Hautfinger, der Bolzen reicht
	_male_links(g, p)   # linke Hand eigenes Bild
	var nr := 0
	var t := hbild.seit_schuss()
	if _hack:
		nr = 5 + int(jetzt / 120) % 3
	elif t < takt:
		nr = 1 if t < takt * 0.3 else 2 + mini(2, int((t / takt - 0.3) / 0.7 * 3.0))
	hbild.zeichne("finger", nr, g, p, 0.0 if _hack else hbild.rueck(takt) * 0.6)
	var m := hbild.punkt("muendung")
	if _hack and _links <= 0.6:
		hbild.licht(m, p, 0.6 + 0.4 * sin(jetzt / 50.0), HACK_FARBE)
	elif nr == 1:
		hbild.licht(m, p, 1.0, hand_farbe())
	elif hand_ring() != "":
		hbild.licht(m, p, 0.25, hand_farbe())


func _holo_an() -> bool:
	return Time.get_ticks_msec() - ring_wechsel_ms() < int(HOLO_SEK * 1000.0)


## linke Hand – unten aus dem Bild, hebt sich beim Ringwechsel (Holo-Ring über der Hand), beim Hack (die
## Handfläche glüht gelb, der Strahl kommt von dort) und bei Brakks gemeinsamen Gesten (Lichttreppe, Ringfeld).
## Im Armband vier Fassungen: die Ringe des Held-Satzes, der aktive pulsiert.
func _male_links(g: Vector2, p: float) -> void:
	if _links <= 0.0 or not HeldWaffenbild.da("hand_links"):
		return
	var w := UiBewegung.weich(_links)
	var jetzt := Time.get_ticks_msec()
	# Vorgabe Paul: „E wie bei Brakk“ – Lichttreppe – die Hand stößt kurz nach vorn oben (wie Brakks Handschuh beim Werfen)
	var stoss := Vector2.ZERO
	if _treppe_geste():
		if _treppe_ms < 0:
			_treppe_ms = jetzt
		var lauf := float(jetzt - _treppe_ms) / 1000.0
		stoss = Vector2(10.0, -14.0) * (sin(clampf((lauf - 0.12) / 0.32, 0.0, 1.0) * PI) * 0.8 + 0.2 * clampf(lauf / 0.12, 0.0, 1.0))
	else:
		_treppe_ms = -1
	hlinks.zeichne("hand_links", 0, g, p, 0.0, Vector2(-14.0, 92.0) * (1.0 - w) + stoss)
	var liste := f().satz_ringe("held")
	var gew := f().satz_gewaehlt("held")
	for i in BrakkFortschritt.SATZ_MAX:
		var q := hlinks.punkt("s%d" % i)
		if q == Vector2.INF:
			continue
		if i < liste.size():
			var farbe := ego._ring_farbe(liste[i])
			var an := i == gew
			var puls := (0.75 + 0.25 * sin(jetzt / 110.0)) if an else 0.55
			ego._bild.draw_circle(q, (2.6 if an else 1.8) * p, Color(farbe, 0.35 * puls))
			ego._bild.draw_rect(Rect2((q - Vector2(p, p)).round(), Vector2(2.0 * p, 2.0 * p)), Color(farbe.lightened(0.3 if an else 0.0), puls))
		else:
			ego._bild.draw_rect(Rect2((q - Vector2(p, p) * 0.5).round(), Vector2(p, p)), Color(0.12, 0.14, 0.18, 0.9))
	if _hack:
		_male_hack_fenster(p, w)
	elif _treppe_geste():
		# Vorgabe Paul: „E wie bei Brakk“ – Lichttreppe – die Hand stößt nach vorn, aus der Handfläche schießt ein Lichtstrahl
		# zum Fuß der Treppe, Lichtkreis und Funken an der Hand (wie Brakks Handschuh beim Werfen)
		_male_treppe_geste(p)
	# beim Ringwechsel kein Holo-Ring mehr – die Hand hebt sich kurz, die Fassung im Armband leuchtet auf


## Vorgabe Paul: „Hack nicht direkt aus der Hand“ – das Armband arbeitet – die Fassungen laufen der Reihe nach in der
## Hack-Farbe an, darüber schwebt ein kleines Holo-Fenster mit laufenden Datenzeilen und dem Takt des fremden Schusses.
func _male_hack_fenster(p: float, w: float) -> void:
	var ci := ego._bild
	var jetzt := Time.get_ticks_msec()
	var q := maxf(1.0, roundf(p))
	for i in BrakkFortschritt.SATZ_MAX:
		var s := hlinks.punkt("s%d" % i)
		if s == Vector2.INF:
			continue
		var an := (jetzt / 110) % BrakkFortschritt.SATZ_MAX == i
		ci.draw_rect(Rect2((s - Vector2(q, q)).round(), Vector2(2.0, 2.0) * q), Color(HACK_FARBE.lightened(0.4 if an else 0.0), (1.0 if an else 0.55) * w))
	var s1 := hlinks.punkt("s1")
	if s1 == Vector2.INF:
		return
	var o := (s1 + Vector2(24.0, -34.0) * p).round()   # rechts neben der Hand, über dem Handgelenk
	var gr := (Vector2(30.0, 18.0) * p).round()
	var flim := 0.85 + 0.15 * sin(jetzt / 37.0)
	# Projektionskegel vom Armband zum Fenster
	ci.draw_colored_polygon(PackedVector2Array([s1, o + Vector2(0, gr.y), o + gr]), Color(HACK_FARBE, 0.12 * w))
	ci.draw_rect(Rect2(o, gr), Color(HACK_FARBE, 0.16 * w * flim))
	ci.draw_rect(Rect2(o, gr), Color(HACK_FARBE.lightened(0.3), 0.85 * w), false, q)
	for zeile in 3:
		var y := o.y + (4.0 + zeile * 4.5) * p
		var lauf := fmod(jetzt / 9.0 + zeile * 37.0, gr.x)
		for k in 4:
			var x := o.x + fmod(lauf + k * gr.x / 4.0, gr.x - 6.0 * p) + 2.0 * p
			ci.draw_rect(Rect2(Vector2(x, y).round(), Vector2(3.0 * p, q)), Color(HACK_FARBE.lightened(0.5), 0.8 * w))
	var takt_k := clampf(1.0 - _hack_takt / maxf(0.05, 0.6), 0.0, 1.0)
	ci.draw_rect(Rect2(o + Vector2(2.0 * p, gr.y - 3.0 * p), Vector2((gr.x - 4.0 * p) * takt_k, q)), Color(Color.WHITE, 0.9 * w))


## Lichttreppe [E] läuft (Aufbau oder Klettern) – die linke Hand zeigt die Geste wie Brakks Handschuh.
func _treppe_geste() -> bool:
	return (ego.lichtwerk != null and (ego.lichtwerk._treppe_aufbau >= 0.0 or ego._klettern >= 0.0)) or (tor != null and tor.aufbau_an())   # auch beim Holotor


func _male_treppe_geste(p: float) -> void:
	# Vorgabe Paul: „E wie bei Brakk“ – dieselbe Bildfolge wie Brakks Handschuh-Zeile TREPPE (hier 11 Bilder/s, sobald die Hand oben ist) in Pixeln aus Code –
	# 0 Licht sammelt sich in der Handfläche · 1 Sternblitz mit Strahlen · 2 Funken stieben auseinander · danach glimmt sie
	var h := hlinks.punkt("handflaeche")
	if h == Vector2.INF:
		return
	var ci := ego._bild
	var jetzt := Time.get_ticks_msec()
	var lauf := float(jetzt - maxi(0, _treppe_ms)) / 1000.0 - 0.18   # erst wenn die Hand oben ist
	if lauf < 0.0:
		return
	var bild := int(lauf * 11.0)
	var licht := EgoModus.LICHT
	var hell := licht.lightened(0.55)
	var q := roundf(p) if p >= 1.0 else p
	if bild == 0:
		_pixel_scheibe(ci, h, 7.0, q, Color(licht, 0.55))
		_pixel_scheibe(ci, h, 4.5, q, Color(hell, 0.9))
		_pixel_scheibe(ci, h, 2.0, q, Color.WHITE)
	elif bild == 1:
		_pixel_scheibe(ci, h, 5.0, q, Color(hell, 0.95))
		_pixel_scheibe(ci, h, 3.0, q, Color.WHITE)
		for i in 8:
			var r := Vector2.from_angle(TAU * i / 8.0 + 0.2)
			var lang := 15.0 if i % 2 == 0 else 9.0
			for k in int(lang):
				var dicke := 2.0 if k < lang * 0.4 else 1.0
				ci.draw_rect(Rect2((h + r * (4.0 + k) * q).round(), Vector2(dicke, dicke) * q), Color(hell if k < lang * 0.5 else licht, 1.0 - k / lang * 0.6))
	elif bild == 2:
		_pixel_scheibe(ci, h, 2.5, q, Color(hell, 0.7))
		for i in 9:
			var r := Vector2.from_angle(TAU * i / 9.0 + 0.5)
			var weg := 12.0 + 6.0 * float(i % 3)
			ci.draw_rect(Rect2((h + r * weg * q).round(), Vector2(q, q) * (2.0 if i % 3 == 0 else 1.0)), Color(hell, 0.85))
	else:
		var puls := 0.6 + 0.4 * sin(jetzt / 90.0)
		_pixel_scheibe(ci, h, 2.5, q, Color(licht, 0.5 * puls))
		ci.draw_rect(Rect2((h - Vector2(q, q)).round(), Vector2(2.0, 2.0) * q), Color(hell, puls))


## Gefüllter Kreis aus Bildpunkten (Radius in Bildpunkten des Waffenbilds, `q` = Bildschirmpixel je Bildpunkt).
static func _pixel_scheibe(ci: CanvasItem, mitte: Vector2, r: float, q: float, farbe: Color) -> void:
	var n := int(ceil(r))
	for y in range(-n, n + 1):
		var breite := int(floor(sqrt(maxf(0.0, r * r - y * y))))
		if breite <= 0 and y != 0:
			continue
		ci.draw_rect(Rect2((mitte + Vector2(-breite, y) * q).round(), Vector2((2 * breite + 1) * q, q)), farbe)


## Fähigkeiten-Leiste wie bei Brakk (ego_modus._faehigkeiten) – hier nur Rest, Text darüber, läuft.
func leiste_info(was: String) -> Array:
	var welle := int(ego.spiel.welle)
	match was:
		"hack":
			return [0.0, "", _hack]
		"ueberladen":
			return [_ueberladen_rest / float(Werte.IRRTUERMER["ueberladen"]["abkling"]), "", false]
		"hierher":
			return [0.0, tr("bleibt") if pp.hier != Vector2.INF else "", pp.hier != Vector2.INF]
		"holotor":   # Abklingzeit, Zahl der Tore
			return [tor.abkling / float(Werte.HOLOTOR["abkling"]), "%d/%d" % [tor.tore.size(), int(Werte.HOLOTOR["max"])] if not tor.tore.is_empty() else "", false]
		"cockpit":
			var verbraucht := cockpit.welle == welle and not cockpit.an()
			return [1.0 if verbraucht else 0.0, tr("ab R.%d") % (welle + 1) if verbraucht else "", cockpit.an()]
	return [0.0, "", false]


func leiste_farbe() -> Color:
	return HACK_FARBE


## Rechts die beiden Ringsätze und der PliPlop.
func male_leisten(g: Vector2) -> void:
	_slots(g)


## rechts zwei Sätze zu je vier Ringen – Held und PliPlop, der aktive umrandet.
func _slots(g: Vector2) -> void:
	var bild := ego._bild
	var breite := 236.0
	var x := g.x - breite - 14.0
	var y := roundf(g.y * 0.30)
	var zeile := 24.0
	var block := 22.0 + zeile * float(BrakkFortschritt.SATZ_MAX)
	var hinter := Rect2(x - 6.0, y - 30.0, breite + 12.0, block * 2.0 + 84.0)
	bild.draw_rect(hinter, Color(0.04, 0.05, 0.08, 0.6))
	Stil.schreibe(bild, Vector2(x, y - 14.0), tr("RINGE"), 18, Stil.GOLD)
	for si in 2:
		var satz := "held" if si == 0 else "pp"
		var by := y + si * block
		var liste := f().satz_ringe(satz)
		var titel := tr("Irrtürmer · Prellbolzen") if si == 0 else "PliPlop · " + tr(str(pfad()["name"]))   # sprache: fest (Eigenname)
		Stil.schreibe(bild, Vector2(x, by + 6.0), titel, 14, hand_farbe() if si == 0 else pp_farbe())
		for i in BrakkFortschritt.SATZ_MAX:
			var r := Rect2(x, by + 14.0 + i * zeile, breite, zeile - 3.0)
			var mi := Vector2(r.position.x + 12.0, r.get_center().y)
			if i < liste.size():
				var ring := liste[i]
				var farbe := ego._ring_farbe(ring)
				bild.draw_rect(r, Color(farbe, 0.12))
				if i == f().satz_gewaehlt(satz):
					bild.draw_rect(r, farbe, false, 2.0)
				ego._male_ring(bild, mi, 8.0, ring)
				Stil.schreibe(bild, Vector2(r.position.x + 26.0, r.get_center().y), tr("%s St.%d") % [EgoModus.ring_kurz(ring), f().satz_stufe(satz, i)], 14, farbe)
			else:
				bild.draw_arc(mi, 6.0, 0.0, TAU, 16, Color(0.3, 0.32, 0.36), 1.0)
	# PliPlop: Leben und Zustand
	var py := y + block * 2.0 + 4.0
	var anteil := clampf(pp.leben / maxf(1.0, pp.max_leben), 0.0, 1.0)
	Stil.schreibe(bild, Vector2(x, py + 6.0), "PliPlop 3cK", 16, pp_farbe())   # sprache: fest (Eigenname)
	var zustand := ""
	if pp.gefallen:
		zustand = tr("gefallen – %d s") % ceili(pp.respawn) if pp.respawn != INF else tr("gefallen")
	elif pp.leer():
		zustand = tr("leer %d s") % ceili(float(pp.leer_bis - Time.get_ticks_msec()) / 1000.0)
	elif pp.ueberladen():
		zustand = tr("überladen")
	elif pp.hier != Vector2.INF:
		zustand = tr("bleibt dort")
	Stil.schreibe(bild, Vector2(x + breite - Stil.breite(zustand, 14), py + 6.0), zustand, 14, HACK_FARBE if pp.ueberladen() else Stil.TEXT_BLASS)
	var lb := Rect2(x, py + 16.0, breite, 8.0)
	bild.draw_rect(lb.grow(1.0), Color(0, 0, 0, 0.6))
	bild.draw_rect(Rect2(lb.position, Vector2(lb.size.x * (0.0 if pp.gefallen else anteil), lb.size.y)), Color("8fe39a") if anteil > 0.35 else Stil.ROT)
	Stil.schreibe(bild, Vector2(x, py + 40.0), tr("V Holotor (Ring der Hand) · Mausrad: Ring des Helden"), 13, Stil.TEXT_BLASS)


func werte_zeilen() -> Dictionary:
	var d: Dictionary = Werte.IRRTUERMER["bolzen"]
	var schaden := float(d["schaden"]) * f().schaden_faktor() * float(ring_wert("@held", "schaden", 1.0))
	var rt := float(ring_wert("@held", "takt", 1.0))
	# Dreischuss (Salve + Pause), mit [Q] Dauerfeuer
	var pro_sek := float(d["salve"]) / maxf(0.01, float(d["takt"]) * rt + (float(d["salve"]) - 1.0) * float(d["salve_takt"]))
	if _dauerfeuer():
		pro_sek = 1.0 / maxf(0.01, float(Werte.IRRTUERMER["ueberladen"]["dauerfeuer_takt"]) * rt)
	var zusatz: Array = [
		[tr("Hand: %s") % _ring_name(hand_ring()), hand_farbe()],
		["PliPlop: %s → %s" % [_ring_name(pp_ring()), tr(str(pfad()["name"]))], pp_farbe()],   # sprache: fest (nur Namen)
		[tr("Hack: %s") % (_hack_name() if _hack else tr("aus")), HACK_FARBE if _hack else Stil.TEXT_BLASS],
	]
	var vb := hand_ring() != "" and pp_ring() != ""
	zusatz.append([tr("Verbund +%d %%") % roundi((float(Werte.IRRTUERMER["verbund"]["bonus"]) - 1.0) * 100.0) if vb else tr("Verbund – zwei Ringe nötig"), VERBUND_FARBE if vb else Stil.TEXT_BLASS])
	return {"zeilen": [
		["schaden", tr("Bolzen"), "%.0f" % schaden, []],
		["takt", tr("Schüsse/s"), Sprache.komma("%.1f" % pro_sek), []],
		["dps", tr("Schaden/s"), "%.0f" % (schaden * pro_sek), []],
	], "zusatz": zusatz}


# ------------------------------------------------------------------ Platzhalter-Grafik

var _werfer_je_ring := {}

## Werfer mit Leuchtadern in der Farbe des Handrings (ohne Ring gelb).
func _werferbild() -> Texture2D:
	var r := hand_ring()
	if r == "":
		return _tex_werfer
	if not _werfer_je_ring.has(r):
		var img := _male_werfer()
		var gelb := Color("ffd34d")
		var ziel := hand_farbe()
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).is_equal_approx(gelb):
					img.set_pixel(x, y, ziel)
		_werfer_je_ring[r] = ImageTexture.create_from_image(img)
	return _werfer_je_ring[r]


## Prellbolzenwerfer (rechte Hand): Brakks gezeichnete Pistole, umgefärbt in Kupfer und Gelb (Irrtürmer-Farbe).
static func _male_werfer() -> Image:
	var img := EgoModus._male_pistole()
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0 or c == EgoModus.UMRISS:
				continue
			if c.b > c.r + 0.1 and c.b > 0.5:
				img.set_pixel(x, y, Color("ffd34d"))          # Leuchtadern: gelb statt cyan
			elif c.b > c.g and c.r > 0.25:
				img.set_pixel(x, y, Color(c.r * 1.25, c.g * 0.85, c.b * 0.45))   # Lila → Kupfer
	return img
