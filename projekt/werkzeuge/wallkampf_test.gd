extends SceneTree
## Technogunner-Boss gegen Brakk auf dem Wall, headless in der Bossarena:
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/wallkampf_test.gd
## Je Angriff: Brakk unten / oben vorn / oben hinten; Bodenschläge wirken nur auf ihrer Ebene; Boss von der Krone;
## Linien und Markierungen in der richtigen Höhe; Steilfeuer und Wallramme (trifft, ausweichen); Trefferkugel; Wallzahl.

var spiel: Node
var o: Order24
var h: NemesisHerausforderer
var g: NemesisBossGunner
var warte := 10
var t := 0.0
var fehler := 0
var geprueft := 0
var wand := Vector2i.ZERO     # Mitte einer freien Prüfwand (drei Felder quer, eines tief)
var kante := 0.0              # x der vorderen Wallkante (der Boss steht rechts davon)


func _initialize() -> void:
	OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
	Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
	BrakkBossarena.laeuft = true
	BrakkBossarena.wahl = {"boss": "technogunner", "stufe": 8, "ringe": "standard", "frei": [["laser", 1], ["markierung", 1], ["feuerteam", 1]],
		"ladungen": 0, "phase2": false}
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func pruefe(ok: bool, text: String) -> void:
	geprueft += 1
	fehler += 0 if ok else 1
	print("%s %s" % ["OK  " if ok else "FEHL", text])


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	o = spiel.order24
	if o == null:
		return false
	t += 1.0 / 60.0
	h = o.herausforderer
	if h != null and h.zustand == "duell" and h.einzug.is_empty() and h.kampfplatz.zu() and h.kampfplatz._plan.is_empty() and h.typ is NemesisBossGunner:
		g = h.typ as NemesisBossGunner
		_alles()
	elif t < 90.0:
		return false
	else:
		pruefe(false, "kein Duell nach 90 s")
	print("TEST WALLKAMPF %s (%d Prüfungen, %d Fehler)" % ["OK" if fehler == 0 and geprueft >= 30 else "FEHLER", geprueft, fehler])
	quit(0 if fehler == 0 and geprueft >= 30 else 1)
	return true


# ------------------------------------------------------------------ Aufbau

func _wand_bauen() -> void:
	var karte: Karte = o.karte
	g.bunker_kiting = false
	if h.klon != null:
		h.klon.gezogen = false   # eine zufällige Klonmaschine schösse sonst in die Messungen
	for x: Dictionary in g.alle_bunker:
		for z: Vector2i in x["zellen"]:
			if karte.inhalt(z) == Karte.WALL:
				karte.entferne(z)
	g.alle_bunker.clear()
	var frei := func(z: Vector2i) -> bool: return h.kampfplatz.im_innern(z) and h._begehbar(z)
	for dy in range(-6, 7):
		for dx in range(-8, 5):
			var c := h.kampfplatz.mitte + Vector2i(dx, dy)
			var ok := true
			for y in range(-2, 3):
				for x in range(-2, 7):
					ok = ok and frei.call(c + Vector2i(x, y))
			if ok:
				wand = c
				for y in range(-1, 2):
					karte.setze(c + Vector2i(0, y), Karte.WALL)
				kante = karte.mitte(c).x + 0.5 * Werte.ZELLE
				return


