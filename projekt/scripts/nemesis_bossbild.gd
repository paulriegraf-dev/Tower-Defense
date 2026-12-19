class_name NemesisBossbild
extends RefCounted
## H3 (1.12., Paul): Bild eines Bosses (Herausforderer) – eigenes Boss-Blatt statt des Elite-Blatts der Truppe, der Look
## der Person (NemesisLook) wird darauf gemalt. Zeilen 0–2 wie jedes Truppenblatt (Stehen 1, Laufen 8, Angriff 9), darunter
## je Hauptangriff eine Move-Zeile: Bilder 0–1 Ausholen (gehalten bis zum Treffer), Bilder 2–3 Abfeuern.
## Fehlt das Blatt, bleibt alles wie bisher (die Aufrufe tun dann nichts).
## Boss-Präsenz 2 (7.12., Paul): daneben ein Front-Blatt „<boss>_boss_front.png“ (gleiche Zeilen, die Moves von vorn,
## PixelLab): gezeigt, solange Blickrichtung und Richtung zu Brakk weniger als Werte.BOSS_FRONT_WINKEL trennen. Ausholen:
## Bild 1 Werte.BOSS_AUSHOLEN_HALT s, dann Bild 2 bis zum Schuss; beim Abfeuern ein kurzer Rückstoß (nur Bild, Meta
## „rueckstoss“ für die HD-Ansicht). Fehlt das Front-Blatt, bleibt die Seitenansicht.

const ABFEUERN_SEK := 0.32           # so lange laufen die beiden Abfeuern-Bilder, dann wieder das normale Blatt
## Boss-Präsenz 1d (7.12., Paul): die liegende Sturm-Zeile (Zeile 5) wird nicht mehr gezeigt – im Sturm läuft die Lauf-Zeile,
## vorgebeugt um Werte.BOSS_STURM_NEIGUNG (HD-Ansicht neigt das Billboard um den Fußpunkt).
const STURM_ARTEN: Array[String] = ["sturm", "sturmring"]
const BILDER := [1, 8, 9]            # Stehen, Laufen, Angriff im Boss-Blatt
const LAUF_ZEILE := 1
const LAUF_BILDER := 8
const LAUF_TAKT := 12.0              # Bilder je Sekunde im Sturm

var e: Einheit = null
var zeilen := {}                     # Angriff -> Zeile im Blatt
var _an := false                     # Blatt gesetzt
var _zeile := -1                     # gerade gespielte Move-Zeile (-1 = keine)
var _abfeuern := -1.0                # > 0: Abfeuern läuft noch so lange (echte s)
var _sturm := false                  # Boss-Präsenz 1d: vorgebeugter Lauf statt der Sturm-Zeile
var _seite: Texture2D = null         # Boss-Präsenz 2: Boss-Blatt (mit Look) …
var _front: Texture2D = null         # … und Front-Blatt (mit Look); null = keins
var blick := Vector2.ZERO            # Blickrichtung des Moves (beim Ausholen: zu Brakk; die Minigun setzt ihren Strom)
var _rueck := -1.0                   # >= 0: Rückstoß läuft seit so vielen Sekunden
var front := false                   # Prüfung: gerade das Front-Blatt


## Setzt das Boss-Blatt `pfad` (gleiche Zellgröße wie das Truppenblatt) und malt den Look `look` darauf.
func anziehen(p_e: Einheit, pfad: String, p_zeilen: Dictionary, look: int) -> bool:
	e = p_e
	zeilen = p_zeilen
	if e == null or e._sprite == null or not ResourceLoader.exists(pfad):
		return false
	var tex := load(pfad) as Texture2D
	var s: Figur = e._sprite
	if tex == null or tex.get_width() < s._zelle * 9:
		return false
	# Der Boss trägt immer sein eigenes Blatt: Visier-Glut zuerst zurücknehmen (sie würde sonst beim Look das
	# Truppenblatt in _normal zurückschreiben), die Stellungs-Haltung verlassen und abschalten (auf der Wallkrone
	# tauschte Figur.haltung() sonst auf das generische Stellungsblatt; dessen Lauf-Zeile hat nur ein Bild → Blinken).
	Befehl24Feindbild.zuruecknehmen(e)
	s.haltung(false)
	s._haltung = {}
	s.texture = tex
	s._normal["tex"] = tex
	s._bilder = BILDER   # das Truppenblatt steht mit mehr Bildern – hier wären sie leer, die Figur verschwände immer wieder
	s._normal["bilder"] = BILDER
	if s.has_meta("nemesis_look"):
		s.remove_meta("nemesis_look")
	if look >= 0:
		NemesisLook.anziehen(e, look)
	s._normal["tex"] = s.texture
	s.set_meta("feind_glut", {})   # keine spätere Glut über dem Boss-Blatt
	_seite = s.texture
	var fpfad := pfad.get_basename() + "_front.png"
	if ResourceLoader.exists(fpfad):
		var ft := load(fpfad) as Texture2D
		if ft != null and ft.get_size() == tex.get_size():
			_front = NemesisLook.bild(ft, s._zelle, look) if look >= 0 else ft
	_an = true
	return true


## Blätter schon zum Duellbeginn laden und ausmessen (hd_ansicht.blatt_bild) – beim ersten Auftritt ruckelt es sonst im
## Browser. Der Aufrufer hält die Rückgabe, solange er sie braucht.
static func vorladen(hd: Node, pfade: Array) -> Array:
	var tex := []
	for pfad: String in pfade:
		for p: String in [pfad, pfad.get_basename() + "_front.png"]:
			if ResourceLoader.exists(p):
				tex.append(load(p))
				if hd is HdAnsicht:
					(hd as HdAnsicht).blatt_bild(tex.back())
	return tex


