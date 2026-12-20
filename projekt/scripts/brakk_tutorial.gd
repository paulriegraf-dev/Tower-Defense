class_name BrakkTutorial
extends Tutorial
## Übungsgelände des Brakk-Modus (22.11.; 2.12., Block L4, Paul: ohne Pflicht-Schritte): Brakk landet per Beam, Sonde 7
## sagt einmal kurz, worum es geht, danach ist alles frei – Parkour, Schießstand, Bauen, Ringe, Probewellen mit [Enter].
## Fragen beantwortet das Hilfe-Fenster am Lichtterminal (brakk_hilfe.gd), auch über das Pausenmenü.
## Übungsgelände: eine Classic-Partie, aber viel Budget, Basis und Brakk fallen nicht, kein Countdown, keine Erfolge, nach
## Runde RUNDEN geht es wieder bei 1 los (kein Endkampf, kein Sieg).
## Spielplatz-Schalter im Hilfe-Fenster, nur hier wirksam: „Abklingzeiten −80 %“ und „Alle Stufen frei“ (an: sofort höchste
## Stufe, alle Fähigkeiten, fünf Finger; aus: Stufe 1 mit Erfahrung wie im echten Einsatz).
## „Einsatz starten“ lädt einen frischen, echten Brakk-Modus (Budget, Stufen, Ringe, Countdown echt).
## Abfrage: beim ersten Brakk-Mode je Profil (Merker MERKER in Profil.einstellung): „" = noch offen (Frage kommt
## wieder), „gespielt" = einmal gestartet, „abgelehnt" = ausdrücklich nein. Wiederholen: Brakk-Mode → Tutorial.

const MERKER := "brakk_tutorial"
const UEBUNG_BUDGET := 99999
const RUNDEN := 10                      # danach beginnt das Übungsgelände wieder bei Runde 1
const FUNK_STEHT := 7.0                 # Sekunden: so lange steht der fertige Funkspruch noch
const SCHNELL := 5.0                    # „Abklingzeiten −80 %“: alles lädt fünfmal so schnell
const STAND_NEU := 2.5                  # Sekunden, bis abgeräumte Zielscheiben wieder stehen
const STAND: Array[String] = ["hund", "hund", "hund", "schild"]

static var erzwingen := false           # Test: Abfrage auch ohne Bildschirm (headless)
static var direkt := false              # Startmenü „Tutorial“: ohne Frage gleich los
static var ohne_neustart := false       # Test: „Einsatz starten“ lädt keinen neuen Brakk-Mode
static var letzter_ausgang := ""        # Test: "einsatz", "spaeter", "abgelehnt"

var schnell := false                    # Schalter „Abklingzeiten −80 %“
var alle_stufen := true                 # Schalter „Alle Stufen frei“
var funk := ""                          # "" = wartet auf die Landung, "spricht", "vorbei"
var _funk_rest := FUNK_STEHT
var _stand: Array[Vector2i] = []        # feste Plätze des Schießstands (nach der ersten Aufstellung)
var _btn_ablehnen: Button
var _abdunkeln: ColorRect
var _platz := Karte.KEINE               # Start des Parkours; Wall A liegt 3 Felder links, Wall B 6
var _wall_a: Array[Vector2i] = []
var _wall_b: Array[Vector2i] = []
var _hangar: BrakkHangar                # Halle in der Ego-/Schultersicht (brakk_hangar.gd)
var _plan: BrakkUebungsplan             # Lage von Schießstand, Parkour und Gefecht (brakk_uebungsplan.gd)
var _challenge := 0.0                   # Restzeit der Challenge (0 = keine)
var _zaehlen := 0.0                     # Countdown vor der Challenge (3 … 0; 0 = keiner)
var _punkte := 0
var _ergebnis := -1                     # Punkte der letzten Challenge (−1 = noch keine)
const REKORD := "brakk_schiessstand_rekord"
const EINSTIEG_MIN := 1.5               # Sekunden: so lange steht das Ladebild im Übungsgelände mindestens
var _start_ms := 0


