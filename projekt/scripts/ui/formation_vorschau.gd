class_name FormationVorschau
extends SubViewport
## 01.12. (Block A3, Prototyp): Vorschau einer Formation aus der echten Spielgrafik. Eigener SubViewport mit eigener
## 3D-Welt (wie die Menü-Bühne), darin eine echte Karte mit der echten HD-2D-Ansicht (HdAnsicht): Wände v2, Stellungen
## mit Truppen in Stellungs-Haltung (Figur), Fabriken, Checkpoints und Basis kommen aus dem Kartenzustand, Türme als
## TurmBild. Dazu eine Beispielwelle aus Attrappen-Gegnern (nur Figur, keine Spiellogik), die den Weg der Karte abläuft
## und von den Stellungen beschossen wird (Leuchtschüsse der echten Effekte) – in Schleife.
## Der „spiel“-Knoten darin ist ein schlanker Stellvertreter für main.gd: nur, was Karte, Effekte und HdAnsicht lesen.
## Wichtig: Die Vorschau-Karte würfelt nie (Zufall der Partie bleibt unberührt, Replays bleiben gleich).
## Gerendert wird nur, solange `an` ist (Formationen [H] offen); sonst steht alles still.

## Karte der Vorschau: Checkpoints nie würfeln (Karte._zufalls_checkpoints zieht aus dem Zufall der Partie).
class VorschauKarte extends Karte:
	func _zufalls_checkpoints() -> Array[Vector2i]:
		return Werte.CHECKPOINTS.duplicate()


## Stellvertreter für main.gd – genau die Felder und Aufrufe, die Karte, Effekte und HdAnsicht brauchen.
class VorschauSpiel extends Node2D:
	var karte: Karte
	var figuren: Node2D
	var effekte: Effekte
	var hd: HdAnsicht
	var klonmaschine: Node = null
	var werkzeug := Karte.FREI
	var _zieh_von := Karte.KEINE
	var gegner: Array = []
	var _schlange: Array = []

	func melde(_text: String, _sek: float = 0.0) -> void:
		pass

	func wasd_kamera() -> bool:
		return false

	func weg_quellen() -> Dictionary:
		return {Werte.START_ZELLE: 1}   # nur der Hauptweg (Start in der Mitte der Zone)


const WELLE := ["hund", "hund", "hund", "schild", "hund", "hund", "fahne", "hund"]   # Beispielwelle (Attrappen)
const WELLE_ABSTAND := 0.75     # Sekunden zwischen zwei Gegnern
const WELLE_PAUSE := 2.5        # Pause, bis die Welle von vorn beginnt
const LEBEN_ATTRAPPE := 6       # so viele Treffer hält eine Attrappe aus (nur fürs Bild)
const REICHWEITE := 3.4         # Felder, auf die eine Stellung schießt
const TRUPPEN := ["technogunner", "scharfschuetze", "plasmawerfer"]

var an := false:
	set(v):
		an = v
		_schalten()
var spiel: VorschauSpiel
var _attrappen: Array = []      # {"knoten": Node2D, "figur": Figur, "weg": float, "leben": int, "tot": float}
var _stellungen: Array = []     # {"knoten": Node2D, "figur": Figur, "pause": float, "farbe": Color}
var _welle_zeit := 0.0
var _welle_nr := 0
var _weg_px: Array = []         # Wegpunkte in Kartenpixeln
var _weg_laenge := 0.0


func _init() -> void:
	own_world_3d = true
	transparent_bg = false
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_DISABLED


func _ready() -> void:
	spiel = VorschauSpiel.new()
	add_child(spiel)
	var k := VorschauKarte.new()
	spiel.karte = k
	k.spiel = spiel
	spiel.add_child(k)
	# Gelände der laufenden Karte (Fels, Wasser …) gehört nicht in die Beispielanlage
	for z: Vector2i in k.gelaende.keys():
		k.gelaende.erase(z)
	k.boden.clear()
	spiel.figuren = Node2D.new()
	spiel.figuren.y_sort_enabled = true
	spiel.add_child(spiel.figuren)
	spiel.effekte = Effekte.new()
	spiel.add_child(spiel.effekte)
	spiel.hd = HdAnsicht.new()
	spiel.add_child(spiel.hd)
	spiel.hd.einrichten(spiel)
	_ausschnitt()
	if not _wartend.is_empty():
		zeige.callv(_wartend)