## Ausholen: die ersten beiden Bilder der Move-Zeile (das zweite wird gehalten), bis abfeuern() oder ende().
func ausholen(art: String) -> void:
	if art in STURM_ARTEN:
		_sturm_an()
		return
	if not _an or not zeilen.has(art) or not is_instance_valid(e):
		return
	_zeile = int(zeilen[art])
	_abfeuern = -1.0
	_t = 0.0
	blick = _zu_brakk()
	_zeigen(0)
	e._sprite.set_process(false)


## Abfeuern: Bilder 2–3, danach das normale Blatt.
func abfeuern(art: String) -> void:
	if art in STURM_ARTEN:
		ende()   # der Schlag: wieder aufrecht
		return
	if not _an or not zeilen.has(art) or not is_instance_valid(e):
		return
	_zeile = int(zeilen[art])
	_abfeuern = ABFEUERN_SEK
	if blick == Vector2.ZERO:
		blick = _zu_brakk()
	_rueck = 0.0
	_zeigen(2)
	e._sprite.set_process(false)


var _t := 0.0
var _schritt_bild := -1


## Jeden Schritt (echte Sekunden).
func weiter(echt: float) -> void:
	_rueckstoss(echt)
	if _sturm and is_instance_valid(e):
		_t += echt
		var z: int = e._sprite._zelle
		_blatt()
		e.set_meta("neigung", 0.0 if front else Werte.BOSS_STURM_NEIGUNG)   # von vorn kein seitliches Vorbeugen
		var bild := int(_t * LAUF_TAKT) % LAUF_BILDER
		if bild % (LAUF_BILDER / 2) == 0 and bild != _schritt_bild:
			NemesisSturmspur.schritt(e, bild == 0)   # schwerer Schritt: Staub, Riss, Wackeln
		_schritt_bild = bild
		e._sprite.region_rect = Rect2(bild * z, LAUF_ZEILE * z, z, z)
		return
	if _zeile < 0 or not is_instance_valid(e):
		return
	_t += echt
	if _abfeuern > 0.0:
		_abfeuern -= echt
		_zeigen(2 if _abfeuern > ABFEUERN_SEK / 2.0 else 3)
		if _abfeuern <= 0.0:
			ende()
	else:
		_zeigen(0 if _t < Werte.BOSS_AUSHOLEN_HALT else 1)


## Zurück zum normalen Blatt (Stehen/Laufen/Angriff steuert wieder die Figur).
func ende() -> void:
	_zeile = -1
	_abfeuern = -1.0
	_sturm = false
	blick = Vector2.ZERO
	front = false
	if is_instance_valid(e) and e._sprite != null:
		e.set_meta("neigung", 0.0)
		_rueck = -1.0
		if e.has_meta("rueckstoss"):
			e.remove_meta("rueckstoss")
		if _front != null and e._sprite.texture == _front:
			e._sprite.texture = _seite
		e._sprite.set_process(true)


## Gerade ein vorgebeugter Sturm (oder eine Move-Zeile)?
func zeigt() -> bool:
	return _zeile >= 0 or _sturm


func _sturm_an() -> void:
	if e == null or not is_instance_valid(e) or e._sprite == null:
		return
	_zeile = -1
	_abfeuern = -1.0
	_sturm = true
	_t = 0.0
	blick = _zu_brakk()
	_blatt()
	e.set_meta("neigung", 0.0 if front else Werte.BOSS_STURM_NEIGUNG)
	e._sprite.set_process(false)


func _zeigen(bild: int) -> void:
	var s: Figur = e._sprite
	var z := s._zelle
	if s.texture == null or s.texture.get_height() < (_zeile + 1) * z:
		return   # Haltungsblatt (auf der Krone) hat keine Move-Zeilen
	_blatt()
	s.region_rect = Rect2(bild * z, _zeile * z, z, z)


## Richtung Boss → Brakk (ZERO ohne Brakk).
func _zu_brakk() -> Vector2:
	var k: Node2D = e.spiel.get("kommandant") if is_instance_valid(e) and e.spiel != null else null
	if k == null or not is_instance_valid(k) or k.position.distance_to(e.position) < 1.0:
		return Vector2.ZERO
	return (k.position - e.position).normalized()


## Seiten- oder Front-Blatt: von vorn, solange Blick und Richtung zu Brakk weniger als BOSS_FRONT_WINKEL trennen.
func _blatt() -> void:
	var s: Figur = e._sprite
	if _front == null or (s.texture != _seite and s.texture != _front):
		front = false
		return   # kein Front-Blatt, oder ein fremdes Blatt (Haltung auf der Krone)
	var zu := _zu_brakk()
	front = blick != Vector2.ZERO and zu != Vector2.ZERO and absf(rad_to_deg(blick.angle_to(zu))) < Werte.BOSS_FRONT_WINKEL
	var soll := _front if front else _seite
	if s.texture != soll:
		s.texture = soll


## Rückstoß beim Abfeuern: BOSS_RUECKSTOSS_FELDER gegen den Blick, in BOSS_RUECKSTOSS_SEK zurück (nur Bild).
func _rueckstoss(echt: float) -> void:
	if _rueck < 0.0 or not is_instance_valid(e):
		return
	_rueck += echt
	var k := 1.0 - _rueck / Werte.BOSS_RUECKSTOSS_SEK
	if k <= 0.0 or blick == Vector2.ZERO:
		_rueck = -1.0
		e.remove_meta("rueckstoss")
		return
	e.set_meta("rueckstoss", -blick * Werte.BOSS_RUECKSTOSS_FELDER * Werte.ZELLE * k)