## Vom Brakk-Mode-Start (main.gd, nach dem Einschalten der Ego-Sicht): Frage zeigen – oder gleich los (Startmenü).
static func anbieten(p: Node) -> void:
	var gleich := direkt
	direkt = false
	if p.ego == null or p.order24 != null or p.tutorial != null or (p.ego as EgoModus).kit != null:
		return   # nur Classic mit Brakk (Irrtürmer und Sonde 7 haben ein eigenes Kit)
	if not gleich:
		if Labor.aktiv or Profil.nur_lesen or Touch.ohne_maus():
			return
		if str(Profil.einstellung(MERKER, "")) != "":
			return
		if DisplayServer.get_name() == "headless" and not erzwingen:
			return
	var t := BrakkTutorial.new()
	t.spiel = p
	p.tutorial = t
	p.add_child(t)
	if gleich:
		t._weiter()


## Startmenü (Brakk-Mode → Tutorial): Brakk-Mode mit Brakk starten, das Tutorial beginnt ohne Frage.
static func aus_menue(menue: Node) -> void:
	direkt = true
	Werte.setze_anfuehrer("brakk")
	menue._starte(true, "brakk")


func _ready() -> void:
	super()
	_name.text = tr("SONDE 7 · ÜBUNGSGELÄNDE")
	# Holo-Tafel – seit 07.12. in Tutorial selbst (_male_box, _knopf)
	_btn_nein.text = tr("Später")
	_btn_ablehnen = _knopf(_btn_nein.get_parent(), tr("Nein, danke"), false)
	_btn_nein.get_parent().move_child(_btn_ablehnen, _btn_nein.get_index())
	_btn_ablehnen.pressed.connect(_ablehnen)
	_abdunkeln = ColorRect.new()
	_abdunkeln.color = Color(0.0, 0.02, 0.05, 0.55)
	_abdunkeln.set_anchors_preset(Control.PRESET_FULL_RECT)
	_abdunkeln.mouse_filter = Control.MOUSE_FILTER_STOP   # solange gefragt wird, geht kein Klick ins Spiel
	_wurzel.add_child(_abdunkeln)
	_wurzel.move_child(_abdunkeln, 0)
	BrakkUebung.vorwaermen()
	_zeige_frage()


## Braucht die Frage gerade die Maus? (ego_modus.gd gibt sie dann frei; brakk_landung.gd wartet so lange im Schwarzen)
func braucht_maus() -> bool:
	return not _aus and _frage


func _baue_schritte() -> Array:
	return []


# ------------------------------------------------------------------ Ablauf

func _zeige_frage() -> void:
	_frage = true
	Ton.spiele(self, "funkspruch")
	_setze_text(tr("Brakk, hier Sonde 7. Dein erster Einsatz in der Ego-Sicht. Ich habe ein Übungsgelände vorbereitet: Parkour, Schießstand, Bauen und deine Ringe – ohne Risiko, so lange du willst. Willst du dich erst dort umsehen?"))
	_fortschritt.text = ""
	_hinweis.text = ""
	_btn_weiter.text = tr("Übungsgelände ▸ [Enter]")
	_btn_weiter.visible = true
	_btn_nein.visible = true
	_btn_skip.visible = false
	_btn_ende.visible = false
	if _btn_ablehnen != null:
		_btn_ablehnen.visible = true
	if _abdunkeln != null:
		_abdunkeln.visible = true


