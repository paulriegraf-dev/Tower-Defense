extends SceneTree
## Balance: eine einzelne Runde gegen Pauls echte, aufgezeichnete Basis (labor/bauweisen/paul/P1|P2) – der „gute Bau“.
## Die Züge aller Runden bis `runde` werden ohne Kampf nachgebaut (Geld unbegrenzt, gebaut wird genau die Aufzeichnung),
## dann läuft die Runde einmal. Eine Runde dauert Sekunden statt der Minuten einer Labor-Partie.
##   … --headless --path . --fixed-fps 60 -s werkzeuge/rundenmessung.gd -- [plan=P1] [runde=16] [held=schaden|stuetze]
##      [wer=brakk|sonde7|irrtuermer|paul] [stufe=7] [samen=1] [anteil=1.0] [elite=<Akt-Typ>] [hoechstens=25] [aus=<Datei>]
##   stufe: ohne Angabe die Stufe der EXP-Kurve beim Kauf in Runde 3 · anteil: nur dieser Teil der Fabriken wird aufgewertet
##   (1.0 = Pauls Bau, kleiner = schwächerer „Standardbau“) · elite: Herausforderung Elitewellen mit diesem Akt
## Ausgabe: eine JSON-Zeile; mit `hoechstens` Test: FEHL, wenn der Held mehr Prozent des Schadens macht.

const KURVE := {3: 1, 4: 1, 5: 2, 6: 3, 7: 3, 8: 4, 9: 4, 10: 5, 11: 5, 12: 6, 13: 6, 14: 7, 15: 7, 16: 8, 17: 8, 18: 9, 19: 9, 20: 10}

var o := {"plan": "P1", "runde": "16", "wer": "brakk", "samen": "1", "anteil": "1.0"}
var bot: BotApi
var held: HeldBot
var schritt := "warten"
var leben := 0
var hoechstens := 0
var frist := 90
var _aufwertungen := 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	OS.set_environment("TD_GRAFIK", "neu")
	Engine.max_physics_steps_per_frame = 10
	bot = BotApi.neue_partie(root, o["wer"], int(o["samen"]), "paulland")


func _process(_d: float) -> bool:
	var s: Node = bot.spiel
	match schritt:
		"warten":
			if bot.bereit():
				_baue()
				if schritt == "ende":
					return true
				s._tempo_faktor = 8.0
				Engine.time_scale = Werte.SPIELTEMPO * 8.0
				leben = s.leben
				if held != null:
					held.nach_kauf()
				schritt = "laufen"
		"laufen":   # der Held geht auf seinen Posten
			frist -= 1
			if frist <= 0:
				bot.welle_starten()
				schritt = "welle"
		"welle":
			if held != null:
				held.tick()
			hoechstens = maxi(hoechstens, s.gegner.size())
			if s.phase != 1 or s.leben <= 0 or s._kampf_tick * Werte.SIM_SCHRITT > 400.0 or s.endkampf:
				return _fertig()
	return false


func _baue() -> void:
	var s: Node = bot.spiel
	var d := Nachspiel.lade(o["plan"])
	for r: Dictionary in d["runden"]:   # schwächerer Bau: ein Teil der Aufwertungen fehlt
		r["aktionen"] = (r["aktionen"] as Array).filter(func(a: Dictionary) -> bool:
			a.erase("t")
			if a["a"] != "upgrade":
				return true
			_aufwertungen += float(o["anteil"])
			if _aufwertungen < 1.0:
				return false
			_aufwertungen -= 1.0
			return true)
	var plan := Nachspiel.new(d)
	plan.richte_ein(bot)
	for nr in range(1, int(o["runde"]) + 1):
		s.welle = nr
		s.budget = 100000
		plan.kaufe(bot)
	if o.has("elite"):
		s.herausforderung = "elitewellen"
		s.elitewellen.akte.assign([o["elite"], o["elite"]])
		s.elitewellen._akte_samen = -1
	if o.has("held"):
		held = HeldBot.new(bot, o["wer"], o["held"], 1, false)
		held.vor_kauf()
		var k: Kommandant = s.kommandant
		if k == null:
			print("MESSUNG: Held nicht gekauft")
			schritt = "ende"
			quit(1)
			return
		k.stufen.stufe = int(o.get("stufe", KURVE.get(int(o["runde"]), 1)))
		k.stufe_anwenden()
		held.vor_kauf()   # Karten der Stufe


func _fertig() -> bool:
	var s: Node = bot.spiel
	var e := {"plan": o["plan"], "runde": int(o["runde"]), "wer": o["wer"], "held": o.get("held", ""), "samen": int(o["samen"]), "anteil": float(o["anteil"]),
		"elite": o.get("elite", ""), "verlust": mini(leben, leben - maxi(0, s.leben)), "verloren": s.leben <= 0, "sek": roundi(s._kampf_tick * Werte.SIM_SCHRITT), "gegner_max": hoechstens}
	if held != null:
		var b := held.beitrag()
		var eigen := float(b["n"]) + float(b["q"]) + float(b["e"]) + float(b["r"]) + float(b["karte"])
		e.merge({"stufe": s.kommandant.stufen.stufe, "eigen": snappedf(100.0 * eigen / maxf(1.0, float(b["gesamt"])), 0.1), "ermoeglicht": snappedf(100.0 * float(b["ermoeglicht"]) / maxf(1.0, float(b["gesamt"])), 0.1),
			"schutz": b["schutz"], "gold": b["gold"], "wirkungen": b["wirkungen"], "gefallen": b["gefallen"], "nqerk": ["n", "q", "e", "r", "karte"].map(func(t: String) -> int: return roundi(100.0 * float(b[t]) / maxf(1.0, float(b["gesamt"]))))})
	var zeile := JSON.stringify(e)
	print(zeile)
	if o.has("aus"):
		var f := FileAccess.open(o["aus"], FileAccess.READ_WRITE if FileAccess.file_exists(o["aus"]) else FileAccess.WRITE)
		f.seek_end()
		f.store_line(zeile)
	var gut: bool = not o.has("hoechstens") or float(e.get("eigen", 0.0)) <= float(o["hoechstens"])
	if o.has("hoechstens"):
		print("TEST HELDANTEIL %s" % ("OK" if gut else "1 FEHLER"))
	quit(0 if gut else 1)
	return true