## ort: "unten" (vor der Wand), "dahinter" (Boden hinter der Wand), "vorn", "hinten" (auf der Krone).
func _stelle(ort: String, boss_weit: float = 4.0, boss_oben: bool = false) -> void:
	var k: Kommandant = spiel.kommandant
	var y := o.karte.mitte(wand).y
	var x: float = {"unten": kante + 1.2 * Werte.ZELLE, "dahinter": kante - 1.6 * Werte.ZELLE, "vorn": kante - 0.2 * Werte.ZELLE, "hinten": kante - 0.8 * Werte.ZELLE}[ort]
	spiel.brakk_geschosse.leeren()
	k.oben = ort in ["vorn", "hinten"]
	k.posten_zelle = wand if k.oben else Karte.KEINE
	k.zustand = Einheit.Zustand.AUF_POSTEN if k.oben else Einheit.Zustand.BODEN
	k.unverwundbar = 0.0
	k.leben = k.max_leben
	spiel.ego.hoehe = spiel.ego._boden()
	spiel.ego.steig = 0.0
	spiel.ego._setze_fuss(Vector2(x, y))
	h.brakk_v = Vector2.ZERO
	var e := h.einheit
	e.zustand = Einheit.Zustand.AUF_POSTEN if boss_oben else Einheit.Zustand.BODEN
	e.position = o.karte.mitte(wand) if boss_oben else Vector2(kante + boss_weit * Werte.ZELLE, y)
	e.set_meta("hebt_ab", 0.0)
	h.angriff = {}
	h.schritt_jetzt = {}
	h._aktion = {}
	h._weg.clear()
	g.muster._lauf_in = 999.0
	h.gebunden_rest = 0.0


func _ruhe() -> void:
	h._wall_abkling = 999.0
	h._bis_angriff = 999.0
	h._vergeltung_in = 999.0


func _schaden() -> float:
	var s := 0.0
	for q: String in o.schaden_an_brakk:
		if q.begins_with("herausforderer"):
			s += float(o.schaden_an_brakk[q])
	return s


## Läuft `sek` s; gibt den Schaden an Brakk (Anteile eines Treffers) zurück. `steht`: Brakk wird festgehalten.
func _lauf(sek: float, jeder: Callable = Callable()) -> float:
	var k: Kommandant = spiel.kommandant
	var vor := _schaden()
	for i in int(sek * 60.0):
		k.leben = k.max_leben
		_ruhe()
		h.schritt(1.0 / 60.0)
		spiel.brakk_geschosse.weiter(Werte.SPIELTEMPO / 60.0)
		h.kampfplatz.schritt(1.0 / 60.0)
		if jeder.is_valid():
			jeder.call(i)
	return (_schaden() - vor) / maxf(0.001, h.schaden())


func _neue(ab: int, was: String) -> Array:
	return h.protokoll.slice(ab).filter(func(x: Dictionary) -> bool: return str(x["was"]) == was)


# ------------------------------------------------------------------ Prüfungen

func _alles() -> void:
	_wand_bauen()
	var hd: HdAnsicht = spiel.hd
	pruefe(wand != Vector2i.ZERO and hd.ist_hoch(wand) and hd.H > 1.0, "Prüfwand steht bei %s, Kronenhöhe %.1f" % [str(wand), hd.H])
	_schuesse()
	_enden()
	_schlaege()
	_anker()
	_steil()
	_ramme()
	_ersatz()
	_figur()
	_waelle()


