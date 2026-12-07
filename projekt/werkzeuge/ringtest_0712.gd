extends SceneTree
## 7.12. (Paul, Ringe-Check): Brakks Ringe in Classic und Befehl 24 – Wirkung und DPS am Schießstand, headless.
##
##   godot --headless --path . -s werkzeuge/ringtest_0712.gd -- classic|b24 [wirkung|dps|alles]
##
## Ohne --fixed-fps: der Test hält selbst 60 Bilder je Sekunde ein, denn Brakk schießt in Echtzeit (Wanduhr), Brandfelder
## brennen in Spielzeit. Ziele: Classic fünf Gegner („hund“), Befehl 24 fünf Technoclan-Truppen (TechnoZiel). Sie stehen
## in einer Reihe in Schussrichtung vor Brakk (Abstand REIHE_ABSTAND Felder), haben 1e6 Leben und werden jedes Bild an
## ihren Platz zurückgesetzt. Der Schuss ist die Trefferschleife aus EgoModus._schiess (Zielen und Hitze ausgenommen).
## Ausgabe: „OK/FEHL …“, Zeilen „DPS …“ und am Ende „TEST RINGE OK“ oder die Fehler.
## Schreibt wie das Spiel in user:// – mit eigenem APPDATA starten.

const LEBEN := 1.0e6
const REIHE_ABSTAND := 0.8      # Felder zwischen zwei Zielen der Reihe
const MESS_SEK := 8.0           # Wanduhr-Sekunden je DPS-Messung
const NACHBRENNEN := 3.0        # danach noch so lange zählen (Brand brennt nach), ohne zu schießen

