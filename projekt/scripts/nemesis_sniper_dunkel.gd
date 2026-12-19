class_name NemesisSniperDunkel
extends RefCounted
## Phase 2 des Scharfschützen-Bosses: „Jagd im Dunkeln“. Das Licht wird gedämpft, im Wechsel ist er
## BOSS_SNIPER_DUNKEL_SEK unsichtbar und BOSS_SNIPER_HELL_SEK sichtbar. Im Dunkeln fehlen Figur, Umriss, Lebensbalken
## und Namensschild (alles hängt an der Sichtbarkeit der Figur); seine KI sieht unverändert.
## Sichtbar wird er trotzdem: während jedes Angriffs (Ausholen = Mündungsglühen bis zum Schuss), BOSS_SNIPER_NACHGLUEHEN s
## danach und je Treffer von Brakk BOSS_SNIPER_TREFFER_SEK s (stapelbar bis BOSS_SNIPER_TREFFER_MAX, nur als Umriss).
## Im Dunkeln kein Laservisier (kann_laser()). Übergänge blenden in BOSS_SNIPER_BLENDE s, mit Ton.
##
## Pirsch (Werte.SNIPER_TARNUNG_AN): im Dunkeln läuft statt der Abfolge ein fester Zyklus, sobald die Zielmarkierung steht:
##   abtauchen  Flimmern und Klang, SNIPER_PIRSCH_ABTAUCHEN s – dabei nie ein Angriff
##   umsetzen   unsichtbar in einem Bogen um Brakk zur neuen Schussposition (_position), nur die Schritte sind zu hören
##   angriff    Linsenblitz an der neuen Stelle, dann ein Angriff aus PIRSCH_FOLGE mit verkürzter Ansage
##              (SNIPER_PIRSCH_ANSAGE_MAL, der Linsenblitz steht aber mindestens SNIPER_PIRSCH_BLITZ_MIN s); das
##              Mündungsfeuer verrät ihn SNIPER_PIRSCH_SICHT s lang, danach taucht er sofort wieder ab.
## Fair bleibt es so: hinter Brakks Rücken kommt ein Extra-Klang und mehr Ansage dazu; ein Sturm rennt immer sichtbar an;
## die Vergeltung (Lichtsäule) liegt zwischen zwei Zyklen und zeigt ihn. Nur beim Umsetzen ist er ganz fort: kein Bild, kein
## Rangsymbol, kein Schild und kein Ziel (Meta „weg“) – ein Treffer würde ihn sonst über Umriss und Schadenszahl verraten.
## Die Hälfte wechselt erst, wenn der laufende Zyklus zu Ende ist.

const UMRISS := Color(0.75, 0.55, 1.0, 0.6)
const FLIMMERN := Color("b08fb0")
const PIRSCH_FOLGE: Array[String] = ["salve", "sturm", "salve", "reihe"]   # feste Reihenfolge der Auftauch-Angriffe
const SCHRITT_TAKT := 0.3      # Sekunden zwischen zwei hörbaren Schritten beim Umsetzen