func _starte() -> void:
	_frage = false
	for b: Button in [_btn_weiter, _btn_nein, _btn_ablehnen, _btn_ende, _btn_skip]:
		b.visible = false
	_abdunkeln.visible = false
	_wurzel.visible = false   # erst landen, dann spricht Sonde 7
	Profil.setze_einstellung(MERKER, "gespielt")
	spiel._protokoll["brakk_tutorial"] = true
	spiel._protokoll["sandbox_sprung"] = true   # hier zählen keine Erfolge
	spiel.budget = UEBUNG_BUDGET
	_setze_stufen()
	_plan = BrakkUebungsplan.new(self)
	if spiel.kommandant != null:
		_plan.planen(_brakk_zelle(), _blick())
		if _plan.blick_start != Vector2.ZERO and spiel.ego != null:
			(spiel.ego as EgoModus).gier = atan2(-_plan.blick_start.x, -_plan.blick_start.y)   # beide Torbögen im Bild
			(spiel.ego as EgoModus).nick = START_NICK
	_baue_parkour()
	_start_ms = Time.get_ticks_msec()
	Ladebild.nur_schwarz(get_tree())   # nach der Frage kurz wieder das Ladebild, bis die Halle steht
	_halle_bauen()
	EinstiegBereit.anmelden(_einstieg)


## Ladebild und Landung warten, bis Halle, Schießstand und Schilder stehen – mindestens EINSTIEG_MIN Sekunden.
func _einstieg() -> float:
	if _aus:
		return 1.0
	if _hangar == null:
		return 0.0
	return clampf(float(Time.get_ticks_msec() - _start_ms) / 1000.0 / EINSTIEG_MIN, 0.0, 1.0)


## Halle, Schießstand und Schilder auf einen Schlag, noch hinter dem Ladebild: die Landung beginnt schon in der Halle.
func _halle_bauen() -> void:
	if _hangar != null or spiel.ego == null or spiel.hd == null:
		return
	if _ss == null and spiel.kommandant != null:
		_stand_aufstellen()
	_hangar = BrakkHangar.new()
	(spiel.hd as Node).add_child(_hangar)
	_hangar.einrichten(spiel)
	_hangar.sichtbar(true)
	_hq_fest(true)
	_ue = BrakkUebung.new(self)
	_ue.einrichten(_hangar, _plan)


## HQ-Bilder in der Halle (hd_ansicht.gd): das Gegner-HQ steht fest in seiner Nische zur Halle hin, statt sich zur Kamera
## zu drehen; das eigene bleibt aufrecht (dreht nur um die Hochachse, kippt nicht in Wand oder Boden).
func _hq_fest(an: bool) -> void:
	var hq: Variant = spiel.get("hq")
	if hq is Node and is_instance_valid(hq):
		if an and Werte.START_ZELLE.x <= 0:
			(hq as Node).set_meta("bild_fest", PI / 2.0)
		elif (hq as Node).has_meta("bild_fest"):
			(hq as Node).remove_meta("bild_fest")
	if an:
		spiel.karte.set_meta("basis_aufrecht", true)
	elif spiel.karte.has_meta("basis_aufrecht"):
		spiel.karte.remove_meta("basis_aufrecht")


## Die Halle für die Landung (Kamera und Lichtsäule bleiben unter der Decke), sonst null.
func halle() -> BrakkHangar:
	return _hangar if is_instance_valid(_hangar) and not _aus else null


## „Später“ (in der Frage).
func beenden() -> void:
	if _aus or not _frage:
		return
	letzter_ausgang = "spaeter"
	spiel.melde(tr("Sonde 7 fragt beim nächsten Brakk-Modus wieder – oder jederzeit unter Brakk-Modus → Tutorial."), 5.0)
	_schliessen(false)


func _ablehnen() -> void:
	if _aus or not _frage:
		return
	letzter_ausgang = "abgelehnt"
	Profil.setze_einstellung(MERKER, "abgelehnt")
	spiel.melde(tr("Verstanden. Das Tutorial findest du jederzeit unter Brakk-Modus → Tutorial."), 5.0)
	_schliessen(false)


## Hilfe-Fenster: „Einsatz starten“.
func einsatz_starten() -> void:
	if _aus or _frage:
		return
	letzter_ausgang = "einsatz"
	_schliessen(true)


