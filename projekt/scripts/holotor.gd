class_name HoloTore
extends RefCounted
## Holotor des Irrtürmers im Brakk-Modus – ersetzt den Ringtausch auf [V].
##
## [V] zieht ein Holotor in die Lücke zwischen zwei Erdwällen (1–3 Felder, gerade Linie) unter dem Fadenkreuz. Der aktive
## Ring der Hand beim Setzen bestimmt die Wirkung (Werte.HOLOTOR „ringe“) und WEN sie trifft:
##   gegner       – Gegner, die durchlaufen (Nachteil: Bremse, Brand, Markierung, Schredder)
##   geschoss     – Bolzen des Irrtürmers und Schüsse des PliPlop, die durchfliegen (Schaden, Durchschlag, Sprung)
##   verbuendete  – Irrtürmer, PliPlop und eigene Truppen, die durchlaufen (Takt, Schild)
## Tore blockieren nichts, verschwinden nicht von selbst, nutzen sich aber ab (Ladung, je Auslösung etwas). Höchstens
## „max“ gleichzeitig – ein neues ersetzt das älteste. Zwei Tore mit verschiedenen Ringen, die mindestens „abstand“
## Felder auseinander stehen, bilden Paare (Werte.HOLOTOR „paare“): wenn ihre Zustände auf demselben Gegner, Geschoss
## oder Treffer zusammenkommen. Dasselbe Ring-Tor zweimal stapelt nicht (frischt nur auf).

const HOEHE := 1.15                 # Felder: so hoch ist das Lichtfeld (Bolzen darüber fliegen vorbei)
const AUFBAU := 0.45                # Vorgabe Paul: wie Brakks Treppe – so lange baut sich das Tor auf, Strahl aus der Hand

var kit: EgoIrrtuermer
var tore: Array = []                # {id, ring, st, zellen: Array[Vector2i], a: Vector2, b: Vector2, mitte, wand: [Vector2i, Vector2i], ladung, knoten, feld}
var abkling := 0.0
var _naechste_id := 1
var _verb: Dictionary = {}          # "held"/"pp" -> {ring -> [bis ms, tor id]}: Zustände der Verbündeten
var gesetzt := 0                    # Prüfung: so viele Tore wurden gesetzt
var _vorschau: Node3D = null        # Umriss des Tors unter dem Fadenkreuz
var _vorschau_schl := ""
var _ziel_bild := -1                # je Bild nur einmal zielen
var _ziel_l := {}
var paare_ausgeloest: Dictionary = {}   # Prüfung: Paar -> Anzahl


func _init(p_kit: EgoIrrtuermer) -> void:
	kit = p_kit


static func daten() -> Dictionary:
	return Werte.HOLOTOR


static func ring_daten(ring: String) -> Dictionary:
	return (Werte.HOLOTOR["ringe"] as Dictionary).get(ring, {})


static func ziel_von(ring: String) -> String:
	return str(ring_daten(ring).get("ziel", ""))


static func paar_schluessel(a: String, b: String) -> String:
	return (a + "+" + b) if a < b else (b + "+" + a)


static func paar_daten(a: String, b: String) -> Dictionary:
	return (Werte.HOLOTOR["paare"] as Dictionary).get(paar_schluessel(a, b), {})


func _w(ring: String, st: int) -> float:
	return Werte.ring_spell_wert(ring_daten(ring), st)


func _bolzen_schaden() -> float:
	return float(Werte.IRRTUERMER["bolzen"]["schaden"]) * kit.f().schaden_faktor()


func _tor(id: int) -> Dictionary:
	for t: Dictionary in tore:
		if int(t["id"]) == id:
			return t
	return {}


