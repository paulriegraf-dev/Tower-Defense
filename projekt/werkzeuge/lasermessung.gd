extends SceneTree
## Balance: wie viele Truppen der Myriaden-Laser im Gegenangriff der letzten Runde fällt. Pauls aufgezeichnete Basis
## (labor/bauweisen/paul/P1|P2) wird ohne Kampf nachgebaut, dann läuft nur der Gegenangriff `sek` Sekunden.
##   … --headless --path . --fixed-fps 60 -s werkzeuge/lasermessung.gd -- [plan=P1] [samen=1] [sek=60] [spalte=9]
## Ausgabe: gefallen = alle Verluste, laser = davon durch den Laser (letzter Treffer), nahe = Truppen, die in Reichweite kamen.

var o := {"plan": "P1", "samen": "1", "sek": "60", "spalte": "9"}
var bot: BotApi
var schritt := "warten"
var nahe := {}
var tot := {}
var hq_start := 0.0
var _leben := {}
var vorn := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	OS.set_environment("TD_GRAFIK", "neu")
	bot = BotApi.neue_partie(root, "brakk", int(o["samen"]), "paulland")


func _process(_d: float) -> bool:
	var s: Node = bot.spiel
	if schritt == "warten":
		if bot.bereit():
			var plan := Nachspiel.new(Nachspiel.lade(o["plan"]))
			plan.richte_ein(bot)
			for nr in range(1, Werte.LETZTE_RUNDE + 1):
				s.welle = nr
				s.budget = 100000
				plan.kaufe(bot)
			s._aktualisiere_zone()   # die Laser stehen erst ab der letzten Runde
			bot.welle_starten()
			s._tempo_faktor = 8.0
			Engine.time_scale = Werte.SPIELTEMPO * 8.0
			Engine.max_physics_steps_per_frame = 10
			schritt = "gegenangriff"
		return false
	if schritt == "gegenangriff":
		s._starte_gegenangriff()
		hq_start = s.hq.leben
		schritt = "welle"
	s.leben = 999
	s.hq.leben = maxf(s.hq.leben, 400.0)   # das HQ hält, damit die Truppen wirklich in die Zone ziehen
	for e: Einheit in s.einheiten:   # jede Bodentruppe einmal vor die Zone stellen (sonst fallen fast alle schon unterwegs)
		if is_instance_valid(e) and e.am_boden() and not e.has_meta("vorn"):
			e.set_meta("vorn", true)
			var platz := _freies_feld(s.karte, vorn)
			e.position = s.karte.mitte(platz)
			vorn += 1
	var weite: float = Werte.LASER["reichweite"] * Werte.ZELLE
	for e: Einheit in s.einheiten:
		if not is_instance_valid(e) or not e.am_boden():
			continue
		for b: Zonenbau in s.zonenbauten:
			if is_instance_valid(b) and b.art == "laser" and b.position.distance_to(e.position) <= weite:
				nahe[e.get_instance_id()] = true
	for id: int in _leben:
		if not is_instance_id_valid(id) or (instance_from_id(id) as Einheit) not in s.einheiten:
			tot[id] = true
	_leben = {}
	for e: Einheit in s.einheiten:
		_leben[e.get_instance_id()] = true
	if s._kampf_tick * Werte.SIM_SCHRITT < float(o["sek"]) and s.phase == 1 and is_instance_valid(s.hq) and s.hq.leben > 0.0:
		return false
	print(JSON.stringify({"gestellt": vorn, "runde": s.welle, "laser_da": s.zonenbauten.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.art == "laser").size(), "plan": o["plan"], "samen": o["samen"], "sek": roundi(s._kampf_tick * Werte.SIM_SCHRITT), "nahe": nahe.size(), "gefallen": tot.size(),
		"laser": Zonenbau.gefallen_durch_laser, "hq": [roundi(hq_start), roundi(s.hq.leben) if is_instance_valid(s.hq) else 0], "laserwerte": [Werte.LASER["schaden"], Werte.LASER["abklingzeit"], Werte.LASER["reichweite"], Werte.LASER["ziele"]]}))
	quit(0)
	return true


## Begehbares Feld in der Startspalte vor dem HQ, der Reihe nach über die Zeilen verteilt.
func _freies_feld(karte: Karte, nr: int) -> Vector2i:
	for i in Werte.ZEILEN:
		var z := Vector2i(int(o["spalte"]), (nr * 5 + i) % Werte.ZEILEN)
		if karte.ist_begehbar(z):
			return z
	return Werte.ANGRIFFS_ZELLE + Vector2i(8, 0)
