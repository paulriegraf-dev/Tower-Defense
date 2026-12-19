class_name HeldZwilling
extends Node2D
## Meisterstück „Plop-Armee“: der kleine Zwilling eines PliPlops. Er steht vor ihm, rollt mit, trägt dasselbe Bild in klein
## und schießt im selben Takt auf ein eigenes Ziel. Takt und Schaden rechnet weiter() im Simulationsschritt.

const VERSATZ := Vector2(40, 16)

var spiel: Node
var zelle := Karte.KEINE
var groesse := 0.55
var _abkling := 0.3
var _bilder: Array[Sprite2D] = []   # Kasten, zwei Aufsätze, Gesicht – wie beim Großen


static func neu(p_spiel: Node, z: Vector2i, p_groesse: float) -> HeldZwilling:
	var h := HeldZwilling.new()
	h.spiel = p_spiel
	h.zelle = z
	h.groesse = p_groesse
	h.position = p_spiel.karte.mitte(z) + VERSATZ
	for i in 4:
		var s := Sprite2D.new()
		s.centered = false
		s.position = Vector2(0, 22)   # Füße im unteren Teil des Felds, wie die Figuren
		h.add_child(s)
		h._bilder.append(s)
	p_spiel.figuren.add_child(h)
	return h


func weiter(delta: float, anteil: float) -> void:
	var karte: Karte = spiel.karte
	var tf: Turmfeuer = spiel.turmfeuer
	var roll: Vector2 = tf.pp_roll_punkt(zelle)[0]
	position = (roll if roll != Vector2.INF else karte.mitte(zelle)) + VERSATZ
	if not spiel.im_kampf() or roll != Vector2.INF or karte.pp_ko.has(zelle) or not karte.turm_aktiv(zelle):
		return
	var plop: bool = spiel.held_aura.plop(zelle)
	_abkling -= delta * float(spiel.turm_takt(zelle)) * (float(Werte.FIGUR_IRRTUERMER["r"]["takt"]) if plop else 1.0)
	if _abkling > 0.0:
		return
	var von := karte.mitte(zelle) + Vector2(0, -12)   # sieht, was der Große sieht
	var weite := float(karte.turm_wert(zelle, "reichweite")) * Werte.ZELLE * (float(Werte.FIGUR_IRRTUERMER["r"]["weite"]) if plop else 1.0)
	var erstes: Gegner = spiel.gegner_in_reichweite(von, weite, false, zelle)
	if erstes == null:
		_abkling = 0.0
		return
	_abkling = float(karte.turm_wert(zelle, "abklingzeit"))
	var anderes := tf._pp_anderes_ziel(von, weite, [erstes])
	var ziel := erstes if anderes == null else anderes
	spiel.schadensquelle = "turm:pliplop"
	spiel.schuetze = null
	spiel.schadensobjekt = zelle
	spiel.schuss_herkunft = von
	spiel.effekte.leuchtschuss(position, 10.0, ziel.position + Vector2(0, -8), 0.0, FigurIrrtuermer.KERN, 0.08 + position.distance_to(ziel.position) / 3000.0, 4.0)
	ziel.nimm_schaden(float(karte.turm_wert(zelle, "schaden")) * anteil)


func _process(_delta: float) -> void:
	var gross: TurmBild = spiel.turmbilder.get(zelle)
	var vorlagen: Array = [gross._bild, gross._pp_aufsatz, gross._pp_aufsatz2, gross._pp_gesicht] if gross != null else [null, null, null, null]
	for i in 4:
		var b: Sprite2D = vorlagen[i]
		var s := _bilder[i]
		s.visible = b != null and b.visible and b.texture != null
		if not s.visible:
			continue
		s.texture = b.texture
		s.region_enabled = b.region_enabled
		s.region_rect = b.region_rect
		s.offset = b.offset
		s.flip_h = b.flip_h
		s.scale = b.scale * groesse
		s.modulate = b.modulate if i > 0 else b.modulate.lerp(Color("b8f4ff"), 0.35)