var boss: NemesisBossScharf
var an := false
var dunkel := false            # gerade die unsichtbare Hälfte des Wechsels
var _takt := 0.0               # Sekunden in der laufenden Hälfte
var _nach := 0.0               # Nachglühen nach einem Angriff
var _treffer := 0.0            # Sichtbarkeit durch Treffer (Umriss)
var _leben := -1.0
var _licht := 1.0              # aktuelle Helligkeit (1 = normal)
var _sicht := 1.0              # 0 = unsichtbar, 1 = sichtbar (geblendet)
var protokoll: Array = []      # Prüfung: je {"was", "bei"} (Pirsch: "abtauchen", "umsetzen", "blitz", "schuss")
var phase := ""                # Pirsch: "", "abtauchen", "umsetzen", "angriff"
var im_ruecken := false        # Pirsch: die neue Position liegt hinter Brakk (mehr Ansage)
var _phase_t := 0.0
var _folge_i := 0
var _von := Vector2.ZERO       # Umsetzen: Start, Bogenpunkt, Ziel …
var _bogen := Vector2.ZERO
var _nach_ort := Vector2.ZERO
var _umsetz_sek := 2.0         # … und Dauer
var _oben := false             # … das Ziel ist eine Krone
var _blitz := -1.0             # Tarnung: Sekunden seit Beginn des Linsenblitzes (-1 = keiner)
var _blitz_takt := 0.0
var _linse: Sprite3D = null    # der Stern des Linsenblitzes
var _gefeuert := false         # Tarnung: der laufende Angriff hat schon geschossen
var _schritt := 0.0            # Pirsch: Takt der hörbaren Schritte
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
	_uhr += dt
	if not _markierung_offen():
		_takt += dt   # die Hälften zählen erst, wenn die Stellungen stehen
	if _takt >= (Werte.BOSS_SNIPER_DUNKEL_SEK if dunkel else Werte.BOSS_SNIPER_HELL_SEK) and phase == "":
		_takt = 0.0
		dunkel = not dunkel
		Ton.spiele(boss.spiel, "boss_telegraph")
		protokoll.append({"was": "dunkel" if dunkel else "hell", "bei": boss.o24.zeit})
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
	var voll := not dunkel or (greift and not (tarnt() and phase == "angriff")) or _nach > 0.0
	var soll := 1.0 if voll else (UMRISS.a if _treffer > 0.0 else 0.0)
	var schritt := dt / maxf(0.01, Werte.BOSS_SNIPER_BLENDE)
	_sicht = move_toward(_sicht, soll, schritt)
	if phase == "abtauchen":   # Flimmern: er blitzt zwischen da und weg, bis er fort ist
		_sicht = (1.0 - _phase_t / maxf(0.01, Werte.SNIPER_PIRSCH_ABTAUCHEN)) * (1.0 if int(_phase_t * 24.0) % 2 == 0 else 0.35)
	if phase == "umsetzen":   # ganz fort, auch wenn eben noch Treffer oder Nachglühen ihn gezeigt haben
		_treffer = 0.0
		_sicht = 0.0
		voll = false
	_licht = move_toward(_licht, Werte.BOSS_SNIPER_LICHT if dunkel else 1.0, schritt)
	_anwenden(e, voll)


## Tarnung an: im Dunkeln (und eingeschaltet).
func tarnt() -> bool:
	return an and dunkel and Werte.SNIPER_TARNUNG_AN


func _tarnung_weiter(dt: float, e: Einheit, greift: bool) -> void:
	_nach = maxf(0.0, _nach - dt)
	_pirsch_weiter(dt, e)
	greift = greift or not boss.h.angriff.is_empty() and str(boss.h.angriff.get("teil", "")) != "fenster"
	if phase != "angriff" or not greift:
		_gefeuert = false
		_blitz = -1.0
		_linse_aus()
		return
	if str(boss.h.angriff.get("art", "")) == "sturm":
		_nach = maxf(_nach, 0.3)   # ein Sturm ist nie getarnt: er rennt sichtbar auf Brakk zu
	if not _gefeuert:
		if _blitz < 0.0:
			_blitz = 0.0
			protokoll.append({"was": "blitz", "bei": boss.o24.zeit, "uhr": _uhr})
			Ton.am_ort(boss.spiel, "laser", e.position)
		_blitz += dt
		_linsenblitz(e, dt)


# ------------------------------------------------------------------ Pirsch

## Er ist gerade weg (taucht ab oder setzt um): kein Angriff, keine eigene Bewegung (NemesisBossScharf.steht).
func weg() -> bool:
	return phase == "abtauchen" or phase == "umsetzen"


## Faktor auf seine Ansagen (nur für den Auftauch-Angriff).
func ansage_mal() -> float:
	return Werte.SNIPER_PIRSCH_ANSAGE_MAL if phase == "angriff" else 1.0