## Stehen die Tore `id_a` und `id_b` weit genug auseinander, dass sie ein Paar bilden?
func _weit_genug(id_a: int, id_b: int) -> bool:
	var a := _tor(id_a)
	var b := _tor(id_b)
	if a.is_empty() or b.is_empty() or id_a == id_b:
		return false
	return (a["mitte"] as Vector2).distance_to(b["mitte"]) >= float(daten()["abstand"]) * Werte.ZELLE - 0.5


# ------------------------------------------------------------------ Setzen

## Lücke zwischen zwei Erdwällen durch die Zelle `z` (waagerecht oder senkrecht, die kürzere). {} = keine.
func luecke(z: Vector2i) -> Dictionary:
	var k := kit.ego.karte
	if not k.in_karte(z) or k.inhalt(z) == Karte.WALL:
		return {}
	var beste := {}
	var breite_max := int(daten()["breite"])
	for achse: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		var zellen: Array[Vector2i] = [z]
		var enden: Array[Vector2i] = []
		for dir: int in [-1, 1]:
			var c := z
			var gefunden := false
			for i in breite_max:
				c += achse * dir
				if not k.in_karte(c):
					break
				if k.inhalt(c) == Karte.WALL:
					gefunden = true
					break
				if dir < 0:
					zellen.push_front(c)
				else:
					zellen.append(c)
			if not gefunden:
				break
			enden.append(c)
		if enden.size() < 2 or zellen.size() > breite_max:
			continue
		if beste.is_empty() or zellen.size() < (beste["zellen"] as Array).size():
			var a := k.mitte(zellen[0]) - Vector2(achse) * Werte.ZELLE * 0.5
			var b := k.mitte(zellen[zellen.size() - 1]) + Vector2(achse) * Werte.ZELLE * 0.5
			beste = {"zellen": zellen, "a": a, "b": b, "mitte": (a + b) * 0.5, "wand": enden, "achse": achse}
	return beste


## [V]: Tor unter dem Fadenkreuz setzen. Rückgabe: Meldung ("" = gesetzt).
func setzen() -> String:
	if abkling > 0.0:
		return tr("Holotor wieder in %.1f s.") % abkling
	var ring := kit.hand_ring()
	if ring == "" or ring_daten(ring).is_empty():
		return tr("Holotor braucht einen aktiven Ring an der Hand (Lichtterminal).")
	var l := ziel()
	if l.is_empty():
		return tr("Kein Platz: ein Holotor spannt sich zwischen zwei Erdwälle (1–%d Felder Lücke, bis %d Felder weit).") % [int(daten()["breite"]), int(daten()["weite"])]
	return setzen_bei((l["zellen"] as Array)[0], ring)


## Vorgabe Paul: genau wie Brakks Treppe – Lücke unter dem Fadenkreuz – der Blickstrahl trifft den Boden in der Lücke
## oder die Wand daneben (dann zählt das Feld davor). Höchstens HOLOTOR „weite“ Felder weit. {} = keine.
func ziel() -> Dictionary:
	var bild := Engine.get_process_frames()
	if bild == _ziel_bild:
		return _ziel_l
	_ziel_bild = bild
	_ziel_l = {}
	var ego := kit.ego
	if ego.hd == null or ego.hd.kamera == null:
		return _ziel_l
	var weite := float(daten()["weite"])
	var von := ego.hd.kamera.global_position
	var r := ego._blick()
	var t := ego._strahl_bis(von, r, weite + 1.0)
	var p := von + r * t
	var kand: Array[Vector2i] = []
	var z := Vector2i(floori(p.x), floori(p.z))
	if ego.hd.ist_hoch(z):
		var vor := von + r * maxf(0.0, t - 0.08)
		kand.append(Vector2i(floori(vor.x), floori(vor.z)))   # die Wand getroffen: das Feld davor
	kand.append(z)
	for c: Vector2i in kand:
		if Vector2(c).distance_to(Vector2(ego.karte.zelle_bei(ego._fuss2d()))) > weite + 0.5:
			continue
		var l := luecke(c)
		if not l.is_empty():
			_ziel_l = l
			break
	return _ziel_l


