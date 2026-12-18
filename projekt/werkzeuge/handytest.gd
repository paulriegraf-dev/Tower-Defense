extends SceneTree
## Block D (Handy): Variante B für alle Helden headless prüfen.
##   TD_TOUCH=1 godot --headless --path . --fixed-fps 60 -s werkzeuge/handytest.gd
## 1. Plätze: je Held bei 915×412 und 2400×1080 (quer) kein Knopf näher als 12 Bildpunkte an Rand oder Nachbar,
##    Tippfläche mindestens 44 Bildpunkte, höchstens fünf feste Knöpfe rechts.
## 2. Finger: je Held die festen Knöpfe antippen bzw. halten (Sprung/Schweben, großer Knopf, Ausweichen, Kontext),
##    Pauls Elemente und Zauberknopf, Ringleiste (Symbol antippen, Ring wählen, schließt nach 2 s), Wischen über den
##    Kontextknopf, Wisch-Lehre einmal je Profil. Am Ende „TEST HANDY OK“. Mit eigenem APPDATA starten.

var spiel: Node
var ego: EgoModus
var fehler: Array[String] = []
const HELDEN := ["brakk", "sonde7", "irrtuermer", "paul"]


func _initialize() -> void:
	if not Touch.ohne_maus():
		print("TEST HANDY: nur mit TD_TOUCH=1")
		quit(1)
		return
	Werte.setze_anfuehrer("brakk")
	Profil.setze_einstellung("perspektive_brakk", "ego")
	Profil.setze_einstellung(EgoTouch.WISCH_HINWEIS, false)
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	_ablauf.call_deferred()


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _bilder(n: int) -> void:
	for i in n:
		if ego != null and ego.brakk != null:
			ego.brakk.leben = ego.brakk.max_leben
		await process_frame


# ------------------------------------------------------------------ Plätze

## Knopf-Mitten und Radien in Bildschirmpunkten für ein Querformat B×H (Entwurf 1280×720, aspect expand).
func _plaetze(liste: Array, b: float, h: float) -> Array:
	var k := minf(b / 1280.0, h / 720.0)
	var d := Vector2(b / k - 1280.0, h / k - 720.0).max(Vector2.ZERO)
	var aus: Array = []
	for e: Array in liste:
		var p: Vector2 = e[1]
		var m := p + Vector2(d.x if p.x > 640.0 else 0.0, d.y)
		aus.append([str(e[0]), m * k, float(e[2]) * k, (float(e[2]) + 8.0) * k])
	return aus


func _pruefe_plaetze(held: String, liste: Array) -> void:
	for groesse: Vector2 in [Vector2(915, 412), Vector2(2400, 1080)]:
		var pl := _plaetze(liste, groesse.x, groesse.y)
		var eng: Array[String] = []
		for i in pl.size():
			var a: Array = pl[i]
			var m: Vector2 = a[1]
			var r: float = a[2]
			if m.x - r < 12.0 or m.y - r < 12.0 or groesse.x - (m.x + r) < 12.0 or groesse.y - (m.y + r) < 12.0:
				eng.append("%s am Rand" % a[0])
			if float(a[3]) * 2.0 < 44.0:
				eng.append("%s Tippfläche %d px" % [a[0], roundi(float(a[3]) * 2.0)])
			for j in range(i + 1, pl.size()):
				var b: Array = pl[j]
				var luecke := m.distance_to(b[1]) - r - float(b[2])
				if luecke < 12.0 and not _nie_zusammen(held, str(a[0]), str(b[0])):
					eng.append("%s–%s %.0f px" % [a[0], b[0], luecke])
		pruefe(eng.is_empty(), "%s %dx%d: Abstände ≥ 12 px, Tippflächen ≥ 44 px %s" % [held, groesse.x, groesse.y, str(eng)])


## Brakks alte Knöpfe „ring“ und „treppe“ erscheinen in Variante B nie.
func _nie_zusammen(held: String, a: String, b: String) -> bool:
	return held == "brakk" and (a in ["ring", "treppe"] or b in ["ring", "treppe"])


# ------------------------------------------------------------------ Finger

func _mitte(id: String) -> Vector2:
	var t := ego.touch
	for e: Array in t._liste():
		if str(e[0]) == id:
			return SichererRand.nach_aussen_voll(t._an(e[1]))
	return Vector2.INF


