class_name NemesisEliteSchuetzen
extends RefCounted
## Scharfschützen-Boss, Phase 2: die Elite-Schützen seiner Zielmarkierung. Sie beamen auf die sechs Stellungen, tragen
## seinen Look in Violett und halten mehr aus. Ein lilafarbener Waben-Schild (Kuppel des Schildgenerators) gibt den Rhythmus:
##  - nach dem Landen BOSS_SNIPER_STELLUNG_SCHILD_SEK s alle geschützt, danach wandert er alle BOSS_SNIPER_STELLUNG_WECHSEL s
##    zu 1–2 anderen; die neue Kuppel baut sich BOSS_SNIPER_STELLUNG_AUFBAU s sichtbar auf, erst dann verglimmt die alte,
##  - Geschützte sind die Jäger: schneller Takt, eine Linie mit Vorhalt, aus der Brakk heraus muss,
##  - Ungeschützte schießen langsam auf seine Stelle – sie sind die Beute.
## Höchstens BOSS_SNIPER_STELLUNG_ZUGLEICH zielen gleichzeitig, nie während der Boss stürmt. Gefallene kommen nicht wieder.
## Dazu sind sie schwer zu fassen (_tarnung, _springen):
##  - solange höchstens einer gefallen ist, blendet alle BOSS_SNIPER_STELLUNG_TARN_TAKT s ein zufälliger Ungeschützter ganz
##    aus. Unsichtbar schießt er nicht; ein Treffer auf seine Stellung enttarnt ihn,
##  - ab BOSS_SNIPER_STELLUNG_SPRUNG_AB Gefallenen beamen die übrigen auf frei gewordene Stellungen; das Ziel leuchtet vorher.
## Lebt nur noch einer, setzt sein Schild jeden zweiten Takt aus (sonst wäre er nie zu treffen).

const BLATT := "res://assets/neu/truppen/sni_elite.png"
const ROT := Color("ff3b3b")
const LILA := [Color("5a2d8a"), Color("8a4fd0"), Color("b57bff"), Color("efe0ff")]   # dunkel → Kante → Treffer
const RADIUS := 0.8        # Kuppel (Felder)
const STAUCHUNG := 1.5     # höher als breit: der Schütze steht ganz darin
const VERGLIMMEN := 0.4    # s

var boss: NemesisBossScharf
## je {"e": Einheit, "z", "in": s bis zum Schuss, "leuchtet", "leucht_t", "linie", "bild": NemesisBossbild,
##  "schild": "" | "aufbau" | "an", "schild_t", "kuppel": MeshInstance3D, "treffer": Array}
var liste: Array = []
var _wechsel := 0.0        # s bis zum nächsten Wechsel
var _tarn_in := 0.0        # s bis zum nächsten Ausblenden bzw. Sprung
var _plaetze: Array = []   # alle sechs Stellungen
var _pause := false        # der letzte Schütze: diesen Takt ohne Schild


func _init(p_boss: NemesisBossScharf) -> void:
	boss = p_boss


## Ein Erdwall der Zielmarkierung ist gelandet: daraus wird eine Stellung, ein Elite-Schütze beamt hinauf.
func gelandet(z: Vector2i) -> void:
	var o24 := boss.o24
	var h := boss.h
	var karte: Karte = o24.karte
	karte.baue_aus(z, Karte.STELLUNG)
	var e := o24._neue_truppe("scharfschuetze", h._fabrik_fuer("scharfschuetze"), 1)
	e.set_meta("kampfplatz_erlaubt", true)   # die Lichtwand schiebt ihn nicht hinaus
	e.halt = true                            # schießt nur hier
	e._punkte.clear()
	e.zustand = Einheit.Zustand.AUF_POSTEN
	e.posten_zelle = z
	karte.posten[z] = e
	e.position = karte.mitte(z)
	e.max_leben *= Werte.BOSS_SNIPER_STELLUNG_LEBEN
	e.leben = e.max_leben
	var bild := NemesisBossbild.new()
	bild.anziehen(e, BLATT, NemesisBossScharf.MOVE_ZEILEN, -1)
	NemesisFx.spiele(boss.spiel, "beamen", e.position, h.boden_h(e.position))
	Ton.am_ort(boss.spiel, "beamen", e.position, "tc-arc")
	liste.append({"e": e, "z": z, "in": 1.0 + Werte.BOSS_SNIPER_STELLUNG_VERSATZ * liste.size(), "leuchtet": false, "leucht_t": 0.0,
		"linie": {}, "bild": bild, "schild": "aufbau", "schild_t": 0.0, "kuppel": null, "treffer": [], "tarn": 0.0, "sicht": 1.0, "leben": e.leben, "sprung": -1.0})
	_plaetze.append(z)
	_tarn_in = Werte.BOSS_SNIPER_STELLUNG_SCHILD_SEK
	_wechsel = Werte.BOSS_SNIPER_STELLUNG_SCHILD_SEK
	boss._protokoll("stellung", {"z": z})