var _wartend: Array = []
const ZOOM_PLUS := 0.05          # näher als „ganze Karte“: die Anlage füllt das Bild
const MITTE := Vector2(15.5, 7.4)  # Blickpunkt in Feldern (das Spielfeld rechts der Zone)


## Bildausschnitt der HD-Ansicht fest setzen (ihre Kamera folgt sonst Zoom und Schwenken der Spielerin).
func _ausschnitt() -> void:
	var hd := spiel.hd
	hd._tz = minf(1.0, hd._z_min + ZOOM_PLUS)
	hd._z = hd._tz
	hd._tcx = MITTE.x
	hd._cx = MITTE.x
	hd._tcz = MITTE.y
	hd._cz = MITTE.y
	hd._kamera_setzen()


## Die Anlage eines Plans bauen (Zeilen wie in nachschlag.gd: # Wall, S Stellung, T Turm, O Tor, F Fabrik, 1/2
## Checkpoints). `basis` = Basisfeld. Die Art eines Turms bestimmt wie im Spiel die Form der Erdwälle (Karte.turm_form).
func zeige(plan: Array, basis: Vector2i) -> void:
	if spiel == null:
		_wartend = [plan, basis]   # noch nicht im Baum: nach _ready bauen
		return
	_wartend = []
	var k := spiel.karte
	k.weg_sammeln(true)   # 01.12.: den Weg nur einmal am Ende neu rechnen, nicht nach jeder Mauer (Stocken beim Reiterwechsel)
	for z: Vector2i in k.feld.keys():
		k.entferne(z)
	for n in spiel.figuren.get_children():
		n.queue_free()
	_attrappen.clear()
	_stellungen.clear()
	k.basis = basis
	var cps: Array[Vector2i] = [Karte.KEINE, Karte.KEINE]
	for y in plan.size():
		var zeile: String = plan[y]
		for x in zeile.length():
			var z := Vector2i(x, y)
			match zeile[x]:
				"#", "S", "T", "O":
					k.setze(z, Karte.WALL)
				"F":
					k.setze(z, Karte.FABRIK)
					k.fabrik_typ[z] = TRUPPEN[(x + y) % TRUPPEN.size()]
					k.fabrik_stufe[z] = 1
				"1", "2":
					cps[int(zeile[x]) - 1] = z
	for y in plan.size():
		var zeile: String = plan[y]
		for x in zeile.length():
			var z := Vector2i(x, y)
			match zeile[x]:
				"S":
					k.baue_aus(z, Karte.STELLUNG)
					_truppe(z, TRUPPEN[(x * 7 + y * 3) % TRUPPEN.size()])
				"T":
					var art := k.turm_form(z)   # wie im Spiel: die Form der Erdwälle legt die Art fest
					k.baue_aus(z, Karte.TURM, art if Werte.TURMARTEN.has(art) else "geschuetz")
					var t := TurmBild.new()
					t.karte = k
					t.zelle = z
					t.position = k.mitte(z) + Vector2(0, 24)
					spiel.figuren.add_child(t)
				"O":
					k.baue_aus(z, Karte.TOR)
	for i in mini(2, k.checkpoints.size()):
		if cps[i] != Karte.KEINE:
			k.checkpoints[i] = cps[i]
	k.cp_aktiv = true
	k.weg_sammeln(false)   # rechnet den Weg einmal neu
	_weg_px.clear()
	_weg_laenge = 0.0
	for i in k.pfad.size():
		var p := k.mitte(k.pfad[i])
		if i > 0:
			_weg_laenge += p.distance_to(_weg_px[-1])
		_weg_px.append(p)
	_welle_zeit = 0.0
	_welle_nr = 0


## Truppe in Stellungs-Haltung (echte Figur, wie eine Einheit oben auf der Stellung).
func _truppe(z: Vector2i, typ: String) -> void:
	var knoten := Node2D.new()
	knoten.position = spiel.karte.mitte(z)
	spiel.figuren.add_child(knoten)
	var f := Figur.new()
	knoten.add_child(f)
	f.einrichten(Werte.EINHEITEN[typ])
	if Werte.grafik_neu and Werte.NEU_HALTUNG.has(typ):
		f.setze_haltung(Werte.NEU_HALTUNG[typ])
		f.haltung(true)
	_stellungen.append({"knoten": knoten, "figur": f, "pause": randf() * 1.5,
		"farbe": Color(str(Werte.EINHEITEN[typ].get("schussfarbe", "7fe0ff"))), "takt": float(Werte.EINHEITEN[typ]["abklingzeit"]) + 0.6})