## Ansage nach dem Vorlauf: verkürzt, aber der Linsenblitz (läuft ab dem Vorlauf) steht mindestens SNIPER_PIRSCH_BLITZ_MIN s.
func ansage(normal: float) -> float:
	if phase != "angriff":
		return normal
	var mindestens := Werte.SNIPER_PIRSCH_BLITZ_MIN - Werte.BOSS_ANSAGE_VORLAUF * ansage_mal()
	return maxf(normal * ansage_mal(), mindestens) + (Werte.SNIPER_PIRSCH_RUECKEN_PLUS if im_ruecken else 0.0)


func salve_wellen() -> int:
	return Werte.SNIPER_PIRSCH_WELLEN if phase == "angriff" else Werte.BOSS_SNIPER_SALVE_WELLEN


func _markierung_offen() -> bool:
	return boss._marke_offen and not boss.marke_gesetzt


func _pirsch_weiter(dt: float, e: Einheit) -> void:
	var h := boss.h
	_phase_t += dt
	if phase == "angriff" and h.angriff.is_empty():
		phase = ""
	match phase:
		"":
			if _takt >= Werte.BOSS_SNIPER_DUNKEL_SEK:
				return   # die Dunkelhälfte ist um: kein neuer Zyklus, weiter() schaltet auf hell
			if h.angriff.is_empty() and h._aktion.is_empty() and not _markierung_offen():
				_abtauchen(e)
		"abtauchen":
			_flimmern(e)
			if _phase_t >= Werte.SNIPER_PIRSCH_ABTAUCHEN:
				_umsetzen(e)
		"umsetzen":
			var a := clampf(_phase_t / _umsetz_sek, 0.0, 1.0)
			e.position = _von.lerp(_bogen, a).lerp(_bogen.lerp(_nach_ort, a), a)
			_schritt -= dt
			if _schritt <= 0.0:
				_schritt = SCHRITT_TAKT
				Ton.am_ort(boss.spiel, "hit-thud", e.position)
			if a >= 1.0:
				_auftauchen(e)


func _abtauchen(e: Einheit) -> void:
	phase = "abtauchen"
	_phase_t = 0.0
	_nach = 0.0
	boss.h._druck_aus()
	boss.h._weg.clear()
	Ton.am_ort(boss.spiel, "tarnen", e.position, "beamen")
	NemesisFx.spiele(boss.spiel, "tarnen", e.position, boss.h.boden_h(e.position), 1.0, false, FLIMMERN.lightened(0.4))
	protokoll.append({"was": "abtauchen", "bei": boss.o24.zeit, "uhr": _uhr, "ort": e.position})


## Tarn-Effekt: schmale Lichtstreifen zerren an seiner Silhouette.
func _flimmern(e: Einheit) -> void:
	var bg: BrakkGeschosse = boss.spiel.get("brakk_geschosse")
	if bg == null:
		return
	var p := e.position + Vector2(randf_range(-0.4, 0.4) * Werte.ZELLE, 0.0)
	var fuss := bg._zu3d(p, boss.h.boden_h(e.position) + randf_range(0.0, 0.9))
	bg._balken(fuss, fuss + Vector3(randf_range(0.15, 0.4) * (1.0 if randf() < 0.5 else -1.0), 0.0, 0.0), FLIMMERN.lerp(Color.WHITE, randf() * 0.6), 0.03, NemesisHerausforderer._bg(0.12))


