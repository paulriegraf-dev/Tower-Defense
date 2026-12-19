class_name BefehlSchild
extends RefCounted
## Befehl 24 – der Schild um das Technoclan-HQ: hohe Wabenkuppel in Violett und eine Lichtsäule darüber, die man auch
## vom Myriaden-HQ aus sieht. Nur das Bild; die Grenze im Spiel bleibt Order24.SCHILD_RADIUS (HQ-Schild: erster Eintrag).
## Beide Shader sind die vorhandenen (HdKuppel, BrakkLandung), im Browser also schon vorgewärmt.

const HOCH := 1.05                # Höhe der Kuppel im Verhältnis zum Radius
const SAEULE_HOCH := 16.0
const SAEULE_BREIT := 0.6


static func bauen(eltern: Node3D, ort: Vector3, radius: float) -> MeshInstance3D:
	var kuppel := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = 1.0
	kugel.height = 2.0
	kugel.radial_segments = 48
	kugel.rings = 24
	kuppel.mesh = kugel
	var m := ShaderMaterial.new()
	m.shader = HdKuppel.shader()
	var f := Order24.TECHNO_FARBE
	m.set_shader_parameter("eis0", f.darkened(0.5))
	m.set_shader_parameter("eis1", f.darkened(0.15))
	m.set_shader_parameter("eis2", f.lightened(0.15))
	m.set_shader_parameter("eis3", f.lightened(0.7))
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("wabe", HdKuppel.WABE_FELDER * 1.6)
	m.set_shader_parameter("px", HdKuppel.PX_FELDER)
	m.set_shader_parameter("spalten", roundf(HdKuppel.spalten_fuer(radius) / 1.6))
	kuppel.material_override = m
	kuppel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kuppel.position = ort
	kuppel.scale = Vector3(radius, radius * HOCH, radius)
	eltern.add_child(kuppel)
	var zyl := CylinderMesh.new()
	zyl.top_radius = SAEULE_BREIT * 0.4
	zyl.bottom_radius = SAEULE_BREIT
	zyl.height = SAEULE_HOCH
	zyl.radial_segments = 16
	zyl.rings = 0
	zyl.cap_top = false
	zyl.cap_bottom = false
	var saeule := MeshInstance3D.new()
	saeule.mesh = zyl
	var sm := ShaderMaterial.new()
	sm.shader = BrakkLandung._shader(BrakkLandung.SAEULE_SHADER)
	sm.set_shader_parameter("farbe", f)
	sm.set_shader_parameter("farbe2", f.lightened(0.5))
	sm.set_shader_parameter("unten", 0.0)
	saeule.material_override = sm
	saeule.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	saeule.scale = Vector3(1.0 / radius, 1.0 / (radius * HOCH), 1.0 / radius)
	saeule.position.y = 1.0 + SAEULE_HOCH * 0.5 / (radius * HOCH)
	kuppel.add_child(saeule)
	return kuppel


## `auf` 0 = ruhig (vor dem Verrat), 1 = hochgefahren; dazwischen darf es überschwingen.
static func pflegen(kuppel: MeshInstance3D, auf: float) -> void:
	var zeit := float(Time.get_ticks_msec()) * 0.001
	(kuppel.material_override as ShaderMaterial).set_shader_parameter("puls", lerpf(1.0, 1.4, auf) + 0.1 * sin(zeit * 2.0))
	var sm := (kuppel.get_child(0) as MeshInstance3D).material_override as ShaderMaterial
	sm.set_shader_parameter("lauf", zeit)
	sm.set_shader_parameter("staerke", lerpf(0.4, 0.75, auf) + 0.05 * sin(zeit * 1.3))
