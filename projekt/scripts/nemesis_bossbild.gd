class_name NemesisBossbild
extends RefCounted
## H3 (1.12., Paul): Bild eines Bosses (Herausforderer) – eigenes Boss-Blatt statt des Elite-Blatts der Truppe, der Look
## der Person (NemesisLook) wird darauf gemalt. Zeilen 0–2 wie jedes Truppenblatt (Stehen 1, Laufen 8, Angriff 9), darunter
## je Hauptangriff eine Move-Zeile: Bilder 0–1 Ausholen (gehalten bis zum Treffer), Bilder 2–3 Abfeuern.
## Fehlt das Blatt, bleibt alles wie bisher (die Aufrufe tun dann nichts).

const ABFEUERN_SEK := 0.32           # so lange laufen die beiden Abfeuern-Bilder, dann wieder das normale Blatt

var e: Einheit = null
var zeilen := {}                     # Angriff -> Zeile im Blatt
var _an := false                     # Blatt gesetzt
var _zeile := -1                     # gerade gespielte Move-Zeile (-1 = keine)
var _abfeuern := -1.0                # > 0: Abfeuern läuft noch so lange (echte s)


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
	s.texture = tex
	s._normal["tex"] = tex
	if s.has_meta("nemesis_look"):
		s.remove_meta("nemesis_look")
	if look >= 0:
		NemesisLook.anziehen(e, look)
	_an = true
	return true


## Ausholen: die ersten beiden Bilder der Move-Zeile (das zweite wird gehalten), bis abfeuern() oder ende().
func ausholen(art: String) -> void:
	if not _an or not zeilen.has(art) or not is_instance_valid(e):
		return
	_zeile = int(zeilen[art])
	_abfeuern = -1.0
	_zeigen(0)
	e._sprite.set_process(false)
	_t = 0.0


## Abfeuern: Bilder 2–3, danach das normale Blatt.
func abfeuern(art: String) -> void:
	if not _an or not zeilen.has(art) or not is_instance_valid(e):
		return
	_zeile = int(zeilen[art])
	_abfeuern = ABFEUERN_SEK
	_zeigen(2)
	e._sprite.set_process(false)


var _t := 0.0


## Jeden Schritt (echte Sekunden).
func weiter(echt: float) -> void:
	if _zeile < 0 or not is_instance_valid(e):
		return
	_t += echt
	if _abfeuern > 0.0:
		_abfeuern -= echt
		_zeigen(2 if _abfeuern > ABFEUERN_SEK / 2.0 else 3)
		if _abfeuern <= 0.0:
			ende()
	else:
		_zeigen(0 if _t < 0.15 else 1)


## Zurück zum normalen Blatt (Stehen/Laufen/Angriff steuert wieder die Figur).
func ende() -> void:
	_zeile = -1
	_abfeuern = -1.0
	if is_instance_valid(e) and e._sprite != null:
		e._sprite.set_process(true)


func _zeigen(bild: int) -> void:
	var s: Figur = e._sprite
	var z := s._zelle
	s.region_rect = Rect2(bild * z, _zeile * z, z, z)
