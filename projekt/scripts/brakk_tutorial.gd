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
var _stand_rest := 0.0
var _stand: Array[Vector2i] = []        # feste Plätze des Schießstands (nach der ersten Aufstellung)
var _btn_ablehnen: Button
var _abdunkeln: ColorRect
var _platz := Karte.KEINE               # Start des Parkours; Wall A liegt 3 Felder links, Wall B 6
var _wall_a: Array[Vector2i] = []
var _wall_b: Array[Vector2i] = []
var _ziele: Array = []                  # aufgestellte Zielscheiben (Gegner, die in der Bauphase stillstehen)
var _hangar: BrakkHangar                # Halle in der Ego-/Schultersicht (brakk_hangar.gd)
var _stand_schild: Label3D              # Schild über dem Schießstand: Rekord bzw. Zeit und Punkte der Challenge
var _start_feld := Karte.KEINE          # Leuchtfeld: wer es betritt, startet die Schießstand-Challenge
var _challenge := 0.0                   # Restzeit der Challenge (0 = keine)
var _punkte := 0
var _start_frei := false                # erst vom Feld gehen, dann zählt das nächste Betreten
var _satz_zeit := 0.0                   # seit dem Aufstellen der Scheiben (Zeit für „alle getroffen“)
const REKORD := "brakk_schiessstand_rekord"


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
	_baue_parkour()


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
			_setze_text(tr("Übungsgelände, Brakk. Tob dich aus und probier alles aus – hier geht nichts schief. Mit [Enter] kommt eine Probewelle. Fragen? Das Lichtterminal an der Basis erklärt dir alles: [F].") if ego.touch == null
				else tr("Übungsgelände, Brakk. Tob dich aus und probier alles aus – hier geht nichts schief. Fragen? Das Lichtterminal an der Basis erklärt dir alles."))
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
	elif not _ziele.is_empty():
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
	b.max_leben = f.basis_leben + BrakkFortschritt.LEBEN_JE_STUFE * float(f.stufe - 1)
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


## Platz für den Parkour suchen und bauen: zwei Mauerstücke (je 3 Felder quer), dazwischen 2 Felder Lücke.
## Anlauf = 3 Felder rechts von Wall A. Gesucht wird nah bei Brakk, wo das ganze Rechteck frei ist.
func _baue_parkour() -> void:
	var k: Karte = spiel.karte
	var b := _brakk_zelle()
	var beste := INF
	for dy in range(-6, 7):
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


## Schießstand (2.12.): In der Bauphase stehen immer Scheiben bereit; abgeräumte kommen nach STAND_NEU Sekunden auf
## denselben Feldern wieder. Aufgestellt wird er das erste Mal nach der Landung, vor Brakk.
func _schiessstand(echt: float) -> void:
	if spiel.phase != BAU or funk == "":
		return
	if _ziele_uebrig() > 0:
		_stand_rest = Werte.UEBUNG_CHALLENGE_NEU if _challenge > 0.0 else STAND_NEU
		return
	_stand_rest -= echt
	if _stand_rest > 0.0:
		return
	_ziele_weg()
	if _stand.is_empty():
		_stand = _stand_plaetze(STAND.size())
		_start_feld = _challenge_feld()
	for i in _stand.size():
		if _ziel_platz(_stand[i]):
			_stelle_ziel(STAND[i], _stand[i])
	_ziele_anfang = _ziele.size()
	_satz_zeit = 0.0
	_stand_rest = STAND_NEU


## Plätze für `n` Zielscheiben vor Brakk – in Blickrichtung, etwa ZIEL_ABSTAND Felder weit, mit freier Sicht.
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


func _stelle_ziel(typ: String, z: Vector2i) -> void:
	var g := Gegner.new()
	spiel.figuren.add_child(g)
	g.start(spiel, spiel.karte, typ, 1.0, z, 0)
	spiel.gegner.append(g)
	_ziele.append(g)
	_scheibe_an(g, typ == "schild")