## Jeder gezielte Angriff: unten und oben vorn trifft er, oben hinten fängt ihn die Wallkante.
func _schuesse() -> void:
	for art: String in ["salve4", "kegel", "salve5", "minigun"]:
		var aus := {}
		for ort: String in ["unten", "vorn", "hinten"]:
			_stelle(ort)
			h.beginne_angriff(art)
			aus[ort] = _lauf(2.6 if art != "minigun" else 4.6, func(_i: int) -> void:
				if str(h.angriff.get("phase", "")) in ["kegel"]:
					h.angriff["nach"] = h.angriff["von"]   # er weicht hier nicht zurück
				if art == "minigun":
					h.einheit.position = Vector2(kante + 4.0 * Werte.ZELLE, o.karte.mitte(wand).y))
		pruefe(aus["unten"] > 0.1 and aus["vorn"] > 0.1 and aus["hinten"] == 0.0, "%s: unten %.2f, oben vorn %.2f, oben hinten %.2f Treffer" % [art, aus["unten"], aus["vorn"], aus["hinten"]])
	var ring := {}
	for ort: String in ["unten", "vorn", "hinten", "dahinter"]:
		_stelle(ort, 3.0)
		for i in 3:
			g._schussring(i)
		ring[ort] = _lauf(2.0)
	pruefe(ring["unten"] > 0.0 and ring["vorn"] == 0.0 and ring["hinten"] == 0.0 and ring["dahinter"] == 0.0, "Sturmring-Ringe (flach am Boden): %s" % str(ring))
	var sprint := {}
	for ort: String in ["unten", "vorn", "hinten"]:
		_stelle(ort)
		h.angriff = {"art": "sprint", "teil": "typ", "phase": "sprint", "t": 0.0, "von": h.einheit.position, "nach": h.einheit.position, "schuss": 0, "um": 0.0, "angesagt": 0.4, "ziel": Vector2.ZERO, "richtung": Vector2.LEFT, "nr": 1}
		sprint[ort] = _lauf(2.4)
	pruefe(sprint["unten"] > 0.0 and sprint["vorn"] > 0.0 and sprint["hinten"] == 0.0, "Sprint-Salve: %s" % str(sprint))
	# Bunker-Schüsse laufen über dieselbe Linie wie die 4er-Salve
	var bunker := {}
	for ort: String in ["unten", "vorn", "hinten"]:
		_stelle(ort)
		g._bunker_schuss(g.vierer_linie(h.einheit, 0.1, g.ROT), 9000 + bunker.size())
		bunker[ort] = _lauf(1.5)
	pruefe(bunker["unten"] > 0.0 and bunker["vorn"] > 0.0 and bunker["hinten"] == 0.0, "Bunker-Salve: %s" % str(bunker))
	# Er oben, Brakk unten: davor trifft er über die eigene Kante hinweg, hinter einer fremden Wand nicht
	_stelle("unten", 4.0, true)
	spiel.ego._setze_fuss(Vector2(kante + 3.5 * Werte.ZELLE, o.karte.mitte(wand).y))
	var l := g.vierer_linie(h.einheit, 0.1, g.ROT)
	g._bunker_schuss(l, 9100)
	var x: Dictionary = spiel.brakk_geschosse.geschosse.back()
	pruefe(float(x["h0"]) > spiel.hd.H and is_equal_approx(float(x["h1"]), 0.5) and _lauf(1.5) > 0.0, "von der Krone nach unten: Mündung %.1f, Ziel %.1f, trifft" % [x["h0"], x["h1"]])
	_stelle("dahinter")
	g._bunker_schuss(g.vierer_linie(h.einheit, 0.1, g.ROT), 9101)
	pruefe(_lauf(1.5) == 0.0, "Brakk unten hinter der Wand: gedeckt")


## Bahnen enden an der Wallfront oder am Boden, nicht in der Wand; Linien liegen auf Boden und Krone.
func _enden() -> void:
	var bg: BrakkGeschosse = spiel.brakk_geschosse
	_stelle("hinten")
	var von := h.einheit.position
	var b := NemesisHoehe.bahn(h, von, Vector2.LEFT, 0.5, von.x - spiel.ego._fuss2d().x, 12.0 * Werte.ZELLE)
	var ende := von.x - float(b["lang"])
	var hoch := lerpf(0.5, float(b["h1"]), float(b["lang"]) / (von.x - spiel.ego._fuss2d().x))
	pruefe(absf(ende - kante) < 0.1 * Werte.ZELLE and hoch > 1.3 and hoch < spiel.hd.H and not bool(b["luft"]), "oben hinten: Einschlag an der Wallfront (%.2f Felder vor der Kante, Höhe %.2f)" % [(ende - kante) / Werte.ZELLE, hoch])
	_stelle("vorn")
	b = NemesisHoehe.bahn(h, von, Vector2.LEFT, 0.5, von.x - spiel.ego._fuss2d().x, 6.0 * Werte.ZELLE)
	pruefe(float(b["h1"]) >= spiel.hd.H and bool(b["luft"]), "oben vorn: steigt auf %.2f und verglüht dahinter ohne Einschlag in der Luft" % float(b["h1"]))
	_stelle("unten", 4.0, true)
	b = NemesisHoehe.bahn(h, o.karte.mitte(wand), Vector2.RIGHT, spiel.hd.H + 0.5, 3.0 * Werte.ZELLE, 12.0 * Werte.ZELLE)
	pruefe(not bool(b["luft"]) and float(b["lang"]) < 5.0 * Werte.ZELLE, "von oben nach unten: endet am Boden (%.1f Felder)" % (float(b["lang"]) / Werte.ZELLE))
	for ort: String in ["vorn", "hinten"]:
		_stelle(ort)
		var ab := bg._knoten.size()
		var lang := NemesisHoehe.linie(h, von, von, Vector2.LEFT, 6.0 * Werte.ZELLE, g.ROT, 0.04, 1.0)
		var hoehen := {}
		for e: Array in bg._knoten.slice(ab):
			hoehen[snappedf((e[0] as Node3D).position.y, 0.01)] = true
		var soll := [0.05, snappedf(spiel.hd.H + 0.05, 0.01)] if ort == "vorn" else [0.05]
		pruefe(hoehen.keys() == soll, "Linie (%s): liegt auf Höhe %s, %.1f Felder lang" % [ort, str(hoehen.keys()), lang / Werte.ZELLE])


