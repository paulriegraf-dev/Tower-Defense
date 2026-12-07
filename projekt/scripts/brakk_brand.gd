class_name BrakkBrand
## 7.12. (Paul): Brandring – Brakks eigene Brandfelder (jeder N-te Pistolentreffer, RINGE brandfeld "brand_jeder").
## Sie liegen in main._braende wie alle Brandfelder, tragen aber an Stelle FELD_MARKE eine Marke (1 = Brakk, 2 = mit Heilsperre).
## Deckel: höchstens JE_ZIEL schaden einem Ziel gleichzeitig, höchstens GESAMT liegen (das älteste verlöscht).
## Brandfelder von Truppen, Türmen, Lichtsäule und Kits haben keine Marke und bleiben, wie sie sind.

const FELD_MARKE := 7               # Index im Eintrag von main._braende (lege_brand füllt 0..6)
const JE_ZIEL := 2
const GESAMT := 12
const SPERRE_MS := 300              # Heilsperre: so lange nach dem letzten Brandtakt (ms)
const STICH := Color(1.0, 0.8, 0.66)   # kleiner Farbstich an Brennenden (nur mit Heilsperre)

static var _gefaerbt: Array = []    # Sprites mit Farbstich aus dem letzten Takt


## Ein Brandfeld Brakks legen (Brakk-Quelle muss gesetzt sein). Liegen schon GESAMT, verlöscht das älteste.
static func lege(spiel: Node, mitte: Vector2, radius: float, schaden_je_sek: float, heilsperre: bool) -> void:
	var eigene: Array = (spiel._braende as Array).filter(func(b: Array) -> bool: return b.size() > FELD_MARKE and float(b[2]) > 0.0)
	while eigene.size() >= GESAMT:
		var alt: Array = eigene.pop_front()
		(spiel._braende as Array).erase(alt)
		_bild_weg(spiel, alt[0], float(alt[1]))
	spiel.lege_brand(mitte, radius, schaden_je_sek)
	((spiel._braende as Array).back() as Array).append(2 if heilsperre else 1)


static func _bild_weg(spiel: Node, mitte: Vector2, radius: float) -> void:
	var liste: Array = spiel.effekte._braende
	for i in liste.size():
		if (liste[i][0] as Vector2) == mitte and is_equal_approx(float(liste[i][1]), radius):
			liste.remove_at(i)
			return


## Zu Beginn jedes Brandtakts (main._braende_wirken): Farbstich des letzten Takts zurücknehmen.
static func beginn() -> void:
	for s in _gefaerbt:
		if is_instance_valid(s):
			(s as CanvasItem).self_modulate = Color.WHITE
	_gefaerbt.clear()


## Darf Brandfeld `b` dem Ziel `g` in diesem Takt schaden? Zählt Brakks Felder je Ziel (`zaehler`) und setzt die Heilsperre.
static func darf(b: Array, g: Gegner, zaehler: Dictionary) -> bool:
	if b.size() <= FELD_MARKE:
		return true
	if int(b[FELD_MARKE]) == 2:
		_sperre(g)
	var n := int(zaehler.get(g, 0))
	if n >= JE_ZIEL:
		return false
	zaehler[g] = n + 1
	return true


static func _sperre(g: Gegner) -> void:
	var bis := Time.get_ticks_msec() + SPERRE_MS
	g.heilsperre_bis = maxi(g.heilsperre_bis, bis)   # Sanitäter (Gegner._heile)
	var spr: CanvasItem = g.get("_sprite")
	if g is Order24.TechnoZiel and is_instance_valid((g as Order24.TechnoZiel).einheit):
		var e: Einheit = (g as Order24.TechnoZiel).einheit
		e.set_meta("heilsperre_bis", maxi(int(e.get_meta("heilsperre_bis", 0)), bis))   # Heilturm (Turmfeuer)
		spr = e.get("_sprite")
	if spr != null and not _gefaerbt.has(spr):
		spr.self_modulate = STICH
		_gefaerbt.append(spr)


## Befehl 24: Brakks Brandfelder brennen auch die Technoclan-Ziele (mit demselben Deckel je Ziel).
static func techno(spiel: Node, b: Array, schaden: float, zaehler: Dictionary) -> void:
	var o24: Order24 = spiel.order24
	for t: Gegner in o24.ego_ziele():
		if (b[0] as Vector2).distance_to(t.position) <= float(b[1]) and darf(b, t, zaehler):
			t.nimm_schaden(schaden, true)