# ------------------------------------------------------------------ Zielscheiben (Bild wie ein Schießstand)
## Statt Myriaden stehen runde Zielscheiben auf einem Ständer da. 2.12. (Block Q,
## Paul): im Stil des Technoclans – Metallrahmen mit violetten Klammern, darin Holo-Ringe und ein glühender Kern. Der Gegner bleibt als Trefferziel (unsichtbar; die HD-Ansicht spiegelt nur sichtbare Figuren),
## Trefferhöhe und -radius kommen über seine Metadaten (ego_modus.gd _ziel_mitte/_ziel_radius). Treffer lassen die
## Scheibe aufblitzen, eine gefallene klappt weg; die Meldung zählt mit („Treffer 2 / 3“).
const SCHEIBE_PIXEL := 0.022 * 2.0 / 3.0   # Felder je Bildpunkt (Scheibe 46 Bildpunkte ≈ 0,7 Felder)
const SCHEIBE_B := 48
const SCHEIBE_H := 69
const SCHEIBE_MITTE_Y := 23             # Scheibenmitte im Bild (von oben)
const SCHEIBE_R := 22.5
static var _scheibe_tex: Texture2D = null
var _scheiben: Dictionary = {}          # Gegner -> [Sprite3D, Leben vorher, Blitz-Rest, Größe]
var _ziele_anfang := 0