## Bodenschlag, Ladungen: nur auf ihrer Ebene, Markierung dort, wo sie wirken.
func _schlaege() -> void:
	var fuss := Vector2(kante + 0.6 * Werte.ZELLE, o.karte.mitte(wand).y)
	var aus := {}
	for ort: String in ["unten", "vorn"]:
		_stelle(ort)
		var ab := h.protokoll.size()
		var vor := _schaden()
		g._sturm_schlag(fuss)
		aus[ort] = (_schaden() - vor) / h.schaden()
		pruefe(_neue(ab, "sturmring_schlag").size() == 1, "Sturm-Schlag ausgeführt (%s)" % ort)
	pruefe(aus["unten"] > 0.5 and aus["vorn"] == 0.0, "Bodenschlag am Wallfuß: unten trifft er, auf der Krone nicht (%s)" % str(aus))
	if h.klon != null:
		var alt: Einheit = h.klon.e
		h.klon.e = h.einheit   # der Schlag seines Klons: gleiche Regel
		aus.clear()
		for ort: String in ["unten", "vorn"]:
			_stelle(ort, 0.8)
			var vor := _schaden()
			h.klon._sturm_schlag(spiel.kommandant)
			aus[ort] = (_schaden() - vor) / h.schaden()
		h.klon.e = alt
		pruefe(aus["unten"] > 0.5 and aus["vorn"] == 0.0, "Bodenschlag des Klons: auf der Krone nicht (%s)" % str(aus))
	pruefe(h.boden_h(g._boden_ort(o.karte.mitte(wand))) == 0.0, "der Sturmkreis liegt nie auf oder im Wall")
	aus.clear()
	for ort: String in ["unten", "vorn"]:
		_stelle(ort)
		g.muster._werfen(fuss, 0)
		aus[ort] = _lauf(2.4)
	pruefe(aus["unten"] > 0.0 and aus["vorn"] == 0.0, "Streuladung am Wallfuß: unten %.2f, auf der Krone %.2f" % [aus["unten"], aus["vorn"]])
	var ab2: int = spiel.hd.get_child_count()
	_stelle("vorn")
	g.wall.kreis(fuss, 1.0, 1.0)
	g.wall.kreis(spiel.ego._fuss2d(), 1.0, 1.0)
	var ys: Array = []
	for c: Node in spiel.hd.get_children().slice(ab2):
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is TorusMesh:
			ys.append(snappedf((c as Node3D).position.y, 0.01))
	pruefe(ys == [0.05, snappedf(spiel.hd.H + 0.05, 0.01)], "Kreise liegen auf Boden und Krone: %s" % str(ys))


