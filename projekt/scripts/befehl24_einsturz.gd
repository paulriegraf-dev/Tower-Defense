class_name Befehl24Einsturz
extends RefCounted
## Befehl 24 – leere Bühne für den Auftakt: Zu sehen sind nur das Technoclan-HQ, die Bauten in seinem Schild, Brakk und
## die Drei. Mit dem Verrat fällt der Rest der Karte herab: Erdwälle in Blöcken, dann Fabriken, Türme, Stellungen und
## Truppen darauf, von Brakk aus nach außen.
## Nur das Bild: `karte.feld`, Wege und Truppen sind die ganze Zeit die echten. HdAnsicht ruft `nach_bild` nach jedem Bild.

const BLOCK := 3                  # Kantenlänge eines fallenden Wallblocks (Felder)
const HOCH := 10.0                # Fallhöhe (Felder)
const FALL_SEK := 0.75
const WELLE_SEK := 4.2           # so lange läuft der Einsturz von Brakk bis zum fernsten Rand
const VORLAUF := 1.0              # so lange schwenkt erst die Kamera herum
const NACH := 0.28                # Bauten und Truppen landen so viel nach dem Wall darunter
const STAUB_WEIT := 9.0           # so weit um Brakk staubt es

var o24: Order24
var hd: HdAnsicht
var karte: Karte
var mitte := Vector2i.ZERO        # von hier aus läuft der Einsturz (Brakks Platz)
var vorlauf := VORLAUF
var tempo := 1.0                  # schneller beim Überspringen
var t := -1.0                     # Sekunden seit dem Beginn (-1 = noch leer)
var stoesse := 0.0                # Stärke der Einschläge seit der letzten Abfrage (Kamera)
var _bleibt := {}                 # Felder, die auch auf der leeren Bühne stehen
var _bloecke: Array = []          # [MeshInstance3D, Beginn, Felder, gelandet, Block]
var _steht: MeshInstance3D
var _lage := {}                   # Bild → [Höhe ohne Fall, zuletzt gesetzte Höhe]
var _dauer := 0.0
var _weit := 1.0                  # bis zur fernsten Ecke (Felder)
var _klang := 0.0


func _init(e: Order24, platz: Vector2, sek := VORLAUF) -> void:
	o24 = e
	vorlauf = sek
	hd = e.spiel.hd
	karte = e.karte
	mitte = karte.zelle_bei(platz)
	_weit = Vector2(maxi(mitte.x, Werte.SPALTEN - mitte.x), maxi(mitte.y, Werte.ZEILEN - mitte.y)).length()
	var hq := karte.mitte(karte.basis)
	var bloecke := {}
	var verborgen := {}
	for z: Vector2i in karte.feld:
		if karte.feld[z] != Karte.WALL and karte.mitte(z).distance_to(hq) < (Order24.SCHILD_RADIUS + 0.4) * Werte.ZELLE:
			_bleibt[z] = true
			continue
		verborgen[z] = true
	for z: Vector2i in verborgen.keys() + karte.gelaende.keys():
		var b := z / BLOCK
		if not bloecke.has(b):
			bloecke[b] = {}
		bloecke[b][z] = true
	for b: Vector2i in bloecke:
		var mi := MeshInstance3D.new()
		mi.mesh = hd.waende_mesh(bloecke[b])
		mi.visible = false
		hd.add_child(mi)
		_bloecke.append([mi, _beginn(b * BLOCK), bloecke[b], false, b])
		_dauer = maxf(_dauer, _beginn(b * BLOCK) + FALL_SEK + NACH)
	_steht = MeshInstance3D.new()
	_steht.mesh = hd.waende_mesh(_bleibt)
	hd.add_child(_steht)
	karte.verborgen = verborgen
	karte.boden_neu()
	hd._waende.visible = false
	hd.buehne = self


## Wann der Block um `z` zu fallen beginnt.
func _beginn(z: Vector2i) -> float:
	var b := z / BLOCK
	return vorlauf + Vector2(b * BLOCK + Vector2i.ONE - mitte).length() / _weit * WELLE_SEK + float(hash(b) % 100) * 0.0025


func fallen() -> void:
	if t < 0.0:
		t = 0.0


