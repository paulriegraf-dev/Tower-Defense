class_name HeldDoppel
extends Node2D
## Meisterstück „Doppelgänger“: Ein Holo-Brakk läuft in der Welle neben ihm her und macht nach, was er tut. Nichts greift
## ihn an. Wann und worauf er schießt, rechnet FigurBrakk; hier stehen Platz, Laufen und Bild.

## Platz neben ihm, solange er nach rechts schaut (nach links gespiegelt): schräg hinter ihm, sonst der erste freie.
const PLAETZE := [Vector2(-44, -8), Vector2(44, -8), Vector2(0, 46), Vector2(0, -46)]
const WENDE_LAUF := 0.3    # so lange läuft er in die andere Richtung, bis der Doppelgänger die Seite wechselt …
const WENDE_STAND := 1.5   # … und so lange schaut er im Stehen dorthin

## Brakks Blätter als Hologramm (werkzeuge/brakk_holo.py); vorgeladen, damit der Kampfbeginn nicht ruckelt.
const BLATT := preload("res://assets/neu/anfuehrer/brakk_holo.png")
const BLATT_LINKS := preload("res://assets/neu/anfuehrer/brakk_holo_links.png")

var spiel: Node
var k: Kommandant
var bild: Figur
var _platz := 0
var _links := false        # Seite richtet sich nach diesem Blick
var _wende := 0.0
var _vorher := Vector2.ZERO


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
	h._links = p_k._sprite.flip_h
	h._vorher = p_k.position
	h.bild.flip_h = h._links
	h.position = p_k.position + h._versatz()
	h.spiel.figuren.add_child(h)
	HeldFx.zeige(h.spiel, "beam", h.position, HeldKopie.FARBE)
	return h


## Läuft im Simulationsschritt des Helden mit und schaut, wohin er schaut. Nur beim eigenen Schuss und wenn er ihm
## nachläuft, zählt die eigene Richtung.
func weiter(delta: float) -> void:
	var er_laeuft := k.position.distance_to(_vorher) > 0.05
	_vorher = k.position
	var blick: bool = k._sprite.flip_h
	_wende = _wende + delta if blick != _links else 0.0
	if _wende > (WENDE_LAUF if er_laeuft else WENDE_STAND):
		_links = blick
	var ziel := k.position + _versatz()
	var weit := position.distance_to(ziel)
	if weit > Werte.ZELLE * 3.0:
		position = ziel
	else:
		position = position.move_toward(ziel, float(k.daten["tempo"]) * 1.4 * Werte.ZELLE * delta)
	if bild._angriff_sek <= 0.0:
		bild.flip_h = ziel.x < position.x if not er_laeuft and absf(ziel.x - position.x) > 6.0 else blick
	bild.bewegt(er_laeuft or weit > 3.0)


func _versatz() -> Vector2:
	for i in PLAETZE.size():
		if _frei(i):
			_platz = i
			break
	return _ort(_platz)


func _ort(i: int) -> Vector2:
	var p: Vector2 = PLAETZE[i]
	return Vector2(-p.x, p.y) if _links else p


func _frei(i: int) -> bool:
	var z := k.karte.zelle_bei(k.position + _ort(i))
	return k.karte.in_karte(z) and k.karte.ist_begehbar(z)


func muendung() -> Vector2:
	var m: Vector2 = k.daten["muendung"]
	return position + Vector2(-m.x if bild.flip_h else m.x, m.y)


func verschwinde() -> void:
	HeldFx.zeige(spiel, "funken", position, HeldKopie.FARBE)
	queue_free()
