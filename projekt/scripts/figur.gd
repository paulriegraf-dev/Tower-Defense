class_name Figur
extends Sprite2D
## Animierte Figur aus einem Terrain-Conquester-Blatt:
## drei Zeilen (Stehen, Laufen, Angriff), quadratische Zellen, Blick nach rechts, Figur steht mittig unten.
## Figuren Sonde 7 / Irrtürmer haben dazu Zeilen für Q, E, R (einmal abspielen, dann zurück) und
## eine gehaltene Schleife (Sonde 7: Düsen beim Schweben). Brakk und Truppen nutzen nur die ersten drei Zeilen.
## Helden des Normalmodus können weitere Zeilen benennen („reihen“ in den Daten: "tod", "aufstieg" …) und ein eigenes
## Blatt für den Blick nach links haben („blatt_links“, ebenfalls nach rechts gezeichnet und gespiegelt gezeigt).

enum { STEHEN, LAUFEN, ANGRIFF, Q, E, R }

const SCHLEIFE_SEK := [1.0, 0.8]   # Dauer eines Durchlaufs für Stehen / Laufen

var _zelle := 48
var _bilder: Array = [1, 1, 1]
var _reihe := STEHEN
var _zeit := 0.0
var _angriff_sek := 0.0            # > 0, solange die Angriffsanimation läuft
var _angriff_dauer := 1.0
var _angriff_basis := 1.0         # Dauer laut Blatt; jeder Angriff wird höchstens auf die Pause gekürzt
var _normal := {}                  # neue Grafik: Blatt für Stand und Laufen ...
var _haltung := {}                 # ... und die Stellungs-Haltung (kniend bzw. liegend)
var _in_haltung := false
var _halte := -1                   # gehaltene Schleife (Zeile) statt Stehen/Laufen; -1 = keine
var atmen := 0.0                   # leichtes Atmen im Stehen (Anteil der Höhe), 0 = aus
var hoehe := 0.0                   # so viele Bildpunkte über dem Boden (Schweben)
var _fuss_y := 22.0
var _gehoben := false
var _massstab := 1.0
var reihen := {}                   # Name -> Zeile ("tod", "aufstieg", …)
var _blatt := {}                   # {false: Blick rechts, true: Blick links} – leer = ein Blatt für beide
var _am_boden := false             # gefallen: letztes Bild der Sterbezeile bleibt stehen
var stehen_sek := 0.0              # eigene Dauer der Steh-Schleife in echter Zeit (0 = SCHLEIFE_SEK, mit Spieltempo)


func einrichten(daten: Dictionary) -> void:
	daten = Werte.grafik_daten(daten)
	texture = TruppenGrafik.textur(daten)   # wie load(blatt), Stufe 3 mit Kennfarbe am Helmkamm
	_zelle = daten["zelle"]
	_bilder = daten["bilder"]
	_angriff_dauer = daten["angriff_dauer"]
	_angriff_basis = _angriff_dauer
	scale = Vector2.ONE * float(daten["massstab"])
	centered = false
	offset = Vector2(-_zelle / 2.0, -_zelle)   # Fußpunkt = Position des Knotens
	position = Vector2(0, 22)                  # Füße im unteren Teil des Felds
	_massstab = scale.x
	region_enabled = true
	_zeige(0)
	reihen = daten.get("reihen", {})
	if daten.has("blatt_links"):
		_blatt = {false: texture, true: load(str(daten["blatt_links"]))}
	offset.y += float(daten.get("fuss", 0.0))
	_normal = {"tex": texture, "zelle": _zelle, "bilder": _bilder, "y": position.y}


## Neue Grafik: Blatt für die Stellungs-Haltung (Zeile 0/1 Warten, Zeile 2 Schuss mit 8 Bildern).
func setze_haltung(h: Dictionary) -> void:
	_haltung = {"tex": TruppenGrafik.textur(h), "zelle": 48, "bilder": h.get("bilder", [1, 1, 8]), "y": float(h["y"])}