func _lebende() -> Array:
	return liste.filter(func(s: Dictionary) -> bool: return Nemesis.lebt(s["e"]))


func geschuetzt(s: Dictionary) -> bool:
	return str(s["schild"]) == "an"


## Brakk trifft die Truppe `e`: true = der Schild fängt alles ab (Welle auf den Waben, Klang).
func blockt(e: Einheit) -> bool:
	for s: Dictionary in liste:
		if s["e"] == e and geschuetzt(s):
			var zu := (boss.spiel.kommandant as Kommandant).position - e.position
			(s["treffer"] as Array).append([zu.normalized(), 0.0])
			if (s["treffer"] as Array).size() > 8:
				(s["treffer"] as Array).pop_front()
			Ton.am_ort(boss.spiel, "schild_treffer", e.position)
			return true
	return false


func weiter(dt: float, k: Kommandant) -> void:
	if liste.is_empty():
		return
	var da := _lebende()
	for s: Dictionary in liste:
		if not da.has(s):
			_kuppel_weg(s)
	_wechsel -= dt
	if _wechsel <= 0.0 and not da.is_empty():
		_wechsel = Werte.BOSS_SNIPER_STELLUNG_WECHSEL
		_schild_wandert(da)
	_beweglich(dt, da)
	var h := boss.h
	var stuermt := str(h.angriff.get("art", "")) == "sturm" and str(h.angriff.get("teil", "")) != "fenster"
	var zielen := da.filter(func(s: Dictionary) -> bool: return bool(s["leuchtet"])).size()
	for s: Dictionary in da:
		var u: Einheit = s["e"]
		u.halt = true
		(s["bild"] as NemesisBossbild).weiter(dt)
		_schild_weiter(s, dt)
		if _tarnung(s, u, dt) or _springt(s, u, dt):
			continue
		if stuermt and not bool(s["leuchtet"]):
			continue   # nicht, solange der Boss stürmt
		s["in"] = float(s["in"]) - dt
		if bool(s["leuchtet"]):
			s["leucht_t"] = float(s["leucht_t"]) + dt
			_laserpunkt(s, k)
			if float(s["in"]) <= 0.0:
				_schuss(s)
		elif float(s["in"]) <= Werte.BOSS_SNIPER_STELLUNG_ANSAGE:
			if zielen >= Werte.BOSS_SNIPER_STELLUNG_ZUGLEICH or not boss.o24.karte.sicht_frei(u.position, k.position):
				s["in"] = Werte.BOSS_SNIPER_STELLUNG_ANSAGE + 0.15   # erst, wenn er ihn sieht und an der Reihe ist
				continue
			zielen += 1
			_zielt(s, u)


## Er legt an: die Flugbahn als rote Linie am Boden – geschützt mit Vorhalt, sonst auf Brakks Stelle von jetzt.
func _zielt(s: Dictionary, u: Einheit) -> void:
	s["leuchtet"] = true
	s["leucht_t"] = 0.0
	s["in"] = Werte.BOSS_SNIPER_STELLUNG_ANSAGE
	s["linie"] = boss.h.salve_linien(u, Werte.BOSS_SNIPER_STELLUNG_ANSAGE, 0.0, Werte.BOSS_SNIPER_STELLUNG_VORHALT if geschuetzt(s) else 0.0, Werte.BOSS_SNIPER_STELLUNG_TEMPO, ROT, 1)
	(s["bild"] as NemesisBossbild).ausholen("salve")
	Ton.am_ort(boss.spiel, "laser", u.position)


