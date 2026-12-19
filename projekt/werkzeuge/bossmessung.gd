extends SceneTree
## Messung der Bossduelle (headless): ein ganzes Duell in der Bossarena mit einem Ausweich-Bot.
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/bossmessung.gd -- scharf|gunner|plasma|sonde
##
## Der Bot sieht, was ein Spieler sieht: Geschossbahnen, rote Kreise, Feuer und Gel am Boden, den stürmenden Boss. Er läuft
## (BOT_TEMPO), springt über den Schlag des Sturms und über Wellen und rollt mit der Abklingzeit des Spiels, wenn ihn sonst etwas trifft. Er trifft
## den Boss mit Sicht zu BOT_TREFFER. Brakk hält durch. Ausgabe: eine Zeile „MESS {json}“.

const ARTEN := {"scharf": "scharfschuetze", "gunner": "technogunner", "plasma": "plasmawerfer", "sonde": "sonde"}
const BOT_TEMPO := 4.5
const BOT_TREFFER := 0.4      # Anteil von Brakks Schaden je Sekunde, der ankommt
const DPS := 157.0            # Anzeige bei Stufe 8 mit Standardringen
const MAX_SEK := 150.0

var spiel: Node
var o: Order24
var h: NemesisHerausforderer
var art := "scharf"
var warte := 10
var t0 := -1.0
var boden_t := 0.0
var rolle_rest := 0.0
var sprung_rest := 0.0
var rollen := 0
var schuss := 0.0


func _initialize() -> void:
	art = str(OS.get_cmdline_user_args()[0])
	OS.set_environment("TD_KARTE_NAME", Werte.ORDER24_KARTE_NAME)
	Werte.lade_karte(Werte.ORDER24_KARTE_NAME)
	BrakkBossarena.laeuft = true
	BrakkBossarena.wahl = {"boss": str(ARTEN[art]), "stufe": 8, "ringe": "standard", "frei": [["laser", 1], ["markierung", 1], ["feuerteam", 1]],
		"ladungen": 1, "phase2": false, "klon": false}
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	paused = false
	o = spiel.order24
	if o == null:
		return false
	h = o.herausforderer
	var k: Kommandant = spiel.kommandant
	k.leben = k.max_leben
	if t0 < 0.0:
		if h.zustand == "duell" and h.einzug.is_empty() and h.kampfplatz.zu():
			t0 = o.zeit
		elif o.zeit > 60.0:
			print("MESS kein Duell")
			quit(1)
		return false
	var t := o.zeit - t0
	if h.zustand != "duell" or t >= MAX_SEK:
		var treffer := {}
		var leben := {}   # Schaden in % von Brakks Leben, je Angriffsart
		for a: String in h.zaehlung["treffer"]:
			treffer[a] = int(h.zaehlung["treffer"][a]["n"])
			leben[a] = roundi(100.0 * float(h.zaehlung["treffer"][a]["schaden"]) / spiel.kommandant.max_leben)
		print("MESS " + JSON.stringify({"boss": art, "sek": snappedf(t, 0.1), "zu_ende": h.zustand != "duell", "angriffe": h.angriffe_je_art if h.zustand == "duell" else h.zaehlung["angriffe"],
			"treffer": treffer, "leben": leben, "lauffeuer": h.typ.muster.lauffeuer if art == "gunner" else 0, "boden": roundi(100.0 * boden_t / maxf(t, 0.1)), "rollen": rollen}))
		quit(0)
		return true
	var dt := 1.0 / 60.0
	if _kreise().size() > 0 or _feuer().size() > 0:
		boden_t += dt
	_bot(k, dt)
	schuss += dt
	if schuss >= 0.25:
		schuss = 0.0
		var bestes: Order24.TechnoZiel = null   # Eliten der Sonde zuerst, dann der Boss
		for z: Variant in o.ego_ziele():
			if not z is Order24.TechnoZiel:
				continue
			var e := (z as Order24.TechnoZiel).einheit
			if is_instance_valid(e) and e._sprite.visible and h.sieht(k.position, e.position) and (e == h.einheit or (art == "sonde" and bestes == null)):
				if bestes == null or e != h.einheit:
					bestes = z
		if bestes != null:
			spiel.brakk_quelle = "pistole"
			o.treffer(bestes, DPS * 0.25 * BOT_TREFFER)
			spiel.brakk_quelle = ""
	return false


