class_name NemesisGunnerMuster
extends RefCounted
## Schussmuster des Technogunner-Bosses, mit denen er Brakk in Bewegung hält. Druck macht er mit Blei und Takt, nicht wie
## der Plasmawerfer mit Feuer, das liegen bleibt:
##  - „kegel“ Kegelsalve: er weicht langsam zurück und feuert BOSS_GUNNER_KEGEL_WELLEN Fächer, jeder durch die Lücken des
##    vorigen und neu auf Brakk gerichtet: einmal muss er in die Lücke treten, einmal steht er schon darin – Linien lesen.
##  - Lauffeuer: ist er unterwegs (in die Deckung, zwischen zwei Angriffen), feuert er kleine Kegel, mit Vorhalt:
##    Weiterlaufen ist nicht sicher, Haken schlagen schon.
##  - Streuladungen: stürmt er, fliegen Ladungen links, rechts und hinter Brakk und schneiden ihm kurz die Seiten ab; geht
##    er in Deckung, legt er sie zwischen sich und Brakk. Sie blinken, knallen nacheinander und sind dann weg.
## Alles ist angesagt (Linien bzw. Kreise am Boden, Ton). In seinem verwundbaren Fenster bleibt er still.

const ROT := Color("ff3b3b")
const GLUT := Color("ff9a3d")

var boss: NemesisBossGunner
var lauffeuer := 0              # Prüfung: gefeuerte kleine Kegel …
var ladungen := 0               # … und geworfene Ladungen
var _lauf_in := 1.5             # s bis zum nächsten kleinen Kegel
var _lauf_linie := {}           # angesagt, noch nicht gefeuert
var _lauf_t := 0.0
var _alt := Vector2.INF         # seine Stelle im vorigen Schritt (für sein Tempo)
var _tempo := Vector2.ZERO      # Bildpunkte je s


func _init(p_boss: NemesisBossGunner) -> void:
	boss = p_boss


# ------------------------------------------------------------------ Kegelsalve

func kegel_sek() -> float:
	return Werte.BOSS_GUNNER_KEGEL_ANSAGE + Werte.BOSS_GUNNER_KEGEL_TAKT * float(_wellen() - 1)


func _wellen() -> int:
	return Werte.BOSS_GUNNER_KEGEL_WELLEN + (1 if boss.phase2 else 0)


func kegel_beginnt() -> void:
	var a := boss.h.angriff
	a["teil"] = "typ"
	a["phase"] = "kegel"
	a["nr"] = 0
	_kegel_welle(Werte.BOSS_GUNNER_KEGEL_ANSAGE)


func _kegel_welle(vor: float) -> void:
	var a := boss.h.angriff
	var e := boss.h.einheit
	var k := boss._brakk()
	a["t"] = 0.0
	a["vor"] = vor
	a["von"] = e.position
	var nach := e.position + (e.position - k.position).normalized() * boss.h.tempo() * Werte.BOSS_GUNNER_KEGEL_RUECK * Werte.ZELLE * vor
	a["nach"] = nach if e.zustand != Einheit.Zustand.AUF_POSTEN and _frei(nach) else e.position
	a["linie"] = NemesisKegel.linien(boss.h, e, vor, Werte.BOSS_GUNNER_KEGEL_GRAD, Werte.BOSS_GUNNER_KEGEL_ZAHL, int(a["nr"]) % 2 == 1, ROT, a["nach"])
	boss.bild.ausholen("kegel")
	Ton.am_ort(boss.spiel, "boss_telegraph", e.position, "tc-arc")


