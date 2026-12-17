class_name NemesisSniperDunkel
extends RefCounted
## Phase 2 des Scharfschützen-Bosses: „Jagd im Dunkeln“. Das Licht wird gedämpft, im Wechsel ist er
## BOSS_SNIPER_DUNKEL_SEK unsichtbar und BOSS_SNIPER_HELL_SEK sichtbar. Im Dunkeln fehlen Figur, Umriss, Lebensbalken
## und Namensschild (alles hängt an der Sichtbarkeit der Figur); seine KI sieht unverändert.
## Sichtbar wird er trotzdem: während jedes Angriffs (Ausholen = Mündungsglühen bis zum Schuss), BOSS_SNIPER_NACHGLUEHEN s
## danach und je Treffer von Brakk BOSS_SNIPER_TREFFER_SEK s (stapelbar bis BOSS_SNIPER_TREFFER_MAX, nur als Umriss).
## Im Dunkeln kein Laservisier (kann_laser()). Übergänge blenden in BOSS_SNIPER_BLENDE s, mit Ton.
##
## Tarnung (Werte.SNIPER_TARNUNG_AN): im Dunkeln bleibt er auch beim Ausholen unsichtbar und fehlt auf der Minikarte.
## Zu Beginn jeder Dunkelhälfte schleicht er seitlich in eine neue Stellung (Schritte hörbar). Fair bleibt es so:
##  - Linsenblitz: ab dem Ausholen flackert ein dünner roter Laser von seiner Mündung zu Brakk, mindestens
##    SNIPER_TARNUNG_ANSAGE s vor dem Schuss (alle seine Angriffe haben Vorlauf + Ansage ≥ 0,8 s; der Test prüft es).
##  - Das Mündungsfeuer verrät ihn: nach jedem Tarnschuss ist er SNIPER_TARNUNG_SICHT s voll sichtbar; erst danach
##    kann der nächste Tarnschuss angesagt werden (nie zwei Tarnschüsse ohne Sichtfenster).
##  - Getroffen werden kann er immer (Flächen und Zauber treffen den Ort, nicht das Bild).

const UMRISS := Color(0.75, 0.55, 1.0, 0.6)

var boss: NemesisBossScharf
var an := false
var dunkel := false            # gerade die unsichtbare Hälfte des Wechsels
var _takt := 0.0               # Sekunden in der laufenden Hälfte
var _nach := 0.0               # Nachglühen nach einem Angriff
var _treffer := 0.0            # Sichtbarkeit durch Treffer (Umriss)
var _leben := -1.0
var _licht := 1.0              # aktuelle Helligkeit (1 = normal)
var _sicht := 1.0              # 0 = unsichtbar, 1 = sichtbar (geblendet)
var protokoll: Array = []      # Prüfung: je {"was", "bei"} (Tarnung: "blitz", "schuss", "wechsel")
var _blitz := -1.0             # Tarnung: Sekunden seit Beginn des Linsenblitzes (-1 = keiner)
var _blitz_takt := 0.0
var _gefeuert := false         # Tarnung: der laufende Angriff hat schon geschossen
var _schritt := 0.0            # Tarnung: Takt der hörbaren Schritte beim Stellungswechsel
var _uhr := 0.0                # Sekunden seit start() (Protokoll „uhr“)


func _init(p_boss: NemesisBossScharf) -> void:
	boss = p_boss


func start() -> void:
	if an:
		return
	an = true
	dunkel = true
	_takt = 0.0
	_leben = _einheit().leben if _einheit() != null else -1.0
	boss.spiel.melde(boss.tr("„Licht aus. Ich sehe dich trotzdem.“"), 3.5)
	Ton.spiele(boss.spiel, "boss_telegraph")
	protokoll.append({"was": "dunkel", "bei": boss.o24.zeit})


## Das Laservisier nur, solange er sichtbar ist.
func kann_laser() -> bool:
	return not (an and dunkel)


func weiter(dt: float) -> void:
	if not an:
		return
	var e := _einheit()
	if e == null:
		return
	_takt += dt
	_uhr += dt
	if _takt >= (Werte.BOSS_SNIPER_DUNKEL_SEK if dunkel else Werte.BOSS_SNIPER_HELL_SEK):
		_takt = 0.0
		dunkel = not dunkel
		Ton.spiele(boss.spiel, "boss_telegraph")
		protokoll.append({"was": "dunkel" if dunkel else "hell", "bei": boss.o24.zeit})
		if dunkel and tarnt():
			_stellung_wechseln()
	if e.leben < _leben:
		_treffer = minf(_treffer + Werte.BOSS_SNIPER_TREFFER_SEK, Werte.BOSS_SNIPER_TREFFER_MAX)
	_leben = e.leben
	var greift := not boss.h.angriff.is_empty() and str(boss.h.angriff.get("teil", "")) != "fenster"
	if tarnt():
		_tarnung_weiter(dt, e, greift)
	elif greift:
		_nach = Werte.BOSS_SNIPER_NACHGLUEHEN
	else:
		_nach = maxf(0.0, _nach - dt)
	_treffer = maxf(0.0, _treffer - dt)
	var voll := not dunkel or (greift and not tarnt()) or _nach > 0.0
	var soll := 1.0 if voll else (UMRISS.a if _treffer > 0.0 else 0.0)
	var schritt := dt / maxf(0.01, Werte.BOSS_SNIPER_BLENDE)
	_sicht = move_toward(_sicht, soll, schritt)
	_licht = move_toward(_licht, Werte.BOSS_SNIPER_LICHT if dunkel else 1.0, schritt)
	_anwenden(e, voll)


