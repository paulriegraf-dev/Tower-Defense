extends SceneTree
## Esc und Pausenmenü (Block G2):
##   godot --headless --path . --fixed-fps 60 -s werkzeuge/esc_pausetest.gd
## Prüft im Normalspiel und im Brakk-Modus (Ego): Esc schließt zuerst das Oberste (Werkzeug, [I], Lichtterminal),
## sonst öffnet es das Pausenmenü; im Menü eine Ebene zurück (Einstellungen → Hauptseite → zu); [P] öffnet und schließt;
## „Vollbild“ auf der Hauptseite schaltet um, ohne das Menü zu schließen; „Klicken zum Weiterspielen“ lässt per Klick
## weiterlaufen. Browser-Wege (Vollbild-/Mausfang-Verlust) gehen nur im Web und stehen im Bericht block-g2.md.

var fehler := 0
var schritt := 0
var warte := 0
var bilder := 0
var spiel: Node
var modus := "normal"


func _initialize() -> void:
	OS.set_environment("TD_GRAFIK", "neu")
	Labor.sperren()
	_starte("normal")


func _starte(start: String) -> void:
	if spiel != null:
		spiel.queue_free()
	paused = false
	modus = start
	Werte.setze_anfuehrer("brakk")
	Profil.setze_einstellung("perspektive_brakk", "ego")
	var skript: GDScript = load("res://scripts/main.gd")
	skript.set("naechster_start", start)
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false
	schritt = 0
	warte = 10


func _pruefe(ok: bool, text: String) -> void:
	print(("OK   " if ok else "FEHL ") + "[%s] %s" % [modus, text])
	if not ok:
		fehler += 1


func _ende() -> bool:
	print("TEST ESC_PAUSE %s (%d Fehler)" % ["OK" if fehler == 0 else "FEHLGESCHLAGEN", fehler])
	quit(0 if fehler == 0 else 1)
	return true


func _taste(kc: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = kc
	e.physical_keycode = kc
	e.pressed = true
	root.push_input(e)
	var los := e.duplicate() as InputEventKey
	los.pressed = false
	root.push_input(los)


func _hud() -> Node:
	return spiel._hud


func _vollbild_knopf() -> BaseButton:
	for k: BaseButton in _hud()._pause_knoepfe:
		if is_instance_valid(k) and str(k.get("beschriftung")).begins_with("Vollbild"):
			return k
	return null


## Ebenen im Pausenmenü: Hauptseite → Einstellungen → Esc → Hauptseite → Esc → zu; [P] auf und zu; Vollbild-Zeile.
func _pause_ebenen() -> void:
	var h := _hud()
	_taste(KEY_ESCAPE)
	_pruefe(h.pausiert() and paused, "Esc ohne Offenes öffnet das Pausenmenü, Spiel steht")
	var k: BaseButton = _vollbild_knopf()
	_pruefe(k != null, "Hauptseite hat „Vollbild: an/aus“")
	if k != null:
		var vorher: bool = Werte.vollbild
		k.pressed.emit()
		_pruefe(Werte.vollbild != vorher and h.pausiert(), "Vollbild schaltet um, Menü bleibt offen")
		Werte.setze_vollbild(vorher)
	h._einstellungsseite()
	_taste(KEY_ESCAPE)
	_pruefe(h.pausiert() and not h._einstellungen, "Esc in den Einstellungen: zurück zur Hauptseite")
	_taste(KEY_ESCAPE)
	_pruefe(not h.pausiert() and not paused, "Esc auf der Hauptseite schließt, Spiel läuft")
	_pruefe(not h.wiedereinstieg_offen(), "am PC kein „Klicken zum Weiterspielen“")
	_taste(KEY_P)
	_pruefe(h.pausiert(), "[P] öffnet das Pausenmenü (auch am PC)")
	_taste(KEY_P)
	_pruefe(not h.pausiert() and not paused, "[P] schließt es wieder")


func _process(_delta: float) -> bool:
	bilder += 1
	if bilder > 6000:
		_pruefe(false, "Zeitüberschreitung in Schritt %d" % schritt)
		return _ende()
	if warte > 0:
		warte -= 1
		return false
	if modus == "normal":
		return _normal()
	return _brakk()


func _normal() -> bool:
	match schritt:
		0:
			if _hud() == null or _hud().get("_pause") == null:
				return false
			schritt = 1
		1:
			spiel.waehle(Karte.FABRIK)
			_taste(KEY_ESCAPE)
			_pruefe(spiel.werkzeug == Karte.FREI and not _hud().pausiert(), "Esc legt erst das Werkzeug weg")
			_taste(KEY_I)
			_pruefe(spiel._lexikon.visible, "[I] öffnet die Übersicht")
			_taste(KEY_ESCAPE)
			_pruefe(not spiel._lexikon.visible and not _hud().pausiert(), "Esc schließt erst die Übersicht")
			_pause_ebenen()
			# „Klicken zum Weiterspielen“: Klick lässt weiterlaufen und geht nicht ans Spiel
			_hud().wiedereinstieg_zeigen()
			_pruefe(_hud().wiedereinstieg_offen() and paused, "Hinweis hält das Spiel an")
			var klick := InputEventMouseButton.new()
			klick.button_index = MOUSE_BUTTON_LEFT
			klick.pressed = true
			for druck: bool in [true, false]:   # Tafeln handeln beim Loslassen
				klick.pressed = druck
				_hud()._wiedereinstieg_klick(klick)
			_pruefe(not _hud().wiedereinstieg_offen() and not paused, "Klick auf den Hinweis: Spiel läuft weiter")
			_starte("brakk")
	return false


func _brakk() -> bool:
	match schritt:
		0:
			if spiel.ego == null or spiel.ego.landet() or _hud() == null:
				return false
			warte = 30
			schritt = 1
		1:
			var ego: Node = spiel.ego
			_pause_ebenen()
			ego.ringwerk._terminal_auf()
			_pruefe(ego._terminal != null and ego._terminal.visible, "Lichtterminal offen")
			_taste(KEY_ESCAPE)
			_pruefe(not ego._terminal.visible and not _hud().pausiert(), "Esc schließt das Lichtterminal, nicht das Spiel")
			_taste(KEY_ESCAPE)
			_pruefe(_hud().pausiert(), "danach öffnet Esc das Pausenmenü")
			_taste(KEY_ESCAPE)
			_pruefe(not _hud().pausiert() and not paused, "Esc schließt es wieder")
			return _ende()
	return false