## `neu`: Das Übungsgelände ist vorbei – ein frischer Brakk-Mode startet (Budget, Stufen, Countdown echt).
func _schliessen(neu: bool) -> void:
	_aus = true
	_ziele_weg()
	_scheiben_weg()
	if is_instance_valid(_hangar):
		_hangar.queue_free()
		_hq_fest(false)
	if spiel != null:
		spiel.tutorial = null
	queue_free()
	if neu and spiel != null and not ohne_neustart:
		spiel._neustart()


## Nur die Frage sperrt die Welle – im Übungsgelände startet [Enter] jederzeit eine Probewelle.
func sperrt_welle() -> bool:
	return not _aus and _frage


func _input(event: InputEvent) -> void:
	if _aus or not _frage or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo:
		match k.keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_weiter()
			KEY_ESCAPE:
				beenden()
			KEY_N:
				_ablehnen()
		get_viewport().set_input_as_handled()   # solange die Frage steht, gehören die Tasten ihr


func _process(delta: float) -> void:
	if _aus:
		return
	var echt := delta / maxf(Engine.time_scale, 0.01)
	_scheiben_weiter(echt)
	if not _frage:
		_uebungsgelaende()
		_schiessstand(echt)
		_hangar_weiter(echt)
		if schnell:
			_schneller_laden(echt)
		_funk_weiter(echt)
	if _wurzel.visible:
		super(delta)
		_box.queue_redraw()


## Nach der Landung spricht Sonde 7 einmal und meldet sich wieder ab.
func _funk_weiter(echt: float) -> void:
	var ego: EgoModus = spiel.ego
	match funk:
		"":
			if ego == null or ego.landet():
				return
			funk = "spricht"
			_wurzel.visible = true
			_setze_text(tr("Übungsgelände, Brakk. Vor dir die Bögen: cyan der Schießstand, gelb der Parkour, rot das Gefecht in der Ecke. Am Pult Stufe wählen und Start drücken: [F]. Mit [Enter] kommt eine Probewelle. Fragen? Das Lichtterminal an der Basis: [F].") if ego.touch == null
				else tr("Übungsgelände, Brakk. Vor dir die Bögen: cyan der Schießstand, gelb der Parkour, rot das Gefecht in der Ecke. Am Pult Stufe wählen und Start antippen. Fragen? Das Lichtterminal an der Basis erklärt dir alles."))
		"spricht":
			if _gezeigt >= _text.text.length():
				_funk_rest -= echt
			if _funk_rest <= 0.0 or ego._hud_aus():   # Terminal/Hilfe auf – der Funkspruch lag darüber
				_funk_rest = 0.0
				funk = "vorbei"
				_wurzel.visible = false


## Die Frage steht in der Mitte, der Funkspruch oben unter den Inseln – Fadenkreuz und Leisten bleiben frei.
func _lege_box() -> void:
	_box.reset_size()
	var g := _wurzel.get_viewport_rect().size
	_box.position = Vector2((g.x - _box.size.x) / 2.0, (g.y - _box.size.y) / 2.0 if _frage else 84.0).round()


## Auch je Simulationsschritt auffüllen: in der Probewelle erreichen sonst mehrere Gegner zwischen zwei Bildern die Basis.
func _physics_process(_takt: float) -> void:
	if not _aus and not _frage:
		_uebungsgelaende()


## Übungsgelände: nichts kann verloren gehen.
func _uebungsgelaende() -> void:
	spiel.leben = maxi(int(spiel.leben), Werte.START_LEBEN)
	if int(spiel.budget) < UEBUNG_BUDGET / 2:
		spiel.budget = UEBUNG_BUDGET
	var b: Kommandant = spiel.kommandant
	if b != null and not b.gefallen:
		b.leben = b.max_leben
	if spiel.phase == BAU:
		if int(spiel.welle) > RUNDEN:
			spiel.welle = 1
			spiel.melde(tr("Übungsgelände: wieder Runde 1."), 3.0)
	elif _ziele_uebrig() > 0:
		_ziele_weg()   # in der Welle liefen die Scheiben los