func kegel_weiter(t: float) -> void:
	var h := boss.h
	var a := h.angriff
	var e := h.einheit
	var f := clampf(t / float(a["vor"]), 0.0, 1.0)
	e.position = (a["von"] as Vector2).lerp(a["nach"], f)
	h.telegraph(t)
	if f < 1.0:
		return
	h.telegraph_aus()
	if int(a["nr"]) == 0:
		a["angesagt"] = float(a["vor"])
		h.ansage_treffer()
	boss.bild.abfeuern("kegel")
	h.salve_feuern(a["linie"], h.schaden() * Werte.BOSS_GUNNER_KEGEL_ANTEIL, Werte.BOSS_GUNNER_KEGEL_TEMPO, "kegel")
	boss.bg.aufblitzen((a["linie"] as Dictionary)["m"], GLUT, h._hoehe_er(), 0.7)
	Ton.am_ort(boss.spiel, "tc-blaster", e.position)
	boss._protokoll("kegel_welle", {"nr": int(a["nr"]), "ansage": float(a["vor"])})
	a["nr"] = int(a["nr"]) + 1
	if int(a["nr"]) >= _wellen():
		h.fenster()
	else:
		_kegel_welle(Werte.BOSS_GUNNER_KEGEL_TAKT)


# ------------------------------------------------------------------ Lauffeuer

func weiter(dt: float, k: Kommandant) -> void:
	var h := boss.h
	var e := h.einheit
	_tempo = (e.position - _alt) / maxf(0.001, dt) if _alt != Vector2.INF and e.position.distance_to(_alt) < Werte.ZELLE else Vector2.ZERO
	_alt = e.position
	if not _lauf_linie.is_empty():
		_lauf_t -= dt
		if _lauf_t <= 0.0:
			_lauf_feuern()
		return
	_lauf_in -= dt
	if _lauf_in > 0.0 or not _laeuft() or not h.sieht(e.position, k.position):
		return
	_lauf_in = Werte.BOSS_GUNNER_LAUF_TAKT
	_lauf_t = Werte.BOSS_GUNNER_LAUF_ANSAGE
	var dort := e.position + _tempo.limit_length(4.0 * Werte.ZELLE) * _lauf_t   # wo er schießt, nicht wo er ansagt
	_lauf_linie = NemesisKegel.linien(h, e, _lauf_t, Werte.BOSS_GUNNER_LAUF_GRAD, Werte.BOSS_GUNNER_LAUF_ZAHL, false, ROT, dort if _frei(dort) else e.position, Werte.BOSS_GUNNER_LAUF_VORHALT)
	boss.bg.aufblitzen(e.position, ROT, h._hoehe_er(), 0.45)
	Ton.am_ort(boss.spiel, "laser", e.position)


## Unterwegs: in die Deckung, im Anlauf zum Sturm (solange er noch weit weg ist) oder zwischen zwei Angriffen – und der
## Boden gehört gerade keinem anderen als ihm selbst.
func _laeuft() -> bool:
	var h := boss.h
	if h.zustand != "duell" or not h.einzug.is_empty() or _tempo.length() < 0.8 * Werte.ZELLE or h.einheit.kampfunfaehig:
		return false
	if h.angriff.is_empty():
		return h.boden_frei(["boss"]) and h._bis_angriff > 0.1 and h._bis_angriff < 50.0
	if str(h.angriff.get("phase", "")) == "sturm_lauf":
		return h.boden_frei(["boss"]) and h.einheit.position.distance_to(boss._brakk().position) > 5.0 * Werte.ZELLE
	return str(h.angriff.get("phase", "")) == "bunker_hin"


func _lauf_feuern() -> void:
	var l := _lauf_linie
	_lauf_linie = {}
	var h := boss.h
	if h.zustand != "duell" or str(h.angriff.get("teil", "")) == "fenster":
		return
	h.salve_feuern(l, h.schaden() * Werte.BOSS_GUNNER_LAUF_ANTEIL, Werte.BOSS_GUNNER_KEGEL_TEMPO, "lauffeuer")
	boss.bg.aufblitzen(l["m"], GLUT, h._hoehe_er(), 0.5)
	Ton.am_ort(boss.spiel, "tc-blaster", l["m"])
	lauffeuer += 1
	boss._protokoll("lauffeuer")


# ------------------------------------------------------------------ Streuladungen