func _schuss(s: Dictionary) -> void:
	var u: Einheit = s["e"]
	var jagt := geschuetzt(s)
	s["leuchtet"] = false
	s["in"] = Werte.BOSS_SNIPER_STELLUNG_TAKT * (Werte.BOSS_SNIPER_STELLUNG_SCHNELL if jagt else 1.0)
	(s["bild"] as NemesisBossbild).abfeuern("salve")
	boss.h.salve_feuern(s["linie"], boss.h.schaden() * Werte.BOSS_SNIPER_STELLUNG_ANTEIL, Werte.BOSS_SNIPER_STELLUNG_TEMPO, "stellung")
	boss.bg.aufblitzen(u.position, ROT, boss.h.boden_h(u.position) + 0.5)
	Ton.am_ort(boss.spiel, "tc-blaster", u.position)
	boss._protokoll("stellung_schuss", {"angesagt": float(s["leucht_t"]), "jagt": jagt})


## Dünner Zielstrahl von der Mündung zu dem Punkt der Linie auf Brakks Höhe, dort ein roter Punkt.
func _laserpunkt(s: Dictionary, k: Kommandant) -> void:
	var l: Dictionary = s["linie"]
	var m: Vector2 = l["m"]
	var h := boss.h
	var von := boss.bg._zu3d(m, h.boden_h((s["e"] as Einheit).position) + 0.5)
	var punkt := boss.bg._zu3d(m + (l["dirs"][0] as Vector2) * minf(float(l["lang"][0]), m.distance_to(k.position)), h.markierung_h() + 0.05)
	var kurz := NemesisHerausforderer._bg(0.03)
	boss.bg._balken(von, punkt, Color(1.0, 0.25, 0.3, 0.7), 0.02, kurz)
	boss.bg._balken(punkt, punkt + Vector3(0.0, 0.001, 0.0), ROT, 0.14, kurz)


# ------------------------------------------------------------------ Tarnung und Stellungswechsel

func gefallen(da: Array) -> int:
	return liste.size() - da.size()


## Wer ist als Nächstes dran: ausblenden, solange fast alle stehen, danach springen.
func _beweglich(dt: float, da: Array) -> void:
	_tarn_in -= dt
	if _tarn_in > 0.0 or da.is_empty():
		return
	var ruhig := da.filter(func(s: Dictionary) -> bool: return not bool(s["leuchtet"]) and float(s["tarn"]) <= 0.0 and float(s["sprung"]) < 0.0)
	if gefallen(da) < Werte.BOSS_SNIPER_STELLUNG_SPRUNG_AB:
		ruhig = ruhig.filter(func(s: Dictionary) -> bool: return str(s["schild"]) == "")
		if ruhig.is_empty():
			return
		var s: Dictionary = ruhig.pick_random()
		s["tarn"] = Werte.BOSS_SNIPER_STELLUNG_TARN_SEK
		s["leben"] = (s["e"] as Einheit).leben
		_tarn_in = Werte.BOSS_SNIPER_STELLUNG_TARN_TAKT
		Ton.am_ort(boss.spiel, "beamen", (s["e"] as Einheit).position, "tc-arc")
		boss._protokoll("stellung_tarnt", {"z": s["z"]})
		return
	var frei := _freie(da)
	if ruhig.is_empty() or frei.is_empty():
		return
	var s: Dictionary = ruhig.pick_random()
	s["sprung"] = Werte.BOSS_SNIPER_STELLUNG_SPRUNG_ANSAGE
	s["nach"] = frei.pick_random()
	_tarn_in = Werte.BOSS_SNIPER_STELLUNG_SPRUNG_TAKT
	var ziel: Vector2 = boss.o24.karte.mitte(s["nach"])
	var fuss := boss.bg._zu3d(ziel, boss.h.boden_h(ziel))
	boss.bg._balken(fuss, fuss + Vector3(0.0, 2.2, 0.0), LILA[2], 0.12, NemesisHerausforderer._bg(Werte.BOSS_SNIPER_STELLUNG_SPRUNG_ANSAGE))
	Ton.am_ort(boss.spiel, "boss_telegraph", ziel, "tc-arc")


## Stellungen, auf denen gerade niemand steht und die es noch gibt.
func _freie(da: Array) -> Array:
	var karte: Karte = boss.o24.karte
	return _plaetze.filter(func(z: Vector2i) -> bool:
		return karte.ausbau.get(z, -1) == Karte.STELLUNG and not da.any(func(s: Dictionary) -> bool: return s["z"] == z or s.get("nach", Karte.KEINE) == z))


