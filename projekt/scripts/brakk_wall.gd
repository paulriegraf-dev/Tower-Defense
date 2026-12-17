class_name BrakkWall
extends RefCounted
## Wallring – Lichtkuppel der Lichtsäule und Notschild (Stufe 3). Teil von ego_modus.gd (`ego.wall`).
##  - Lichtsäule mit aktivem Wallring: am Einschlag eine Lichtkuppel (KUPPEL_RADIUS Felder, RINGE bollwerk "kuppel_sek").
##    Steht Brakk darin, nimmt er KUPPEL_SCHUTZ weniger Schaden (mal dem Ringschutz). Gegner werden nicht aufgehalten.
##  - Notschild (RINGE bollwerk "notschild", Stufe 3): fällt Brakk durch einen Treffer unter NOTSCHILD_SCHWELLE seines
##    Lebens, nimmt er NOTSCHILD_SEK keinen Schaden; danach NOTSCHILD_ABKLING. Nicht während Landung oder Verrat-Sequenz.
## Zeiten in Echtzeit (wie Brakks Fähigkeiten). Kommandant.nimm_schaden ruft schaden_faktor() und nach_treffer().
## Bild: die Waben-Kuppel des Schildgenerators (HdKuppel.shader) in der Farbe des Wallrings.

const KUPPEL_RADIUS := 2.0           # Felder
const KUPPEL_SCHUTZ := 0.40          # Brakk in der Kuppel: so viel weniger Schaden
const NOTSCHILD_SCHWELLE := 0.30     # Anteil des Lebens
const NOTSCHILD_SEK := 2.0
const NOTSCHILD_ABKLING := 45.0
const BLASE_RADIUS := 0.9            # Felder, Blase um Brakk (die Kamera steht darin)
const BLASE_HOEHE := 0.4             # Mitte der Blase über dem Boden (Felder)

var ego: EgoModus
var kuppeln: Array = []              # [Mitte (2D), bis (ms), MeshInstance3D oder null]
var schild_bis := 0                  # ms: bis dahin Notschild
var schild_bereit_ab := 0            # ms: ab dann kann der Notschild wieder auslösen
var _blase: MeshInstance3D = null
var _leben_vorher := -1.0            # Leben des Anführers vor dem Treffer (nur mit Kit, für dessen Schild)


func _init(e: EgoModus) -> void:
	ego = e


func _jetzt() -> int:
	return Time.get_ticks_msec()


## Lichtsäule mit aktivem Wallring: Kuppel am Einschlag, Dauer nach der Stufe des aktiven Rings.
func kuppel(p: Vector2) -> void:
	var f := ego.brakk.fortschritt
	var sek := float(f.brakk_wert_aktiv("kuppel_sek", BrakkFortschritt.RINGE["bollwerk"]["brakk_stufen"][0]["kuppel_sek"])) if f != null else 3.0
	var bild := _kuppel_bild(p, KUPPEL_RADIUS, HdKuppel.HOEHE, 0.0)
	kuppeln.append([p, _jetzt() + int(sek * 1000.0), bild])


func in_kuppel(p: Vector2) -> bool:
	for k: Array in kuppeln:
		if _jetzt() < int(k[1]) and (k[0] as Vector2).distance_to(p) <= KUPPEL_RADIUS * Werte.ZELLE:
			return true
	return false


func schild_an() -> bool:
	return _jetzt() < schild_bis


## Rest der Abklingzeit des Notschilds in Sekunden (0 = bereit) – für die Ringleiste.
func schild_rest() -> float:
	return maxf(0.0, (schild_bereit_ab - _jetzt()) / 1000.0)


## Kommandant.nimm_schaden, vor dem Abzug: 0 = Notschild, sonst Faktor der Kuppel.
func schaden_faktor(pos: Vector2) -> float:
	_leben_vorher = ego.brakk.leben if ego.kit != null else -1.0
	if schild_an():
		return 0.0
	return 1.0 - KUPPEL_SCHUTZ if in_kuppel(pos) else 1.0


