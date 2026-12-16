class_name EgoGefuehl
extends RefCounted
## Bewegungsgefühl der Ego-/Schultersicht (alle Helden): Beschleunigen und Abbremsen statt sofort voller Geschwindigkeit,
## weniger Lenkung in der Luft, Coyote-Zeit (kurz nach der Kante noch springen), Sprungpuffer (kurz vor der Landung
## gedrückt = Sprung beim Aufsetzen) und Zielreibung (Maus wird über einem Gegner etwas träger). Werte: Werte.EGO_*.
## Schalter im Pausenmenü: „Bewegungsglättung“ (aus = alte, direkte Bewegung) und „Zielhilfe (Maus)“.

const GLATT := "ego_bewegung_glatt"
const REIBUNG := "ego_ziel_reibung"

var ego: EgoModus
var v := Vector2.ZERO        # Laufgeschwindigkeit (Felder/s, x und z)
var coyote := 0.0            # Restzeit, in der ein Sprung noch als vom Boden gilt
var puffer := 0.0            # Restzeit eines zu früh gedrückten Sprungs
var _kreuz_bild := -1
var _kreuz_gegner := false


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