## Sturm: links, rechts und hinter Brakk. Die Richtung zum Boss bleibt frei – dort kommt sein Schlag, darüber springt man.
func ladungen_um(k: Kommandant) -> void:
	var zu := (k.position - boss.h.einheit.position).normalized()
	for i in 3:
		_werfen(k.position + zu.rotated(deg_to_rad([-100.0, 0.0, 100.0][i])) * Werte.BOSS_GUNNER_LADUNG_WEIT * Werte.ZELLE, i)
	_ton()


## Rückzug: eine Reihe quer zwischen ihm und Brakk.
func ladungen_vor(k: Kommandant) -> void:
	var e := boss.h.einheit
	var zu := (k.position - e.position).normalized()
	if e.position.distance_to(k.position) < 4.0 * Werte.ZELLE:
		return   # zu nah: sie lägen unter Brakk
	var mitte := e.position.lerp(k.position, 0.55)
	for i in 3:
		_werfen(mitte + zu.orthogonal() * float(i - 1) * 2.0 * Werte.ZELLE, i)
	_ton()


func _ton() -> void:
	Ton.am_ort(boss.spiel, "tc-grenade", boss.h.einheit.position)
	boss._protokoll("streuladungen")


func _werfen(p: Vector2, nr: int) -> void:
	var h := boss.h
	if h.kampfplatz.aktiv():
		var platz := h.kampfplatz.rechteck.grow(-0.5 * Werte.ZELLE)
		p = p.clamp(platz.position, platz.end)
	if not _frei(p):
		return   # in einem Wall
	var zuender := Werte.BOSS_GUNNER_LADUNG_ZUENDER + Werte.BOSS_GUNNER_LADUNG_NACH * nr
	flugbild(h.einheit.position, p, Werte.BOSS_GUNNER_LADUNG_FLUG, 1.1)
	h._treffbereich(p, Werte.BOSS_GUNNER_LADUNG_RADIUS, Werte.BOSS_GUNNER_LADUNG_FLUG + zuender, h.boden_h(p) + 0.05)
	boss.bg.spaeter(boss._bg(Werte.BOSS_GUNNER_LADUNG_FLUG), func() -> void:
		if h.zustand != "duell":
			return
		boss.bg.falle(p, boss._bg(zuender), Werte.BOSS_GUNNER_LADUNG_RADIUS * Werte.ZELLE, h.schaden() * Werte.BOSS_GUNNER_LADUNG_ANTEIL, h.quelle())
		var w: Dictionary = boss.bg.wuerfe.back()
		w["typ"] = "herausforderer"
		w["zaehl"] = "ladung"
		w["ebene"] = h.boden_h(p)   # am Boden gezündet, trifft sie niemanden auf der Krone
		boss.bg.spaeter(boss._bg(zuender), func() -> void: NemesisFx.spiele(boss.spiel, "explosion", p, h.boden_h(p), 0.55)))
	ladungen += 1


## Die Ladung im Flug: ein kleiner Kasten im Bogen (`bogen` Felder hoch, `sek` s), wie er danach am Boden liegt.
func flugbild(von: Vector2, nach: Vector2, sek: float, bogen: float) -> void:
	var hd: Node3D = boss.spiel.get("hd")
	if hd == null:
		return
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.22, 0.12, 0.22)
	m.mesh = box
	m.material_override = boss.bg._leucht_mat(GLUT, 0.95)
	hd.add_child(m)
	var a := boss.bg._zu3d(von, boss.h.boden_h(von) + 0.6)
	var b := boss.bg._zu3d(nach, boss.h.boden_h(nach) + 0.07)
	var tw := m.create_tween()
	tw.tween_method(func(f: float) -> void: m.position = a.lerp(b, f) + Vector3(0.0, 4.0 * f * (1.0 - f) * bogen, 0.0), 0.0, 1.0, sek)
	tw.tween_callback(m.queue_free)


func _frei(p: Vector2) -> bool:
	return boss.h._begehbar(boss.o24.karte.zelle_bei(p))


func ende() -> void:
	_lauf_linie = {}