## Kommandant.nimm_schaden, nach dem Abzug: Notschild auslösen?
func nach_treffer(k: Kommandant) -> void:
	if ego.schulter != null:
		ego.schulter.treffer()   # Schulterfigur zuckt
	if ego.kit != null and _leben_vorher >= 0.0:
		ego.kit.nach_treffer(k, _leben_vorher - k.leben)   # z. B. Schild der Sonde 7 fängt den Verlust ab
		_leben_vorher = -1.0
	var f := k.fortschritt
	if f == null or not bool(f.brakk_wert("notschild", false)) or k.leben <= 0.0 or k.leben >= k.max_leben * NOTSCHILD_SCHWELLE:
		return
	if _jetzt() < schild_bereit_ab or ego.landet() or (ego.spiel.order24 != null and ego.spiel.order24.sperrt_steuerung()):
		return
	schild_bis = _jetzt() + int(NOTSCHILD_SEK * 1000.0)
	schild_bereit_ab = _jetzt() + int(NOTSCHILD_ABKLING * 1000.0)
	Ton.spiele(ego.spiel, "schild_auf", 2.0, 0.0, "tc-arc")
	ego.spiel.melde(tr("Notschild!"), 1.5)
	print("BRAKK Notschild bei %.0f / %.0f Leben" % [k.leben, k.max_leben])


## Jedes Bild (ego._process).
func weiter(_echt: float) -> void:
	var jetzt := _jetzt()
	for k: Array in kuppeln:
		if jetzt >= int(k[1]) and is_instance_valid(k[2]):
			(k[2] as Node3D).queue_free()
	kuppeln = kuppeln.filter(func(k: Array) -> bool: return jetzt < int(k[1]))
	if schild_an():
		if not is_instance_valid(_blase):
			_blase = _kuppel_bild(ego.brakk.position, BLASE_RADIUS, 1.0, BLASE_HOEHE)
		if is_instance_valid(_blase):
			_blase.position = ego._zu3d(ego.brakk.position, BLASE_HOEHE + (ego.hd.H if ego.hd.ist_hoch(ego.karte.zelle_bei(ego.brakk.position)) else 0.0))
			(_blase.material_override as ShaderMaterial).set_shader_parameter("puls", 0.8 + 0.2 * sin(jetzt / 80.0))
	elif is_instance_valid(_blase):
		_blase.queue_free()
		_blase = null


## Halbtransparente Waben-Kuppel (Shader des Schildgenerators) in der Farbe des Wallrings. null ohne 3D-Ansicht.
func _kuppel_bild(p: Vector2, radius: float, stauchung: float, ueber_boden: float) -> MeshInstance3D:
	if ego.hd == null:
		return null
	var mi := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = 1.0
	kugel.height = 2.0
	kugel.radial_segments = 32
	kugel.rings = 16
	mi.mesh = kugel
	var mat := ShaderMaterial.new()
	mat.shader = HdKuppel.shader()
	var farbe: Color = Einheit.ABZEICHEN["bollwerk"]
	mat.set_shader_parameter("eis0", farbe.darkened(0.45))
	mat.set_shader_parameter("eis1", farbe.darkened(0.2))
	mat.set_shader_parameter("eis2", farbe)
	mat.set_shader_parameter("eis3", farbe.lightened(0.6))
	var spalten := HdKuppel.spalten_fuer(radius)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("wabe", HdKuppel.WABE_FELDER)
	mat.set_shader_parameter("px", HdKuppel.PX_FELDER)
	mat.set_shader_parameter("spalten", spalten)
	mat.set_shader_parameter("puls", 0.9)
	mat.set_shader_parameter("bruch", -1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ego.hd.add_child(mi)
	mi.position = ego._zu3d(p, ueber_boden + (ego.hd.H if ego.hd.ist_hoch(ego.karte.zelle_bei(p)) else 0.0))
	mi.scale = Vector3(radius, radius * stauchung, radius)
	return mi


## Beim Verlassen der Ego-Sicht.
func aufraeumen() -> void:
	for k: Array in kuppeln:
		if is_instance_valid(k[2]):
			(k[2] as Node3D).queue_free()
	kuppeln.clear()
	if is_instance_valid(_blase):
		_blase.queue_free()
	_blase = null
