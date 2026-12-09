extends SceneTree
## 9.12. (Paul): Anführer-Regeln im Normalmodus.
##   Sonde 7: nur Funkturm (Kreuzung) und Heilturm (Treppe), beide bis Stufe 3; ein T-Stück trägt keinen Turm,
##            die Turm-Wahl [4] zeigt nur Funk und Heil, waehle_turm lehnt andere ab.
##   Irrtürmer: höchstens 4 Fabriken, Fabrik-Stufen ohne Aufschlag, PliPlop 100 und je PliPlop das Doppelte.
##   Brakk: alle Türme wie bisher.
## Aufruf: godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/anfuehrerregeltest.gd

var fehler := 0
var schritt := "start"
var bot: BotApi
var s: Node
var k: Karte


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	OS.set_environment("TD_GRAFIK", "neu")
	Labor.sperren()


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _process(_delta: float) -> bool:
	match schritt:
		"start":
			var skript: GDScript = load("res://scripts/main.gd")
			skript.set("naechster_start", "sandbox")
			OS.set_environment("TD_KARTE_NAME", "paulland")
			Werte.setze_anfuehrer("sonde7")
			Werte.herausforderung = ""
			Zufall.gewuenscht = 4242
			var szene: Node = load("res://main.tscn").instantiate()
			root.add_child(szene)
			bot = BotApi.new(szene)
			schritt = "warte"
		"warte":
			if bot.bereit():
				s = bot.spiel
				k = s.karte
				s.ohne_spuren = true
				_alles()
				print("TEST ANFUEHRER-REGELN %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
				quit(0 if fehler == 0 else 1)
				return true
	return false


## Freies 5×5-Feld abseits des Gegnerwegs.
func _frei(ab_x: int) -> Vector2i:
	var weg := {}
	for z: Vector2i in k.pfad:
		weg[z] = true
	for x in range(maxi(Werte.ZONE_SPALTEN + 3, ab_x), Werte.SPALTEN - 3):
		for y in range(3, Werte.ZEILEN - 3):
			var gut := true
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var z := Vector2i(x + dx, y + dy)
					if weg.has(z) or k.inhalt(z) != Karte.FREI or k.checkpoints.has(z) or z == k.basis:
						gut = false
			if gut:
				return Vector2i(x, y)
	return Karte.KEINE


func _waelle(mitte: Vector2i, versatz: Array) -> void:
	for v: Vector2i in versatz:
		k.setze(mitte + v, Karte.WALL)


func _alles() -> void:
	s.budget = 100000
	# ---- Sonde 7
	Werte.setze_anfuehrer("sonde7")
	_pruefe(Werte.turm_max_stufe() == 3, "Sonde 7: Türme bis Stufe %d (soll 3)" % Werte.turm_max_stufe())
	_pruefe(Werte.turmart_erlaubt("funk") and Werte.turmart_erlaubt("heil") and not Werte.turmart_erlaubt("geschuetz") and not Werte.turmart_erlaubt("lanze") and not Werte.turmart_erlaubt("frost"), "Sonde 7: nur Funk und Heil erlaubt")
	var arten: Array = (load("res://scripts/ui/hud.gd") as GDScript).call("formen_liste").map(func(f: Array) -> String: return str(f[0]))
	_pruefe(arten == ["funk", "heil"], "Turm-Wahl [4] zeigt nur %s" % str(arten))
	var t := _frei(Werte.ZONE_SPALTEN + 3)
	_waelle(t, [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)])   # T-Stück = Geschütz
	_pruefe(k.turm_form(t) == "", "T-Stück trägt bei Sonde 7 keinen Turm (Form „%s“)" % k.turm_form(t))
	var kz := _frei(t.x + 6)
	_waelle(kz, [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)])   # Kreuzung = Funk
	_pruefe(k.turm_form(kz) == "funk", "Kreuzung = Funkturm (Form „%s“)" % k.turm_form(kz))
	var tr := _frei(kz.x + 6)
	_waelle(tr, [Vector2i(0, 0), Vector2i(-1, -1), Vector2i(1, 1)])   # Treppe = Heil
	_pruefe(k.turm_form(tr) == "heil", "Treppe = Heilturm (Form „%s“)" % k.turm_form(tr))
	s.phase = s.Phase.BAU
	_pruefe(s.bau_hindernis(kz, Karte.TURM) == "", "Funkturm baubar („%s“)" % s.bau_hindernis(kz, Karte.TURM))
	_pruefe(s.bau_hindernis(t, Karte.TURM) != "", "Geschütz nicht baubar („%s“)" % s.bau_hindernis(t, Karte.TURM))
	s.turm_wunsch = ""
	s.waehle_turm("geschuetz")
	_pruefe(s.turm_wunsch != "geschuetz", "waehle_turm(geschuetz) wird abgelehnt (Wunsch „%s“)" % s.turm_wunsch)
	s.waehle_turm("funk")
	_pruefe(s.turm_wunsch == "funk", "waehle_turm(funk) geht (Wunsch „%s“)" % s.turm_wunsch)
	s.turm_wunsch = ""
	s.werkzeug = Karte.FREI
	# ---- Brakk: unverändert
	Werte.setze_anfuehrer("brakk")
	_pruefe(k.turm_form(t) == "geschuetz", "Brakk: T-Stück = Geschütz (Form „%s“)" % k.turm_form(t))
	_pruefe((load("res://scripts/ui/hud.gd") as GDScript).call("formen_liste").size() >= 6, "Brakk: alle Turmformen in der Wahl (%d)" % (load("res://scripts/ui/hud.gd") as GDScript).call("formen_liste").size())
	# ---- Irrtürmer
	Werte.setze_anfuehrer("irrtuermer")
	_pruefe(int(Werte.af("max_fabriken")) == 4, "Irrtürmer: höchstens %d Fabriken (soll 4)" % int(Werte.af("max_fabriken")))
	_pruefe(is_equal_approx(float(Werte.af("preis_fabrik_stufe")), 1.0), "Irrtürmer: Fabrik-Stufen ×%.2f (soll 1,0)" % float(Werte.af("preis_fabrik_stufe")))
	Werte.setze_anfuehrer("brakk")
	var brakk_stufen: Array = Werte.kosten_stufen()
	Werte.setze_anfuehrer("irrtuermer")
	_pruefe(Werte.kosten_stufen() == brakk_stufen, "Irrtürmer: Fabrik-Stufen kosten wie bei Brakk %s" % str(Werte.kosten_stufen()))
	_pruefe(Werte.pliplop_preis(0) == 100 and Werte.pliplop_preis(1) == 200 and Werte.pliplop_preis(4) == 1600, "PliPlop 100 / 200 / … / 1600 (fünfter)")
	_pruefe(Werte.pliplop_preis(12) > 0, "PliPlop ohne Deckel (13.: %d)" % Werte.pliplop_preis(12))
