class_name NemesisGunnerMinigun
extends RefCounted
## Minigun des Technogunner-Bosses als Folge von Schlägen – jeder verlangt eine andere Antwort:
##  - Schwenk: der Strom fegt flach über den ganzen Bogen um Brakk. Vorher laufen die Linien am Boden in Schwenkrichtung auf.
##    Drüberspringen, hindurchtumbeln, hinter einen Wall oder aus der Reichweite; stehen bleiben kostet einen Treffer.
##  - Gegenschwenk: sofort zurück, aus der anderen Richtung (in Phase 2 noch einmal hin).
##  - Nachführen: der Strom folgt Brakk höchstens BOSS_GUNNER_MINIGUN_DREH Grad/s – quer laufen schlägt ihn.
## Danach ist sie heiß gelaufen: in seinem verwundbaren Fenster weicht er dampfend zurück, statt still zu stehen.

const ROT := Color("ff3b3b")
const GLUT := Color("ff9a3d")
const DAMPF := Color("d8e2ee")
const LINIE_GRAD := 11.0     # Abstand der angesagten Linien

var boss: NemesisBossGunner
var schwenks := 0            # Prüfung


func _init(p_boss: NemesisBossGunner) -> void:
	boss = p_boss


## Auf der Krone nur einer: dort bleibt er höchstens BOSS_GUNNER_KRONE_MAX s.
func _zahl() -> int:
	if boss.h.einheit.zustand == Einheit.Zustand.AUF_POSTEN:
		return 1
	return Werte.BOSS_GUNNER_SCHWENK_ZAHL + (1 if boss.phase2 else 0)


## Dauer ohne Vorlauf (s).
func dauer() -> float:
	return Werte.BOSS_GUNNER_MINIGUN_ANLAUF + Werte.BOSS_GUNNER_SCHWENK_SEK * _zahl() + Werte.BOSS_GUNNER_SCHWENK_ANSAGE * (_zahl() - 1) + Werte.BOSS_GUNNER_MINIGUN_SEK


func beginnt() -> void:
	var a := boss.h.angriff
	a["teil"] = "typ"
	a["nr"] = 0
	a["seite"] = 1.0 if randf() < 0.5 else -1.0
	_ansage(Werte.BOSS_GUNNER_MINIGUN_ANLAUF)


## Der nächste Schwenk: Bogen um Brakks Stelle von jetzt, die Linien wandern vom Anfang zum Ende.
func _ansage(vor: float) -> void:
	var h := boss.h
	var a := h.angriff
	var e := h.einheit
	a["phase"] = "an"
	a["t"] = 0.0
	a["vor"] = vor
	var bogen := deg_to_rad(Werte.BOSS_GUNNER_SCHWENK_BOGEN) * float(a["seite"])
	a["ab"] = (boss._brakk().position - e.position).normalized().rotated(-bogen * 0.5)
	a["bogen"] = bogen
	a["strom"] = a["ab"]
	boss.bild.ausholen("minigun")
	boss.bild.blick = a["ab"]
	var n := int(Werte.BOSS_GUNNER_SCHWENK_BOGEN / LINIE_GRAD) + 1
	var von := e.position
	for i in n:
		var f := float(i) / float(n - 1)
		var erscheint := vor * 0.75 * f
		boss.bg.spaeter(boss._bg(erscheint), func() -> void:
			if str(h.angriff.get("phase", "")) == "an":
				_linie(von, (a["ab"] as Vector2).rotated(bogen * f), GLUT, vor - erscheint + Werte.BOSS_GUNNER_SCHWENK_SEK * f))
	Ton.am_ort(boss.spiel, "boss_telegraph", e.position, "tc-arc")


func _linie(von: Vector2, r: Vector2, farbe: Color, sek: float) -> void:
	var h := boss.h
	var lang := h.weite_bis_wand(von, r, Werte.BOSS_GUNNER_MINIGUN_WEITE * Werte.ZELLE)
	boss.bg._balken(boss.bg._zu3d(von, h.markierung_h()), boss.bg._zu3d(von + r * lang, h.markierung_h()), farbe, 0.05, boss._bg(sek))


func weiter(dt: float, k: Kommandant, t: float) -> void:
	var h := boss.h
	var a := h.angriff
	var e := h.einheit
	match str(a["phase"]):
		"an":
			h.telegraph(t)
			e._sprite.bewegt(false)
			if int(t * 14.0) != int((t - dt) * 14.0):
				boss.bg.aufblitzen(h._muendung(a["ab"]), Color("ffd27a"), h._hoehe_er(), lerpf(0.35, 0.7, t / float(a["vor"])))
			if t < float(a["vor"]):
				return
			h.telegraph_aus()
			if int(a["nr"]) == 0:
				a["angesagt"] = float(a["vor"])
				h.ansage_treffer()
			h._salven += 1
			a["gruppe"] = h._salven
			a["takt"] = 0.0
			a["phase"] = "schwenk"
			a["t"] = 0.0
			schwenks += 1
			boss._protokoll("minigun_schwenk", {"nr": int(a["nr"]), "ansage": float(a["vor"]), "seite": float(a["seite"])})
		"schwenk":
			var f := clampf(t / Werte.BOSS_GUNNER_SCHWENK_SEK, 0.0, 1.0)
			a["strom"] = (a["ab"] as Vector2).rotated(float(a["bogen"]) * f)
			_feuer(dt, k, Werte.BOSS_GUNNER_SCHWENK_TAKT, true)
			if f < 1.0:
				return
			a["nr"] = int(a["nr"]) + 1
			a["seite"] = -float(a["seite"])
			if int(a["nr"]) < _zahl():
				_ansage(Werte.BOSS_GUNNER_SCHWENK_ANSAGE)
			else:
				a["phase"] = "feuer"
				a["t"] = 0.0
		"feuer":
			if e.zustand != Einheit.Zustand.AUF_POSTEN:   # auf der Krone steht er
				h._laufe(dt, k, 2.0, h.tempo() * Werte.BOSS_GUNNER_MINIGUN_TEMPO)
			var zu := (k.position - e.position).normalized()
			var dreh := deg_to_rad(Werte.BOSS_GUNNER_MINIGUN_DREH) * dt   # er schwenkt höchstens so schnell nach: quer laufen schlägt ihn
			var strom: Vector2 = a["strom"]
			a["strom"] = strom.rotated(clampf(strom.angle_to(zu), -dreh, dreh))
			boss.bg.kegel_bild(e.position, a["strom"], maxf(3.0, Werte.BOSS_GUNNER_MINIGUN_STREU), Werte.BOSS_GUNNER_MINIGUN_WEITE * Werte.ZELLE, ROT, boss._bg(dt * 1.5))
			_feuer(dt, k, Werte.BOSS_GUNNER_MINIGUN_TAKT, false)
			if t >= Werte.BOSS_GUNNER_MINIGUN_SEK:
				boss._protokoll("minigun_ende", {"schaden": boss.minigun_schaden})
				h.fenster()


