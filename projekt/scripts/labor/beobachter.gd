class_name Beobachter
extends RefCounted
## Balance-Labor: hört in einer Bot-Partie mit, was in der Welle passiert – das, was ein Spieler sieht, das Spiel aber
## nicht aufhebt (Fabriken werden zur Bauphase repariert, Treffer haben keinen Ort). Verändert nichts an der Simulation.
## Gehört zu BotApi (bot.beobachter). welle_beginnt() ruft BotApi.welle_starten(), tick() der Lauf in jedem Bild der
## Welle, welle_endet() der Lauf, sobald sie vorbei ist.

var spiel: Node   # main.gd

# --- letzte Welle
var leben_verloren := 0
var cp_verloren: Array[int] = []   # Nummern der in dieser Welle verlorenen Checkpoints (auch zurückeroberte)
var fabriken_getroffen := {}       # Fabrik-Zelle -> {"schaden": 0..1 (1 = ausgefallen oder weg), "sphaere": Zelle oder KEINE}
var treffer := {}                  # Zelle des getroffenen Gegners -> Schaden
# --- ganze Partie
var treffer_gesamt := {}
var posten_schaden := {}           # Zelle der Stellung, des Turms oder MG-Nests -> Schaden von dort

var _leben_start := 0
var _cp_start: Array = []
var _fabriken_start: Array = []
var _verbunden := false


func _init(p_spiel: Node) -> void:
	spiel = p_spiel
	spiel.schaden_horcher = _treffer


func welle_beginnt() -> void:
	if not _verbunden:
		_verbunden = true
		spiel.karte.ausgefallen_ist.connect(_weg_oder_ausgefallen)
		spiel.karte.zerstoert.connect(_weg_oder_ausgefallen)
	leben_verloren = 0
	cp_verloren = []
	fabriken_getroffen = {}
	treffer = {}
	_leben_start = spiel.leben
	_cp_start = Array(spiel.karte.cp_feind)
	_fabriken_start = spiel.fabriken.keys()


func tick() -> void:
	if spiel.phase != 1:
		return
	var k: Karte = spiel.karte
	_zaehle_verluste()
	for z: Vector2i in _fabriken_start:
		if not k.feld.has(z):
			continue
		var voll: float = k.max_leben(int(k.feld[z]))
		if k.ausgefallen.has(z):
			_fabrik(z, 1.0)
		elif float(k.leben.get(z, voll)) < voll - 0.01:
			_fabrik(z, 1.0 - float(k.leben[z]) / voll)


func welle_endet() -> void:
	_zaehle_verluste()


func _zaehle_verluste() -> void:
	leben_verloren = maxi(0, _leben_start - int(spiel.leben))
	for i in spiel.karte.cp_feind.size():
		if spiel.karte.cp_feind[i] and i < _cp_start.size() and not _cp_start[i] and not cp_verloren.has(i):
			cp_verloren.append(i)


func _weg_oder_ausgefallen(z: Vector2i, typ: int) -> void:
	if typ == Karte.FABRIK or typ == Karte.BATTERIE:
		_fabrik(z, 1.0)


func _fabrik(z: Vector2i, schaden: float) -> void:
	if not _fabriken_start.has(z):
		return
	if not fabriken_getroffen.has(z):
		fabriken_getroffen[z] = {"schaden": 0.0, "sphaere": Karte.KEINE}
	var e: Dictionary = fabriken_getroffen[z]
	e["schaden"] = maxf(float(e["schaden"]), schaden)
	if e["sphaere"] == Karte.KEINE:
		e["sphaere"] = _sphaere_bei(z)


## Von wo schießt die nächste Battlesphäre in Reichweite auf die Fabrik? (KEINE = keine in der Nähe, z. B. Schleuder)
func _sphaere_bei(z: Vector2i) -> Vector2i:
	var k: Karte = spiel.karte
	var weite: float = (float(Werte.GEGNER["sphaere"].get("reichweite", 3.0)) + 0.5) * Werte.ZELLE
	var beste := Karte.KEINE
	var d_beste := weite
	for g in spiel.gegner:
		if not is_instance_valid(g) or g.typ != "sphaere":
			continue
		var d: float = g.position.distance_to(k.mitte(z))
		if d <= d_beste:
			d_beste = d
			beste = k.zelle_bei(g.position)
	return beste


func _treffer(g: Node2D, menge: float) -> void:
	if menge <= 0.0:
		return
	var ort: Vector2i = spiel.karte.zelle_bei(g.position)
	treffer[ort] = float(treffer.get(ort, 0.0)) + menge
	treffer_gesamt[ort] = float(treffer_gesamt.get(ort, 0.0)) + menge
	var von := Karte.KEINE
	var wer: Variant = spiel.schuetze
	var quelle: String = spiel.schadensquelle
	if quelle.begins_with("turm:") and spiel.schadensobjekt != Karte.KEINE:
		von = spiel.schadensobjekt
	elif quelle.begins_with("mg:"):
		var xy := quelle.trim_prefix("mg:").split(",")
		if xy.size() == 2:
			von = Vector2i(int(xy[0]), int(xy[1]))
	elif typeof(wer) == TYPE_OBJECT and is_instance_valid(wer) and wer is Einheit and (wer as Einheit).in_stellung():
		von = (wer as Einheit).posten_zelle
	if von != Karte.KEINE:
		posten_schaden[von] = float(posten_schaden.get(von, 0.0)) + menge


## Summe der Werte aus `karte_werte` (Zelle -> Zahl) im Umkreis von `radius` Feldern um `z`.
static func im_umkreis(karte_werte: Dictionary, z: Vector2i, radius: float) -> float:
	var s := 0.0
	for o: Vector2i in karte_werte:
		if Vector2(o - z).length() <= radius:
			s += float(karte_werte[o])
	return s