func _attrappe(typ: String) -> void:
	var knoten := Node2D.new()
	spiel.figuren.add_child(knoten)
	var f := Figur.new()
	knoten.add_child(f)
	f.einrichten(Werte.GEGNER[typ])
	f.bewegt(true)
	_attrappen.append({"knoten": knoten, "figur": f, "weg": 0.0, "leben": LEBEN_ATTRAPPE, "tot": -1.0,
		"tempo": float(Werte.GEGNER[typ]["tempo"]) * Werte.ZELLE})


func _process(delta: float) -> void:
	_vignette_anpassen()
	if _weg_px.size() < 2:
		return
	# Welle: Gegner nacheinander, danach eine Pause, dann von vorn
	_welle_zeit += delta
	if _welle_nr < WELLE.size() and _welle_zeit >= _welle_nr * WELLE_ABSTAND:
		_attrappe(WELLE[_welle_nr])
		_welle_nr += 1
	if _welle_nr >= WELLE.size() and _attrappen.is_empty() and _welle_zeit > WELLE.size() * WELLE_ABSTAND + WELLE_PAUSE:
		_welle_zeit = 0.0
		_welle_nr = 0
	for a: Dictionary in _attrappen.duplicate():
		var knoten: Node2D = a["knoten"]
		if float(a["tot"]) >= 0.0:
			a["tot"] = float(a["tot"]) + delta
			knoten.modulate.a = maxf(0.0, 1.0 - float(a["tot"]) / 0.35)
			if float(a["tot"]) > 0.35:
				knoten.queue_free()
				_attrappen.erase(a)
			continue
		a["weg"] = float(a["weg"]) + float(a["tempo"]) * delta
		if float(a["weg"]) >= _weg_laenge:
			knoten.queue_free()   # an der Basis angekommen
			_attrappen.erase(a)
			continue
		var p := _punkt(float(a["weg"]))
		var vor := _punkt(float(a["weg"]) + 4.0)
		(a["figur"] as Figur).flip_h = vor.x < p.x - 0.5
		knoten.position = p
	# Stellungen schießen auf die nächste Attrappe in Reichweite
	for s: Dictionary in _stellungen:
		s["pause"] = float(s["pause"]) - delta
		if float(s["pause"]) > 0.0:
			continue
		var von: Vector2 = (s["knoten"] as Node2D).position
		var ziel: Dictionary = {}
		var beste := REICHWEITE * Werte.ZELLE
		for a: Dictionary in _attrappen:
			if float(a["tot"]) >= 0.0:
				continue
			var d := von.distance_to((a["knoten"] as Node2D).position)
			if d < beste:
				beste = d
				ziel = a
		if ziel.is_empty():
			continue
		s["pause"] = float(s["takt"])
		var nach: Vector2 = (ziel["knoten"] as Node2D).position
		(s["figur"] as Figur).flip_h = nach.x < von.x
		(s["figur"] as Figur).angriff(0.5)
		spiel.effekte.leuchtschuss(von, 38.0, nach, 10.0, s["farbe"], 0.18, 6.0)
		ziel["leben"] = int(ziel["leben"]) - 1
		if int(ziel["leben"]) <= 0:
			ziel["tot"] = 0.0


## Vignette und Tilt-Shift der HD-Ansicht sind auf das Spielfenster (1280×720) gesetzt – hier auf die Größe der Vorschau.
func _vignette_anpassen() -> void:
	var ebene: CanvasLayer = spiel.hd._vignette_ebene
	if ebene == null or ebene.get_child_count() == 0:
		return
	var flaeche := ebene.get_child(0) as Control
	if flaeche != null and flaeche.size != Vector2(size):
		flaeche.size = Vector2(size)


## Punkt auf dem Weg nach `s` Kartenpixeln.
func _punkt(s: float) -> Vector2:
	var rest := s
	for i in range(1, _weg_px.size()):
		var a: Vector2 = _weg_px[i - 1]
		var b: Vector2 = _weg_px[i]
		var l := a.distance_to(b)
		if rest <= l:
			return a.lerp(b, rest / maxf(l, 0.001))
		rest -= l
	return _weg_px[-1]


## Ein: rendern und laufen. Aus: alles steht, auch die inneren Zeichenflächen der HD-Ansicht.
func _schalten() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS if an else Node.PROCESS_MODE_DISABLED
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if an else SubViewport.UPDATE_DISABLED
	for vp in find_children("*", "SubViewport", true, false):
		(vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS if an else SubViewport.UPDATE_DISABLED