static func _scheiben_bild() -> Texture2D:
	if _scheibe_tex != null:
		return _scheibe_tex
	var img := Image.create(SCHEIBE_B, SCHEIBE_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Farben aus palette.png (STIL.md): Neutral, Technoclan Violett und Akzent
	var rand := Color("150520")
	var metall := [Color("8a949f"), Color("6f8491"), Color("4e6571"), Color("333e48")]   # oben hell, unten dunkel
	var m := Vector2(SCHEIBE_B / 2.0, SCHEIBE_MITTE_Y)
	# Ständer: Rohr mit Gelenk, breiter Fuß mit Leuchtstreifen
	for y in range(SCHEIBE_MITTE_Y + 20, SCHEIBE_H):
		var halb := 3
		if y < SCHEIBE_MITTE_Y + 27:
			halb = 5      # Gelenk unter der Scheibe
		elif y >= SCHEIBE_H - 7:
			halb = 9 + (y - (SCHEIBE_H - 7))
		for x in range(24 - halb, 24 + halb):
			var kante := x == 24 - halb or x == 23 + halb or y == SCHEIBE_H - 1 or y == SCHEIBE_H - 7 and absi(x * 2 - 47) > 6
			var c: Color = metall[clampi((x - (24 - halb)) * 4 / (2 * halb), 0, 3)]
			if halb == 5:
				c = Color("856391") if x < 24 else Color("644170")
			elif y == SCHEIBE_H - 4:
				c = Color("70d0da")
			img.set_pixel(x, y, rand if kante else c)
	for y in SCHEIBE_H:
		for x in SCHEIBE_B:
			var p := Vector2(x + 0.5, y + 0.5) - m
			var d := p.length()
			if d > SCHEIBE_R:
				continue
			var c := rand
			if d <= SCHEIBE_R - 1.0 and d > 18.0:   # Rahmen, an den Schrägen violette Klammern
				c = metall[clampi(int((p.y + 22.0) / 11.0), 0, 3)]
				var schraeg := absf(absf(fposmod(p.angle(), PI / 2.0)) - PI / 4.0)
				if schraeg < 0.24:
					c = Color("b08fb0") if p.y < 0.0 else Color("644170")
				elif schraeg < 0.3:
					c = rand
			elif d <= 17.0:   # Holo-Fläche mit Ringen
				c = Color("28153e") if y % 3 != 0 else Color("170720")
				if d > 14.0 and d <= 16.0:
					c = Color("b08fb0")
				elif d > 8.5 and d <= 10.5:
					c = Color("70d0da")
				elif minf(absf(p.x), absf(p.y)) < 1.0 and d > 10.5:
					c = Color("74b3bb")   # Fadenkreuz-Striche
				elif d <= 2.5:
					c = Color("eed7d1")
				elif d <= 5.0:
					c = Color("e8945a")   # Kern: hierhin zielen
				elif d <= 6.0:
					c = Color("c87743")
			img.set_pixel(x, y, c)
	_scheibe_tex = ImageTexture.create_from_image(img)
	return _scheibe_tex


func _scheibe_an(g: Gegner, gross: bool) -> void:
	var groesse := 1.4 if gross else 1.0
	g.visible = false   # nur noch Trefferziel – zu sehen ist die Scheibe
	g.set_meta("treffer_hoehe", (SCHEIBE_H - SCHEIBE_MITTE_Y) * SCHEIBE_PIXEL * groesse)
	g.set_meta("treffer_radius", SCHEIBE_R * SCHEIBE_PIXEL * groesse)
	if spiel.hd == null:
		return
	var s := Sprite3D.new()
	s.texture = _scheiben_bild()
	s.pixel_size = SCHEIBE_PIXEL * groesse
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y   # dreht sich zu Brakk, bleibt aber aufrecht
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = true
	(spiel.hd as Node).add_child(s)
	_scheiben[g] = [s, g.leben, 0.0, groesse]
	_scheibe_stellen(g)


func _scheibe_stellen(g: Gegner) -> void:
	var e: Array = _scheiben[g]
	var s: Sprite3D = e[0]
	var p := g.position
	s.position = Vector3(p.x / Werte.ZELLE, SCHEIBE_H * 0.5 * SCHEIBE_PIXEL * float(e[3]), (p.y - Werte.KARTE_OBEN) / Werte.ZELLE)


## Je Bild: Aufblitzen bei Treffer, Wegklappen gefallener Scheiben, Zähler.
func _scheiben_weiter(echt: float) -> void:
	for g: Variant in _scheiben.keys():
		var e: Array = _scheiben[g]
		var s: Sprite3D = e[0]
		var weg: bool = not is_instance_valid(g) or not spiel.gegner.has(g)
		if weg:
			if float(e[2]) > -1.0:
				e[2] = -1.0   # klappt nach hinten weg
				var getroffen := _ziele_anfang - _ziele_uebrig()
				if _challenge > 0.0:
					_punkte += 2 if float(e[3]) > 1.0 else 1   # Schildträger-Scheibe (groß) zählt doppelt
				elif _ziele_anfang > 1 and getroffen == _ziele_anfang:
					spiel.melde(tr("Alle %d getroffen in %.1f s.") % [_ziele_anfang, _satz_zeit], 2.5)
				elif _ziele_anfang > 1 and getroffen > 0:
					spiel.melde(tr("Treffer! %d / %d") % [getroffen, _ziele_anfang], 1.5)
			s.rotation.x = move_toward(s.rotation.x, -PI / 2.0, echt * 8.0)
			s.modulate.a = move_toward(s.modulate.a, 0.0, echt * 2.5)
			if s.modulate.a <= 0.0:
				s.queue_free()
				_scheiben.erase(g)
			continue
		var gg := g as Gegner
		if gg.leben < float(e[1]):
			e[2] = 0.12   # getroffen: kurz hell
		e[1] = gg.leben
		e[2] = maxf(0.0, float(e[2]) - echt)
		s.modulate = Color(2.2, 2.2, 2.2) if float(e[2]) > 0.0 else Color.WHITE
		_scheibe_stellen(gg)


func _scheiben_weg() -> void:
	for e: Array in _scheiben.values():
		if is_instance_valid(e[0]):
			(e[0] as Node).queue_free()
	_scheiben.clear()


func _ziel_platz(z: Vector2i) -> bool:
	var k: Karte = spiel.karte
	return z.x >= Werte.ZONE_SPALTEN and k.in_karte(z) and k.ist_frei(z) and k.ist_begehbar(z) and not k.ist_basis(z) \
		and not k.checkpoints.has(z) and z != _brakk_zelle()


## Keine Mauer und kein Gebäude zwischen Brakk und dem Feld `nach` – von Brakks echter Position aus, in kleinen
## Schritten abgetastet, mit einem Rand von 0,3 Feldern zu beiden Seiten (die Scheibe ist kein Punkt).
func _sicht_frei(_von: Vector2i, nach: Vector2i) -> bool:
	var k: Karte = spiel.karte
	var a: Vector2 = spiel.kommandant.position
	var b: Vector2 = k.mitte(nach)
	var quer := (b - a).orthogonal().normalized() * 0.3 * Werte.ZELLE
	var eigene := _brakk_zelle()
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
	for g: Variant in _ziele:
		if _scheiben.has(g):
			(_scheiben[g] as Array)[2] = -1.0   # klappt weg, ohne als Treffer zu zählen
		if is_instance_valid(g) and spiel.gegner.has(g):
			spiel.gegner_entfernt(g as Gegner)
	_ziele.clear()


func _ziele_uebrig() -> int:
	var n := 0
	for g: Variant in _ziele:
		if is_instance_valid(g) and spiel.gegner.has(g):
			n += 1
	return n


# ------------------------------------------------------------------ Hangar und Schießstand-Challenge

## Halle nur in der Ego-/Schultersicht (Draufsicht: Decke wäre im Bild). Schilder an Parkour und Schießstand,
## Leuchtfeld für die Challenge: drauftreten startet WERTE.UEBUNG_CHALLENGE_SEK Sekunden, Scheiben kommen sofort wieder,
## große zählen doppelt; der beste Wert bleibt im Profil (REKORD).
func _hangar_weiter(echt: float) -> void:
	var ego: EgoModus = spiel.ego
	if _hangar == null and ego != null and spiel.hd != null and not ego.landet():
		_hangar = BrakkHangar.new()
		(spiel.hd as Node).add_child(_hangar)
		_hangar.einrichten(spiel)
		if _platz != Karte.KEINE:
			_hangar.schild(tr("PARKOUR"), _feld3(_platz + Vector2i(-4, 0)), 2.4)
	if _hangar == null:
		return
	_hangar.visible = ego != null
	_satz_zeit += echt
	if _stand_schild == null and _start_feld != Karte.KEINE:
		var m := Vector2.ZERO
		for z: Vector2i in _stand:
			m += _feld3(z)
		_stand_schild = _hangar.schild("", m / float(_stand.size()), 2.6)
		_hangar.feld_marke(_feld3(_start_feld), BrakkHangar.LICHT)
		_hangar.schild(tr("Aufs Feld: 30-s-Challenge"), _feld3(_start_feld), 1.0).font_size = 24
	if _stand_schild == null:
		return
	var auf_feld: bool = spiel.kommandant != null and _brakk_zelle() == _start_feld
	if _challenge > 0.0:
		_challenge -= echt
		if spiel.phase != BAU:
			_challenge = 0.0   # Probewelle gestartet: abgebrochen
		elif _challenge <= 0.0:
			_challenge_ende()
	elif auf_feld and _start_frei and spiel.phase == BAU:
		_challenge = Werte.UEBUNG_CHALLENGE_SEK
		_punkte = 0
		_stand_rest = 0.0
		Ton.spiele(spiel, "ui-klick-neu", 0.0, 0.0, "ui-klick")
		spiel.melde(tr("Challenge läuft: %d Sekunden!") % int(Werte.UEBUNG_CHALLENGE_SEK), 2.0)
	_start_frei = not auf_feld and _challenge <= 0.0
	_stand_schild.text = tr("%d s · %d Punkte") % [ceili(_challenge), _punkte] if _challenge > 0.0 \
		else tr("SCHIESSSTAND") + "\n" + tr("Rekord: %d") % int(Profil.einstellung(REKORD, 0))


func _challenge_ende() -> void:
	_challenge = 0.0
	var rekord := int(Profil.einstellung(REKORD, 0))
	if _punkte > rekord:
		Profil.setze_einstellung(REKORD, _punkte)
		spiel.melde(tr("Neuer Rekord: %d Punkte!") % _punkte, 4.0)
	else:
		spiel.melde(tr("Challenge vorbei: %d Punkte (Rekord %d).") % [_punkte, rekord], 4.0)


## Leuchtfeld zwei Felder von Brakks Start in Richtung Schießstand – nicht auf dem Start selbst (dort steht das Terminal,
## jeder Gang zurück würde die Challenge auslösen).
func _challenge_feld() -> Vector2i:
	var b := _brakk_zelle()
	if _stand.is_empty():
		return Karte.KEINE
	var m := Vector2.ZERO
	for z: Vector2i in _stand:
		m += Vector2(z)
	var r := (m / float(_stand.size()) - Vector2(b)).normalized()
	for d: float in [2.0, 3.0, 1.0]:
		var z := b + Vector2i((r * d).round())
		if z != b and spiel.karte.in_karte(z) and spiel.karte.ist_begehbar(z) and not _stand.has(z):
			return z
	return Karte.KEINE


func _feld3(z: Vector2i) -> Vector2:
	return Vector2(float(z.x) + 0.5, float(z.y) + 0.5)