## Blendet ihn aus und wieder ein. true = er ist getarnt und schießt nicht.
func _tarnung(s: Dictionary, u: Einheit, dt: float) -> bool:
	if float(s["tarn"]) > 0.0:
		s["tarn"] = float(s["tarn"]) - dt
		if u.leben < float(s["leben"]) or str(s["schild"]) != "":
			s["tarn"] = 0.0   # getroffen, oder der Schild zieht zu ihm
		if float(s["tarn"]) <= 0.0:
			s["in"] = Werte.BOSS_SNIPER_STELLUNG_ANSAGE + Werte.BOSS_SNIPER_STELLUNG_BLENDE   # er taucht auf und legt gleich an
	var weg := float(s["tarn"]) > 0.0
	if not weg and float(s["sicht"]) >= 1.0:
		return false
	s["sicht"] = move_toward(float(s["sicht"]), 0.0 if weg else 1.0, dt / Werte.BOSS_SNIPER_STELLUNG_BLENDE)
	u._sprite.visible = float(s["sicht"]) > 0.02
	u._sprite.self_modulate = Color(Color.WHITE if float(s["sicht"]) >= 1.0 else LILA[3] as Color, float(s["sicht"]))
	u.set_meta("getarnt", not u._sprite.visible)   # Minikarte
	return weg


## Der angesagte Sprung auf eine freie Stellung. true = er sammelt sich noch und schießt nicht.
func _springt(s: Dictionary, u: Einheit, dt: float) -> bool:
	if float(s["sprung"]) < 0.0:
		return false
	s["sprung"] = float(s["sprung"]) - dt
	if float(s["sprung"]) > 0.0:
		return true
	s["sprung"] = -1.0
	var nach: Vector2i = s["nach"]
	s.erase("nach")
	var karte: Karte = boss.o24.karte
	if karte.ausbau.get(nach, -1) != Karte.STELLUNG:
		return false
	var h := boss.h
	NemesisFx.spiele(boss.spiel, "beamen", u.position, h.boden_h(u.position))
	if karte.posten.get(s["z"]) == u:
		karte.posten.erase(s["z"])
	boss._protokoll("stellung_sprung", {"von": s["z"], "nach": nach})
	s["z"] = nach
	u.posten_zelle = nach
	karte.posten[nach] = u
	u.position = karte.mitte(nach)
	s["in"] = Werte.BOSS_SNIPER_STELLUNG_ANSAGE + 0.4
	NemesisFx.spiele(boss.spiel, "beamen", u.position, h.boden_h(u.position))
	Ton.am_ort(boss.spiel, "beamen", u.position, "tc-arc")
	return false


# ------------------------------------------------------------------ Schild

## Der Schild zieht weiter: 1–2 (höchstens BOSS_SNIPER_STELLUNG_SCHILDE) zufällige Schützen, bevorzugt solche ohne Schild.
func _schild_wandert(da: Array) -> void:
	if da.size() == 1:
		_pause = not _pause
		if _pause:
			_ablegen(da[0])
			return
	var ohne := da.filter(func(s: Dictionary) -> bool: return str(s["schild"]) == "")
	ohne.shuffle()
	var mit := da.filter(func(s: Dictionary) -> bool: return str(s["schild"]) != "")
	mit.shuffle()
	var zahl := randi_range(1, Werte.BOSS_SNIPER_STELLUNG_SCHILDE) if da.size() >= 3 else 1
	var neu: Array = (ohne + mit).slice(0, zahl)
	for s: Dictionary in da:
		s["bleibt"] = neu.has(s)
		if neu.has(s) and str(s["schild"]) == "":
			s["schild"] = "aufbau"
			s["schild_t"] = 0.0
	if not da.any(func(s: Dictionary) -> bool: return str(s["schild"]) == "aufbau"):
		_alte_ablegen()   # alle Neuen tragen ihn schon (nach der Landung)
	Ton.am_ort(boss.spiel, "schild_auf", (neu[0]["e"] as Einheit).position)
	boss._protokoll("schild_wechsel", {"neu": neu.map(func(s: Dictionary) -> Vector2i: return s["z"]), "zahl": da.size()})


func _alte_ablegen() -> void:
	for x: Dictionary in liste:
		if not bool(x.get("bleibt", true)) and str(x["schild"]) == "an":
			_ablegen(x)


func _ablegen(s: Dictionary) -> void:
	if str(s["schild"]) != "":
		s["schild"] = "ab"
		(s["e"] as Einheit)._schutz_rest = 0.0   # ab jetzt verwundbar
		s["schild_t"] = 0.0


