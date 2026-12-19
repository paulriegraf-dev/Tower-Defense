class_name HeldKopie
extends Node2D
## Hologramm, das eine Zeit lang für den Spieler kämpft und dann zerfällt: geklonte Gegner (Meister-Karte „Fehlkopie“,
## läuft auf Gegner zu) und gefallene Truppen („Letzte Order“, feuert vom Fleck weiter). Nichts greift es an.
## Rechnet im festen Simulationsschritt.

const FARBE := Color("b48cff")

var spiel: Node
var daten: Dictionary
var rest := 3.0
var schaden := 10.0
var takt := 1.0
var weite := 1.5            # Felder
var laeuft := false
var quelle := ""
var _abkling := 0.2
var _bild: Figur


static func neu(p_spiel: Node, p_daten: Dictionary, ort: Vector2, sek: float, p_schaden: float, p_takt: float, p_weite: float, p_laeuft: bool, p_quelle: String) -> HeldKopie:
	var h := HeldKopie.new()
	h.spiel = p_spiel
	h.daten = p_daten
	h.rest = sek
	h.schaden = p_schaden
	h.takt = p_takt
	h.weite = p_weite
	h.laeuft = p_laeuft
	h.quelle = p_quelle
	h.position = ort
	h._bild = Figur.new()
	h.add_child(h._bild)
	h._bild.einrichten(p_daten)
	h._bild.modulate = FARBE
	p_spiel.figuren.add_child(h)
	HeldFx.zeige(p_spiel, "einschlag", ort, FARBE, 0.0, 0.8)
	return h


func _physics_process(_takt: float) -> void:
	var delta := Werte.sim_schritt()
	rest -= delta
	if rest <= 0.0 or not spiel.im_kampf():
		HeldFx.zeige(spiel, "funken", position, FARBE)
		queue_free()
		return
	_bild.modulate.a = 1.0 if rest > 1.0 or int(rest * 10.0) % 2 == 0 else 0.6   # zerfällt gleich
	_abkling -= delta
	var ziel: Gegner = spiel.gegner_in_reichweite(position, weite * Werte.ZELLE, true, Karte.KEINE, "erste", false)
	if ziel == null:
		if laeuft:
			_laufe(delta)
		return
	_bild.bewegt(false)
	if _abkling > 0.0:
		return
	_abkling = takt
	_bild.flip_h = ziel.position.x < position.x
	_bild.angriff(takt)
	spiel.schadensquelle = quelle
	spiel.schuetze = null
	spiel.schuss_herkunft = position
	if weite > 2.0:
		spiel.strahl(position + Vector2(0, -20), ziel.position + Vector2(0, -8), FARBE, 2.0)
	ziel.nimm_schaden(schaden)


## Auf den nächsten Gegner zu, höchstens bis vor ein Hindernis.
func _laufe(delta: float) -> void:
	var bester: Gegner = null
	for g: Gegner in spiel.gegner:
		if is_instance_valid(g) and not g._tot and (bester == null or g.position.distance_to(position) < bester.position.distance_to(position)):
			bester = g
	_bild.bewegt(bester != null)
	if bester == null:
		return
	var karte: Karte = spiel.karte
	var ziel := bester.position
	var weg := karte.einheiten_weg(karte.zelle_bei(position), karte.zelle_bei(ziel))
	if weg.size() >= 2:
		ziel = karte.mitte(weg[1])
	var neu_ort := position.move_toward(ziel, float(daten.get("tempo", 1.0)) * Werte.ZELLE * delta)
	if karte.ist_begehbar(karte.zelle_bei(neu_ort)):
		_bild.flip_h = neu_ort.x < position.x
		position = neu_ort