## Tor in der Lücke durch Zelle `z` mit `ring` (Stufe des Rings der Hand). Rückgabe: Meldung ("" = gesetzt).
func setzen_bei(z: Vector2i, ring: String) -> String:
	var l := luecke(z)
	if l.is_empty():
		# auch eine Wallzelle als Ziel: die Lücke daneben suchen
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			l = luecke(z + d)
			if not l.is_empty():
				break
	if l.is_empty():
		return tr("Kein Platz: ein Holotor spannt sich zwischen zwei Erdwälle (1–%d Felder Lücke).") % int(daten()["breite"])
	# schon ein Tor in dieser Lücke? – wird ersetzt
	for t: Dictionary in tore.duplicate():
		for c: Vector2i in l["zellen"]:
			if (t["zellen"] as Array).has(c):
				_weg(t)
				break
	while tore.size() >= int(daten()["max"]):
		_weg(tore[0])
	var t := l.duplicate()
	t["id"] = _naechste_id
	_naechste_id += 1
	t["ring"] = ring
	t["st"] = maxi(1, kit.ring_stufe(ring))
	t["ladung"] = float(daten()["ladung"])
	t["drin"] = {}   # Ziel-Schlüssel -> ms der letzten Auslösung (Sperre)
	_baue_bild(t)
	tore.append(t)
	gesetzt += 1
	abkling = float(daten()["abkling"])
	var farbe := kit.ego._ring_farbe(ring)
	kit.ego.spiel.effekte.strahl(t["a"], t["b"], farbe, 3.0)
	kit.ego.spiel.effekte.welle(t["mitte"], Werte.ZELLE * 0.8, farbe, "funk", 0.4)
	return ""


func _weg(t: Dictionary) -> void:
	var kn: Node3D = t.get("knoten")
	if is_instance_valid(kn):
		kn.queue_free()
	tore.erase(t)


func alle_weg() -> void:
	for t: Dictionary in tore.duplicate():
		_weg(t)
	if is_instance_valid(_vorschau):
		_vorschau.queue_free()
	_vorschau = null
	_vorschau_schl = ""


## Lichtfeld zwischen den Wällen: durchscheinende Fläche, helle Kanten oben/unten, Leuchtstäbe an den Wänden.
func _baue_bild(t: Dictionary) -> void:
	var ego := kit.ego
	var farbe := ego._ring_farbe(str(t["ring"]))
	var a3 := ego._zu3d(t["a"], 0.0)
	var b3 := ego._zu3d(t["b"], 0.0)
	var laenge := a3.distance_to(b3)
	var kn := Node3D.new()
	ego.hd.add_child(kn)
	kn.position = (a3 + b3) * 0.5
	kn.rotation.y = 0.0 if (t["achse"] as Vector2i).x != 0 else PI / 2.0
	var feld := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(laenge, HOEHE, 0.03)
	feld.mesh = q
	feld.material_override = ego.fx.licht(farbe, 0.28, 1.6)   # Lichtkante wie Brakks Treppe
	feld.position.y = HOEHE * 0.5
	feld.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kn.add_child(feld)
	t["feld"] = feld
	for y: float in [0.04, HOEHE, HOEHE * 0.5]:
		var kante := MeshInstance3D.new()
		var km := BoxMesh.new()
		km.size = Vector3(laenge, 0.035 if y != HOEHE * 0.5 else 0.015, 0.05)
		kante.mesh = km
		kante.material_override = ego.fx.licht(farbe.lightened(0.5), 0.9 if y != HOEHE * 0.5 else 0.45, 3.0, true, false)
		kante.position.y = y
		kante.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kn.add_child(kante)
	for x: float in [-laenge * 0.5, laenge * 0.5]:
		var stab := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.08, HOEHE + 0.1, 0.08)
		stab.mesh = sm
		stab.material_override = ego.fx.licht(farbe.lightened(0.3), 0.95, 4.0, true, false)
		stab.position = Vector3(x, (HOEHE + 0.1) * 0.5, 0.0)
		stab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kn.add_child(stab)
	t["knoten"] = kn
	t["aufbau"] = 0.0
	kn.scale = Vector3(1.0, 0.01, 1.0)


