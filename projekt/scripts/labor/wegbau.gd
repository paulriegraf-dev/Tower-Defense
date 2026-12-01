class_name Wegbau
extends RefCounted
## Balance-Labor: Wälle planen, ohne den Gegnerweg zu schließen. Das Spiel verbietet das nicht – ein Erdwall „kostet“ den
## Gegner nur so viel wie 1000 Felder Umweg, er bricht also durch, sobald kein anderer Weg offen ist. „Offen“ heißt hier:
## Keiner der Wege (Hauptweg und die Wege von den anderen Eingängen) muss durch mehr Erdwälle als vorher.
## Alles rechnet nur mit der Wegsuche der Karte und lässt sie so zurück, wie sie war.

const N4: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func _denke_dazu(k: Karte, dazu: Array) -> void:
	var a := k._astar_gegner["hund"] as AStarGrid2D
	for z: Vector2i in dazu:
		if k.in_karte(z):   # 29.11.: Felder außerhalb der Karte kennt die Wegsuche nicht („Point (19,-1) out of bounds“)
			a.set_point_weight_scale(z, k._gewicht("hund", Karte.WALL))


static func _vergiss(k: Karte, dazu: Array) -> void:
	for z: Vector2i in dazu:
		if k.in_karte(z):
			k._gewichte_fuer(z)


## Die Gegnerwege, als stünden auf `dazu` zusätzlich Erdwälle: zuerst der Hauptweg von jetzt, dann die Wege von JEDEM
## Startpunkt, den eine Welle haben kann – von der Zone und ihren Eingängen durch alle Checkpoints und von jedem
## Checkpoint aus, den der Gegner halten kann. Nur den jetzigen Weg zu prüfen reicht nicht: Wird ein Checkpoint
## zurückerobert, beginnt der Weg wieder woanders.
static func wege(k: Karte, dazu: Array = []) -> Array:
	_denke_dazu(k, dazu)
	var aus: Array = [k._route("hund")]
	if Werte.ZONE2.size == Vector2i.ZERO:
		var starts: Array = [Werte.START_ZELLE, Vector2i(0, 1), Vector2i(0, Werte.ZEILEN - 2)] if Werte.EINGAENGE.is_empty() else Array(Werte.EINGAENGE)
		for start: Vector2i in starts:
			aus.append(k._route_ab("hund", start, -1, 0))
		for i in k.checkpoints.size():
			aus.append(k._route_ab("hund", k.checkpoints[i], -1, i + 1))
	_vergiss(k, dazu)
	return aus


## So oft muss ein Weg durch einen Erdwall (0 = ganz offen).
static func durch(k: Karte, weg: Array, dazu: Array = []) -> int:
	var n := 0
	for z: Vector2i in weg:
		if k.inhalt(z) == Karte.WALL or dazu.has(z):
			n += 1
	return n


static func durch_alle(k: Karte, dazu: Array = []) -> int:
	var n := 0
	for w: Array in wege(k, dazu):
		n += durch(k, w, dazu)
	return n


static func offen_mit(k: Karte, dazu: Array) -> bool:
	var vorher := wege(k)
	var nachher := wege(k, dazu)
	for i in nachher.size():
		if durch(k, nachher[i], dazu) > (durch(k, vorher[i]) if i < vorher.size() else 0):
			return false
	return true


## Länge des Hauptwegs, als stünden auf `dazu` zusätzlich Erdwälle.
static func laenge(k: Karte, dazu: Array = []) -> int:
	return hauptweg(k, dazu).size()


static func hauptweg(k: Karte, dazu: Array = []) -> Array:
	_denke_dazu(k, dazu)
	var weg: Array = k._route("hund")
	_vergiss(k, dazu)
	return weg


## Der Teil des Hauptwegs außerhalb der Zone des Gegners.
static func route(k: Karte) -> Array:
	return (k.pfad as Array).filter(func(z: Vector2i) -> bool: return z.x >= Werte.ZONE_SPALTEN)


## Stelle von `z` auf der Route (das Feld selbst, sonst das nächste); -1 = keine Route.
static func index_bei(r: Array, z: Vector2i) -> int:
	var beste := -1
	var d_beste := INF
	for i in r.size():
		var d := Vector2((r[i] as Vector2i) - z).length()
		if d < d_beste:
			d_beste = d
			beste = i
	return beste


## Das Wegstück vor einem Ziel (Basis oder verlorener Checkpoint): die `n` Felder davor. Liegt das Ziel am Anfang des
## Wegs (dort startet nach dem Verlust die nächste Welle), die `n` Felder danach.
static func fenster_vor(k: Karte, ziel: Vector2i, n: int = 8) -> Array:
	var r := route(k)
	var i := index_bei(r, ziel)
	if i < 0:
		return []
	var stueck: Array = r.slice(i, i + n) if i < 3 else r.slice(maxi(0, i - n), i)
	return stueck.filter(func(z: Vector2i) -> bool: return not k.checkpoints.has(z) and not k.ist_basis(z))


## Freie Felder höchstens `weit` Felder um das Wegstück, die nächsten am Ende des Stücks (beim Ziel) zuerst.
static func felder_um_stueck(k: Karte, stueck: Array, weit: int = 1) -> Array:
	var gesehen := {}
	var aus: Array = []
	for i in range(stueck.size() - 1, -1, -1):
		var z: Vector2i = stueck[i]
		for dy in range(-weit, weit + 1):
			for dx in range(-weit, weit + 1):
				var f := z + Vector2i(dx, dy)
				if absi(dx) + absi(dy) <= weit and not gesehen.has(f) and f.x >= Werte.ZONE_SPALTEN and k.ist_bebaubar(f):
					gesehen[f] = true
					aus.append(f)
	return aus


## Gerade und schräge Richtungen: Die Wegsuche kennt nur vier Richtungen, darum sperrt auch eine schräge Kette.
const LINIEN: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, -1)]


## Höchstens `anzahl` neue Wälle in einer Linie (vorhandene Wälle dürfen mitzählen), die den Hauptweg nahe dem
## Wegstück am meisten verlängern, ohne ihn zu schließen; bei Gleichstand die mit weniger Wällen und näher am Ziel.
## Einzelne Wälle bringen auf offenem Feld meist nichts, weil es viele gleich lange Wege gibt. [] = kein Umweg möglich.
static func umweg_felder(k: Karte, stueck: Array, anzahl: int) -> Array:
	return linie(k, felder_um_stueck(k, stueck, 2), LINIEN, anzahl, func(_f: Vector2i, _neu: Array) -> bool: return true)


## Beste Linie ab einem der Felder `anfaenge` in einer der `richtungen`; `erlaubt` darf einzelne Felder ausschließen.
static func linie(k: Karte, anfaenge: Array, richtungen: Array, anzahl: int, erlaubt: Callable) -> Array:
	var jetzt := laenge(k)
	var beste: Array = []
	var gewinn_beste := 0
	for start: Vector2i in anfaenge:
		for r: Vector2i in richtungen:
			var neu: Array = []
			for i in anzahl + 2:
				var f := start + r * i
				if k.inhalt(f) == Karte.WALL:
					continue
				if neu.size() >= anzahl or not k.in_karte(f) or f.x < Werte.ZONE_SPALTEN or not k.ist_bebaubar(f) or not erlaubt.call(f, neu):
					break
				neu.append(f)
				var gewinn := laenge(k, neu) - jetzt
				if gewinn > 0 and (gewinn > gewinn_beste or (gewinn == gewinn_beste and neu.size() < beste.size())) and offen_mit(k, neu):
					gewinn_beste = gewinn
					beste = neu.duplicate()
	return beste