func laeuft() -> bool:
	return hd != null


## Höhe über dem Platz (INF = noch nicht zu sehen).
func _ueber(beginn: float) -> float:
	var s := t - beginn
	if t < 0.0 or s < 0.0:
		return INF
	var f := minf(s / FALL_SEK, 1.0)
	return HOCH * (1.0 - f * f)


func weiter(echt: float) -> void:
	if t < 0.0 or not laeuft():
		return
	t += echt * tempo
	_klang -= echt
	for b: Array in _bloecke:
		if bool(b[3]):
			continue
		var h := _ueber(float(b[1]))
		var mi := b[0] as MeshInstance3D
		var ort := (b[4] as Vector2i) * BLOCK
		var kam := hd.kamera.position
		var vor_linse := h > 0.5 and absf(ort.x + BLOCK * 0.5 - kam.x) < BLOCK and absf(ort.y + BLOCK * 0.5 - kam.z) < BLOCK
		mi.visible = h != INF and not vor_linse   # fällt nicht durch die Kamera
		if h != INF:
			mi.position.y = h
		if h <= 0.0:
			b[3] = true
			_gelandet(b[2])
	if t >= _dauer:
		ende()


func _gelandet(felder: Dictionary) -> void:
	var wall := Karte.KEINE
	for z: Vector2i in felder:
		karte.verborgen.erase(z)
		if karte.feld.has(z):
			wall = z
	karte.queue_redraw()
	if wall == Karte.KEINE:
		return
	var weit := Vector2(wall - mitte).length()
	stoesse = maxf(stoesse, clampf(1.1 - weit / 14.0, 0.15, 0.8))
	if _klang <= 0.0:
		_klang = 0.11
		Ton.spiele(o24.spiel, "hit-boom", -9.0 - weit * 0.7)
	if weit < STAUB_WEIT:
		Befehl24Objekte.funken(hd, Vector3(wall.x + 0.5, 0.1, wall.y + 0.5), BrakkLandung.STAUB, 2.5)


## Nach jedem Bild der HD-Ansicht: Bauten, Türme und Figuren verstecken bzw. fallen lassen.
func nach_bild() -> void:
	var da := {}
	for z: Vector2i in hd._bauten:
		if not _bleibt.has(z) and z != karte.basis:
			(hd._bauten[z] as Node3D).visible = true
			_lege(hd._bauten[z] as Node3D, z, da)
	for id: int in hd._bilder:
		var s := instance_from_id(id) as Sprite2D
		if s == null:
			continue
		var eltern := s.get_parent()
		if eltern == o24.spiel.kommandant or (eltern is Einheit and o24.auftakt.leute.has(eltern)):
			continue
		var z := karte.zelle_bei(s.global_position)
		if not _lege(hd._bilder[id] as Node3D, z, da):
			for n: Variant in [hd._umrisse.get(id), hd._punkte.get(id)] + (hd._balken.get(id, []) as Array):
				if n != null:
					(n as Node3D).visible = false
	_lage = da


## Ist das Bild an seinem Platz (true) oder noch in der Luft bzw. unsichtbar?
func _lege(b: Node3D, z: Vector2i, da: Dictionary) -> bool:
	var h := _ueber(_beginn(z) + NACH)
	var id := b.get_instance_id()
	var alt: Array = _lage.get(id, [])
	var fuss := float(alt[0]) if not alt.is_empty() and is_equal_approx(float(alt[1]), b.position.y) else b.position.y
	if h == INF:
		b.visible = false
		h = 0.0
		b.position.y = fuss
		da[id] = [fuss, fuss]
		return false
	b.position.y = fuss + h
	da[id] = [fuss, b.position.y]
	return h <= 0.0


## Alles steht (auch beim Überspringen): die echte Karte wieder zeigen.
func ende() -> void:
	if not laeuft():
		return
	if t < _dauer:
		stoesse = 1.0
	for b: Array in _bloecke:
		(b[0] as Node).queue_free()
	_bloecke.clear()
	_steht.queue_free()
	t = _dauer + 1.0
	nach_bild()
	hd._waende.visible = true
	karte.verborgen = {}
	karte.boden_neu()
	hd.buehne = null
	hd = null