## Vorgabe Paul: wie Brakks Treppe – Aufbau – das Tor springt von unten mit Überschwung auf, ein Lichtstrahl aus der
## Hand fährt dabei von Wall zu Wall.
func _aufbau_weiter(t: Dictionary, dt: float) -> void:
	var a := float(t.get("aufbau", -1.0))
	if a < 0.0:
		return
	a += dt
	var kn: Node3D = t.get("knoten")
	if not is_instance_valid(kn):
		return
	var x := clampf(a / AUFBAU, 0.0, 1.0)
	var s := 1.0 + 2.70158 * pow(x - 1.0, 3) + 1.70158 * pow(x - 1.0, 2)   # Ease-out-back wie die Treppenstufen
	kn.scale = Vector3(1.0, maxf(0.01, s), 1.0)
	if a < AUFBAU:
		var ego := kit.ego
		var ziel3 := ego._zu3d((t["a"] as Vector2).lerp(t["b"], x), HOEHE * 0.5)
		ego._licht_strahl(ego.licht_hand3d(), ziel3, ego._ring_farbe(str(t["ring"])))
		t["aufbau"] = a
	else:
		t["aufbau"] = -1.0
		kn.scale = Vector3.ONE
		Ton.spiele(kit.ego.spiel, "treppe", -12.0, 0.0, "ui-klick")


## Baut sich gerade ein Tor auf? (Handgeste wie bei der Treppe)
func aufbau_an() -> bool:
	for t: Dictionary in tore:
		if float(t.get("aufbau", -1.0)) >= 0.0:
			return true
	return false


## Umriss des Tors unter dem Fadenkreuz (nur Kanten, blass), solange [V] bereit ist und ein Ring an der Hand.
func _vorschau_weiter() -> void:
	var ego := kit.ego
	var ring := kit.hand_ring()
	var bereit := ego.hd != null and ego.brakk.fortschritt != null and ego.brakk.fortschritt.frei("holotor") and abkling <= 0.0 \
		and ring != "" and not ring_daten(ring).is_empty() and not kit.cockpit.an() and ego._klettern < 0.0
	var l := ziel() if bereit else {}
	var schl := "" if l.is_empty() else "%s|%s" % [str(l["zellen"]), ring]
	if schl == _vorschau_schl:
		return
	_vorschau_schl = schl
	if is_instance_valid(_vorschau):
		_vorschau.queue_free()
	_vorschau = null
	if l.is_empty():
		return
	var farbe := ego._ring_farbe(ring)
	var a3 := ego._zu3d(l["a"], 0.0)
	var b3 := ego._zu3d(l["b"], 0.0)
	var laenge := a3.distance_to(b3)
	_vorschau = Node3D.new()
	ego.hd.add_child(_vorschau)
	_vorschau.position = (a3 + b3) * 0.5
	_vorschau.rotation.y = 0.0 if (l["achse"] as Vector2i).x != 0 else PI / 2.0
	var mat := ego._leucht(farbe, 0.35, 1.5)
	for y: float in [0.03, HOEHE]:
		var k := MeshInstance3D.new()
		var km := BoxMesh.new()
		km.size = Vector3(laenge, 0.02, 0.02)
		k.mesh = km
		k.material_override = mat
		k.position.y = y
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vorschau.add_child(k)
	for x: float in [-laenge * 0.5, laenge * 0.5]:
		var k := MeshInstance3D.new()
		var km := BoxMesh.new()
		km.size = Vector3(0.02, HOEHE, 0.02)
		k.mesh = km
		k.material_override = mat
		k.position = Vector3(x, HOEHE * 0.5, 0.0)
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vorschau.add_child(k)