func _finger(p: Vector2, an: bool, index: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = p
	e.pressed = an
	root.push_input(e, true)


func _zieh(von: Vector2, nach: Vector2, index: int = 0) -> void:
	_finger(von, true, index)
	for i in range(1, 7):
		var d := InputEventScreenDrag.new()
		d.index = index
		d.position = von.lerp(nach, i / 6.0)
		root.push_input(d, true)
		await _bilder(1)
	_finger(nach, false, index)


func _tipp(id: String, halten: int = 2) -> void:
	var p := _mitte(id)
	if p == Vector2.INF:
		pruefe(false, "Knopf %s fehlt" % id)
		return
	_finger(p, true)
	await _bilder(halten)
	_finger(p, false)
	await _bilder(2)


func _feste_rechts() -> int:
	var n := 0
	for e: Array in ego.touch._liste():
		var id := str(e[0])
		if (e[1] as Vector2).x > 640.0 and ego.touch._sichtbar(id) and (e.size() < 5 or str(e[4]) == "fest" or ego.kit == null):
			if ego.kit == null and id in ["anker", "saeule", "zeitlupe", "ulti", "feld", "weg"]:
				continue   # erscheinen nur bei Bereitschaft
			n += 1
	return n


func _ablauf() -> void:
	for held: String in HELDEN:
		_pruefe_plaetze(held, EgoTouch.KNOEPFE if held == "brakk" else EgoTouch.KIT_KNOEPFE[held])
	while spiel.get("ego") == null or spiel.ego.touch == null:
		await _bilder(1)
	ego = spiel.ego
	for nd: Node in root.find_children("*", "", true, false):
		if nd is BrakkTutorial:
			(nd as BrakkTutorial)._ablehnen()
	await _bilder(60)
	if ego.landet():
		ego.landung._ende()   # headless wartet das Vorwärmen sonst lange
	var f := ego.brakk.fortschritt
	f.stufe = 10
	f.ringe.assign(["laser", "plasmagel", "markierung"])
	f.gewaehlt = 0
	spiel.bauzeit_rest = 999.0
	await _bilder(10)
	pruefe(ego.touch._wisch_t >= 0.0, "Wisch-Lehre läuft beim ersten Mal mit Ringen")
	await _ringe()
	spiel.starte_welle()   # im Kampf: kein Lichtterminal, der Kontextknopf hat keine Lage
	await _bilder(30)
	for held: String in HELDEN:
		if held != "brakk":
			ego.wechsle_anfuehrer(held)
			await _bilder(30)
		pruefe(ego.anfuehrer() == held, "Held %s" % held)
		var n := _feste_rechts()
		pruefe(n <= 5, "%s: %d feste Knöpfe rechts (höchstens 5)" % [held, n])
		match held:
			"sonde7":
				await _sonde()
			"irrtuermer":
				await _irrtuermer()
			"paul":
				await _paul()
	print("TEST HANDY OK" if fehler.is_empty() else "TEST HANDY FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func _ringe() -> void:
	var f := ego.brakk.fortschritt
	var t := ego.touch
	_finger(SichererRand.nach_aussen_voll(t._ringsymbol_mitte()), true)
	await _bilder(2)
	_finger(SichererRand.nach_aussen_voll(t._ringsymbol_mitte()), false)
	await _bilder(2)
	pruefe(t._leiste_offen(), "Ringsymbol antippen öffnet die Ringleiste")
	pruefe(t._wisch_t < 0.0 and bool(Profil.einstellung(EgoTouch.WISCH_HINWEIS, false)), "Wisch-Lehre gesehen (Profil)")
	var p := SichererRand.nach_aussen_voll(t._leiste_mitten()[2])
	_finger(p, true)
	await _bilder(2)
	_finger(p, false)
	pruefe(f.gewaehlt == 2, "Ring 3 aus der Leiste gewählt (gewählt %d)" % f.gewaehlt)
	var bis := Time.get_ticks_msec() + EgoTouch.LEISTE_MS + 150
	while Time.get_ticks_msec() < bis:   # Echtzeit
		await _bilder(1)
	pruefe(not t._leiste_offen(), "Ringleiste schließt nach 2 s")
	var k := _mitte("aktion")
	await _zieh(k + Vector2(-50, 0), k + Vector2(50, 0))
	await _bilder(2)
	pruefe(f.gewaehlt == 0, "Wischen über den Kontextknopf: nächster Ring (gewählt %d)" % f.gewaehlt)


func _sonde() -> void:
	var so := ego.kit as EgoSonde
	var h0 := ego.hoehe
	var p := _mitte("sprung")
	_finger(p, true)
	await _bilder(30)
	pruefe(ego.taste_gehalten("leertaste"), "Sonde: Sprungknopf gehalten = Leertaste gehalten")
	pruefe(ego.hoehe > h0 + 0.2, "Sonde: schwebt beim Halten (%.2f -> %.2f)" % [h0, ego.hoehe])
	_finger(p, false)
	await _bilder(60)
	p = _mitte("haupt")
	_finger(p, true)
	await _bilder(3)
	pruefe(so._rechts, "Sonde: großer Knopf hält den Laser")
	_finger(p, false)
	await _bilder(2)
	pruefe(not so._rechts, "Sonde: Laser los")
	await _tipp("beweg")
	pruefe(so._schub >= 0.0 or so._schub_rest > 0.0, "Sonde: Schub")
	pruefe(ego.touch._sichtbar("waffe"), "Sonde: Waffenknopf sichtbar (Stufe 10)")
	await _tipp("waffe")
	await _bilder(5)
	pruefe(so.waffe == "schrot", "Sonde: Waffe → Schrotflinte (%s)" % so.waffe)
	so._wechsel_rest = 0.0
	await _tipp("waffe")
	pruefe(so.waffe == "schildpistole", "Sonde: Waffe → Schild und Pistole (%s)" % so.waffe)
	so._wechsel_rest = 0.0
	await _tipp("waffe")
	pruefe(so.waffe == "", "Sonde: Waffe → MP (%s)" % so.waffe)
	pruefe(ego.touch._kit_taste("aktion") == "Q", "Sonde: Kontext ohne Lage = Teleport")


func _irrtuermer() -> void:
	var irr := ego.kit as EgoIrrtuermer
	var p := _mitte("haupt")
	_finger(p, true)
	await _bilder(20)
	pruefe(irr._taste_r or irr._hack, "Irrtürmer: großer Knopf lädt den Fingerstrahl bzw. hackt")
	_finger(p, false)
	await _bilder(5)
	pruefe(not irr._taste_r and not irr._hack, "Irrtürmer: losgelassen")
	await _bilder(60)
	await _tipp("beweg")
	pruefe(ego._tumble >= 0.0 or ego._tumble_rest > 0.0, "Irrtürmer: Ausweichen (Rolle)")
	var vorher: Vector2 = irr.pp.hier
	await _tipp("aktion")
	pruefe(irr.pp.hier != vorher, "Irrtürmer: Kontext ohne Lage = PliPlop hierher/folgen")


func _paul() -> void:
	var pa := ego.kit as EgoPaul
	pa.zauber.slots.clear()
	for id: String in ["elem_q", "elem_x", "elem_v"]:
		pruefe(ego.touch._sichtbar(id), "Paul: %s sichtbar" % id)
		await _tipp(id)
	pruefe(pa.zauber.slots.size() == 3, "Paul: drei Elemente eingelegt (%s)" % str(pa.zauber.slots))
	await _tipp("haupt")
	pruefe(pa.zielt, "Paul: Zauberknopf öffnet den Zielmodus")
	pruefe(ego.touch._sichtbar("weg"), "Paul: im Zielmodus „Weglegen“ zum Abbrechen")
	await _tipp("haupt")
	await _bilder(5)
	pruefe(not pa.zielt, "Paul: Zauberknopf im Zielmodus zaubert")
	var vor := pa._blink_rest
	await _tipp("beweg")
	pruefe(pa._blink_rest > vor, "Paul: Blink")
	var p := _mitte("muenze")
	_finger(p, true)
	await _bilder(3)
	pruefe(pa._links, "Paul: Münzknopf gehalten wirft")
	_finger(p, false)
	await _bilder(3)
	pruefe(not pa._links or ego._feuer, "Paul: Münzknopf los")