# ------------------------------------------------------------------ Spielplatz-Schalter (2.12., Hilfe-Fenster)

func schalte_schnell() -> void:
	schnell = not schnell
	Ton.spiele(spiel, "ui-klick-neu", 0.0, 0.0, "ui-klick")


func schalte_stufen() -> void:
	alle_stufen = not alle_stufen
	_setze_stufen()
	Ton.spiele(spiel, "ui-klick-neu", 0.0, 0.0, "ui-klick")


func _setze_stufen() -> void:
	var f := _f()
	var b: Kommandant = spiel.kommandant
	if f == null or b == null:
		return
	f.alle_frei = alle_stufen
	f.stufen_fest = alle_stufen
	f.stufe = BrakkFortschritt.STUFE_HOECHST if alle_stufen else 1
	f.erfahrung = int(BrakkFortschritt.ERFAHRUNG_BIS[f.stufe - 1])
	if alle_stufen:
		f.ulti_ladung = BrakkFortschritt.ULTI_KILLS   # die Klonmaschine ist gleich bereit
	b.max_leben = f.basis_leben + BrakkFortschritt.leben_je_stufe(b) * float(f.stufe - 1)
	b.leben = b.max_leben
	while f.ringe.size() > f.finger():
		f.verkaufe(f.ringe[f.ringe.size() - 1], spiel)   # mehr Ringe als freie Finger: zurückgeben


## „Abklingzeiten −80 %“: alles, was lädt, läuft zusätzlich SCHNELL − 1 mal mit. Die Klonmaschine braucht nur ein Fünftel der
## Kills und steht in jeder Runde wieder bereit.
func _schneller_laden(echt: float) -> void:
	var ego: EgoModus = spiel.ego
	var b: Kommandant = spiel.kommandant
	if ego == null or b == null:
		return
	var mehr := echt * (SCHNELL - 1.0)
	ego._tumble_rest -= mehr
	ego._lanze_rest -= mehr
	ego.lichtwerk._anker_rest -= mehr
	ego.lichtwerk._bruecke_cd = maxf(0.0, ego.lichtwerk._bruecke_cd - mehr)
	ego.saeule._saeule_rest -= mehr
	if ego.saeule._zeitlupe <= 0.0:
		ego.saeule._zeitlupe_rest -= mehr
	b.e_rest -= mehr
	var f := _f()
	if f != null:
		f.ulti_ladung = maxi(f.ulti_ladung, roundi(BrakkFortschritt.ULTI_KILLS * (1.0 - 1.0 / SCHNELL)))
		f.ulti_ab_welle = 0
	if spiel.klonmaschine == null:
		b.klon_genutzt = false


# ------------------------------------------------------------------ Hilfen

func _f() -> BrakkFortschritt:
	var b: Kommandant = spiel.kommandant
	return b.fortschritt if b != null else null


func _brakk_zelle() -> Vector2i:
	return spiel.karte.zelle_bei(spiel.kommandant.position)


