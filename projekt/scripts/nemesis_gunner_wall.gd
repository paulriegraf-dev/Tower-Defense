class_name NemesisGunnerWall
extends RefCounted
## Angriffe des Technogunner-Bosses gegen Brakk oben auf dem Wall – dort ist es besser, aber nicht sicher:
##  - „steilfeuer“ Steilfeuer: BOSS_GUNNER_STEIL_ZAHL Granaten im hohen Bogen auf die Krone, die erste auf Brakks Stelle, die
##    nächsten dorthin, wohin er läuft. Kreise auf der Krone zeigen jeden Einschlag; ausweichen: aus dem Kreis gehen oder
##    im Moment des Einschlags springen.
##  - „wallramme“ Wallramme: er stürmt an den Wallfuß unter Brakk, der Wall bebt (Kreis auf der Krone, Staub, „spring!“), dann
##    rammt er: wer dort steht, nimmt Schaden und fliegt vom Wall. Ausweichen: springen oder den Wallabschnitt verlassen.
## Ist Brakk beim Einschlag nicht mehr auf der Krone, trifft beides nicht.

const ROT := Color("ff3b3b")
const STAUB := Color(0.62, 0.52, 0.38)

var boss: NemesisBossGunner
var steil_treffer := 0         # Zählung
var ramm_treffer := 0
var hinweis := 0.0             # HUD „Vom Wall gestoßen!“ noch so lange
var _stoss := {}               # Brakk fliegt gerade vom Wall {"r", "rest", "tempo"}


func _init(p_boss: NemesisBossGunner) -> void:
	boss = p_boss


## Trifft ein Schlag am Ort `p` (Radius in Feldern) Brakk – auf derselben Ebene, nicht im Sprung?
func trifft(p: Vector2, radius: float, sprung: float = Werte.BRAKK_SPRUNG_BODEN) -> bool:
	var k := boss._brakk()
	var ego: EgoModus = boss.spiel.ego
	if k.unverwundbar > 0.0 or boss._brakk_sprung() > sprung:
		return false
	if ego != null and absf(ego._boden() - boss.h.boden_h(p)) > 0.5:
		return false
	return NemesisHoehe.brakk_ort(boss.h).distance_to(p) <= (radius + Werte.BRAKK_RUMPF) * Werte.ZELLE


## Markierung auf der Fläche, auf der der Schlag wirkt.
func kreis(p: Vector2, radius: float, sek: float) -> void:
	var hoch := boss.h.boden_h(p) + 0.05
	boss.bg._ring(boss.bg._zu3d(p, hoch), radius, ROT, boss._bg(sek))
	boss.h._treffbereich(p, radius, sek, hoch)


## Der begehbare Punkt am Wallfuß unter `p`, dem Boss am nächsten (INF = keiner in zwei Feldern).
func wallfuss(p: Vector2) -> Vector2:
	var h := boss.h
	var karte: Karte = boss.o24.karte
	var z := karte.zelle_bei(p)
	var beste := Vector2.INF
	var wert := INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var q := z + Vector2i(dx, dy)
			if not h._begehbar(q):
				continue
			var m := karte.mitte(q)
			var w := m.distance_to(p) * 2.0 + m.distance_to(h.einheit.position) * 0.2
			if w < wert:
				wert = w
				beste = m
	return beste


# ------------------------------------------------------------------ Steilfeuer

func steil_beginnt() -> void:
	var a := boss.h.angriff
	a["teil"] = "typ"
	a["phase"] = "steil"
	a["t"] = 0.0
	a["nr"] = 0
	boss.h.einheit._sprite.angriff(Werte.BOSS_GUNNER_STEIL_ANSAGE + Werte.BOSS_GUNNER_STEIL_TAKT * Werte.BOSS_GUNNER_STEIL_ZAHL)
	boss.bild.ausholen("salve4")
	Ton.am_ort(boss.spiel, "tc-grenade", boss.h.einheit.position)


## Die Granaten gehen nacheinander auf: Kreis (Ansage + Flug), Flug im Bogen, Einschlag.
func steil_weiter(t: float) -> void:
	var h := boss.h
	var a := h.angriff
	var nr := int(a["nr"])
	if nr < Werte.BOSS_GUNNER_STEIL_ZAHL and t >= Werte.BOSS_GUNNER_STEIL_TAKT * nr:
		a["nr"] = nr + 1
		_granate(_steil_ziel(nr), nr)
	var erste := Werte.BOSS_GUNNER_STEIL_ANSAGE
	h.telegraph(t)
	if t >= erste and not bool(a.get("los", false)):
		a["los"] = true
		a["angesagt"] = erste
		h.ansage_treffer()
		boss.bild.abfeuern("salve4")
	if t >= Werte.BOSS_GUNNER_STEIL_TAKT * (Werte.BOSS_GUNNER_STEIL_ZAHL - 1) + erste + Werte.BOSS_GUNNER_STEIL_FLUG:
		h.telegraph_aus()
		h.fenster()


