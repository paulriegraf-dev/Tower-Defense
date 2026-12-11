class_name Granate
extends RefCounted
## Granate des Granatwerfers (Sonde 7s Luftschlag, Pauls Granatwerfer-Trank): Körper und Leuchtspur. Flug und
## Einschlag rechnet jeder Held selbst (Ringe, Ziele).

const SCHWERE := 9.0   # Felder/s² – die Granate fliegt im Bogen


## Körper: dunkle Hülle, leuchtender Kern und ein Leuchtband in `farbe`; [wurzel, dreh]. `wurzel` zeigt in
## Flugrichtung (-Z), `dreh` dreht sich im Flug um die Längsachse.
static func koerper(ego: EgoModus, farbe: Color) -> Array:
	var wurzel := Node3D.new()
	var dreh := Node3D.new()
	wurzel.add_child(dreh)
	var huelle := MeshInstance3D.new()
	var zyl := CylinderMesh.new()
	zyl.top_radius = 0.065
	zyl.bottom_radius = 0.085
	zyl.height = 0.22
	zyl.radial_segments = 6   # eckig wie die Trommelzellen
	huelle.mesh = zyl
	huelle.material_override = ego._leucht(Color("2a2238"), 1.0, 0.0)
	huelle.rotation_degrees = Vector3(90.0, 0.0, 0.0)   # Zylinderachse (Y) in Flugrichtung (-Z)
	dreh.add_child(huelle)
	var kern := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = 0.06
	kugel.height = 0.12
	kern.mesh = kugel
	kern.material_override = ego._leucht(farbe.lightened(0.5), 1.0, 4.0)
	kern.position = Vector3(0, 0, -0.12)   # Spitze vorn
	dreh.add_child(kern)
	var band := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.08
	tor.outer_radius = 0.1
	tor.rings = 8
	tor.ring_segments = 6
	band.mesh = tor
	band.material_override = ego._leucht(farbe, 0.95, 3.0)
	band.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	band.position = Vector3(0, 0, 0.03)
	dreh.add_child(band)
	return [wurzel, dreh]


## Leuchtspur hinter der Granate (doppelt: Saum und heller Kern), ab und zu ein Funke. `gs`: {p, farbe, spur, funke}.
static func spur(ego: EgoModus, gs: Dictionary, dt: float) -> void:
	ego.fx.strahl(gs.get("spur", gs["p"]), gs["p"], gs["farbe"], 0.07, 0.35)
	ego.fx.strahl(gs.get("spur", gs["p"]), gs["p"], Color.WHITE.lerp(gs["farbe"], 0.3), 0.025, 0.18)
	gs["spur"] = gs["p"]
	gs["funke"] = float(gs.get("funke", 0.0)) + dt
	if float(gs["funke"]) > 0.07:
		gs["funke"] = 0.0
		ego.fx._einschlag(gs["p"], gs["farbe"], 0.45)


## Lage im Flug: zeigt in Flugrichtung, dreht sich um die Längsachse.
static func ausrichten(gs: Dictionary, dt: float) -> void:
	var k: Node3D = gs["knoten"]
	k.position = gs["p"]
	var vv: Vector3 = gs["v"]
	if vv.length() > 0.01:
		k.look_at(gs["p"] + vv, Vector3.UP if absf(vv.normalized().y) < 0.98 else Vector3.RIGHT)
	(gs["dreh"] as Node3D).rotate_z(dt * 14.0)