func _umsetzen(e: Einheit) -> void:
	var h := boss.h
	var k: Kommandant = boss.spiel.kommandant
	phase = "umsetzen"
	_phase_t = 0.0
	_schritt = 0.1
	_von = e.position
	var art := PIRSCH_FOLGE[_folge_i % PIRSCH_FOLGE.size()]
	var ziel := _position(e.position, k, art)
	_nach_ort = ziel["p"]
	_oben = bool(ziel["oben"])
	im_ruecken = bool(ziel["ruecken"])
	var weit := _von.distance_to(_nach_ort) / Werte.ZELLE
	_umsetz_sek = clampf(weit / 5.0, Werte.SNIPER_PIRSCH_UMSETZEN_MIN, Werte.SNIPER_PIRSCH_UMSETZEN_MAX)
	# im Bogen um Brakk herum, nicht durch ihn hindurch
	var mitte := (_von + _nach_ort) * 0.5
	var ab := mitte - k.position
	var quer := (_nach_ort - _von).orthogonal().normalized()
	if ab.length() < 4.0 * Werte.ZELLE:
		mitte = k.position + (ab.normalized() if ab.length() > 0.5 * Werte.ZELLE else quer) * 6.0 * Werte.ZELLE
	_bogen = mitte
	if h.kampfplatz.aktiv():
		var rand := Vector2.ONE * 1.2 * Werte.ZELLE
		_bogen = mitte.clamp(h.kampfplatz.rechteck.position + rand, h.kampfplatz.rechteck.end - rand)
	e.zustand = Einheit.Zustand.BODEN
	h._wall_rest = 0.0
	protokoll.append({"was": "umsetzen", "bei": boss.o24.zeit, "uhr": _uhr, "von": _von, "nach": _nach_ort, "oben": _oben, "ruecken": im_ruecken,
		"abstand": _nach_ort.distance_to(k.position) / Werte.ZELLE})


## Er ist da: Linsenblitz und der nächste Angriff der Folge.
func _auftauchen(e: Einheit) -> void:
	var h := boss.h
	var k: Kommandant = boss.spiel.kommandant
	phase = "angriff"
	_phase_t = 0.0
	e.position = _nach_ort
	if _oben:
		e.zustand = Einheit.Zustand.AUF_POSTEN
		h._wall_rest = Werte.HERAUSFORDERER_WALL_SEK.x   # im Hellen springt er danach wieder herunter
		h._krone_angriffe = 0
		h._krone_warte = 0.0
	if im_ruecken:
		Ton.am_ort(boss.spiel, "boss_telegraph", e.position, "alert")
	var art := PIRSCH_FOLGE[_folge_i % PIRSCH_FOLGE.size()]
	_folge_i += 1
	if not boss.kann(art, e.position.distance_to(k.position) / Werte.ZELLE) or (boss.boden_sek(art) >= 0.0 and not h.boden_frei(["boss"])):
		art = "salve"
	h.schritt_jetzt = {"art": art, "fenster": Werte.SNIPER_PIRSCH_SICHT, "bewegung": 0.0}
	h._wartend = ""
	h.beginne_angriff(art)


## Schussposition: alle Felder und Kronen des Platzes bewertet. Pflicht: Sicht auf Brakk, mindestens SNIPER_PIRSCH_ABSTAND
## Felder vom alten Ort und von Brakk. Wertung: Überraschung (Flanke vor Rücken vor Blickfeld), Krone (nur für die Salve),
## Deckung (Wall daneben), passender Abstand zum Angriff. Findet sich nichts, zählt der weiteste Ort.
func _position(alt: Vector2, k: Kommandant, art: String) -> Dictionary:
	var h := boss.h
	var karte: Karte = boss.o24.karte
	var ego: EgoModus = boss.spiel.ego
	var blick := Vector2(-sin(ego.gier), -cos(ego.gier)) if ego != null else Vector2.RIGHT
	var wunsch := Werte.SNIPER_PIRSCH_ABSTAND + 0.5 if art == "sturm" else 8.0
	var halb := BrakkKampfplatz._halb()
	var beste := {"p": alt, "oben": false, "ruecken": false}
	var wert := -INF
	for y in range(-halb.y, halb.y):
		for x in range(-halb.x, halb.x):
			var z := h.kampfplatz.mitte + Vector2i(x, y)
			var oben := h.kampfplatz.ist_krone(z) and not karte.ausbau.has(z)
			if oben and art != "salve" or not oben and not (h.kampfplatz.im_innern(z) and h._begehbar(z)):
				continue
			var p := karte.mitte(z)
			var d_alt := p.distance_to(alt) / Werte.ZELLE
			var d_brakk := p.distance_to(k.position) / Werte.ZELLE
			var w := randf() * 1.5 - absf(d_brakk - wunsch) * 0.6
			if d_alt < Werte.SNIPER_PIRSCH_ABSTAND or d_brakk < Werte.SNIPER_PIRSCH_ABSTAND:
				w -= 50.0 + 5.0 * (maxf(0.0, Werte.SNIPER_PIRSCH_ABSTAND - d_alt) + maxf(0.0, Werte.SNIPER_PIRSCH_ABSTAND - d_brakk))
			if w < wert - 8.0:
				continue   # auch mit allen Zuschlägen schlechter: die Sichtprüfung sparen
			if not (karte.sicht_von_wall(z, p, k.position) if oben else karte.sicht_frei(p, k.position)):
				continue
			var winkel := absf(blick.angle_to(p - k.position))
			var ruecken := winkel > deg_to_rad(130.0)
			if winkel > deg_to_rad(50.0):
				w += 2.0 if ruecken else 3.5
			if oben:
				w += 2.0
			elif [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(r: Vector2i) -> bool: return karte.inhalt(z + r) == Karte.WALL):
				w += 0.8
			if w > wert:
				wert = w
				beste = {"p": p, "oben": oben, "ruecken": ruecken}
	return beste