## Hinweis unter dem Fadenkreuz (wie „[E] Lichttreppe“).
func hinweis() -> String:
	if _vorschau_schl == "":
		return ""
	var ring := kit.hand_ring()
	var wen := {"gegner": "Gegner", "geschoss": "Geschosse", "verbuendete": "Verbündete"}
	return tr("[V] Holotor – wirkt auf %s") % tr(str(wen.get(ziel_von(ring), "")), "holotor")


# ------------------------------------------------------------------ Ablauf

func weiter(echt: float) -> void:
	abkling = maxf(0.0, abkling - echt)
	_vorschau_weiter()
	if tore.is_empty():
		return
	var k := kit.ego.karte
	var jetzt := Time.get_ticks_msec()
	var sperre := int(float(daten()["sperre"]) * 1000.0)
	for t: Dictionary in tore.duplicate():
		# ein Wall fehlt → das Tor fällt in sich zusammen
		var ok := true
		for w: Vector2i in t["wand"]:
			if k.inhalt(w) != Karte.WALL:
				ok = false
		if not ok:
			kit.ego.spiel.effekte.welle(t["mitte"], Werte.ZELLE, kit.ego._ring_farbe(str(t["ring"])), "funk", 0.4)
			_weg(t)
			continue
		_aufbau_weiter(t, echt)
		var ziel := ziel_von(str(t["ring"]))
		var drin: Dictionary = t["drin"]
		if ziel == "gegner":
			for g: Gegner in kit.ego.spiel.ego_gegner().duplicate():
				if not is_instance_valid(g) or g._tot or kit.ego.spiel._geschuetzt(g):
					continue
				if not (t["zellen"] as Array).has(k.zelle_bei(g.position)):
					continue
				var schl := g.get_instance_id()
				if jetzt - int(drin.get(schl, -100000)) < sperre:
					drin[schl] = jetzt
					continue
				drin[schl] = jetzt
				_auf_gegner(t, g)
				_nutze(t, "gegner")
		elif ziel == "verbuendete":
			var wer: Array = [["held", kit.ego._fuss2d()]]
			if kit.pp.einsatzbereit():
				wer.append(["pp", kit.pp.position])
			for e: Einheit in kit.ego.spiel.einheiten:
				if is_instance_valid(e) and not e.is_queued_for_deletion() and e.leben > 0.0:
					wer.append([e, e.position])
			for paar: Array in wer:
				if not (t["zellen"] as Array).has(k.zelle_bei(paar[1])):
					continue
				var schl: Variant = paar[0] if paar[0] is String else (paar[0] as Einheit).get_instance_id()
				if jetzt - int(drin.get(schl, -100000)) < sperre:
					drin[schl] = jetzt
					continue
				drin[schl] = jetzt
				_auf_verbuendete(t, paar[0])
				_nutze(t, "verbuendete")
		# Bild: flimmern, mit der Ladung blasser
		var feld: MeshInstance3D = t.get("feld")
		if is_instance_valid(feld):
			var anteil := clampf(float(t["ladung"]) / float(daten()["ladung"]), 0.0, 1.0)
			var m := feld.material_override as StandardMaterial3D
			m.albedo_color.a = (0.1 + 0.2 * anteil) * (0.85 + 0.15 * sin(float(jetzt) * 0.012 + float(t["id"])))
		if float(t["ladung"]) <= 0.0:
			kit.ego.spiel.effekte.welle(t["mitte"], Werte.ZELLE, kit.ego._ring_farbe(str(t["ring"])), "funk", 0.4)
			_weg(t)


func _nutze(t: Dictionary, art: String) -> void:
	t["ladung"] = float(t["ladung"]) - float((daten()["verschleiss"] as Dictionary).get(art, 1.0))


