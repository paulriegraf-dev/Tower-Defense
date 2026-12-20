class_name WebAblaufHelden
extends Node
## Erst-Einsatz der Helden im Normalmodus (Browser, siehe web_ablauf.gd): Aufstieg, Schuss, Q, E, R, dieselben mit beiden
## Meister-Sätzen, Tod und Rückkehr – jede Aktion zum ersten Mal. Gegner und Truppen kämpfen schon vorher, damit nur die
## Helden gemessen werden. Start: ?mess=normal&held=<held>&ansicht=<hd|neu>&ablauf. Nur zum Messen, nie im Spiel.

var spiel: Node
var _los_ab := -1
var _fest: Array = []   # [Gegner, Ort]: Ziele der Türme bleiben stehen


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_melde({"n": "start", "art": "start"})
	_ablauf()


func _melde(d: Dictionary) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(window.tdAblauf=window.tdAblauf||[]).push(Object.assign(%s,{t:performance.now()}))" % JSON.stringify(d), true)
	else:
		print("ABLAUF ", JSON.stringify(d))


func _process(_dt: float) -> void:
	if not is_instance_valid(spiel) or not spiel.is_inside_tree():
		spiel = get_tree().current_scene
		return
	var h: Variant = spiel.get("_hud")
	if h != null and h.has_method("pause_aus") and h.pausiert():
		h.pause_aus()
	if _los_ab >= 0:
		spiel._spawn_in = 1.0e9
	if not _fest.is_empty():
		spiel.leben = 99   # die echte Welle darf die Messung nicht beenden
	for paar: Array in _fest:
		if is_instance_valid(paar[0]):
			paar[0].position = paar[1]


func _warte(sek: float) -> void:
	await get_tree().create_timer(sek, true, false, true).timeout


## Wartet, bis 4 s lang kein Bild über 40 ms lag: Der Aufbau der Karte und des Kampfs soll nicht mitgemessen werden.
func _ruhe() -> void:
	var ab := Time.get_ticks_msec()
	var ruhig := ab
	var letzt := ab
	while Time.get_ticks_msec() - ruhig < 4000 and Time.get_ticks_msec() - ab < 60000:
		await get_tree().process_frame
		var jetzt := Time.get_ticks_msec()
		if jetzt - letzt > 40:
			ruhig = jetzt
		letzt = jetzt


func _schritt(name: String, tat: Callable, sek := 1.2) -> void:
	_melde({"n": name, "art": "anfang"})
	tat.call()
	await _warte(sek)
	_melde({"n": name, "art": "ende"})
	await _warte(0.5)


func _gegner(anzahl: int) -> void:
	for i in anzahl:
		var g: Gegner = spiel._neuer_gegner("hund" if i % 2 == 0 else "schwarm", spiel.karte.zelle_bei(spiel.kommandant.position), 0)
		g.position = spiel.kommandant.position + Vector2(90 + i * 14, -30 + i * 9)
		g.max_leben = 90000.0
		g.leben = g.max_leben


func _taste(t: String, pz: Vector2i) -> void:
	var k: Kommandant = spiel.kommandant
	k.kit.q_rest = 0.0
	k.kit.e_rest = 0.0
	k.kit.r_genutzt = false
	k.klon_rest = 0
	if k.kit is FigurPaul:
		k.kit.shift_rest = 0
		if t == "r":
			spiel.karte.cp_feind[0] = true
			spiel.leben -= 1
	var punkt := k.position + Vector2(110, 0)
	if k.stufen.held == "irrtuermer" and t == "q":
		punkt = spiel.karte.mitte(pz)
	var text: String = k.kit.taste(t, punkt)
	if k.kit.wartet_auf_klick():
		var alt: Vector2i = k.kit.pp_wahl
		for v: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3), Vector2i(4, 2), Vector2i(-4, 2)]:
			if k.kit.pp_grund(alt, alt + v) == "":   # erstes erlaubtes Feld: Er soll wirklich rollen
				text = k.kit.klick(alt + v)
				break
	_melde({"n": t, "art": "text", "text": text})


