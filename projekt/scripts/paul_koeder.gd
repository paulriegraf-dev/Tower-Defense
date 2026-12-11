class_name PaulKoeder
extends Einheit
## Köder aus Pauls Falschgeld (QQX): ein glitzernder Münzhaufen, auf den die Gegner schießen und schlagen.
## Er ist eine Einheit ohne Weg, ohne Angriff und mit viel Leben, steht aber nicht in `spiel.einheiten`: Die
## Zielwahl (`main.naechste_bodeneinheit`, `main.fernziel`) fragt zuerst `PaulKoeder.naechster`. In Reichweite
## nehmen Gegner also den Haufen statt Truppen und Paul; ihren Weg ändern sie nicht.
## Nach „liegt“ Sekunden oder wenn er „leben“ Schaden gefressen hat, platzt er (Schaden im Umkreis).

static var alle: Array = []   # ohne Typ: freigegebene Köder (Szenenwechsel) dürfen drinstehen

var kit: EgoPaul
var rest := 0.0
var gefressen := 0.0
var _knall_schaden := 0.0
var _knall_radius := 0.0
var _haufen: Array[Sprite3D] = []
var _zeit := 0.0
var fertig := false
var illusion := false             # über eine Silhouette entstanden (Kennzahl „Illusionist“)


## Nächster Köder in `max_abstand` Pixeln um `von` (oder null).
static func naechster(von: Vector2, max_abstand: float) -> Einheit:
	var bester: Einheit = null
	var beste := max_abstand * max_abstand
	for k: Variant in alle:
		if not is_instance_valid(k) or (k as PaulKoeder).fertig:
			continue
		var d := von.distance_squared_to((k as PaulKoeder).position)
		if d <= beste:
			beste = d
			bester = k
	return bester


static func aufraeumen() -> void:
	for k: Variant in alle.duplicate():
		if is_instance_valid(k):
			(k as PaulKoeder)._weg()
	alle.clear()


func einrichten(p_kit: EgoPaul, wo: Vector2, sek: float, staerke: float) -> void:
	kit = p_kit
	spiel = p_kit.ego.spiel
	karte = p_kit.ego.karte
	var d: Dictionary = Werte.PAUL_EGO["falschgeld"]
	max_leben = float(d["leben"])
	leben = max_leben
	rest = sek
	_knall_schaden = float(d["knall"]) * staerke
	_knall_radius = float(d["knall_radius"]) * Werte.ZELLE * p_kit.trank_faktor("weite")
	zustand = Zustand.BODEN
	daten = {"reichweite": 0.0, "leben": max_leben, "schaden": 0.0}
	position = wo
	visible = false   # gezeichnet wird in 3D (Münzhaufen)
	spiel.add_child(self)
	alle.append(self)
	for i in 7:
		var m := p_kit.muenz_bild()
		p_kit.ego.hd.add_child(m)
		var a := TAU * i / 7.0
		var r := 0.0 if i == 0 else 0.16
		m.position = p_kit.ego._zu3d(wo, 0.08 + (0.14 if i == 0 else 0.0)) + Vector3(cos(a) * r, 0, sin(a) * r)
		_haufen.append(m)
	p_kit.ego.spiel.effekte.welle(wo, Werte.ZELLE * 0.8, PaulZauber.GOLD, "funk", 0.4)


func _physics_process(_takt: float) -> void:
	pass   # steht nur da


func _draw() -> void:
	pass


func am_boden() -> bool:
	return not fertig


func in_stellung() -> bool:
	return false


func nimm_fernschaden(menge: float) -> void:
	nimm_schaden(menge)


func nimm_schaden(menge: float) -> void:
	if fertig:
		return
	gefressen += menge
	if is_instance_valid(kit):
		kit.ego._funke(kit.ego._zu3d(position, 0.3), 0.06, PaulZauber.GOLD)
	if gefressen >= max_leben:
		platzen()


## Jedes Bild (aus PaulMisch): Glitzern, Ablauf.
func weiter(dt: float) -> void:
	if fertig:
		return
	_zeit += dt
	rest -= dt
	for i in _haufen.size():
		var m := _haufen[i]
		if is_instance_valid(m):
			m.frame = int(_zeit * 8.0 + i) % 4
			var hell := 1.0 + 0.6 * maxf(0.0, sin(_zeit * 9.0 + i * 1.7))
			m.modulate = Color(hell, hell, hell * 0.8) if rest > 1.0 or int(_zeit * 10.0) % 2 == 0 else Color(1, 0.6, 0.4)
			m.position = kit.ego._zu3d(position, 0.08 + (0.14 if i == 0 else 0.0)) + Vector3(cos(TAU * i / 7.0) * (0.0 if i == 0 else 0.16), 0, sin(TAU * i / 7.0) * (0.0 if i == 0 else 0.16))
	if rest <= 0.0:
		platzen()


func platzen() -> void:
	if fertig:
		return
	fertig = true
	var ego := kit.ego
	ego.spiel.effekte.welle(position, _knall_radius, PaulZauber.GOLD, "funk", 0.5)
	ego.fx._einschlag(ego._zu3d(position, 0.3), PaulZauber.GOLD, 1.6)
	kit.illusion = illusion
	for g: Gegner in ego.spiel.ego_gegner().duplicate():
		if is_instance_valid(g) and not g._tot and not ego.spiel._geschuetzt(g) and g.position.distance_to(position) <= _knall_radius:
			kit.trifft(g, _knall_schaden, "falschgeld")
	kit.illusion = false
	ego._trauma = minf(1.0, ego._trauma + 0.2)
	Ton.spiele(ego.spiel, "hit-boom", -8.0)
	_weg()


func _weg() -> void:
	fertig = true
	alle.erase(self)
	for m in _haufen:
		if is_instance_valid(m):
			m.queue_free()
	_haufen.clear()
	queue_free()