func _anker() -> void:
	for ort: String in ["vorn", "hinten"]:
		_stelle(ort, 5.0)
		var ab := h.protokoll.size()
		h.beginne_angriff("anker")
		_lauf(2.4)
		var k: Kommandant = spiel.kommandant
		if ort == "vorn":
			pruefe(_neue(ab, "anker_treffer").size() == 1 and not k.oben and spiel.ego._fuss2d().x > kante, "Jagdanker (oben vorn): trifft und reißt Brakk auf den Boden")
		else:
			pruefe(_neue(ab, "anker_treffer").is_empty() and k.oben and _neue(ab, "anker_vorbei").size() == 1, "Jagdanker (oben hinten): bleibt an der Wallkante hängen")


func _steil() -> void:
	_stelle("hinten")
	var ab := h.protokoll.size()
	h.beginne_angriff("steilfeuer")
	var steht := _lauf(4.0)
	var an := _neue(ab, "steilfeuer_ansage")
	var ein := _neue(ab, "steilfeuer")
	pruefe(an.size() == Werte.BOSS_GUNNER_STEIL_ZAHL and ein.size() == an.size() and bool(an[0]["oben"]) and steht >= Werte.BOSS_GUNNER_STEIL_ANTEIL - 0.01, "Steilfeuer: %d Granaten auf die Krone, wer hinten stehen bleibt, zahlt %.2f" % [ein.size(), steht])
	pruefe(h.protokoll.slice(ab).any(func(x: Dictionary) -> bool: return str(x["was"]) == "angriff" and str(x["art"]) == "steilfeuer" and float(x["angesagt"]) >= 0.5) or float(h.angriff.get("angesagt", 0.0)) >= 0.5, "Steilfeuer: mindestens 0,5 s angesagt")
	_stelle("hinten")
	h.beginne_angriff("steilfeuer")
	var springt := _lauf(4.0, func(_i: int) -> void: spiel.ego.hoehe = spiel.ego._boden() + 0.8)
	_stelle("hinten")
	ab = h.protokoll.size()
	h.beginne_angriff("steilfeuer")
	var runter := _lauf(4.0, func(_i: int) -> void:
		if spiel.kommandant.oben and _neue(ab, "steilfeuer_ansage").size() > 0:
			spiel.kommandant.oben = false
			spiel.kommandant.zustand = Einheit.Zustand.BODEN
			spiel.ego.hoehe = 0.0
			spiel.ego._setze_fuss(Vector2(kante - 3.0 * Werte.ZELLE, o.karte.mitte(wand).y)))
	pruefe(springt == 0.0 and runter == 0.0, "Steilfeuer: gesprungen %.2f, herunter und weg %.2f" % [springt, runter])


func _ramme() -> void:
	_stelle("vorn", 5.0)
	var ab := h.protokoll.size()
	h.beginne_angriff("wallramme")
	var hud := [false]
	var steht := _lauf(4.0, func(_i: int) -> void:
		hud[0] = hud[0] or g.hud_zeile() == spiel.tr("Der Wall bebt – spring!"))
	var k: Kommandant = spiel.kommandant
	pruefe(_neue(ab, "wallramme").size() == 1 and steht >= Werte.BOSS_GUNNER_RAMME_ANTEIL - 0.01 and not k.oben, "Wallramme: trifft %.2f und stößt Brakk vom Wall (oben: %s)" % [steht, str(k.oben)])
	pruefe(bool(hud[0]) and h.boden_h(h.einheit.position) == 0.0 and h._begehbar(o.karte.zelle_bei(h.einheit.position)), "Wallramme: Warnung im HUD, er steht am Wallfuß")
	_stelle("vorn", 5.0)
	ab = h.protokoll.size()
	h.beginne_angriff("wallramme")
	var springt := _lauf(4.0, func(_i: int) -> void:
		if str(h.angriff.get("phase", "")) == "ramme":
			spiel.ego.hoehe = spiel.ego._boden() + 0.8)
	pruefe(_neue(ab, "wallramme").size() == 1 and springt == 0.0 and k.oben, "Wallramme: wer springt, bleibt heil und oben")
	_stelle("vorn", 5.0)
	h.beginne_angriff("sturmring")
	ab = h.protokoll.size()
	_lauf(4.0)
	pruefe(_neue(ab, "wallramme_ansage").size() == 1 and _neue(ab, "sturmring_schlag").is_empty(), "Sturmring gegen Brakk oben wird zur Wallramme")


