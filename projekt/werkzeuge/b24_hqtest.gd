extends SceneTree
## Befehl 24 – HQ-Gänger und Einnahme: Anteil je Welle, Obergrenze, Ablenkung durch Brakk, ungestörte Einnahme nach
## vorstoss_sek, Treffer aus acht Feldern halten den Ring an und lassen ihn sinken.
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/b24_hqtest.gd

var spiel: Node
var o: Order24
var k: Kommandant
var warte := 10
var fehler: Array[String] = []
var schritt := 0
var seit := 0.0
var platz := Vector2.ZERO
var hq := Vector2.ZERO
var leute: Array = []
var merk := 0.0
var schuss := 0.0


func pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	seed(3)
	Nemesis.datei = "user://nemesis_hq.json"
	Nemesis.zuruecksetzen()
	OS.set_environment("TD_KARTE_NAME", "szenario_order24")
	Werte.lade_karte("szenario_order24")
	var r: Dictionary = (Werte.KARTE_REGELN.get("order24", {}) as Dictionary).duplicate()
	r.merge({"geheim_ab": 0, "herausforderer": false, "brakk_schaden": 0, "flucht_sek": 0, "jagd_start": 1, "vorstoss_start": 2, "welle_groesse": 10,
		"welle_takt": 9999, "elite_ab": 0, "elite_takt": 99999, "jagd_anteil": 0, "jaeger_max": 60, "lager_neu_ab": 99999, "tore_ab": 99999, "truppen_leben": 3000}, true)
	Order24.test_werte = r
	(load("res://scripts/main.gd") as GDScript).set("naechster_start", "normal")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _gaenger() -> Array:
	var aus: Array = []
	for t: Dictionary in o.trupps:
		if str(t["modus"]) == "vorstoss":
			aus.append_array((t["mitglieder"] as Array).filter(func(x: Variant) -> bool: return Nemesis.lebt(x)))
	return aus


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	o = spiel.order24
	if o == null:
		return false
	if not o.laeuft:
		o.verrat_ueberspringen = true
		return false
	k = spiel.kommandant
	k.leben = k.max_leben
	hq = o.karte.mitte(Werte.ANGRIFFS_ZELLE)
	if platz != Vector2.ZERO:
		k.position = platz
	match schritt:
		0:
			if o.zeit > 5.0 and o.phase() == "vorstoss":
				platz = hq + Vector2(8, 0) * Werte.ZELLE
				k.position = platz
				for t: Dictionary in o.trupps:   # was der Start schon losgeschickt hat, zählt hier nicht
					for e: Variant in t["mitglieder"]:
						if is_instance_valid(e):
							spiel.einheiten.erase(e)
							(e as Node).queue_free()
				o.trupps.clear()
				o._wartend = 0
				var erste := true
				for i in 3:
					var vor := _alle()
					o._jagdwelle()
					var neu := _alle() - vor
					print("INFO Welle %d: %d neue Truppen, HQ-Gänger %d" % [i + 1, neu, _gaenger().size()])
					if erste:
						erste = false
						pruefe(_gaenger().size() == maxi(2, roundi(neu * 0.3)), "Welle mit %d: %d zum HQ, %d zu Brakk" % [neu, _gaenger().size(), neu - _gaenger().size()])
				pruefe(_gaenger().size() == 5, "nach drei Wellen leben %d HQ-Gänger, mehr werden es nicht" % _gaenger().size())
				pruefe(_gaenger().all(func(e: Einheit) -> bool: return e.has_node("Marke") and not bool(e.daten.get("elite", false))), "alle tragen das HQ-Zeichen, keine Elite")
				leute = _gaenger()
				var e: Einheit = leute[0]
				e.position = platz + Vector2(-6, 0) * Werte.ZELLE
				pruefe(o.hqgang.ziel(e) == Werte.ANGRIFFS_ZELLE, "Brakk 6 Felder weit: er geht zum HQ")
				e.position = platz + Vector2(-3, 0) * Werte.ZELLE
				pruefe(o.hqgang.ziel(e) != Werte.ANGRIFFS_ZELLE, "Brakk 3 Felder weit: er greift ihn an")
				_weiter()
		1:
			_halten()
			if _seit() > 10.0:
				merk = o.vorstoss_anteil
				pruefe(absf(merk - 10.0 / 35.0) < 0.02 and o.hqgang.stand == "fuellt", "fünf am HQ: nach 10 s %d %%" % roundi(merk * 100.0))
				_weiter()
		2:   # Brakk trifft aus acht Feldern
			_halten()
			schuss -= 1.0 / 60.0
			if schuss <= 0.0:
				schuss = 1.0
				for t: Order24.TechnoZiel in o.ego_ziele():
					if t.einheit == leute[0]:
						o.treffer(t, 5.0)
			if _seit() > 6.0:
				pruefe(o.vorstoss_anteil < merk - 0.03 and o.hqgang.stand == "haelt", "Treffer aus 8 Feldern: angehalten, sinkt auf %d %%" % roundi(o.vorstoss_anteil * 100.0))
				pruefe(o.hqgang.ziel(leute[0]) != Werte.ANGRIFFS_ZELLE, "der Getroffene geht auf Brakk los")
				o.vorstoss_anteil = 0.0
				_weiter()
		3:
			_halten()
			if o.hqgang.stand != "fuellt":
				seit = o.zeit
			if o.hq_eingenommen or _seit() > 50.0:
				pruefe(o.hq_eingenommen and absf(_seit() - 35.0) < 1.0, "ungestört fällt das HQ nach %.1f s" % _seit())
				pruefe(_gaenger().is_empty(), "danach jagen alle wieder Brakk")
				print("TEST HQ OK" if fehler.is_empty() else "TEST HQ FEHLER %d: %s" % [fehler.size(), str(fehler)])
				Nemesis.zuruecksetzen()
				quit(0 if fehler.is_empty() else 1)
				return true
	return false


func _alle() -> int:
	var n := 0
	for t: Dictionary in o.trupps:
		n += (t["mitglieder"] as Array).filter(func(x: Variant) -> bool: return Nemesis.lebt(x)).size()
	return n


func _halten() -> void:
	for i in leute.size():
		if is_instance_valid(leute[i]):
			(leute[i] as Node2D).position = hq + Vector2.from_angle(TAU * i / 5.0) * Werte.ZELLE


func _weiter() -> void:
	schritt += 1
	seit = o.zeit


func _seit() -> float:
	return o.zeit - seit