func _schild_weiter(s: Dictionary, dt: float) -> void:
	var zustand := str(s["schild"])
	s["schild_t"] = float(s["schild_t"]) + dt
	var t := float(s["schild_t"])
	match zustand:
		"":
			return
		"aufbau":
			if t >= Werte.BOSS_SNIPER_STELLUNG_AUFBAU:
				s["schild"] = "an"
				boss._protokoll("schild_an", {"z": s["z"], "aufbau": t})
				_alte_ablegen()   # jetzt steht der neue: die alten verglimmen
		"ab":
			if t >= VERGLIMMEN:
				s["schild"] = ""
				_kuppel_weg(s)
				return
	var u: Einheit = s["e"]
	if geschuetzt(s):
		u._schutz_rest = 0.2   # auch jeder andere Schaden prallt ab
	_kuppel_zeigen(s, u, dt)


func _kuppel_zeigen(s: Dictionary, u: Einheit, dt: float) -> void:
	var hd: HdAnsicht = boss.spiel.get("hd")
	if hd == null:
		return
	if s["kuppel"] == null or not is_instance_valid(s["kuppel"]):
		s["kuppel"] = kuppel(hd)
	var mi: MeshInstance3D = s["kuppel"]
	mi.position = boss.bg._zu3d(u.position, boss.h.boden_h(u.position))
	var m := mi.material_override as ShaderMaterial
	var t := float(s["schild_t"])
	var auf := clampf(t / maxf(0.01, Werte.BOSS_SNIPER_STELLUNG_AUFBAU), 0.0, 1.0) if str(s["schild"]) == "aufbau" else 1.0
	# Aufbau: der Bruch rückwärts – die Waben wachsen von der Krone nach unten zu; Verglimmen: der Bruch vorwärts
	m.set_shader_parameter("bruch", 1.0 - auf if auf < 1.0 else (t / VERGLIMMEN if str(s["schild"]) == "ab" else -1.0))
	m.set_shader_parameter("puls", 2.6 + 0.3 * sin(t * 4.0))
	var uvs := PackedVector2Array()
	var alter := PackedFloat32Array()
	var noch: Array = []
	for tr: Array in s["treffer"]:
		tr[1] = float(tr[1]) + dt
		if float(tr[1]) < KuppelWaben.TREFFER_SEK:
			noch.append(tr)
			var r: Vector2 = tr[0]
			uvs.append(HdKuppel.waben_uv(Vector3(r.x, 0.5, r.y), RADIUS, HdKuppel.spalten_fuer(RADIUS)))
			alter.append(float(tr[1]))
	s["treffer"] = noch
	m.set_shader_parameter("zahl", uvs.size())
	uvs.resize(HdKuppel.TREFFER_MAX)
	alter.resize(HdKuppel.TREFFER_MAX)
	m.set_shader_parameter("treffer", uvs)
	m.set_shader_parameter("alter", alter)


## Die Waben-Kuppel des Schildgenerators in Violett (auch für den Trockenlauf).
static func kuppel(hd: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var kugel := SphereMesh.new()
	kugel.radius = 1.0
	kugel.height = 2.0
	kugel.radial_segments = 32
	kugel.rings = 16
	mi.mesh = kugel
	var mat := ShaderMaterial.new()
	mat.shader = HdKuppel.shader()
	for i in 4:
		mat.set_shader_parameter("eis%d" % i, LILA[i])
	mat.set_shader_parameter("radius", RADIUS)
	mat.set_shader_parameter("wabe", HdKuppel.WABE_FELDER * 0.7)
	mat.set_shader_parameter("px", HdKuppel.PX_FELDER * 0.7)
	mat.set_shader_parameter("spalten", roundf(HdKuppel.spalten_fuer(RADIUS) / 0.7))
	mat.set_shader_parameter("bruch", -1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hd.add_child(mi)
	mi.scale = Vector3(RADIUS, RADIUS * STAUCHUNG, RADIUS)
	return mi


func _kuppel_weg(s: Dictionary) -> void:
	if s["kuppel"] != null and is_instance_valid(s["kuppel"]):
		(s["kuppel"] as Node3D).queue_free()
	s["kuppel"] = null


func ende() -> void:
	for s: Dictionary in liste:
		_kuppel_weg(s)
		if Nemesis.lebt(s["e"]):
			boss.h.nem._wegbeamen(s["e"] as Einheit, true)
	liste.clear()
	_plaetze.clear()