## In der Stellung die Haltung zeigen, sonst das normale Blatt.
func haltung(an: bool) -> void:
	if an == _in_haltung or _haltung.is_empty():
		return
	_in_haltung = an
	var h: Dictionary = _haltung if an else _normal
	texture = h["tex"]
	_zelle = h["zelle"]
	_bilder = h["bilder"]
	offset = Vector2(-_zelle / 2.0, -_zelle)
	position.y = h["y"]
	_zeit = 0.0
	_zeige(0)


## Benannte Zeile einmal abspielen (nichts, wenn das Blatt sie nicht hat).
func einmal_name(name: String, sek: float) -> void:
	if reihen.has(name):
		einmal(int(reihen[name]), sek)


## Sterben: Zeile „tod“ einmal, das letzte Bild bleibt stehen, bis steh_auf() kommt.
func stirb(sek: float) -> void:
	_halte = -1
	if reihen.has("tod"):
		einmal(int(reihen["tod"]), sek)
		_am_boden = true


func steh_auf() -> void:
	_am_boden = false
	_angriff_sek = 0.0
	_reihe = STEHEN
	_zeit = 0.0


## Laufen oder Stehen wählen (der Angriff hat Vorrang, bis er durchgelaufen ist).
func bewegt(laeuft: bool) -> void:
	var neu := LAUFEN if laeuft else STEHEN
	if _angriff_sek <= 0.0 and _halte < 0 and neu != _reihe:
		_reihe = neu
		_zeit = 0.0


## Angriffsanimation einmal abspielen, höchstens `max_sek` lang.
func angriff(max_sek: float) -> void:
	_angriff_dauer = minf(_angriff_basis, max_sek)
	_angriff_sek = _angriff_dauer
	_reihe = ANGRIFF
	_zeit = 0.0


## Zeile `reihe` (Q, E oder R) einmal abspielen, `sek` lang; danach Stehen bzw. die gehaltene Schleife.
func einmal(reihe: int, sek: float) -> void:
	if reihe >= _bilder.size():
		return
	_angriff_dauer = maxf(0.05, sek)
	_angriff_sek = _angriff_dauer
	_reihe = reihe
	_zeit = 0.0


## Zeile `reihe` als Schleife halten (statt Stehen/Laufen), -1 = aufheben.
func halte(reihe: int) -> void:
	_halte = reihe if reihe < _bilder.size() else -1
	if _angriff_sek <= 0.0:
		_reihe = _halte if _halte >= 0 else STEHEN
		_zeit = 0.0


func _process(delta: float) -> void:
	_zeit += delta
	if hoehe != 0.0 or _gehoben:
		position.y = _fuss_y - hoehe   # Schweben
		_gehoben = hoehe != 0.0
	if atmen > 0.0:
		scale.y = _massstab * (1.0 + atmen * sin(_zeit * TAU / 2.4)) if _reihe == STEHEN else _massstab
	if _reihe == ANGRIFF or (_reihe >= Q and _angriff_sek > 0.0):
		_angriff_sek -= delta
		if _angriff_sek <= 0.0 and _am_boden:
			_angriff_sek = 0.001
			_zeige(_bilder[_reihe] - 1)
			return
		if _angriff_sek <= 0.0:
			_reihe = _halte if _halte >= 0 else STEHEN
			_zeit = 0.0
		else:
			_zeige(mini(int(_zeit / _angriff_dauer * _bilder[_reihe]), _bilder[_reihe] - 1))
			return
	var n: int = _bilder[_reihe]
	if _reihe == STEHEN and stehen_sek > 0.0:   # ruhig, auch bei Tempo ×3 (echte Zeit statt Spielzeit)
		_zeige(int(Time.get_ticks_msec() / 1000.0 / stehen_sek * n) % n)
		return
	_zeige(int(_zeit / (SCHLEIFE_SEK[_reihe] if _reihe < SCHLEIFE_SEK.size() else 0.3) * n) % n)


func _zeige(bild: int) -> void:
	bild = mini(bild, int(_bilder[_reihe]) - 1)
	if not _blatt.is_empty() and texture != _blatt[flip_h]:
		texture = _blatt[flip_h]
	region_rect = Rect2(bild * _zelle, _reihe * _zelle, _zelle, _zelle)
