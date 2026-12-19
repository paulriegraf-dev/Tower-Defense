extends SceneTree
## 8.12. (Paul): Sandbox – Anführer wechseln (Sandbox-Leiste „Anführer“) headless prüfen.
##
##   godot --headless --path . -s werkzeuge/sandbox_anfuehrertest.gd
##
## Prüft: Wechsel setzt Werte.anfuehrer, die Figur auf dem Feld wird durch die Figur des neuen Anführers ersetzt (gleiche
## Zelle), Paul hat keine Figur (Feld frei), zurück zu Brakk ohne Figur. Am Ende „TEST SANDBOX-ANFUEHRER OK“.

var spiel: Node
var warte := 20
var fehler: Array[String] = []


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	Werte.setze_anfuehrer("brakk")
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _process(_dt: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	pruefe(spiel.sandbox, "Sandbox läuft")
	var z: Vector2i = spiel.karte.basis + Vector2i(-3, 0)
	spiel._setze_kommandant(z)
	var alt: Kommandant = spiel.kommandant
	spiel.sandbox_anfuehrer("sonde7")
	pruefe(Werte.anfuehrer == "sonde7", "Werte.anfuehrer = sonde7")
	pruefe(spiel.kommandant != null and spiel.kommandant != alt, "neue Figur steht")
	pruefe(spiel.kommandant != null and spiel.karte.zelle_bei(spiel.kommandant.position) == z, "auf derselben Zelle")
	pruefe(spiel.kommandant != null and spiel.kommandant.kit != null, "Figur Sonde 7 hat ihr Kit")
	pruefe(str((spiel._hud.kacheln[Karte.STELLUNG] as Control).get("name_text")) == "MG-Nest", "Bauleiste: Stellung heißt MG-Nest")
	spiel.sandbox_anfuehrer("irrtuermer")
	pruefe(Werte.anfuehrer == "irrtuermer" and spiel.kommandant != null, "Irrtürmer mit Figur")
	# 8.12. (Paul): PliPlop und Truppenturm stehen nicht mehr extra in der Leiste, sondern in der [4]-Tafel
	pruefe(spiel._hud.wunsch_kacheln.is_empty() and spiel._hud.formen_liste().map(func(f: Array) -> String: return str(f[0])).has("pliplop"), "PliPlop in der [4]-Tafel, nicht extra in der Leiste")
	spiel.sandbox_anfuehrer("paul")
	pruefe(Werte.anfuehrer == "paul" and spiel.kommandant != null and spiel.kommandant.kit is FigurPaul, "Paul: Figur Paul (8.12.)")
	spiel.sandbox_anfuehrer("brakk")
	pruefe(Werte.anfuehrer == "brakk" and spiel.kommandant != null and spiel.kommandant.kit is FigurBrakk and spiel.paul == null, "Brakk: Figur Brakk, kein Paul-Teil")
	print("TEST SANDBOX-ANFUEHRER " + ("OK" if fehler.is_empty() else "FEHLER: " + ", ".join(fehler)))
	quit(0 if fehler.is_empty() else 1)
	return true
