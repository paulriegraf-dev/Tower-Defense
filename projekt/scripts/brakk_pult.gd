class_name BrakkPult
extends Node3D
## Bedienpult der Übungshalle (Schießstand, Gefecht): ein schräges Pult mit Tasten, darüber eine Infotafel, daneben die
## Ergebnistafel. Bedient wird durch Anschauen und [F] (am Handy der Kontextknopf, ego_touch.gd); welche Taste man
## anschaut, sagt `taste_im_blick`. Die gewählte Taste leuchtet (`gewaehlt`), die angeschaute ist hell umrandet.
## Gebaut von BrakkTutorial; die Tasten lösen dort aus (BrakkTutorial.pult_f).

const REICH := 2.6                      # Felder: so nah muss Brakk am Pult stehen
const BLICK_WINKEL := 22.0              # Grad: so genau muss man eine Taste anschauen
const TASTE := Vector3(0.2, 0.05, 0.16)
const HOEHE := 0.68                     # Oberkante des Pults (knapp unter Brakks Augen bei 0,82: in der Ego-Sicht gut im Bild)
const NEIGUNG := 0.35                   # Pultdeckel zum Bediener (+z) geneigt
const ABSTAND := 0.34                   # Tastenabstand (die Schilder darüber dürfen sich nicht berühren)
const METALL := Color("4e6571")
const METALL_DUNKEL := Color("333e48")

var farbe := Color("70d0da")
var tasten: Array = []                  # je Taste {id, text, ort (Vector3), deckel, rahmen, schild, farbe}
var gewaehlt := ""                      # leuchtet dauerhaft (gewählte Stufe)
var im_blick := ""                      # gerade angeschaut (von BrakkTutorial je Bild gesetzt)
var info: Label3D                       # über dem Pult: Stufe, Rekord, Satz
var tafel: Label3D                      # Ergebnistafel
var _blink := 0.0


## Pult an `ort` (Felder, Boden), Vorderseite zeigt nach `zu` (Richtung zum Bediener), Tasten nebeneinander.
func bauen(ort: Vector2, zu: Vector2, liste: Array, p_farbe: Color) -> void:
	farbe = p_farbe
	name = "Pult"   # sprache: fest (Knotenname)
	position = Vector3(ort.x, 0.0, ort.y)
	rotation = Vector3(0, atan2(zu.x, zu.y), 0)   # lokales +z zeigt zum Bediener
	var breit := 0.3 + ABSTAND * float(liste.size())
	_kasten(Vector3(breit, HOEHE - 0.06, 0.42), Vector3(0, (HOEHE - 0.06) / 2.0, 0), METALL_DUNKEL)
	var deck := _kasten(Vector3(breit + 0.06, 0.05, 0.5), Vector3(0, HOEHE, 0.02), METALL)
	deck.rotation.x = NEIGUNG   # schräg zum Bediener
	_kasten(Vector3(breit + 0.08, 0.03, 0.03), Vector3(0, HOEHE - 0.12, 0.25), farbe)   # Leuchtkante
	for i in liste.size():
		var e: Dictionary = liste[i]
		var x := (float(i) - float(liste.size() - 1) / 2.0) * ABSTAND
		var lokal := Vector3(x, HOEHE + 0.06, 0.04)
		var tf: Color = e.get("farbe", farbe)
		var rahmen := _kasten(TASTE + Vector3(0.06, -0.02, 0.06), lokal - Vector3(0, 0.02, 0), Color("0b0a10"))
		rahmen.rotation.x = NEIGUNG
		var deckel := _kasten(TASTE, lokal, tf.darkened(0.25))
		deckel.rotation.x = NEIGUNG
		var schild := _schrift(str(e["text"]), 13, tf)
		schild.position = lokal + Vector3(0, 0.2, 0.06)
		tasten.append({"id": e["id"], "text": e["text"], "lokal": lokal, "deckel": deckel, "rahmen": rahmen, "schild": schild, "farbe": tf})
	info = _schrift("", 22, farbe)
	info.position = Vector3(0, HOEHE + 0.5, -0.1)
	tafel = _schrift("", 24, Color("f0c040"))
	tafel.position = Vector3(0, HOEHE + 0.95, -0.1)
	tafel.visible = false


## Weltort einer Taste (3D).
func ort_von(i: int) -> Vector3:
	return to_global((tasten[i] as Dictionary)["lokal"])


## Welche Taste schaut die Kamera gerade an? [id, Winkel in Grad, Abstand in Feldern] oder [] (keine in Reichweite/Blick).
func taste_im_blick(kamera: Camera3D, fuss: Vector2) -> Array:
	if not visible or kamera == null:
		return []
	var abstand := fuss.distance_to(Vector2(position.x, position.z))
	if abstand > REICH:
		return []
	var vorn := -kamera.global_basis.z
	var beste: Array = []
	for i in tasten.size():
		var zu := ort_von(i) - kamera.global_position
		var w := rad_to_deg(vorn.angle_to(zu))
		if w <= BLICK_WINKEL and (beste.is_empty() or w < float(beste[1])):
			beste = [str((tasten[i] as Dictionary)["id"]), w, abstand]
	return beste


func text_von(id: String) -> String:
	for t: Dictionary in tasten:
		if str(t["id"]) == id:
			return str(t["text"])
	return ""


func setze_text(id: String, text: String) -> void:
	for t: Dictionary in tasten:
		if str(t["id"]) == id:
			t["text"] = text
			(t["schild"] as Label3D).text = text


## Je Bild: gewählte Taste leuchtet, angeschaute blinkt im Rahmen.
func weiter(echt: float) -> void:
	_blink += echt
	for t: Dictionary in tasten:
		var tf: Color = t["farbe"]
		var an := str(t["id"]) == gewaehlt
		var blick := str(t["id"]) == im_blick
		((t["deckel"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = \
			tf.lightened(0.35) if an else (tf if blick else tf.darkened(0.25))
		((t["rahmen"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = \
			Color.WHITE.lerp(tf, 0.3 + 0.3 * sin(_blink * 8.0)) if blick else Color("0b0a10")
		(t["schild"] as Label3D).modulate = Color.WHITE if (an or blick) else tf


func _kasten(groesse: Vector3, pos: Vector3, f: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = groesse
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = f
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _schrift(text: String, groesse: int, f: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = BrakkHangar.Stil.schrift()
	l.font_size = groesse
	l.pixel_size = 0.005
	l.modulate = f
	l.outline_size = 6
	l.outline_modulate = Color.BLACK
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)
	return l
