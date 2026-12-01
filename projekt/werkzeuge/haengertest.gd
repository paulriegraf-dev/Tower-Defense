extends SceneTree
## Gegner dürfen nicht endlos an einer Mauer hängen (sonst endet die Welle nie).
## Gestellter Fall: Der Gegner steht neben einer Mauer, sein nächster Wegpunkt liegt gerade dahinter (so, wie wenn ihn
## das Abstandhalten auf ein Nebenfeld geschoben hat). Er muss seinen Weg neu planen und weiterlaufen:
##   1) Battlesphäre auf ihrem normalen Weg
##   2) Sprenger auf seinem Sonderweg zum Zielwall
## Das Patt im Nahkampf an der Mauerkante ist hier nicht nachgestellt; es zeigt sich in der Labor-Partie
##   -s werkzeuge/labor.gd -- spiele <ausgabe.jsonl> 101602 1 brakk W2:K6 figur=0 reaktiv=1 modelle=S-alt
##
## Aufruf:
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/haengertest.gd

const SCHRITTE := 600

var bot: BotApi
var fehler := 0


func _initialize() -> void:
	OS.set_environment("TD_MODELL", "")
	Labor.sperren()


func _process(_delta: float) -> bool:
	if bot == null:
		bot = BotApi.neue_partie(root, "brakk", 4242)
		return false
	if not bot.bereit():
		return false
	_fall("sphaere", false)
	_fall("sprenger", true)
	print("TEST HAENGER %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHL", fehler])
	quit(1 if fehler > 0 else 0)
	return true


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + text)
	if not ok:
		fehler += 1


func _fall(typ: String, mit_sonderziel: bool) -> void:
	var s: Node = bot.spiel
	var k: Karte = s.karte
	var a := Vector2i(14, 5)
	var mauer := a + Vector2i(1, 0)
	var hinter := a + Vector2i(2, 0)
	var ziel_wall := a + Vector2i(4, 2)
	for z: Vector2i in [a, mauer, hinter, ziel_wall, a + Vector2i(0, 1), a + Vector2i(1, 1), a + Vector2i(2, 1)]:
		if not k.ist_frei(z):
			_pruefe(false, "%s: Feld %s ist auf dieser Karte nicht frei – Testaufbau anpassen" % [typ, z])
			return
	k.setze(mauer, Karte.WALL)
	k.setze(ziel_wall, Karte.WALL)
	var g := Gegner.new()
	s.figuren.add_child(g)
	g.start(s, k, typ, 1.0, a, 0)
	g.set_physics_process(false)   # der Test taktet ihn selbst
	s.gegner.append(g)
	var alte_phase: int = s.phase
	s.phase = 1   # Kampf, sonst bewegt sich niemand
	g._versatz = Vector2.ZERO
	g.position = k.mitte(a)
	var weg: Array[Vector2i] = [a + Vector2i(2, -1), hinter, hinter + Vector2i(1, 0)]
	if mit_sonderziel:
		g._sonderziel = ziel_wall
		g._sonderweg = weg
		g._sonder_index = 1
		g._sonder_plan_in = 99.0
	else:
		g._weg = weg
		g._index = 1
	var start := g.position
	for i in SCHRITTE:
		g._physics_process(0.0)
		if g._tot:
			break
	var gelaufen := g.position.distance_to(start)
	# bis an die Mauer sind es 32 Pixel – wer weiter ist, hat neu geplant
	_pruefe(gelaufen > float(Werte.ZELLE), "%s läuft weiter: nach %d Schritten %.0f px vom Start (Feld %s)" % [typ, SCHRITTE, gelaufen, k.zelle_bei(g.position)])
	s.gegner.erase(g)
	g.queue_free()
	k.entferne(mauer)
	k.entferne(ziel_wall)
	s.phase = alte_phase
