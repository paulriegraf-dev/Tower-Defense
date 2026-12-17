class_name EgoGefuehl
extends RefCounted
## Bewegungsgefühl der Ego-/Schultersicht (alle Helden): Beschleunigen und Abbremsen statt sofort voller Geschwindigkeit,
## weniger Lenkung in der Luft, Coyote-Zeit (kurz nach der Kante noch springen), Sprungpuffer (kurz vor der Landung
## gedrückt = Sprung beim Aufsetzen) und Zielreibung (Maus wird über einem Gegner etwas träger). Werte: Werte.EGO_*.
## Schalter im Pausenmenü: „Bewegungsglättung“ (aus = alte, direkte Bewegung) und „Zielhilfe (Maus)“.
## Zweite Runde (Werte.GEFUEHL_*): variable Sprunghöhe, reagierendes Fadenkreuz, Zoom beim Zielen in der Schulter,
## Obergrenze für Treffer-Stopps je Sekunde.

const GLATT := "ego_bewegung_glatt"
const REIBUNG := "ego_ziel_reibung"

var ego: EgoModus
var v := Vector2.ZERO        # Laufgeschwindigkeit (Felder/s, x und z)
var coyote := 0.0            # Restzeit, in der ein Sprung noch als vom Boden gilt
var puffer := 0.0            # Restzeit eines zu früh gedrückten Sprungs
var _kreuz_bild := -1
var _kreuz_gegner := false
var zoom := 0.0              # Grad, um die das Sichtfeld gerade enger ist (Schulter, Zielen)
var _offen := 0.0            # Fadenkreuz-Öffnung 0..1
var _stopps: Array = []      # [Endzeit ms, Dauer s] der Treffer-Stopps der letzten Sekunde


func _init(e: EgoModus) -> void:
	ego = e


static func glatt() -> bool:
	return bool(Profil.einstellung(GLATT, true))


## Geschwindigkeit dieses Schritts aus dem Laufziel: mit Glättung beschleunigt/bremst sie, in der Luft schwächer.
func glaette(ziel: Vector2, dt: float, in_luft: bool) -> Vector2:
	if not glatt():
		v = ziel
		return v
	var a := Werte.EGO_BREMSEN if ziel == Vector2.ZERO else Werte.EGO_BESCHLEUNIGUNG
	if in_luft:
		a *= Werte.EGO_LUFT_STEUERUNG
	v = v.move_toward(ziel, a * dt)
	return v


## Je Bild (Echtzeit): Puffer läuft ab; am Boden ist die Coyote-Zeit voll.
func weiter(dt: float, am_boden: bool) -> void:
	puffer = maxf(0.0, puffer - dt)
	coyote = Werte.EGO_COYOTE if am_boden else maxf(0.0, coyote - dt)


## Mausempfindlichkeit: über einem Gegner etwas geringer (nur mit Maus, abschaltbar).
func maus_faktor() -> float:
	if ego.touch != null or not bool(Profil.einstellung(REIBUNG, true)):
		return 1.0
	var bild := Engine.get_process_frames()
	if bild != _kreuz_bild:
		_kreuz_bild = bild
		_kreuz_gegner = _gegner_im_kreuz()
	return Werte.EGO_ZIEL_REIBUNG if _kreuz_gegner else 1.0


func _gegner_im_kreuz() -> bool:
	var k := ego.hd.kamera
	var von := k.global_position
	var r := -k.global_transform.basis.z
	for g: Variant in ego.spiel.gegner:
		if not is_instance_valid(g):
			continue
		var m := ego._ziel_mitte(g as Gegner)
		var t := (m - von).dot(r)
		if t <= 0.0 or t > EgoModus.SCHUSS_WEITE:
			continue
		if (von + r * t).distance_to(m) <= ego._ziel_radius(g as Gegner, 0.3) * Werte.EGO_ZIEL_REIBUNG_RAND:
			return true
	return false


## Leertaste losgelassen: im Steigen wird der Sprung kürzer (kurz tippen = kleiner Hüpfer).
func sprung_los() -> void:
	if Werte.GEFUEHL_SPRUNG_KURZ < 1.0 and ego.steig > 0.0 and ego._klettern < 0.0:
		ego.steig *= Werte.GEFUEHL_SPRUNG_KURZ


## Je Bild (Echtzeit): Zoom beim Zielen und Öffnung des Fadenkreuzes nachführen.
func weiter2(dt: float) -> void:
	var ziel := Werte.GEFUEHL_ZOOM if ego.schulter_an() and zielt() else 0.0
	zoom = lerpf(zoom, ziel, 1.0 - exp(-12.0 * dt))
	var soll := 0.0
	if Werte.GEFUEHL_KREUZ:
		soll = clampf(v.length() / 3.0 * 0.5 + (0.5 if ego.hoehe > ego._boden() + 0.05 else 0.0) + ego._kick * 12.0, 0.0, 1.0)
	_offen = move_toward(_offen, soll, dt * (8.0 if soll > _offen else 4.0))   # auf schnell, zu langsamer


## Zielt der Spieler gerade (rechte Maustaste, Ladestrahl, Pauls Zielmodus, Dauerfeuer)?
func zielt() -> bool:
	if ego.touch == null and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		return true
	return ego._feuer or ego._glut() > 0.0 or (ego.kit != null and ego.kit.get("zielt") == true)


## Zusätzliche Lücke des Fadenkreuzes in Fadenkreuz-Bildpunkten (0 … 3).
func kreuz_luecke() -> float:
	return 3.0 * _offen


## Darf ein Treffer-Stopp von `dauer` Sekunden jetzt noch? Höchstens GEFUEHL_STOP_JE_SEK je Sekunde.
func stopp_erlaubt(dauer: float) -> bool:
	if Werte.GEFUEHL_STOP_JE_SEK <= 0.0:
		return true
	var jetzt := Time.get_ticks_msec()
	var summe := 0.0
	var noch: Array = []
	for st: Array in _stopps:
		if jetzt - int(st[0]) < 1000:
			noch.append(st)
			summe += float(st[1])
	_stopps = noch
	if summe + dauer > Werte.GEFUEHL_STOP_JE_SEK + 0.0001:
		return false
	_stopps.append([jetzt, dauer])
	return true
