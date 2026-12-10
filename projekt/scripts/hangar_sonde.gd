class_name HangarSonde
extends Node3D
## 9.12. (Paul): Auftritt von Sonde 7 im Hangar – einmal je Spielstart, nach der Schau. Das mittlere Tor hinter dem Podest
## fährt hoch, wer oben steht, tritt zur Seite, Sonde 7 schwebt aus dem Tor aufs Podest und landet; die Reihen davor
## salutieren (Salut-Bilder `<blatt>_salut.png`, PixelLab). Danach schließt das Tor, Sonde 7 bleibt oben stehen.
## Ein Klick oder eine Taste überspringt den Auftritt (Endstand sofort). hangar.gd ruft weiter() und zeichnet das Namensschild.

const BLATT := "res://assets/neu/truppen/sonde_boss_front.png"   # Sonde 7 von vorn (SondeBossBild, Zellen 80)
const ZELLE := 80
const FUSS_LEER := 14
const PIXEL := 0.064
const ZEILE_STEHEN := 0
const ZEILE_SCHWEBEN := 3
const ZEILE_LANDEN := 8
const BILDER := 9
const TOR_AUF := [0.3, 1.8]        # Sekunden: Tor fährt hoch
const PLATZ_AB := 0.6              # oben treten sie zur Seite
const FLUG := [1.5, 3.4]           # aus dem Tor bis über das Podest
const LANDUNG := [3.4, 4.0]
const SALUT := [3.7, 6.6]
const TOR_ZU := [4.6, 5.8]
const ENDE := 6.8
const START := Vector3(0.0, 0.7, -9.55)
const ZIEL := Vector3(0.0, 2.35, -6.05)
const SCHWEBE := 0.55               # so hoch über dem Podest, bevor sie landet

static var gezeigt := false         # einmal je Spielstart

var hangar: Node = null
var tor: MeshInstance3D = null      # mittleres Tor (hangar._raum)
var licht: MeshInstance3D = null    # Schein im offenen Tor
var bild: Sprite3D = null
var t := -1.0                       # -1: noch nicht begonnen
var fertig := false
var _platz_frei := false


func einrichten(p_hangar: Node, p_tor: MeshInstance3D) -> void:
	hangar = p_hangar
	tor = p_tor
	var tex := load(BLATT) as Texture2D if ResourceLoader.exists(BLATT) else null
	if tex == null or tor == null:
		fertig = true
		return
	licht = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(4.9, 5.1)
	licht.mesh = q
	var stoff := StandardMaterial3D.new()
	stoff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stoff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stoff.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	stoff.albedo_color = Color(0.62, 0.45, 1.0, 0.0)
	licht.material_override = stoff
	licht.position = Vector3(0.0, 2.6, -9.86)
	add_child(licht)
	bild = Sprite3D.new()
	bild.texture = tex
	bild.region_enabled = true
	bild.region_rect = Rect2(0, 0, ZELLE, ZELLE)
	bild.pixel_size = PIXEL
	bild.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bild.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	bild.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	bild.offset = Vector2(0, ZELLE / 2.0 - FUSS_LEER)   # Füße am Ursprung
	bild.position = START
	bild.visible = false
	add_child(bild)


## Soll der Auftritt jetzt beginnen? (einmal je Spielstart, nicht ohne Bild)
func soll() -> bool:
	return not fertig and t < 0.0 and not gezeigt


func start() -> void:
	if fertig:
		return
	gezeigt = true
	t = 0.0


func laeuft() -> bool:
	return t >= 0.0 and not fertig


## Sichtbar oben auf dem Podest (für das Namensschild).
func steht() -> bool:
	return bild != null and bild.visible


func ueberspringen() -> void:
	if not laeuft():
		return
	t = ENDE
	weiter(0.0)


func weiter(dt: float) -> void:
	if t < 0.0 or bild == null:
		return
	if fertig:
		bild.region_rect = Rect2(0, ZEILE_STEHEN * ZELLE, ZELLE, ZELLE)
		return
	t += dt
	# Tor: hoch, später wieder zu (die Oberkante bleibt, die Unterkante fährt)
	var auf := _anteil(TOR_AUF) - _anteil(TOR_ZU)
	var s := maxf(0.04, 1.0 - auf)
	tor.scale.y = s
	tor.position.y = 5.2 - 2.6 * s
	(licht.material_override as StandardMaterial3D).albedo_color.a = 0.55 * auf
	if t >= PLATZ_AB and not _platz_frei:
		_platz_frei = true
		hangar.sonde_platz()
		Ton.spiele(hangar, "ui-fenster-auf", -4.0, 0.0, "ui-klick")
	# Flug aus dem Tor, Landung auf dem Podest
	if t >= FLUG[0]:
		bild.visible = true
		var oben := ZIEL + Vector3(0, SCHWEBE, 0)
		if t < FLUG[1]:
			var a := _glatt(_anteil(FLUG))
			bild.position = START.lerp(oben, a)
			bild.region_rect = Rect2((int(t * 12.0) % BILDER) * ZELLE, ZEILE_SCHWEBEN * ZELLE, ZELLE, ZELLE)
		elif t < LANDUNG[1]:
			var a := _anteil(LANDUNG)
			bild.position = oben.lerp(ZIEL, a)
			bild.region_rect = Rect2(mini(BILDER - 1, int(a * BILDER)) * ZELLE, ZEILE_LANDEN * ZELLE, ZELLE, ZELLE)
		else:
			bild.position = ZIEL
			bild.region_rect = Rect2(0, ZEILE_STEHEN * ZELLE, ZELLE, ZELLE)
	hangar.sonde_salut(t >= SALUT[0] and t < SALUT[1])
	if t >= LANDUNG[1] and t - dt < LANDUNG[1]:
		Befehl24Objekte.funken(hangar._welt, ZIEL + Vector3(0, 0.1, 0.2), Color("c8a8ff"))
		Ton.spiele(hangar, Befehl24Objekte.beam_klang(), -8.0)
	if t >= ENDE:
		fertig = true
		hangar.sonde_salut(false)
		bild.position = ZIEL
		bild.region_rect = Rect2(0, ZEILE_STEHEN * ZELLE, ZELLE, ZELLE)
		tor.scale.y = 1.0
		tor.position.y = 2.6
		(licht.material_override as StandardMaterial3D).albedo_color.a = 0.0


func _anteil(von_bis: Array) -> float:
	return clampf((t - float(von_bis[0])) / (float(von_bis[1]) - float(von_bis[0])), 0.0, 1.0)


static func _glatt(a: float) -> float:
	return a * a * (3.0 - 2.0 * a)