## Parkour bauen: zwei Mauerstücke (je 3 Felder quer), dazwischen 2 Felder Lücke, dahinter Kisten zum Springen.
## Anlauf = 3 Felder rechts von Wall A. Die Lage kommt aus dem Plan; ohne Plan nah bei Brakk, wo das Rechteck frei ist.
func _baue_parkour() -> void:
	var k: Karte = spiel.karte
	var b := _brakk_zelle()
	var beste := INF
	if _plan != null and _plan.parkour != Karte.KEINE:
		_platz = _plan.parkour
		beste = -1.0   # Lage aus dem Plan (mit Lücke zu den anderen Bereichen)
	for dy in (range(-6, 7) if beste > 0.0 else []):
		for dx in range(-4, 9):
			var a := b + Vector2i(dx, dy)
			if not _parkour_passt(a):
				continue
			var d := Vector2(dx, dy).length() + (100.0 if absi(dy) <= 2 else 0.0)   # nicht quer vor Brakks erstem Blick
			if d < beste:
				beste = d
				_platz = a
	if _platz == Karte.KEINE:
		_platz = b   # kein freies Rechteck: Schritte lassen sich überspringen
		return
	for dy in [-1, 0, 1]:
		for x: int in [_platz.x - 3, _platz.x - 6]:
			var z := Vector2i(x, _platz.y + int(dy))
			k.setze(z, Karte.WALL)
			k.fest[z] = true   # nicht abreißbar
			(_wall_a if x == _platz.x - 3 else _wall_b).append(z)
	for kiste: Vector2i in KISTEN:   # einzelne Blöcke hinter Wall B: von Krone zu Krone springen
		var z := _platz + kiste
		if z.x > Werte.ZONE_SPALTEN and k.ist_bebaubar(z) and not k.ist_basis(z) and not k.checkpoints.has(z):
			k.setze(z, Karte.WALL)
			k.fest[z] = true


## Kistenreihe: Lage relativ zum Parkour-Start (Wall B steht bei x − 6), je ein Feld Lücke zum Überspringen.
const KISTEN: Array[Vector2i] = [Vector2i(-8, 0), Vector2i(-10, -1), Vector2i(-12, 0), Vector2i(-14, 1)]

func _parkour_passt(a: Vector2i) -> bool:
	var k: Karte = spiel.karte
	for dy in range(-1, 2):
		for dx in range(-6, 1):
			var z := a + Vector2i(dx, dy)
			if z.x < Werte.ZONE_SPALTEN + 1 or not k.ist_bebaubar(z) or k.ist_basis(z) or k.checkpoints.has(z):
				return false
	return true


## Schießstand: In der Bauphase stehen immer Figuren bereit (brakk_schiessstand.gd). Aufgestellt wird er das erste Mal
## nach der Landung, vor Brakk: Theke, Bahnen in die Tiefe, Kugelfang; ohne Platz feste Figuren wie früher.
func _schiessstand(echt: float) -> void:
	if spiel.phase != BAU or funk == "":
		return
	if _ss == null:
		_stand_aufstellen()
	_punkte += _ss.weiter(echt, _challenge > 0.0)


func _stand_aufstellen() -> void:
	_ss = BrakkSchiessstand.new(self)
	var blick := _blick()
	if _plan != null and _plan.stand != Karte.KEINE:
		_stand = _ss.einrichten(_plan.stand, _plan.richtung, true)
	else:
		_stand = _ss.einrichten(_brakk_zelle(), blick)
	if _stand.is_empty():
		_stand = _stand_plaetze(STAND.size())
		_ss.statisch(_stand, blick)


## Brakks Blickrichtung in Feldern (ohne Ego-Sicht: nach links, dorther kommen die Myriaden).
func _blick() -> Vector2:
	var ego: EgoModus = spiel.ego
	return Vector2(ego._vorne().x, ego._vorne().z).normalized() if ego != null else Vector2(-1.0, 0.0)


const ZIEL_ABSTAND := 5.0

func _stand_plaetze(n: int) -> Array[Vector2i]:
	var b := _brakk_zelle()
	var blick := Vector2(-1.0, 0.0)   # ohne Ego-Sicht: nach links, dorther kommen die Myriaden
	var ego: EgoModus = spiel.ego
	if ego != null:
		blick = Vector2(ego._vorne().x, ego._vorne().z).normalized()
	var kandidaten: Array[Vector2i] = []
	var wert := {}
	for dy in range(-8, 9):
		for dx in range(-8, 9):
			var z := b + Vector2i(dx, dy)
			var d := Vector2(dx, dy).length()
			if d < 3.0 or d > 8.0 or not _ziel_platz(z) or not _sicht_frei(b, z):
				continue
			kandidaten.append(z)
			wert[z] = absf(d - ZIEL_ABSTAND) + 3.0 * (1.0 - blick.dot(Vector2(dx, dy) / d))
	kandidaten.sort_custom(func(a: Vector2i, c: Vector2i) -> bool: return float(wert[a]) < float(wert[c]))
	var aus: Array[Vector2i] = []
	var winkel: Array[float] = []
	for z: Vector2i in kandidaten:
		if aus.size() >= n:
			break
		var w := Vector2(z - b).angle()
		var verdeckt := false
		for w2: float in winkel:
			verdeckt = verdeckt or absf(angle_difference(w, w2)) < deg_to_rad(10.0)
		if verdeckt:
			continue   # nicht hintereinander: jede Scheibe ist aus Brakks Sicht ein eigenes Ziel
		winkel.append(w)
		aus.append(z)
	return aus