## Tarnung an: im Dunkeln (und eingeschaltet).
func tarnt() -> bool:
	return an and dunkel and Werte.SNIPER_TARNUNG_AN


func _tarnung_weiter(dt: float, e: Einheit, greift: bool) -> void:
	_nach = maxf(0.0, _nach - dt)
	if greift and str(boss.h.angriff.get("art", "")) == "sturm":
		_nach = maxf(_nach, 0.3)   # ein Sturm ist nie getarnt: er rennt sichtbar auf Brakk zu
	if greift and not _gefeuert and _nach <= 0.0:
		if _blitz < 0.0:
			_blitz = 0.0
			protokoll.append({"was": "blitz", "bei": boss.o24.zeit, "uhr": _uhr})
			Ton.am_ort(boss.spiel, "laser", e.position)
		_blitz += dt
		_linsenblitz(e, dt)
	if not greift:
		_gefeuert = false
		_blitz = -1.0
	_schleichen(dt, e)


## Ein Angriff feuert (NemesisBossScharf.feuer): im Dunkeln verrät ihn das Mündungsfeuer.
func geschossen() -> void:
	if not tarnt() or _gefeuert:
		return
	_gefeuert = true
	if _nach <= 0.0:
		protokoll.append({"was": "schuss", "bei": boss.o24.zeit, "uhr": _uhr, "blitz": _blitz})
	_nach = Werte.SNIPER_TARNUNG_SICHT


## Linsenblitz: flackernder dünner Laser von seiner Mündung auf Brakk.
func _linsenblitz(e: Einheit, dt: float) -> void:
	_blitz_takt -= dt
	if _blitz_takt > 0.0:
		return
	_blitz_takt = 0.12
	var k: Kommandant = boss.spiel.kommandant
	var bg: BrakkGeschosse = boss.spiel.get("brakk_geschosse")
	if k == null or bg == null:
		return
	var h := boss.h
	var von := bg._zu3d(h._muendung((k.position - e.position).normalized()), h._hoehe_er() + 0.4)
	bg._balken(von, bg._zu3d(k.position, h.ziel_h()), Color(1.0, 0.25, 0.3, 0.85), 0.025, NemesisHerausforderer._bg(0.08))
	bg._balken(von, von + Vector3(0, 0.001, 0), Color.WHITE, 0.18, NemesisHerausforderer._bg(0.08))   # Glanz der Linse


## Zu Beginn der Dunkelhälfte: seitlich in eine neue Stellung schleichen.
func _stellung_wechseln() -> void:
	var h := boss.h
	if not h._aktion.is_empty() or not h.angriff.is_empty():
		return
	var e := _einheit()
	var ziel := h.seitwaerts("links" if randf() < 0.5 else "rechts", Werte.SNIPER_TARNUNG_WECHSEL_FELDER)
	if e == null or ziel == Vector2.INF:
		return
	h._aktion = {"art": "lauf", "t": 0.0, "sek": Werte.SNIPER_TARNUNG_WECHSEL_SEK, "von": e.position, "nach": ziel}
	h._weg.clear()
	_schritt = 0.0
	protokoll.append({"was": "wechsel", "bei": boss.o24.zeit})


## Beim Schleichen sind die Schritte zu hören.
func _schleichen(dt: float, e: Einheit) -> void:
	if str(boss.h._aktion.get("art", "")) != "lauf":
		return
	_schritt -= dt
	if _schritt <= 0.0:
		_schritt = 0.45
		Ton.am_ort(boss.spiel, "hit-thud", e.position)


func aus() -> void:
	if not an:
		return
	an = false
	dunkel = false
	_sicht = 1.0
	_licht = 1.0
	var e := _einheit()
	if e != null:
		_anwenden(e, true)


func _anwenden(e: Einheit, voll: bool) -> void:
	var s: Figur = e._sprite
	if s != null:
		s.visible = _sicht > 0.02
		e.set_meta("getarnt", not s.visible)   # Minikarte
		s.self_modulate = Color.WHITE if voll and _sicht >= 1.0 else Color(UMRISS if not voll else Color.WHITE, _sicht)
	var hd = boss.spiel.get("hd")
	var env: Environment = hd.get("_umgebung") if hd != null else null
	if env != null:
		env.adjustment_enabled = _licht < 0.999
		env.adjustment_brightness = _licht


func _einheit() -> Einheit:
	var e = boss.h.einheit if boss.h != null else null
	return e as Einheit if e != null and is_instance_valid(e) else null