## Die erste auf Brakks Stelle, die nächsten voraus in Laufrichtung (steht er: links und rechts auf der Krone).
func _steil_ziel(nr: int) -> Vector2:
	var h := boss.h
	var da := NemesisHoehe.brakk_ort(h)
	if nr == 0:
		h.angriff["erste"] = da
		return da
	if not boss._brakk().oben:
		return h.angriff["erste"]   # er ist herunter: der Rest geht auf die Krone, die er verlassen hat
	if h.brakk_v.length() > 0.5 * Werte.ZELLE:
		return da + h.brakk_v.limit_length(Werte.BOSS_GUNNER_STEIL_WEIT * Werte.ZELLE)
	var quer := (da - h.einheit.position).normalized().orthogonal() * (1.0 if nr % 2 == 1 else -1.0)
	for r: Vector2 in [quer, -quer]:
		var p := da + r * Werte.BOSS_GUNNER_STEIL_WEIT * Werte.ZELLE
		if h.boden_h(p) > 0.0:
			return p
	return da


func _granate(p: Vector2, nr: int) -> void:
	var h := boss.h
	kreis(p, Werte.BOSS_GUNNER_STEIL_RADIUS, Werte.BOSS_GUNNER_STEIL_ANSAGE + Werte.BOSS_GUNNER_STEIL_FLUG)
	boss._protokoll("steilfeuer_ansage", {"ziel": p, "nr": nr, "oben": h.boden_h(p) > 0.0})
	boss.bg.spaeter(boss._bg(Werte.BOSS_GUNNER_STEIL_ANSAGE), func() -> void:
		if h.zustand != "duell" or not Nemesis.lebt(h.einheit):
			return
		boss.muster.flugbild(h.einheit.position, p, Werte.BOSS_GUNNER_STEIL_FLUG, 2.2)
		boss.bg.aufblitzen(h.einheit.position, ROT, h._hoehe_er() + 0.4, 0.7)
		Ton.am_ort(boss.spiel, "tc-grenade", h.einheit.position)
		boss.bg.spaeter(boss._bg(Werte.BOSS_GUNNER_STEIL_FLUG), _platzt.bind(p)))


func _platzt(p: Vector2) -> void:
	var h := boss.h
	if h.zustand != "duell" or not Nemesis.lebt(h.einheit):
		return
	NemesisFx.spiele(boss.spiel, "explosion", p, h.boden_h(p), 0.55)
	boss.spiel.effekte.flaeche(p, Werte.BOSS_GUNNER_STEIL_RADIUS * Werte.ZELLE, Color("ff9a3d"))
	Ton.am_ort(boss.spiel, "hit-boom", p)
	var ja := trifft(p, Werte.BOSS_GUNNER_STEIL_RADIUS)
	boss._protokoll("steilfeuer", {"ziel": p, "trifft": ja})
	if ja:
		steil_treffer += 1
		h.treffe_als("steilfeuer", h.schaden() * Werte.BOSS_GUNNER_STEIL_ANTEIL, p)


# ------------------------------------------------------------------ Wallramme

func ramme_beginnt() -> void:
	var a := boss.h.angriff
	a["teil"] = "typ"
	a["phase"] = "ramme_lauf"
	a["t"] = 0.0
	boss.bild.ausholen("sturmring")
	boss._protokoll("wallramme_lauf")


func ramme_weiter(dt: float, t: float) -> void:
	var h := boss.h
	var a := h.angriff
	var e := h.einheit
	if str(a["phase"]) == "ramme_lauf":
		var k := boss._brakk()
		var fuss := wallfuss(k.position) if k.oben else Vector2.INF
		if fuss == Vector2.INF:   # Brakk ist herunter (oder der Wall ist von unten nicht zu erreichen): er bricht ab
			boss._protokoll("wallramme_aus")
			h.fenster()
		elif e.position.distance_to(fuss) < 0.15 * Werte.ZELLE:
			_ramme_ansage(NemesisHoehe.brakk_ort(h))
		elif t >= Werte.BOSS_GUNNER_RAMME_LAUF:   # nicht hingekommen: dann eben von hier in hohem Bogen
			e._sprite.bewegt(false)
			a["art"] = "steilfeuer"
			h.boden_belegen("boss", boss.boden_sek("steilfeuer"))
			steil_beginnt()
		else:
			_lauf_zu(fuss, h.tempo() * Werte.BOSS_GUNNER_STURM_TEMPO * Werte.ZELLE * dt)
		return
	h.telegraph(t)
	if int(t * 10.0) != int((t - dt) * 10.0):   # der Wall bebt: Staub an der Kante, die Kamera zittert mit
		boss.spiel.effekte.flaeche(a["kreis"], Werte.ZELLE * 0.4, STAUB)
		boss.bg._blitz(boss.bg._zu3d(a["kreis"], h.boden_h(a["kreis"]) + 0.08), STAUB, 0.35)
		if boss.spiel.ego != null and trifft(a["kreis"], Werte.BOSS_GUNNER_RAMME_RADIUS, 99.0):
			boss.spiel.ego._trauma = maxf(boss.spiel.ego._trauma, 0.3)
	if t >= Werte.BOSS_GUNNER_RAMME_ANSAGE:
		h.telegraph_aus()
		a["angesagt"] = Werte.BOSS_GUNNER_RAMME_ANSAGE
		h.ansage_treffer()
		boss.bild.abfeuern("sturmring")
		_rammt(a["kreis"])
		h.boden_freigeben("boss")
		h.fenster()