func _ablauf() -> void:
	while spiel == null or spiel.get("_hud") == null or spiel.get("held_steuerung") == null:
		await _warte(0.2)
	await _warte(6.0)   # Ladebild, Vorwärmen
	while spiel.welle < 3:
		spiel._naechste_bauphase()
	spiel.budget = 9000
	var z: Vector2i = spiel.karte.basis + Vector2i(-5, 0)
	while not spiel.karte.ist_begehbar(z):
		z.x -= 1
	spiel.baue(z, Karte.KOMMANDANT, true)
	var k: Kommandant = spiel.kommandant
	var pz := z + Vector2i(1, 2)
	if k.stufen.held == "irrtuermer":
		BotApi.new(spiel).wunschturm(pz, "pliplop")
	spiel.zeige_ort(k.position)
	k.stufen.setze(3)
	spiel.starte_welle(true)
	_los_ab = 0
	for i in 3:
		var e := Einheit.new()
		spiel.figuren.add_child(e)
		e.start(spiel, spiel.karte, "technogunner", z, 0, "", "")
		e.position = k.position + Vector2(-40 + i * 40, 60)
		spiel.einheiten.append(e)
	k.unverwundbar = 9999.0
	k.kit._abkling = 9999.0   # der Held selbst schießt erst im ersten Schritt
	_gegner(6)
	await _ruhe()
	_melde({"n": "bereit", "art": "bereit"})
	await _schritt("Auswählen", func() -> void: spiel.held_steuerung.waehle())
	await _schritt("Heldenmenü", func() -> void: spiel.held_steuerung.oeffne_menue())
	spiel.held_steuerung.oeffne_menue()
	await _schritt("Schuss", func() -> void: k.kit._abkling = 0.0)
	await _schritt("Aufstieg mit Aura", func() -> void:
		k.stufen.steige()
		k.stufen.steige())
	k.stufen.setze(7)
	k.stufe_anwenden()
	for t: String in ["q", "e", "r"]:
		await _schritt(t.to_upper(), _taste.bind(t, pz), 2.0)
	for satz in 2:
		k.kit.faellt()   # laufende Wirkungen beenden
		k.stufen.setze(10)
		k.stufen.meister.clear()
		for p: String in HeldStufen.KARTEN_PLAETZE:
			k.stufen.waehle(p, str(k.stufen.karten(p)[satz]["id"]))
		k.stufe_anwenden()
		for t: String in ["q", "e", "r"]:
			await _schritt("%s Meister %d" % [t.to_upper(), satz + 1], _taste.bind(t, pz), 2.0)
	await _schritt("Tod", func() -> void:
		k.unverwundbar = 0.0
		k.luft = false
		k.leben = 1.0
		k.nimm_schaden(999999.0), 2.5)
	for g in spiel.gegner.duplicate():
		spiel.gegner_entfernt(g)
	await _warte(0.5)
	await _schritt("Rückkehr", func() -> void: k._zurueckkommen(), 1.5)
	if k.stufen.held == "irrtuermer":   # die Formtürme sind für alle gleich, einer reicht
		await _tuerme()
	_melde({"n": "fertig", "art": "fertig", "sparen": HdAnsicht.sparen})


## Formtürme: jede dritte Verwandlung zum ersten Mal im Gefecht, danach Dauerlast mit drei Sätzen zugleich.
func _tuerme() -> void:
	var m: Vector2i = spiel.karte.zelle_bei(spiel.kommandant.position) + Vector2i(-1, 3)
	var vier := {"geschuetz": "salve", "lanze": "fokus", "frost": "speicher", "heil": "munition", "funk": "netz"}
	spiel.zeige_ort(spiel.karte.mitte(m))
	spiel.kommandant.unverwundbar = 9999.0
	for i in 18:
		var g: Gegner = spiel._neuer_gegner("hund" if i % 2 == 0 else "schwarm", m + Vector2i(i % 6 - 2, 2), 0)
		g.position = spiel.karte.mitte(m + Vector2i(i % 6 - 2, 2)) + Vector2(0, float(i / 6) * 12.0)
		g.max_leben = 900000.0
		g.leben = g.max_leben
		_fest.append([g, g.position])
	for e: Einheit in spiel.einheiten:
		e.position = spiel.karte.mitte(m + Vector2i(0, 1))
	await _warte(1.0)
	var i := 0
	for art: String in vier:
		await _schritt("Turm " + art, _turm.bind(m + Vector2i(i - 2, 0), art, vier[art]), 4.0)
		i += 1
	for art: String in vier:
		i += 1
		_turm(m + Vector2i(i - 8, -2), art, vier[art])
		_turm(m + Vector2i(i - 8, 4), art, vier[art])
	await _warte(1.0)
	await _schritt("Türme Dauerlast", func() -> void: pass, 8.0)


func _turm(z: Vector2i, art: String, vier: String) -> void:
	var k: Karte = spiel.karte
	k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.TURM
	k.turm_art[z] = art
	k.turm_stufe[z] = 4
	k.turm_wahl2[z] = (Werte.TURM_STUFE_2_WAHL[art] as Dictionary).keys()[0]
	k.turm_faehigkeit[z] = (Werte.turm_stufe_3(art) as Dictionary).keys()[2]
	k.turm_stufe4[z] = vier
