extends SceneTree
## Welle ohne Fabrik: statt einer Sperre eine einmalige Rückfrage (main.starte_welle).
##
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/ohnefabriktest.gd
##
##   1. Runde 1 ohne Fabrik: Start-Knopf frei; der erste Druck fragt nach, der zweite startet
##   2. Die Frist läuft ab: es wird neu gefragt
##   3. Eine Fabrik steht: die Rückfrage verfällt; mit Fabrik startet der erste Druck
##   4. `erzwingen` und der Bot starten ohne Rückfrage
##   5. Tutorial: die Welle bleibt gesperrt, auch beim zweiten Druck
## Am Ende „TEST OHNE FABRIK OK“ oder die Fehler. Schreibt ins Profil (user://) – eigenen Benutzerordner nehmen.

const FRAGE := "Noch keine Fabrik gebaut – noch einmal drücken, um trotzdem zu starten."

var spiel: Node
var warte := 20
var schritt := 0
var fehler: Array[String] = []


func _initialize() -> void:
	_neues_spiel("normal")


func _neues_spiel(start: String) -> void:
	if spiel != null:
		root.remove_child(spiel)
		spiel.queue_free()
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("ohne_spuren", true)
	main_skript.set("naechster_start", start)
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	warte = 20


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _ende() -> void:
	print("TEST OHNE FABRIK OK" if fehler.is_empty() else "TEST OHNE FABRIK FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)


## Wie der Start-Knopf im HUD: löst dessen Signal aus.
func _druecke_start() -> void:
	spiel._hud.start.pressed.emit()


func _frei() -> Vector2i:
	for x in range(Werte.ZONE_SPALTEN + 5, Werte.SPALTEN - 2):
		for y in range(1, Werte.ZEILEN - 1):
			var z := Vector2i(x, y)
			if spiel.bau_hindernis(z, Karte.FABRIK) == "" and not spiel.karte.checkpoints.has(z):
				return z
	return Karte.KEINE


func _process(_delta: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	match schritt:
		0:
			pruefe(spiel.welle == 1 and spiel.phase == 0 and spiel.fabriken.is_empty() and not spiel.brakk_modus, "Runde 1, keine Fabrik")
			pruefe(not spiel._hud.start.disabled, "Start-Knopf nicht ausgegraut")
			_druecke_start()
			pruefe(spiel.phase == 0, "erster Druck startet nicht")
			pruefe(spiel._meldung == spiel.tr(FRAGE) and is_equal_approx(spiel._meldung_zeit, 4.0), "Rückfrage 4 s: „%s“" % spiel._meldung)
			warte = 30
		1:
			pruefe(spiel._leerstart_frist > 0.0 and spiel._leerstart_frist < 4.0, "Frist läuft (Rest %.1f s)" % spiel._leerstart_frist)
			spiel._leerstart_frist = 0.05   # kurz vor Ablauf
			warte = 10
		2:
			_druecke_start()
			pruefe(spiel.phase == 0 and spiel._leerstart_frist > 3.0, "nach Ablauf der Frist wird neu gefragt")
			warte = 2
		3:
			pruefe(spiel.baue(_frei(), Karte.FABRIK, true), "Fabrik gebaut")
			warte = 2
		4:
			pruefe(spiel._leerstart_frist == 0.0, "mit Fabrik verfällt die Rückfrage")
			_druecke_start()
			pruefe(spiel.phase == 1, "mit Fabrik startet der erste Druck")
			_neues_spiel("normal")
		5:
			_druecke_start()
			pruefe(spiel.phase == 0, "neue Partie: erster Druck fragt nach")
			warte = 30
		6:
			_druecke_start()
			pruefe(spiel.phase == 1 and spiel.fabriken.is_empty(), "zweiter Druck startet ohne Fabrik")
			pruefe(spiel._leerstart_frist == 0.0, "nach dem Start ist die Rückfrage zurückgesetzt")
			_neues_spiel("normal")
		7:
			spiel.starte_welle(true)
			pruefe(spiel.phase == 1, "erzwingen startet sofort")
			_neues_spiel("normal")
		8:
			var r := BotApi.new(spiel).welle_starten()
			pruefe(r["ok"], "Bot startet sofort %s" % r["grund"])
			_neues_spiel("tutorial")
		9:
			pruefe(spiel.tutorial != null and spiel.tutorial.sperrt_welle() and spiel.fabriken.is_empty(), "Tutorial sperrt die Welle")
			spiel.starte_welle()
			spiel.starte_welle()
			pruefe(spiel.phase == 0 and spiel._leerstart_frist == 0.0, "Tutorial: auch der zweite Druck startet nicht")
			_ende()
	schritt += 1
	return false