func _ramme_ansage(p: Vector2) -> void:
	var a := boss.h.angriff
	a["phase"] = "ramme"
	a["t"] = 0.0
	a["kreis"] = p
	boss.h.einheit._sprite.bewegt(false)
	boss.h.einheit._sprite.angriff(Werte.BOSS_GUNNER_RAMME_ANSAGE + 0.2)
	kreis(p, Werte.BOSS_GUNNER_RAMME_RADIUS, Werte.BOSS_GUNNER_RAMME_ANSAGE)
	Ton.am_ort(boss.spiel, "boss_telegraph", boss.h.einheit.position, "tc-arc")
	boss._protokoll("wallramme_ansage", {"ziel": p})


func _rammt(p: Vector2) -> void:
	var h := boss.h
	var e := h.einheit
	boss.spiel.effekte.flaeche(p, Werte.BOSS_GUNNER_RAMME_RADIUS * Werte.ZELLE, STAUB)
	NemesisFx.spiele(boss.spiel, "landung", e.position, h.boden_h(e.position), 1.0)
	Ton.am_ort(boss.spiel, "hit-boom", e.position)
	var ja := trifft(p, Werte.BOSS_GUNNER_RAMME_RADIUS)
	boss._protokoll("wallramme", {"ziel": p, "trifft": ja})
	if not ja:
		return
	ramm_treffer += 1
	h.treffe_als("wallramme", h.schaden() * Werte.BOSS_GUNNER_RAMME_ANTEIL, p)
	var ego: EgoModus = boss.spiel.ego
	if ego == null:
		return
	var da := NemesisHoehe.brakk_ort(h)
	var r := (e.position - da).normalized() if e.position.distance_to(da) > 1.0 else Vector2.DOWN
	_stoss = {"r": r, "rest": Werte.BOSS_PLASMA_STOSS_SEK, "tempo": Werte.BOSS_PLASMA_STOSS / Werte.BOSS_PLASMA_STOSS_SEK}
	ego.steig = maxf(ego.steig, Werte.BOSS_PLASMA_STOSS_HOCH)   # im Bogen über die Kante, wie beim Wallsprenger
	ego._trauma = minf(1.0, ego._trauma + 0.55)
	hinweis = 1.2


## Geradeaus, um Hindernisse herum auf dem Weg der Karte.
func _lauf_zu(ziel: Vector2, schritt: float) -> void:
	var e := boss.h.einheit
	var karte: Karte = boss.o24.karte
	var nach := e.position.move_toward(ziel, schritt)
	if not karte.sicht_frei(e.position, ziel) or not boss.h._begehbar(karte.zelle_bei(nach)):
		var hier := karte.zelle_bei(e.position)
		for z: Vector2i in karte.einheiten_weg(hier, karte.zelle_bei(ziel)):
			if z != hier:
				nach = e.position.move_toward(karte.mitte(z), schritt)
				break
	e.position = nach
	e._sprite.bewegt(true)


## Jeden Schritt: der Stoß vom Wall.
func weiter(dt: float) -> void:
	hinweis = maxf(0.0, hinweis - dt)
	if _stoss.is_empty() or boss.spiel.ego == null:
		return
	var s := (_stoss["r"] as Vector2) * float(_stoss["tempo"]) * Werte.ZELLE * dt
	boss.spiel.ego._schritt(Vector2(s.x, 0.0))
	boss.spiel.ego._schritt(Vector2(0.0, s.y))
	_stoss["rest"] = float(_stoss["rest"]) - dt
	if float(_stoss["rest"]) <= 0.0:
		boss._protokoll("wallramme_stoss", {"oben": boss._brakk().oben})
		_stoss = {}