var _ss: BrakkSchiessstand = null       # Schießstand (Theke, Bahnen, Zielfiguren)


## Je Bild auch außerhalb der Bauphase: fallende Figuren und Punkte laufen aus.
func _scheiben_weiter(echt: float) -> void:
	if _ss != null and spiel.phase != BAU:
		_ss.weiter(echt, false)


func _scheiben_weg() -> void:
	if _ss != null:
		_ss.aufraeumen()



func _ziel_platz(z: Vector2i) -> bool:
	var k: Karte = spiel.karte
	return z.x >= Werte.ZONE_SPALTEN and k.in_karte(z) and k.ist_frei(z) and k.ist_begehbar(z) and not k.ist_basis(z) \
		and not k.checkpoints.has(z) and z != _brakk_zelle()


## Keine Mauer und kein Gebäude zwischen dem Feld `von` (Brakks Feld: seine echte Position) und dem Feld `nach`, in
## kleinen Schritten abgetastet, mit einem Rand von 0,3 Feldern zu beiden Seiten (die Scheibe ist kein Punkt).
func _sicht_frei(von: Vector2i, nach: Vector2i) -> bool:
	var k: Karte = spiel.karte
	var eigene := _brakk_zelle()
	var a: Vector2 = spiel.kommandant.position if von == eigene else k.mitte(von)
	var b: Vector2 = k.mitte(nach)
	var quer := (b - a).orthogonal().normalized() * 0.3 * Werte.ZELLE
	eigene = von
	var schritte := maxi(1, ceili(a.distance_to(b) / Werte.ZELLE * 10.0))
	for i in range(1, schritte):
		var p := a.lerp(b, float(i) / float(schritte))
		for q: Vector2 in [Vector2.ZERO, quer, -quer]:
			var z := k.zelle_bei(p + q)
			if z == eigene or z == nach:
				continue
			if not k.ist_frei(z) or k.ist_basis(z) or (spiel.hd != null and spiel.hd.ist_hoch(z)):
				return false
	return true


func _ziele_weg() -> void:
	if _ss != null:
		_ss.weg()


func _ziele_uebrig() -> int:
	return _ss.uebrig() if _ss != null else 0



# ------------------------------------------------------------------ Hangar und Schießstand-Challenge

## Halle nur in der Ego-/Schultersicht (Draufsicht: Decke wäre im Bild). Die Challenge startet am Pult des Schießstands
## (BrakkUebung): Stufe wählen, Start → 3-2-1 → WERTE.UEBUNG_CHALLENGE_SEK Sekunden; Scheiben kommen sofort wieder,
## große zählen doppelt; der beste Wert je Stufe bleibt im Profil (REKORD), danach steht das Ergebnis am Pult.
func _hangar_weiter(echt: float) -> void:
	var ego: EgoModus = spiel.ego
	if _hangar == null:
		_halle_bauen()
	if _hangar == null:
		return
	_hangar.sichtbar(ego != null)
	if _zaehlen > 0.0:
		var vorher := ceili(_zaehlen)
		_zaehlen -= echt
		if spiel.phase != BAU:
			_zaehlen = 0.0
		elif _zaehlen <= 0.0:
			_zaehlen = 0.0
			_challenge_los()
		elif ceili(_zaehlen) < vorher:
			Ton.spiele(spiel, "ui-klick-neu", 0.0, 0.0, "ui-klick")
	if _challenge > 0.0:
		_challenge -= echt
		if spiel.phase != BAU:
			_challenge = 0.0   # Probewelle gestartet: abgebrochen
		elif _challenge <= 0.0:
			_challenge_ende()
	_punkte = maxi(0, _punkte)
	if _ue != null:
		_ue.weiter(echt)


