class_name HeldDoppel
extends Node2D
## Meisterstück „Doppelgänger“: Ein Holo-Brakk läuft in der Welle neben ihm her und macht nach, was er tut. Nichts greift
## ihn an. Wann und worauf er schießt, rechnet FigurBrakk; hier stehen Platz, Laufen und Bild.

const PLAETZE := [Vector2(-46, 6), Vector2(46, 6), Vector2(0, 46), Vector2(0, -46)]   # neben ihm, der erste freie zählt

## Brakks Blätter als Hologramm (werkzeuge/brakk_holo.py); vorgeladen, damit der Kampfbeginn nicht ruckelt.
const BLATT := preload("res://assets/neu/anfuehrer/brakk_holo.png")
const BLATT_LINKS := preload("res://assets/neu/anfuehrer/brakk_holo_links.png")

var spiel: Node
var k: Kommandant
var bild: Figur
var _platz := 0


static func neu(p_k: Kommandant) -> HeldDoppel:
	var h := HeldDoppel.new()
	h.k = p_k
	h.spiel = p_k.spiel
	h.bild = Figur.new()
	h.add_child(h.bild)
	var holo := p_k.daten.duplicate()
	holo["blatt"] = BLATT.resource_path
	holo["blatt_links"] = BLATT_LINKS.resource_path
	h.bild.einrichten(holo)
	h.position = p_k.position + h._versatz()
	h.spiel.figuren.add_child(h)
	HeldFx.zeige(h.spiel, "beam", h.position, HeldKopie.FARBE)
	return h


## Läuft im Simulationsschritt des Helden mit.
func weiter(delta: float) -> void:
	var ziel := k.position + _versatz()
	var weit := position.distance_to(ziel)
	if weit > Werte.ZELLE * 3.0:
		position = ziel
	elif weit > 1.0:
		if absf(ziel.x - position.x) > 2.0:
			bild.flip_h = ziel.x < position.x
		position = position.move_toward(ziel, float(k.daten["tempo"]) * 1.4 * Werte.ZELLE * delta)
	bild.bewegt(weit > 1.0)


func _versatz() -> Vector2:
	if not _frei(_platz):
		for i in PLAETZE.size():
			if _frei(i):
				_platz = i
				break
	return PLAETZE[_platz]


func _frei(i: int) -> bool:
	var z := k.karte.zelle_bei(k.position + (PLAETZE[i] as Vector2))
	return k.karte.in_karte(z) and k.karte.ist_begehbar(z)


func muendung() -> Vector2:
	var m: Vector2 = k.daten["muendung"]
	return position + Vector2(-m.x if bild.flip_h else m.x, m.y)


func verschwinde() -> void:
	HeldFx.zeige(spiel, "funken", position, HeldKopie.FARBE)
	queue_free()