func _ersatz() -> void:
	_stelle("vorn")
	var oben := [str(g.ersatz("sturmring", 4.0)[0]), str(g.ersatz("kegel", 4.0)[0]), str(g.ersatz("salve4", 4.0)[0])]
	_stelle("unten")
	var unten := [str(g.ersatz("sturmring", 4.0)[0]), str(g.ersatz("kegel", 4.0)[0])]
	pruefe(oben == ["wallramme", "steilfeuer", "salve4"] and unten == ["sturmring", "kegel"], "Abfolge: gegen oben %s, gegen unten %s" % [str(oben), str(unten)])


## Trefferkugel auf der Figur, auch von der Krone aus; die Wandkante verdeckt ihn nur, wenn sie wirklich dazwischen liegt.
func _figur() -> void:
	_stelle("vorn", 3.0)
	_lauf(0.1)
	o._ziele_pflegen()
	var ego: EgoModus = spiel.ego
	var ziel: Gegner = null
	for x: Gegner in spiel.ego_gegner():
		if x is Order24.TechnoZiel and (x as Order24.TechnoZiel).einheit == h.einheit:
			ziel = x
	var s: Sprite2D = h.einheit._sprite
	var bild_h := 30.0 * absf(s.global_scale.y) / Werte.ZELLE   # sichtbare Zeilen des Stehbilds
	print("MESS Figur %.2f Felder hoch, Trefferkugel %.2f ± %.2f" % [bild_h, ego._ziel_mitte(ziel).y, ego._ziel_radius(ziel, 0.34)])
	var fuss := ego._zu3d(h.einheit.position, 0.0)
	var auge := ego._zu3d(ego._fuss2d(), ego.hoehe + 0.9)
	for teil: Array in [["Kopf", bild_h * 0.9], ["Brust", bild_h * 0.6], ["Beine", bild_h * 0.2]]:
		var r := (fuss + Vector3(0, float(teil[1]), 0) - auge).normalized()
		var bis := ego._strahl_bis(auge, r, EgoModus.SCHUSS_WEITE)
		pruefe(ego._treffer_weite(ziel, auge, r, bis, EgoModus.SCHUSS_WEITE, 0.34) > 0.0, "von der Kante nach unten: %s getroffen" % teil[0])
	var daneben := (fuss + Vector3(0, bild_h + 0.35, 0) - auge).normalized()
	pruefe(ego._treffer_weite(ziel, auge, daneben, ego._strahl_bis(auge, daneben, 30.0), 30.0, 0.34) < 0.0, "über seinen Kopf hinweg: vorbei")


## Nie mehr Stellungen als Ring + BOSS_GUNNER_BUNKER_PAARE, auch wenn Phase 2 beginnt.
func _waelle() -> void:
	for z in range(-1, 2):
		o.karte.entferne(wand + Vector2i(0, z))
	_stelle("unten")
	g.bunker_kiting = true
	g.alle_bunker.clear()
	for i in Werte.BOSS_GUNNER_BUNKER_PAARE:
		g._bunker_abwerfen()
	_lauf(3.0)
	var zaehle := func() -> int:
		var n := 0
		for z: Vector2i in o.karte.feld:
			n += 1 if o.karte.inhalt(z) == Karte.WALL and h.kampfplatz.im_innern(z) else 0
		return n
	var vor: int = zaehle.call()
	for i in 3:
		g.wut()
	_lauf(3.0)
	var nach: int = zaehle.call()
	pruefe(g.alle_bunker.size() == Werte.BOSS_GUNNER_BUNKER_PAARE and nach == vor and nach <= 4 * Werte.BOSS_GUNNER_BUNKER_PAARE, "Wälle: %d Stellungen, %d Felder im Platz, Phase 2 legt keine weitere nach" % [g.alle_bunker.size(), nach])