var spiel: Node
var ego: EgoModus
var o: Order24
var modus := "classic"
var was := "alles"
var warte := 10
var fehler: Array[String] = []
var ziele: Array = []           # Gegner (Classic) bzw. Einheit (Befehl 24) – die Reihe
var plaetze: Array[Vector2] = []
var richtung := Vector2.RIGHT
var _schritt := 0
var _laeuft: Callable
var _messungen: Array = []      # [Name, Ringe {Ring: Stufe}, Zahl der Ziele]
var _mess := {}                 # laufende Messung
var _ergebnis: Array = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	modus = a[0] if a.size() > 0 else "classic"
	was = a[1] if a.size() > 1 else "alles"
	Engine.max_fps = 60
	BrakkTutorial.erzwingen = false
	Nemesis.datei = "user://nemesis_ringtest.json"
	Nemesis.zuruecksetzen()
	Werte.setze_anfuehrer("brakk")
	var main_skript: GDScript = load("res://scripts/main.gd")
	if modus == "b24":
		OS.set_environment("TD_KARTE_NAME", "szenario_order24")
		Werte.lade_karte("szenario_order24")
		var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
		r["karte"] = "3-zitadelle"
		r["brakk_schaden"] = 0
		r["ueberleben_sek"] = 5000
		r["geheim_ab"] = 0
		r["welle_takt"] = 9999
		r["elite_jede"] = 0
		r["flucht_sek"] = 0
		r["jagd_start"] = 9999
		r["vorstoss"] = false
		r["herausforderer"] = false
		Order24.test_werte = r
		main_skript.set("naechster_start", "normal")
	else:
		if Werte.karte_name != "paulland" or not Werte.karte_gross:
			Werte.karte_name = "paulland"
			Werte.setze_karte(true)
		main_skript.set("naechster_start", "brakk")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _ende() -> void:
	print("TEST RINGE OK" if fehler.is_empty() else "TEST RINGE FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	if modus == "b24":
		o = spiel.order24
		if o == null:
			return false
		if not o.laeuft:
			o.verrat_ueberspringen = true
			return false
	if ego == null:
		ego = spiel.ego
		if ego == null or (ego.has_method("landet") and ego.landet()):
			ego = null
			return false
		_aufbauen()
		warte = 30
		return false
	spiel.kommandant.leben = spiel.kommandant.max_leben
	_halte_reihe()
	if _laeuft.is_valid():
		_laeuft.call()
		return false
	match _schritt:
		0:
			if was != "dps":
				_wirkung()
			_schritt = 1
		1:
			if was == "wirkung":
				_ende()
				return false
			_messungen_anlegen()
			_schritt = 2
		2:
			if _messungen.is_empty():
				_tabelle()
				_ende()
				return false
			_starte_messung(_messungen.pop_front())
	return false


# ------------------------------------------------------------------ Aufbau

func _aufbauen() -> void:
	var k: Kommandant = spiel.kommandant
	var f := k.fortschritt
	f.ringe.clear()
	f.ring_stufen.clear()
	f.wechsel_rest = 0.0
	var basis := k.position
	# Reihe: von Brakk weg in die Richtung mit dem meisten freien Platz (Sicht spielt für den Schuss hier keine Rolle)
	richtung = Vector2.LEFT if modus == "classic" else Vector2.RIGHT   # Classic: Brakk steht vor der Basis, links kommen die Gegner
	plaetze.clear()
	for i in 5:
		plaetze.append(basis + richtung * Werte.ZELLE * (2.0 + REIHE_ABSTAND * float(i)))
	ziele.clear()
	if modus == "b24":
		for i in 5:
			var e := o._neue_truppe("technogunner", spiel.karte.zelle_bei(plaetze[i]), 0)   # frische Truppe (keine Stellung, kein Turm)
			ziele.append(e)
		pruefe(ziele.size() == 5, "Befehl 24: fünf Technoclan-Truppen gesetzt")
	else:
		spiel.starte_welle()   # Kampfphase: erst dann laufen Brand, Bremse und Markierung ab (die Welle selbst räumt _halte_reihe weg)
		for i in 5:
			var g := Gegner.new()
			spiel.figuren.add_child(g)
			g.start(spiel, spiel.karte, "hund", 1.0, spiel.karte.zelle_bei(plaetze[i]), 0)
			spiel.gegner.append(g)
			ziele.append(g)
	for z in ziele:
		z.max_leben = LEBEN
		z.leben = LEBEN
	_halte_reihe()


## Jedes Bild: Ziele an ihren Platz, volles Leben merken wir nicht – gezählt wird der Verlust.
func _halte_reihe() -> void:
	for i in ziele.size():
		var z = ziele[i]
		if is_instance_valid(z):
			z.position = plaetze[i] if i < int(_mess.get("n", 5)) or _mess.get("art", "") != "" else plaetze[i] + Vector2(0, 40.0 * Werte.ZELLE)   # Einzelziel: die anderen weit weg
	if o != null:
		o._ziele_pflegen()
	else:
		for g: Gegner in spiel.gegner.duplicate():
			if not ziele.has(g):
				spiel.gegner.erase(g)
				g.queue_free()


## Das Ziel, das Brakks Waffen sehen (Classic: der Gegner, Befehl 24: sein TechnoZiel).
func _waffenziel(i: int) -> Gegner:
	var z = ziele[i]
	if z is Gegner:
		return z
	for t: Gegner in spiel.ego_gegner():
		if t is Order24.TechnoZiel and (t as Order24.TechnoZiel).einheit == z:
			return t
	return null


func _verlust(i: int) -> float:
	return LEBEN - float(ziele[i].leben)


func _voll() -> void:
	for z in ziele:
		z.max_leben = LEBEN
		z.leben = LEBEN
		if z is Gegner:
			(z as Gegner).markiert = 0.0
			(z as Gegner).gebremst = 0.0
	for t: Gegner in spiel.ego_gegner():
		t.markiert = 0.0
		t.gebremst = 0.0
	spiel._braende.clear()


func _ringe(r: Dictionary, aktiv: String = "") -> void:
	var f: BrakkFortschritt = spiel.kommandant.fortschritt
	f.ringe.clear()
	f.ring_stufen.clear()
	for ring: String in r:
		f.ringe.append(ring)
		f.ring_stufen[ring] = int(r[ring])
	f.gewaehlt = maxi(0, f.ringe.find(aktiv)) if aktiv != "" else 0
	f.wechsel_rest = 0.0


## Ein Pistolenschuss auf die ersten `n` Ziele der Reihe (wie EgoModus._schiess ab „getroffen“).
func _schuss(n: int) -> void:
	var f: BrakkFortschritt = spiel.kommandant.fortschritt
	var weitere: Array = f.brakk_wert("weitere", [])
	var getroffen: Array = []
	for i in mini(n, 1 + weitere.size()):
		var t := _waffenziel(i)
		if t != null:
			getroffen.append(t)
	ego._wirbel = minf(1.0, ego._wirbel + 0.08)
	spiel.schadensquelle = "fabrik:-1,-1"
	spiel.schuss_herkunft = spiel.kommandant.position
	var nr := 0
	for g: Gegner in getroffen:
		var durch_anteil := 1.0 if nr == 0 else float(weitere[nr - 1])
		nr += 1
		if not is_instance_valid(g) or g._tot:
			continue
		spiel.brakk_quelle = "pistole" if nr == 1 else "ring"
		var schaden := EgoModus.SCHUSS_SCHADEN * ego._schaden_faktor() * ego._gel_bonus(g) * durch_anteil * ego._selbst_faktor(g)
		g.nimm_schaden(schaden)
		ego._ring_treffer(g, schaden)
	spiel.schadensquelle = ""
	spiel.brakk_quelle = ""
	spiel.schuss_herkunft = Vector2.INF


# ------------------------------------------------------------------ Wirkung (Punkt 0)

func _wirkung() -> void:
	var name := "Befehl 24" if modus == "b24" else "Classic"
	var t0 := _waffenziel(0)
	pruefe(t0 != null, "%s: Waffenziel 0 vorhanden" % name)
	if t0 == null:
		return
	# Zielring: markiert der Treffer? Wirkt die Markierung auf Schaden (Zeitlupe brakk_mark_selbst = alle Quellen)?
	_voll()
	_ringe({"markierung": 3})
	_schuss(1)
	print("INFO %s Zielring: markiert=%.1f s, Faktor %.2f" % [name, t0.markiert, t0.markier_faktor])
	var v0 := _verlust(0)
	spiel.brakk_mark_selbst = true
	spiel.schadensquelle = "fabrik:-1,-1"
	spiel.brakk_quelle = "pistole"
	t0.nimm_schaden(100.0)
	spiel.brakk_mark_selbst = false
	spiel.schadensquelle = "turm:0,0"
	spiel.brakk_quelle = ""
	var v1 := _verlust(0)
	t0.nimm_schaden(100.0)
	spiel.schadensquelle = ""
	var v2 := _verlust(0)
	pruefe(absf(v1 - v0 - 135.0) < 0.5 and absf(v2 - v1 - 135.0) < 0.5, "%s Zielring: 100 Schaden auf Markierte – Brakk in Zeitlupe %.1f, andere Quelle %.1f (soll 135)" % [name, v1 - v0, v2 - v1])
	_zielring(name, t0)
	# Läuft die Markierung/Bremse am Waffenziel ab?
	_ringe({"plasmagel": 3})
	_schuss(1)
	var g_vor := t0.gebremst
	if ziele[0] is Einheit:
		spiel.ego_gegner()
		pruefe((ziele[0] as Einheit).has_meta("brakk_gebremst"), "%s Gelring: die Einheit selbst ist gebremst" % name)
	_mess = {"art": "ablauf", "t": Time.get_ticks_msec(), "g_vor": g_vor, "name": name}
	_laeuft = _ablauf_warten


## 7.12. Punkt 1: eigene Treffer auf Markierte ×selbst (nicht in der Zeitlupe), Lichtsäule markiert 6 s.
func _zielring(name: String, t0: Gegner) -> void:
	for st in [1, 2, 3]:
		_voll()
		_ringe({"markierung": st})
		var soll := float(BrakkFortschritt.RINGE["markierung"]["brakk_stufen"][st - 1]["selbst"])
		_schuss(1)
		var a := _verlust(0)
		_schuss(1)
		var b := _verlust(0) - a
		pruefe(absf(b / a - soll) < 0.005, "%s Zielring St.%d: zweiter Treffer auf eigene Markierte ×%.3f (soll ×%.2f)" % [name, st, b / a, soll])
		spiel.brakk_mark_selbst = true   # Zeitlupe: nur mark_bonus, kein "selbst" zusätzlich
		var c0 := _verlust(0)
		_schuss(1)
		spiel.brakk_mark_selbst = false
		var bonus := float(BrakkFortschritt.RINGE["markierung"]["brakk_stufen"][st - 1]["mark_bonus"])
		pruefe(absf((_verlust(0) - c0) / a - bonus) < 0.005, "%s Zielring St.%d in der Zeitlupe: ×%.3f (soll ×%.2f, ohne selbst)" % [name, st, (_verlust(0) - c0) / a, bonus])
	# Ohne Zielring, aber noch markiert: kein "selbst"
	_voll()
	_ringe({"markierung": 3})
	_schuss(1)
	_ringe({"laser": 1})
	var a1 := _verlust(0)
	_schuss(1)
	pruefe(absf((_verlust(0) - a1) / a1 - 1.2) < 0.005, "%s ohne Zielring: auf Markierte kein Zuschlag (nur Glut ×1,2)" % name)
	# Lichtsäule mit aktivem Zielring St.2: alles Getroffene 6 s markiert, Bonus 1,25
	_voll()
	_ringe({"markierung": 2})
	ego.saeule._saeule_ring = "markierung"
	ego.saeule._saeule_ausloesen(t0.position)
	pruefe(absf(t0.markiert - BrakkSaeule.SAEULE_MARK_SEK) < 0.01 and absf(t0.markier_faktor - 1.25) < 0.001 and t0.markiert_brakk and _verlust(0) > 0.0,
		"%s Lichtsäule mit Zielring: getroffen, %.1f s markiert, Faktor %.2f" % [name, t0.markiert, t0.markier_faktor])
	_voll()


func _ablauf_warten() -> void:
	if Time.get_ticks_msec() - int(_mess["t"]) < 4000:
		return
	var t0 := _waffenziel(0)
	spiel.ego_gegner()
	pruefe(t0.gebremst <= 0.0 and t0.markiert <= 0.0, "%s Gelring/Zielring: Bremse (%.1f s → %.1f s) und Markierung (%.1f s) laufen ab" % [_mess["name"], float(_mess["g_vor"]), t0.gebremst, t0.markiert])
	if ziele[0] is Einheit:
		pruefe(not (ziele[0] as Einheit).has_meta("brakk_gebremst"), "%s Gelring: die Einheit läuft wieder ungebremst" % _mess["name"])
	# Brandfeld direkt am Ziel: schadet es?
	_voll()
	spiel.brakk_quelle = "ring"
	spiel.lege_brand(_waffenziel(0).position, Werte.ZELLE * 0.5, 100.0)
	spiel.brakk_quelle = ""
	_mess = {"art": "brand", "t": Time.get_ticks_msec(), "name": _mess["name"]}
	_laeuft = _brand_warten


func _brand_warten() -> void:
	if Time.get_ticks_msec() - int(_mess["t"]) < 2000:
		return
	pruefe(_verlust(0) > 150.0, "%s Brandfeld 100/s am Ziel: nach 2 s Wanduhr %.0f Schaden" % [_mess["name"], _verlust(0)])
	# Sprung, Gel-Säule, Flächenschaden
	_voll()
	_ringe({"abpraller": 3})
	_schuss(1)
	print("INFO %s Sprungring St.3: Reihe %.1f / %.1f / %.1f / %.1f / %.1f" % [_mess["name"], _verlust(0), _verlust(1), _verlust(2), _verlust(3), _verlust(4)])
	_voll()
	ego.saeule._saeule_ring = "plasmagel"
	ego.saeule._saeule_ausloesen(_waffenziel(0).position)
	print("INFO %s Gelsäule: Schaden Ziel 0 %.1f, gebremst %.1f" % [_mess["name"], _verlust(0), _waffenziel(0).gebremst])
	_voll()
	ego.saeule._saeule_ring = "brandfeld"
	ego.saeule._saeule_ausloesen(_waffenziel(0).position)
	_mess = {"art": "saeule_brand", "t": Time.get_ticks_msec(), "name": _mess["name"], "v0": _verlust(0)}
	_laeuft = _saeulenbrand_warten


func _saeulenbrand_warten() -> void:
	if Time.get_ticks_msec() - int(_mess["t"]) < 2000:
		return
	pruefe(_verlust(0) - float(_mess["v0"]) > 50.0, "%s Brandsäule: Einschlag %.0f, danach 2 s Brand %.0f" % [_mess["name"], float(_mess["v0"]), _verlust(0) - float(_mess["v0"])])
	_voll()
	_brandring_a(_mess["name"])


# ------------------------------------------------------------------ Punkt 2: Brandring

func _brakk_felder() -> Array:
	return (spiel._braende as Array).filter(func(b: Array) -> bool: return b.size() > BrakkBrand.FELD_MARKE)


func _feld_auf(p: Vector2, sperre: bool) -> void:
	spiel.brakk_quelle = "ring"
	BrakkBrand.lege(spiel, p, Werte.ZELLE * 0.5, 100.0, sperre)
	spiel.brakk_quelle = ""


## Feldzahl bei 12 Treffern je Stufe (auch durchschlagene zählen), Deckel 12 gesamt, Brandfeld der Säule zählt nicht mit.
func _brandring_a(name: String) -> void:
	for st in [1, 2, 3]:
		_voll()
		_ringe({"brandfeld": st})
		ego._brand_zaehler = 0
		for i in 12:
			_schuss(1)
		var soll := 12 / int(BrakkFortschritt.RINGE["brandfeld"]["brakk_stufen"][st - 1]["brand_jeder"])
		pruefe(_brakk_felder().size() == soll, "%s Brandring St.%d: 12 Treffer → %d Brandfelder (soll %d)" % [name, st, _brakk_felder().size(), soll])
	_voll()
	_ringe({"brandfeld": 3, "durchschuss": 3})
	ego._brand_zaehler = 0
	for i in 4:
		_schuss(3)   # 3 Treffer je Schuss
	pruefe(_brakk_felder().size() == 6, "%s Brandring St.3 + Durchschlag: 4 Schüsse × 3 Treffer → %d Brandfelder (soll 6)" % [name, _brakk_felder().size()])
	_voll()
	spiel.brakk_quelle = "saeule"
	spiel.lege_brand(plaetze[4], Werte.ZELLE, 50.0)   # wie die Brandsäule: ohne Marke
	spiel.brakk_quelle = ""
	for i in 14:
		_feld_auf(plaetze[i % 5] + Vector2(float(i), 0.0), false)
	var erstes: Array = _brakk_felder()[0]
	pruefe(_brakk_felder().size() == BrakkBrand.GESAMT and spiel._braende.size() == BrakkBrand.GESAMT + 1 and (erstes[0] as Vector2).x == plaetze[2].x + 2.0,
		"%s Brandring: 14 gelegt → %d Brakk-Felder (soll 12, die ältesten verlöscht), Säulenfeld bleibt" % [name, _brakk_felder().size()])
	# Deckel je Ziel: ein Feld gegen drei Felder am selben Ziel
	_voll()
	_feld_auf(_waffenziel(0).position, false)
	_mess = {"t": Time.get_ticks_msec(), "name": name, "art": "deckel1"}
	_laeuft = _brandring_b


func _brandring_b() -> void:
	if Time.get_ticks_msec() - int(_mess["t"]) < 700:
		return
	var name: String = _mess["name"]
	if _mess["art"] == "deckel1":
		var d1 := _verlust(0)
		_voll()
		for i in 3:
			_feld_auf(_waffenziel(0).position, false)
		_mess = {"t": Time.get_ticks_msec(), "name": name, "art": "deckel3", "d1": d1}
		return
	if _mess["art"] == "deckel3":
		var r := _verlust(0) / maxf(1.0, float(_mess["d1"]))
		pruefe(absf(r - 2.0) < 0.25, "%s Brandring: 3 Felder auf einem Ziel schaden wie %.2f (soll 2, Deckel je Ziel)" % [name, r])
		# Heilsperre (St.3): Ziel im Feld mit Sperre
		_voll()
		_waffenziel(0).leben = LEBEN   # (Gegner) bzw. Einheit über ziele[0]
		_feld_auf(_waffenziel(0).position, true)
		_mess = {"t": Time.get_ticks_msec(), "name": name, "art": "sperre"}
		return
	var jetzt := Time.get_ticks_msec()
	if ziele[0] is Einheit:
		var e: Einheit = ziele[0]
		pruefe(int(e.get_meta("heilsperre_bis", 0)) > jetzt and (e.get("_sprite") as CanvasItem).self_modulate != Color.WHITE,
			"%s Brandring St.3: Einheit im Feld gesperrt (Heilturm) und eingefärbt" % name)
	else:
		var g: Gegner = ziele[0]
		var sani := Gegner.new()
		spiel.figuren.add_child(sani)
		sani.start(spiel, spiel.karte, "sani", 1.0, spiel.karte.zelle_bei(g.position), 0)
		sani.position = g.position + Vector2(4, 0)
		spiel.gegner.append(sani)
		var vor := g.leben
		sani._abkling = 0.0
		sani._heile(3.0 * Werte.ZELLE)
		pruefe(g.leben <= vor and g.heilsperre_bis > jetzt and g._sprite.self_modulate != Color.WHITE, "%s Brandring St.3: Sanitäter heilt den Brennenden nicht (%.0f → %.0f), eingefärbt" % [name, vor, g.leben])
		spiel._braende.clear()
		g.heilsperre_bis = 0
		g.leben = LEBEN - 100.0
		sani._abkling = 0.0
		sani._heile(3.0 * Werte.ZELLE)
		pruefe(g.leben > LEBEN - 100.0, "%s Gegenprobe: ohne Brandfeld heilt der Sanitäter (%.0f)" % [name, g.leben - (LEBEN - 100.0)])
		spiel.gegner.erase(sani)
		sani.queue_free()
	_voll()
	_wallring_a(name)


# ------------------------------------------------------------------ Punkt 3: Wallring

func _treffer_brakk(menge: float) -> float:
	var k: Kommandant = spiel.kommandant
	var vor := k.leben
	k.nimm_schaden(menge)
	return vor - k.leben


func _wallring_a(name: String) -> void:
	var k: Kommandant = spiel.kommandant
	var w: BrakkWall = ego.wall
	for st in [1, 2, 3]:
		_ringe({"bollwerk": st})
		var schutz := float(BrakkFortschritt.RINGE["bollwerk"]["brakk_stufen"][st - 1]["schutz"])
		w.kuppeln.clear()
		k.leben = k.max_leben
		var ohne := _treffer_brakk(100.0)
		ego.saeule._saeule_ring = "bollwerk"
		ego.saeule._saeule_ausloesen(k.position)
		var soll_sek := float(BrakkFortschritt.RINGE["bollwerk"]["brakk_stufen"][st - 1]["kuppel_sek"])
		var sek := (int(w.kuppeln[0][1]) - Time.get_ticks_msec()) / 1000.0 if not w.kuppeln.is_empty() else -1.0
		k.leben = k.max_leben
		var drin := _treffer_brakk(100.0)
		pruefe(absf(ohne - 100.0 * (1.0 - schutz)) < 0.01 and absf(drin - 100.0 * (1.0 - schutz) * (1.0 - BrakkWall.KUPPEL_SCHUTZ)) < 0.01 and absf(sek - soll_sek) < 0.1,
			"%s Wallring St.%d: Treffer 100 → %.1f, in der Lichtkuppel %.1f (soll %.1f), Kuppel %.1f s (soll %.0f)" % [name, st, ohne, drin, 100.0 * (1.0 - schutz) * 0.6, sek, soll_sek])
		k.position += Vector2(BrakkWall.KUPPEL_RADIUS * Werte.ZELLE + 4.0, 0.0)
		k.leben = k.max_leben
		var draussen := _treffer_brakk(100.0)
		k.position -= Vector2(BrakkWall.KUPPEL_RADIUS * Werte.ZELLE + 4.0, 0.0)
		if st == 1:
			pruefe(absf(draussen - ohne) < 0.01, "%s Wallring: knapp außerhalb der Kuppel voller Schaden (%.1f)" % [name, draussen])
	w.kuppeln.clear()
	# Notschild: nur St. 3
	_ringe({"bollwerk": 2})
	k.leben = k.max_leben * 0.35
	_treffer_brakk(k.max_leben * 0.1)
	pruefe(not w.schild_an(), "%s Wallring St.2: kein Notschild unter 30 %%" % name)
	_ringe({"bollwerk": 3})
	w.schild_bereit_ab = 0
	k.leben = k.max_leben * 0.35
	_treffer_brakk(k.max_leben * 0.1)
	var schild1 := w.schild_an()
	var rest := w.schild_rest()
	var v := _treffer_brakk(50.0)
	pruefe(schild1 and v == 0.0 and absf(rest - BrakkWall.NOTSCHILD_ABKLING) < 0.2, "%s Wallring St.3: unter 30 %% Notschild, Treffer darin %.0f, Abklingzeit %.0f s" % [name, v, rest])
	_mess = {"t": Time.get_ticks_msec(), "name": name, "art": "schild"}
	_laeuft = _wallring_b


func _wallring_b() -> void:
	if Time.get_ticks_msec() - int(_mess["t"]) < int(BrakkWall.NOTSCHILD_SEK * 1000.0) + 300:
		return
	var name: String = _mess["name"]
	var k: Kommandant = spiel.kommandant
	var w: BrakkWall = ego.wall
	k.leben = k.max_leben * 0.35
	var v := _treffer_brakk(k.max_leben * 0.1)
	pruefe(not w.schild_an() and v > 0.0, "%s Wallring St.3: nach 2 s Schild aus, noch Abklingzeit – kein zweiter Notschild (Treffer %.0f)" % [name, v])
	w.schild_bereit_ab = Time.get_ticks_msec()   # 45 s später
	k.leben = k.max_leben * 0.35
	_treffer_brakk(k.max_leben * 0.1)
	pruefe(w.schild_an(), "%s Wallring St.3: nach der Abklingzeit wieder ein Notschild" % name)
	w.schild_bis = 0
	k.leben = k.max_leben
	_laeuft = Callable()


# ------------------------------------------------------------------ DPS

func _messungen_anlegen() -> void:
	_messungen = [
		["ohne Ring", {}, 1], ["ohne Ring", {}, 5],
		["Brand 3", {"brandfeld": 3}, 1], ["Brand 3", {"brandfeld": 3}, 5],
		["Sprung 3", {"abpraller": 3}, 1], ["Sprung 3", {"abpraller": 3}, 5],
		["Gel 3", {"plasmagel": 3}, 1], ["Gel 3", {"plasmagel": 3}, 5],
		["Brand+Takt+Durchschlag 3", {"brandfeld": 3, "feuerteam": 3, "durchschuss": 3}, 1],
		["Brand+Takt+Durchschlag 3", {"brandfeld": 3, "feuerteam": 3, "durchschuss": 3}, 5],
		["Durch+Sprung+Glut+Gel+Wirbel 3", {"durchschuss": 3, "abpraller": 3, "laser": 3, "plasmagel": 3, "minigun": 3}, 1],
		["Durch+Sprung+Glut+Gel+Wirbel 3", {"durchschuss": 3, "abpraller": 3, "laser": 3, "plasmagel": 3, "minigun": 3}, 5],
	]


func _starte_messung(m: Array) -> void:
	_voll()
	_ringe(m[1])
	ego._wirbel = 0.0
	ego._brand_zaehler = 0
	_mess = {"name": m[0], "n": int(m[2]), "t": Time.get_ticks_msec(), "naechster": 0}
	_halte_reihe()
	_laeuft = _messen


func _messen() -> void:
	var jetzt := Time.get_ticks_msec()
	var seit := (jetzt - int(_mess["t"])) / 1000.0
	if seit < MESS_SEK:
		while jetzt >= int(_mess["naechster"]):
			_schuss(int(_mess["n"]))
			_mess["naechster"] = (int(_mess["naechster"]) if int(_mess["naechster"]) > 0 else jetzt) + int(EgoModus.SCHUSS_TAKT * ego._takt_faktor() * 1000.0)
		return
	if seit < MESS_SEK + NACHBRENNEN:
		return
	var summe := 0.0
	for i in int(_mess["n"]):   # Einzelziel: die anderen stehen abseits und zählen nicht
		if not is_instance_valid(ziele[i]) or float(ziele[i].leben) > LEBEN:
			pruefe(false, "Messung %s: Ziel %d ungültig oder geheilt" % [_mess["name"], i])
			continue
		summe += _verlust(i)
	var dps := summe / MESS_SEK
	print("DPS %s | %s | %d Ziel(e) | %.1f" % ["Befehl 24" if modus == "b24" else "Classic", _mess["name"], int(_mess["n"]), dps])
	_ergebnis.append([_mess["name"], int(_mess["n"]), dps])
	_laeuft = Callable()


func _tabelle() -> void:
	print("TABELLE %s (Schaden je Wanduhr-Sekunde, %d s Feuer + %d s Nachbrennen):" % ["Befehl 24" if modus == "b24" else "Classic", int(MESS_SEK), int(NACHBRENNEN)])
	for e: Array in _ergebnis:
		print("  %-34s %d Ziel(e): %7.1f" % [e[0], e[1], e[2]])