## Zustand eines Tors auf einem Gegner merken (für Paare): meta "holotor" = {ring: [bis ms, tor id]}.
static func gegner_zustand(g: Gegner) -> Dictionary:
	if not is_instance_valid(g):
		return {}
	var z: Dictionary = g.get_meta("holotor", {})
	var jetzt := Time.get_ticks_msec()
	for r: String in z.keys():
		if int(z[r][0]) < jetzt:
			z.erase(r)
	return z


func _auf_gegner(t: Dictionary, g: Gegner) -> void:
	var ring := str(t["ring"])
	var w := _w(ring, int(t["st"]))
	var farbe := kit.ego._ring_farbe(ring)
	match str(ring_daten(ring).get("art", "")):
		"bremse":
			g.gebremst = maxf(g.gebremst, w)
		"brennt":
			kit.glut(g, _bolzen_schaden() * w / 100.0, 3.0)
		"mark":
			kit.markiere(g, w)
		"schredder":
			var s := _bolzen_schaden() * w / 100.0
			var z0 := gegner_zustand(g)
			if z0.has("markierung") and _weit_genug(int(z0["markierung"][1]), int(t["id"])):
				s *= 1.0 + float(paar_daten("minigun", "markierung").get("wert", 0.0)) / 100.0   # Zielschredder
				_paar_zaehlen("markierung+minigun", g.position)
			kit.trifft(g, s, "ring")
	kit.ego.spiel.effekte.flaeche(g.position, Werte.ZELLE * 0.35, farbe)
	if not is_instance_valid(g) or g._tot:
		return
	# Paare Gegner × Gegner: der neue Zustand trifft einen schon getragenen
	var z := gegner_zustand(g)
	for r2: String in z:
		if r2 == ring or ziel_von(r2) != "gegner" or not _weit_genug(int(z[r2][1]), int(t["id"])):
			continue
		_paar_gegner(paar_schluessel(ring, r2), g)
	z[ring] = [Time.get_ticks_msec() + int(float(daten()["zustand_sek"]) * 1000.0), int(t["id"])]
	g.set_meta("holotor", z)


func _paar_gegner(schl: String, g: Gegner) -> void:
	var d: Dictionary = (daten()["paare"] as Dictionary).get(schl, {})
	if d.is_empty() or not is_instance_valid(g) or g._tot:
		return
	var w := float(d.get("wert", 0.0))
	match str(d.get("art", "")):
		"dampf":
			kit.hitzestoss(g.position, 1.0, _bolzen_schaden() * w / 100.0)
		"fangnetz":
			g.gebremst += w
		"funkenflug":
			for h: Gegner in kit._naechste(g.position, 1.5 * Werte.ZELLE, 3):
				if h != g:
					kit.glut(h, _bolzen_schaden() * w / 100.0, 3.0)
					kit.ego.spiel.effekte.strahl(g.position, h.position, Color("ff9a4d"), 2.0)
		_:
			return
	_paar_zaehlen(schl, g.position)


func _paar_zaehlen(schl: String, wo: Vector2) -> void:
	paare_ausgeloest[schl] = int(paare_ausgeloest.get(schl, 0)) + 1
	var d: Dictionary = (daten()["paare"] as Dictionary).get(schl, {})
	kit.ego.spiel.effekte.welle(wo, Werte.ZELLE * 0.7, Color("fff6c8"), "funk", 0.35)
	if not d.is_empty() and int(paare_ausgeloest[schl]) == 1:
		kit.ego.spiel.melde(tr("Holotor-Paar: %s") % tr(str(d.get("name", schl))), 1.6)


