class_name EgoLebendig
extends RefCounted
## Helden lebendig in der Ego-Sicht (Werte.HL_EGO): eigene Handgeste je Taste, Atmen im Stehen, Landedelle nach
## Fallhöhe, Schrittgeräusch je Untergrund im Takt von EgoModus._gang, Eingabepuffer kurz vor dem Abklingende
## ([Shift], [Q], [R]: bis PUFFER Sekunden vorher gedrückt = löst bei Bereitschaft aus; früher = Ton und Wackeln des
## Kästchens), Aufblitzen des Kästchens, wenn es bereit wird. Kamera: nur die stärkste Bewegung (Wippen, Landedelle,
## Wackeln) wirkt, Stärke nach der Einstellung „Kamerawackeln“; Mausempfindlichkeit als eigene Einstellung.

const WACKELN := "ego_kamerawackeln"        # 100 / 50 / 0 (Prozent)
const MAUS := "ego_mausempfindlichkeit"      # 25 … 300 (Prozent)
const PUFFER := 0.2
const PUFFER_TASTEN := ["shift", "Q", "R"]
const BLITZ := 0.35
const GESTE := 0.32

## Je Taste eine eigene Handgeste: [Versatz in Waffen-Bildpunkten am Höhepunkt, Drehung (Bogenmaß)].
const GESTEN := {
	"leertaste": [Vector2(0, -6), 0.0],      # Sprung: Hände kurz hoch
	"shift": [Vector2(-10, 8), -0.12],       # Rolle/Dash: zur Seite gerissen
	"Q": [Vector2(0, -10), 0.08],            # vorgestoßen
	"E": [Vector2(-6, -4), -0.06],           # nach links oben gewunken
	"R": [Vector2(0, 12), 0.0],              # tief geholt (Ulti, Zauber)
	"V": [Vector2(6, -6), 0.1],              # nach rechts oben gedreht
	"X": [Vector2(0, -4), 0.18],             # gedreht
	"C": [Vector2(4, 6), -0.08],             # geworfen nach unten
	"F": [Vector2(0, 4), 0.0],               # zugegriffen
}

var ego: EgoModus
var _geste := ""
var _geste_t := 9.0
var _atem := 0.0
var _schritt := 0
var _rest := {}          # Art → [Rest 0..1 im letzten Bild, geschätzte Abnahme je Sekunde]
var _puffer := {}        # Art → Taste, die bei Bereitschaft auslöst
var _blitz := {}         # Art → Restzeit des Aufblitzens
var _wackel := {}        # Art → Restzeit des Wackelns (zu früh gedrückt)


func _init(e: EgoModus) -> void:
	ego = e


static func wackeln() -> float:
	return float(Profil.einstellung(WACKELN, 100)) / 100.0 if Werte.HL_EGO else 1.0


static func maus() -> float:
	return float(Profil.einstellung(MAUS, 100)) / 100.0 if Werte.HL_EGO else 1.0


static func wackeln_weiter() -> void:
	var w := int(Profil.einstellung(WACKELN, 100))
	Profil.setze_einstellung(WACKELN, 50 if w == 100 else (0 if w == 50 else 100))


static func maus_aendern(d: int) -> void:
	Profil.setze_einstellung(MAUS, clampi(int(Profil.einstellung(MAUS, 100)) + d, 25, 300))


## Je Bild (Echtzeit).
func weiter(dt: float) -> void:
	if not Werte.HL_EGO:
		return
	_geste_t += dt
	_atem += dt
	var schritt := floori(ego._gang / PI)   # ein Schritt je halber Wipp-Welle, wie das Kamerawippen
	if schritt != _schritt:
		_schritt = schritt
		if ego._geht and ego.hoehe <= ego._boden() + 0.001:
			Ton.spiele(ego.spiel, "schritt_" + _untergrund(), -14.0, 0.0, "")
	for k: Variant in _blitz.keys():
		_blitz[k] = float(_blitz[k]) - dt
	for k: Variant in _wackel.keys():
		_wackel[k] = float(_wackel[k]) - dt
	if ego.anzeige == null:
		return
	for e: Array in ego.anzeige._leiste_eintraege():
		var art: String = e[0]
		var rest := clampf(float(e[2]), 0.0, 1.0)
		var alt: Array = _rest.get(art, [rest, 0.0])
		var abnahme := float(alt[1])
		if dt > 0.0 and rest < float(alt[0]) and rest > 0.0:
			abnahme = lerpf(abnahme, (float(alt[0]) - rest) / dt, 0.3) if abnahme > 0.0 else (float(alt[0]) - rest) / dt
		_rest[art] = [rest, abnahme]
		if float(alt[0]) > 0.0 and rest <= 0.0:
			_blitz[art] = BLITZ
			if _puffer.has(art):
				var taste: String = _puffer[art]
				_puffer.erase(art)
				ego._aktion(taste, true)
				ego._aktion(taste, false)
			else:
				Ton.spiele(ego.spiel, "bereit_ping", -16.0, 0.0, "")