func _feuer(dt: float, k: Kommandant, takt: float, fegt: bool) -> void:
	var a := boss.h.angriff
	if not boss.bild.zeigt():
		boss.bild.abfeuern("minigun")
	boss.bild.blick = a["strom"]
	a["takt"] = float(a.get("takt", 0.0)) + dt
	while float(a["takt"]) >= takt:
		a["takt"] = float(a["takt"]) - takt
		_schuss(a["strom"], k, fegt)
	a["ton"] = float(a.get("ton", 0.0)) - dt
	if float(a["ton"]) <= 0.0:
		a["ton"] = 0.1
		Ton.am_ort(boss.spiel, "minigun", boss.h.einheit.position, "tc-pistol")


## Ein Geschoss des Stroms – fliegt sichtbar bis zur Reichweite oder zur nächsten Wand; jedes dritte wirft eine Hülse aus.
## Im Schwenk (`fegt`) fliegt es flach (darüber springen) und der ganze Schwenk trifft höchstens einmal.
func _schuss(strom: Vector2, k: Kommandant, fegt: bool) -> void:
	var h := boss.h
	var bg := boss.bg
	var e := h.einheit
	var r := strom if fegt else strom.rotated(deg_to_rad(randf_range(-0.5, 0.5) * Werte.BOSS_GUNNER_MINIGUN_STREU))
	var m := h._muendung(r)
	var vor := bg.geschosse.size()
	var d := maxf(1.0, m.distance_to(k.position))
	bg.schiesse(boss.geschoss_art(), m, h._hoehe_er(), h.schaden() * (Werte.BOSS_GUNNER_SCHWENK_ANTEIL if fegt else Werte.BOSS_GUNNER_MINIGUN_ANTEIL), "herausforderer", h.quelle(), 1.0, m + r * d)
	if bg.geschosse.size() == vor:
		return
	var g: Dictionary = bg.geschosse.back()
	g["r"] = r
	var lang := minf(bg._bahn_ende(m, r, d), Werte.BOSS_GUNNER_MINIGUN_WEITE * Werte.ZELLE)
	var wand := bg._lichtwand(m, m + r * lang)
	if wand != Vector2.INF:
		lang = minf(lang, maxf(1.0, m.distance_to(wand)))
	g["lang"] = lang
	g["tempo"] = 8.0 / maxf(0.05, Werte.BOSS_GUNNER_MINIGUN_FLUG) * Werte.ZELLE / Werte.SPIELTEMPO   # brakk_geschosse rechnet in seinen Sekunden
	g["zaehl"] = "minigun"
	g["bei_treffer"] = boss._minigun_traf
	if fegt:
		g["flach"] = true
		g["gruppe"] = int(h.angriff["gruppe"])
		g["gruppe_max"] = 1
	h._an_der_wand_enden(g)
	boss.minigun_schuesse += 1
	if boss.minigun_schuesse % 3 == 0:
		bg.bild.huelse(bg._zu3d(e.position, h._hoehe_er() - 0.1), Vector3(-r.y, 0.0, r.x) * (1.0 if randf() < 0.5 else -1.0))


## Heiß gelaufen: im Fenster danach weicht er rückwärts aus, der Lauf dampft. Verwundbar bleibt er.
func rueckzug(dt: float, k: Kommandant) -> void:
	var h := boss.h
	var a := h.angriff
	if str(a.get("art", "")) != "minigun" or str(a.get("teil", "")) != "fenster":
		return
	var e := h.einheit
	var weg := (e.position - k.position).normalized()
	var t := float(a["t"])
	if int(t * 12.0) != int((t - dt) * 12.0):
		boss.bg.aufblitzen(h._muendung(-weg), DAMPF, h._hoehe_er() + 0.15, 0.4)
	if e.zustand == Einheit.Zustand.AUF_POSTEN:
		return
	var nach := e.position + weg * h.tempo() * Werte.ZELLE * Werte.BOSS_GUNNER_MINIGUN_RUECK * dt
	if h._begehbar(boss.o24.karte.zelle_bei(nach)) and (not h.kampfplatz.aktiv() or h.kampfplatz.innen_px(nach)):
		e.position = nach
		e._sprite.bewegt(true)