func _auf_verbuendete(t: Dictionary, wer: Variant) -> void:
	var ring := str(t["ring"])
	var w := _w(ring, int(t["st"]))
	var sek := float(daten()["zustand_sek"])
	var bis := Time.get_ticks_msec() + int(sek * 1000.0)
	var art := str(ring_daten(ring).get("art", ""))
	if wer is String:
		var z: Dictionary = _verb.get(wer, {})
		z[ring] = [bis, int(t["id"]), w]
		_verb[wer] = z
		if art == "schild" and wer == "held":
			kit.schutz_fuer(sek, w / 100.0)
		var wo: Vector2 = kit.ego._fuss2d() if wer == "held" else kit.pp.position
		kit.ego.spiel.effekte.welle(wo, Werte.ZELLE * 0.5, kit.ego._ring_farbe(ring), "funk", 0.35)
		return
	var e := wer as Einheit
	match art:
		"takt":
			e.set_meta("holotor_takt", [bis, 1.0 + w / 100.0])
		"schild":
			e.ring_schild = maxf(e.ring_schild, w)
			e.ring_schild_bis = maxi(e.ring_schild_bis, bis)
	kit.ego.spiel.effekte.flaeche(e.position, Werte.ZELLE * 0.3, kit.ego._ring_farbe(ring))


## Zustand eines Verbündeten ("held"/"pp") mit diesem Ring gerade an? → [bis, tor id, wert] oder [].
func verb(wer: String, ring: String) -> Array:
	var z: Dictionary = _verb.get(wer, {})
	if not z.has(ring) or int(z[ring][0]) < Time.get_ticks_msec():
		return []
	return z[ring]


## Takt-Faktor (Pause × Faktor) für Irrtürmer ("held") oder PliPlop ("pp").
func takt_faktor(wer: String) -> float:
	var v := verb(wer, "feuerteam")
	return 1.0 if v.is_empty() else 1.0 / (1.0 + float(v[2]) / 100.0)


## Schutz des PliPlop (Anteil) aus einem Bollwerk-Tor.
func pp_schutz() -> float:
	var v := verb("pp", "bollwerk")
	return 0.0 if v.is_empty() else float(v[2]) / 100.0


static func truppen_takt(e: Einheit) -> float:
	if not e.has_meta("holotor_takt"):
		return 1.0
	var m: Array = e.get_meta("holotor_takt")
	if int(m[0]) < Time.get_ticks_msec():
		return 1.0
	return 1.0 / float(m[1])


# ------------------------------------------------------------------ Geschosse

## Tore, die die Strecke `von`→`nach` (2D) kreuzt – nur Geschoss-Tore.
func gekreuzt(von: Vector2, nach: Vector2) -> Array:
	var liste: Array = []
	var k := kit.ego.karte
	var n := maxi(1, ceili(von.distance_to(nach) / 6.0))
	for t: Dictionary in tore:
		if ziel_von(str(t["ring"])) != "geschoss":
			continue
		for i in n + 1:
			if (t["zellen"] as Array).has(k.zelle_bei(von.lerp(nach, float(i) / float(n)))):
				liste.append(t)
				break
	return liste


## Ein Geschoss (Bolzen-Dictionary oder Mod-Dictionary des PliPlop-Schusses) fliegt durch Tor `t`.
func geschoss_durch(b: Dictionary, t: Dictionary) -> void:
	var tor: Dictionary = b.get("tore", {})
	var ring := str(t["ring"])
	if tor.has(ring):
		return   # dasselbe Ring-Tor stapelt nicht
	var w := _w(ring, int(t["st"]))
	# Paare Geschoss × Geschoss (mit den schon passierten Toren)
	for r2: String in tor:
		if _weit_genug(int(tor[r2]), int(t["id"])) and not paar_daten(ring, r2).is_empty():
			var schl := paar_schluessel(ring, r2)
			var paare: Array = b.get("tor_paare", [])
			paare.append(schl)
			b["tor_paare"] = paare
			_paar_zaehlen(schl, kit.ego._zu2d(b["p"]) if b.has("p") and b["p"] is Vector3 else t["mitte"])
	tor[ring] = int(t["id"])
	b["tore"] = tor
	b["tor_w_" + ring] = w
	match ring:
		"laser":
			b["mal"] = float(b.get("mal", 1.0)) * (1.0 + w / 100.0)
		"durchschuss":
			b["tor_durch_offen"] = true
	_nutze(t, "geschoss")
	kit.ego.spiel.effekte.flaeche(t["mitte"], Werte.ZELLE * 0.25, kit.ego._ring_farbe(ring))