## Ein Angriff feuert (NemesisBossScharf.feuer): im Dunkeln verrät ihn das Mündungsfeuer.
func geschossen() -> void:
	if not tarnt() or phase != "angriff" or _gefeuert:
		return
	_gefeuert = true
	_linse_aus()
	protokoll.append({"was": "schuss", "bei": boss.o24.zeit, "uhr": _uhr, "blitz": _blitz, "art": str(boss.h.angriff.get("art", "")), "ort": _einheit().position})
	_nach = Werte.SNIPER_PIRSCH_SICHT


## Linsenblitz: ein flackernder Stern an seiner Mündung und ein dünner Laser auf Brakk – beides steht bis zum Schuss.
func _linsenblitz(e: Einheit, dt: float) -> void:
	var k: Kommandant = boss.spiel.kommandant
	var bg: BrakkGeschosse = boss.spiel.get("brakk_geschosse")
	if k == null or bg == null:
		return
	var h := boss.h
	var ort := h._muendung((k.position - e.position).normalized())
	var von := bg._zu3d(ort, h._hoehe_er() + 0.4)
	if _linse == null or not is_instance_valid(_linse):
		_linse = NemesisFx.spiele(boss.spiel, "linse", ort, h._hoehe_er() + 0.4, 1.0, true)
	if _linse != null:
		_linse.position = von
		var kam: Camera3D = boss.spiel.hd.kamera
		if kam != null:   # aus der Ferne nicht kleiner als ein deutlicher Punkt
			_linse.pixel_size = NemesisFx.PIXEL * maxf(1.0, kam.global_position.distance_to(von) / 6.0)
	_blitz_takt -= dt
	if _blitz_takt > 0.0:
		return
	_blitz_takt = 0.1
	bg._balken(von, bg._zu3d(k.position, h.ziel_h()), Color(1.0, 0.25, 0.3, 0.85), 0.025, NemesisHerausforderer._bg(0.12))


func _linse_aus() -> void:
	if _linse != null and is_instance_valid(_linse):
		_linse.queue_free()
	_linse = null


func aus() -> void:
	if not an:
		return
	an = false
	dunkel = false
	phase = ""
	_linse_aus()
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
		var rang := e.get_node_or_null("Rang") as Sprite2D   # das Rangsymbol über ihm ist ein eigenes Bild   (Knotenname; sprache: fest)
		if rang != null:
			rang.visible = s.visible
	var fort := phase == "umsetzen"
	if fort != e.has_meta("weg"):
		if fort:
			e.set_meta("weg", true)
		else:
			e.remove_meta("weg")
		boss.o24._ziele_pflegen()   # sofort, nicht erst im nächsten Takt: kein Ziel mehr bzw. wieder eins
	var hd = boss.spiel.get("hd")
	var env: Environment = hd.get("_umgebung") if hd != null else null
	if env != null:
		env.adjustment_enabled = _licht < 0.999
		env.adjustment_brightness = _licht


func _einheit() -> Einheit:
	var e = boss.h.einheit if boss.h != null else null
	return e as Einheit if e != null and is_instance_valid(e) else null