const STUFEN_NAME := {"leicht": "Leicht", "normal": "Normal", "schwer": "Schwer"}
const STUFEN_FARBE := {"leicht": Color("74b3bb"), "normal": Color("70d0da"), "schwer": Color("c87743")}
const STUFEN_SATZ := {"leicht": "Langsame Ziele, viel Zeit zum Zielen.",
	"normal": "Wie im Einsatz: Ziele ducken sich, Serien zählen.",
	"schwer": "Schnell, Zickzack, Flinke – und Geiseln: nicht schießen!"}
const ZAEHLEN_SEK := 3.0                # Countdown vor der Challenge
const START_NICK := 0.12                # Startblick leicht gehoben: die Schilder der Torbögen sind im Bild
var _stufe := "normal"
var _ue: BrakkUebung                   # Bereiche, Pulte, Anzeige, Parkour, Gefecht (brakk_uebung.gd)


## Rekord je Stufe; Normal behält den alten Namen (frühere Rekorde bleiben gültig).
func _rekord_name(st: String) -> String:
	return REKORD if st == "normal" else REKORD + "_" + st


## Pult „Start“: Countdown 3-2-1, dann die Challenge in der gewählten Stufe. Auch während einer laufenden Challenge
## beginnt sie von vorn.
func challenge_starten(st: String) -> void:
	if spiel.phase != BAU:
		spiel.melde(tr("Erst nach der Probewelle."), 2.0)
		return
	_stufe = st
	_challenge = 0.0
	_ergebnis = -1
	_zaehlen = ZAEHLEN_SEK
	if _ss != null:
		_ss.stufe = _stufe
		_ss.weg()
	Ton.spiele(spiel, "ui-klick-neu", 0.0, 0.0, "ui-klick")


func _challenge_los() -> void:
	_challenge = Werte.UEBUNG_CHALLENGE_SEK
	_punkte = 0
	if _ss != null:
		_ss.stufe = _stufe
		_ss.weg(true)   # frisch los: gleich die ersten Figuren
	Ton.spiele(spiel, "stand-serie", 0.0, 0.0, "ui-klick-neu")


func _challenge_ende() -> void:
	_challenge = 0.0
	_ergebnis = _punkte
	Ton.spiele(spiel, "stand-ende", 0.0, 0.0, "ui-klick")
	var rekord := int(Profil.einstellung(_rekord_name(_stufe), 0))
	if _punkte > rekord:
		Profil.setze_einstellung(_rekord_name(_stufe), _punkte)
		spiel.melde(tr("Neuer Rekord: %d Punkte!") % _punkte, 4.0)
	else:
		spiel.melde(tr("Challenge vorbei: %d Punkte (Rekord %d).") % [_punkte, rekord], 4.0)


## Nimmt eine Pulttaste [F] statt des Lichtterminals? (brakk_ringe.gd) Es gilt, was man anschaut, bei Gleichstand das
## Nähere – nie beides.
func pult_vor_terminal() -> bool:
	return _ue != null and _ue.f_ziel() != []


## [F] bzw. Kontextknopf: die angeschaute Pulttaste drücken. false = keine Taste im Blick.
func pult_f() -> bool:
	return _ue != null and _ue.druecken()


func _feld3(z: Vector2i) -> Vector2:
	return Vector2(float(z.x) + 0.5, float(z.y) + 0.5)