static func hat_paar(b: Dictionary, schl: String) -> bool:
	return (b.get("tor_paare", []) as Array).has(schl)


## Anteil des Tor-Durchschlags (Glühbohrer: voll).
func durch_anteil(b: Dictionary) -> float:
	if hat_paar(b, "durchschuss+laser"):
		return 1.0
	return float(b.get("tor_w_durchschuss", 0.0)) / 100.0


## Faktor eines Geschoss-Treffers auf `g` (Paare Geschoss × Gegner: Zündung).
func geschoss_mal(b: Dictionary, g: Gegner) -> float:
	var tor: Dictionary = b.get("tore", {})
	if not tor.has("laser"):
		return 1.0
	var z := gegner_zustand(g)
	if z.has("brandfeld") and _weit_genug(int(z["brandfeld"][1]), int(tor["laser"])):
		_paar_zaehlen("brandfeld+laser", g.position)
		return 1.0 + float(paar_daten("laser", "brandfeld")["wert"]) / 100.0
	return 1.0


## Nach dem Treffer eines Geschosses auf `g` mit `schaden`: Sprung (Abpraller-Tor, Kettenglut, Querschläger, Zielsprung).
func geschoss_sprung(b: Dictionary, g: Gegner, schaden: float) -> void:
	var tor: Dictionary = b.get("tore", {})
	if not tor.has("abpraller") or not is_instance_valid(g) or bool(b.get("tor_gesprungen", false)):
		return
	b["tor_gesprungen"] = true
	var anteil := 1.0 if hat_paar(b, "abpraller+laser") else float(b.get("tor_w_abpraller", 0.0)) / 100.0
	var n := 1
	if hat_paar(b, "abpraller+durchschuss"):
		n += 1
	var z := gegner_zustand(g)
	if z.has("markierung") and _weit_genug(int(z["markierung"][1]), int(tor["abpraller"])):
		n += 1
		_paar_zaehlen("abpraller+markierung", g.position)
	kit.kette(g, n, schaden * anteil)


# ------------------------------------------------------------------ Treffer der Verbündeten

## Faktor auf einen Treffer des Irrtürmers ("hand") oder PliPlop ("pp") gegen `g` (Paar Treibjagd).
func treffer_mal(g: Gegner, slot: String) -> float:
	var wer := "held" if slot == "hand" else "pp"
	var v := verb(wer, "feuerteam")
	if v.is_empty():
		return 1.0
	var z := gegner_zustand(g)
	if z.has("markierung") and _weit_genug(int(z["markierung"][1]), int(v[1])):
		_paar_zaehlen("feuerteam+markierung", g.position)
		return 1.0 + float(paar_daten("feuerteam", "markierung")["wert"]) / 100.0
	return 1.0


## Nach einem Treffer (Paar Stellung: Treffer auf gebremste Gegner geben PliPlop Leben).
func nach_treffer(g: Gegner, slot: String) -> void:
	var wer := "held" if slot == "hand" else "pp"
	var v := verb(wer, "bollwerk")
	if v.is_empty() or not is_instance_valid(g):
		return
	var z := gegner_zustand(g)
	if z.has("plasmagel") and _weit_genug(int(z["plasmagel"][1]), int(v[1])) and kit.pp.einsatzbereit():
		kit.pp.leben = minf(kit.pp.max_leben, kit.pp.leben + float(paar_daten("bollwerk", "plasmagel")["wert"]))
		_paar_zaehlen("bollwerk+plasmagel", g.position)