## Rote Kreise am Boden: [Mitte, Radius in Pixeln].
func _kreise() -> Array:
	var liste := []
	for n: Node in (spiel.hd as Node).get_children():
		var m := n as MeshInstance3D
		if m == null or not m.visible or not m.mesh is CylinderMesh or not m.material_override is StandardMaterial3D:
			continue
		var f := (m.material_override as StandardMaterial3D).albedo_color
		if f.r > 0.8 and f.g < 0.4 and f.b < 0.4 and (m.mesh as CylinderMesh).height < 0.1:
			liste.append([Vector2(m.position.x * Werte.ZELLE, m.position.z * Werte.ZELLE + Werte.KARTE_OBEN), (m.mesh as CylinderMesh).top_radius * Werte.ZELLE * m.scale.x])
	return liste


func _feuer() -> Array:
	var liste := []
	for b: Dictionary in spiel.brakk_geschosse.braende:
		if bool(b.get("boss", false)):
			liste.append([b["mitte"], float(b["r"])])
	return liste


func _bot(k: Kommandant, dt: float) -> void:
	var ego: EgoModus = spiel.ego
	rolle_rest -= dt
	sprung_rest -= dt
	var rumpf := Werte.BRAKK_RUMPF * Werte.ZELLE
	var bahnen: Array = []
	for g: Dictionary in spiel.brakk_geschosse.geschosse:
		if bool(g.get("harmlos", false)) or str(g.get("typ", "herausforderer")) != "herausforderer":
			continue
		var r: Vector2 = g["r"]
		var vorn: Vector2 = (g["von"] as Vector2) + r * float(g["s"])
		var tempo := float(g["tempo"]) * Werte.SPIELTEMPO
		bahnen.append([vorn, vorn + r * minf(maxf(0.0, float(g["lang"]) - float(g["s"])), tempo * 0.8), float(g["radius"]) + rumpf, tempo])
	var flaechen := _kreise() + _feuer()
	var saeule := (EgoModus.SAEULE_RADIUS + 0.2) * Werte.ZELLE
	if str(h.angriff.get("art", "")) == "saeule" and h.angriff.has("ziel"):
		flaechen.append([h.angriff["ziel"], saeule])
	if not h.stehende_saeule.is_empty():
		flaechen.append([h.stehende_saeule["pos"], saeule])
	if h.reihe != null and h.reihe.bild != null:
		for b: Dictionary in h.reihe.bild.baender:
			for j in 5:   # Band als Kreise
				var q: Rect2 = b["rect"]
				flaechen.append([q.position + q.size * Vector2(0.5 if q.size.x < q.size.y else (j + 0.5) / 5.0, 0.5 if q.size.x >= q.size.y else (j + 0.5) / 5.0), minf(q.size.x, q.size.y) * 0.5])
	if art == "sonde":   # angesagte Bahnen am Boden (Feuerstoß, Tiefflug)
		for b: Dictionary in h.typ.luft._bahnen:
			bahnen.append([b["von"], b["nach"], 1.2 * Werte.ZELLE, 0.0])
	if str(h.angriff.get("art", "")) == "anker" and h.einheit != null and str(h.angriff.get("phase", "")) != "zug":
		var zu := h.einheit.position
		var ziel: Vector2 = h.angriff.get("ziel", k.position)
		bahnen.append([zu, zu + (ziel - zu).normalized() * 14.0 * Werte.ZELLE, 0.8 * Werte.ZELLE, 0.0])
	var stuermt := str(h.angriff.get("art", "")) in ["sturm", "sturmring"] and h.einheit != null
	# springen: Schlag des Sturms, Band der Reihenwelle
	if sprung_rest <= -0.5:
		if stuermt and str(h.angriff.get("teil", "")) == "ansage" and float(h.angriff.get("um", 0.0)) - float(h.angriff.get("t", 0.0)) < 0.25:
			sprung_rest = 0.5
		if h.reihe != null and h.reihe.bild != null:
			for b: Dictionary in h.reihe.bild.baender:
				if float(b["t"]) > float(b["sek"]) - 0.25 and (b["rect"] as Rect2).grow(Werte.ZELLE).has_point(k.position):
					sprung_rest = 0.5
	ego.hoehe = ego._boden() + (Werte.HERAUSFORDERER_STURM_SPRUNG + 0.3 if sprung_rest > 0.0 else 0.0)
	ego.steig = 0.0
	# rollen: ein Geschoss ist in 0,1 s da
	if rolle_rest <= 0.0:
		for b: Array in bahnen:
			var weg := (b[1] as Vector2) - (b[0] as Vector2)
			var nah: Vector2 = (b[0] as Vector2) + weg.limit_length(float(b[3]) * 0.1)
			if Geometry2D.get_closest_point_to_segment(k.position, b[0], nah).distance_to(k.position) < float(b[2]):
				rolle_rest = EgoModus.TUMBLE_ABKLING
				k.unverwundbar = Werte.BRAKK_TUMBLE_DURCHLASS
				rollen += 1
				break
	var schritt := BOT_TEMPO * Werte.ZELLE * dt
	var bester := k.position
	var bester_wert := -INF
	for i in 17:
		var weite := 0.4 if i < 9 else 1.6
		var p := k.position if i == 0 else k.position + Vector2.RIGHT.rotated(TAU * float(i - 1) / 8.0) * Werte.ZELLE * weite
		var z := o.karte.zelle_bei(p)
		if i > 0 and (not h.kampfplatz.im_innern(z) or not o.karte.ist_begehbar(z) or not o.karte.ist_begehbar(o.karte.zelle_bei((p + k.position) * 0.5))):
			continue
		var wert := 1.2
		for b: Array in bahnen:
			wert = minf(wert, (Geometry2D.get_closest_point_to_segment(p, b[0], b[1]).distance_to(p) - float(b[2])) / Werte.ZELLE)
		for f: Array in flaechen:
			wert = minf(wert, ((f[0] as Vector2).distance_to(p) - float(f[1]) - rumpf) / Werte.ZELLE)
		if stuermt:
			wert = minf(wert, h.einheit.position.distance_to(p) / Werte.ZELLE - Werte.HERAUSFORDERER_STURM_RADIUS - 0.5)
		wert -= 0.02 if i > 0 else 0.0
		if wert > bester_wert:
			bester_wert = wert
			bester = p
	if str(h.angriff.get("art", "")) == "laser" and bahnen.is_empty():
		bester = _deckung(k)
	if bester != k.position:
		ego._setze_fuss(k.position + (bester - k.position).limit_length(schritt))


## Nächster Schritt auf dem Weg zum nächsten Feld ohne Sichtlinie zum Boss (bricht das Laservisier).
func _deckung(k: Kommandant) -> Vector2:
	var karte: Karte = o.karte
	if not h.sieht(h.einheit.position, k.position):
		return k.position
	var hier := karte.zelle_bei(k.position)
	var felder := []
	for x in range(-7, 8):
		for y in range(-7, 8):
			var z := hier + Vector2i(x, y)
			if h.kampfplatz.im_innern(z) and karte.ist_begehbar(z) and not h.sieht(h.einheit.position, karte.mitte(z)):
				felder.append(z)
	felder.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(hier) < b.distance_squared_to(hier))
	for z: Vector2i in felder.slice(0, 4):
		for w: Vector2i in karte.einheiten_weg(hier, z):
			if w != hier:
				return karte.mitte(w)
	return k.position