## Taste gedrückt (vor der eigentlichen Aktion): true = im Puffer, die Aktion folgt bei Bereitschaft.
func taste(taste_name: String) -> bool:
	if not Werte.HL_EGO:
		return false
	if GESTEN.has(taste_name):
		_geste = taste_name
		_geste_t = 0.0
	if not taste_name in PUFFER_TASTEN:
		return false
	var was := str((Werte.ANFUEHRER_EGO[ego.anfuehrer()]["tasten"] as Dictionary).get(taste_name, ""))
	if not _rest.has(was):
		return false
	var rest := _rest_jetzt(was)   # frisch gelesen: ein Abklingen kann seit dem letzten Bild zurückgesetzt sein
	if rest <= 0.0:
		return false
	var abnahme := float(_rest[was][1])
	var sek := rest / abnahme if abnahme > 0.0 else 99.0
	if sek <= PUFFER:
		_puffer[was] = taste_name
		return true
	_wackel[was] = 0.25
	Ton.spiele(ego.spiel, "ui-gesperrt", -10.0)
	return false


func _rest_jetzt(was: String) -> float:
	for e: Array in ego.anzeige._leiste_eintraege():
		if str(e[0]) == was:
			return clampf(float(e[2]), 0.0, 1.0)
	return 0.0


## Kästchen der Leiste: [Aufblitzen 0..1, Wackeln in Bildschirmpunkten].
func kaestchen(art: String) -> Array:
	var b := clampf(float(_blitz.get(art, 0.0)) / BLITZ, 0.0, 1.0)
	var w := float(_wackel.get(art, 0.0))
	return [b, sin(w * 60.0) * 4.0 * clampf(w / 0.25, 0.0, 1.0) if w > 0.0 else 0.0]


## Zusatz für die Hände (Waffen-Bildpunkte): Atmen im Stehen, Geste der letzten Taste (die Landedelle nach Fallhöhe
## steckt schon in EgoModus._delle).
func hand() -> Vector2:
	if not Werte.HL_EGO:
		return Vector2.ZERO
	var v := Vector2.ZERO
	if not ego._geht:
		v += Vector2(cos(_atem * 0.9) * 0.6, sin(_atem * 1.8) * 1.0)
	return v + _gesten_kurve() * (GESTEN.get(_geste, [Vector2.ZERO, 0.0])[0] as Vector2)


func hand_drehung() -> float:
	if not Werte.HL_EGO:
		return 0.0
	return _gesten_kurve().x * float(GESTEN.get(_geste, [Vector2.ZERO, 0.0])[1])


## Verlauf einer Geste: schnell hin, weich zurück (0 → 1 → 0).
func _gesten_kurve() -> Vector2:
	if _geste_t >= GESTE:
		return Vector2.ZERO
	var t := _geste_t / GESTE
	var k := sin(minf(t / 0.3, 1.0) * PI * 0.5) if t < 0.3 else 1.0 - ease((t - 0.3) / 0.7, 2.0)
	return Vector2(k, k)


func _untergrund() -> String:
	if ego.brakk.oben:
		return "licht" if ego.lichtwerk._auf_bruecke(ego.karte.zelle_bei(ego._fuss2d())) else "stein"
	return "gras"


## Nur die stärkste Kamerabewegung: [Wippen, Delle, Trauma², zufälliges Wackeln], je nach Einstellung gedämpft.
## Die Stärke wird an ihrer größten Auslenkung gemessen (Felder bzw. Bogenmaß × 2 Felder Blickweite).
func kamera(wippen: float, delle: float, w2: float, wackel: float) -> Array:
	if not Werte.HL_EGO:
		return [wippen, delle, w2, wackel]
	var s := wackeln()
	var staerke := [absf(wippen), 0.12 * delle, EgoModus.WACKEL_WINKEL * w2 * 2.0, wackel / Werte.ZELLE * 0.4]
	var beste := 0
	for i in 4:
		if float(staerke[i]) > float(staerke[beste]):
			beste = i
	var aus := [wippen, delle, w2, wackel]
	for i in 4:
		aus[i] = float(aus[i]) * s if i == beste else 0.0
	return aus
