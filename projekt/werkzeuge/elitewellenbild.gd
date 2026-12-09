extends SceneTree
## 9.12. (Elitewellen, E-UI): Bilder der Bauphase mit Rundenleiste, wartender Elite bzw. Boss und Ansage;
## dazu die Bosse im Kampf (je ein Bild). Nur zum Anschauen, prüft nichts.
##   xvfb-run godot --path . --resolution 1280x720 -s werkzeuge/elitewellenbild.gd -- <Ausgabeordner> [Akt-Typen, z. B. hund,schild]

var spiel: Node
var aus := "user://"
var schritt := 0
var warte := 30
var typen: Array = ["hund"]
var i := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		aus = a[0]
	if a.size() > 1:
		typen = str(a[1]).split(",")
	BrakkTutorial.erzwingen = false
	Online.gesperrt = true
	Zufall.gewuenscht = 4711
	var main_skript: GDScript = load("res://scripts/main.gd")
	main_skript.set("ohne_spuren", true)
	main_skript.set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _bild(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(aus.path_join(name))
	print("BILD ", name)


func _process(_d: float) -> bool:
	if warte > 0:
		warte -= 1
		return false
	var ew: EliteWellen = spiel.elitewellen
	schritt += 1
	match schritt:
		1:
			spiel.herausforderung = "elitewellen"
			ew.akte = [str(typen[0]), "schild", "sani", "hund"]
			spiel._setze_runde(4)
		40:
			_bild("e_bau_akt_v2.png")
			spiel._setze_runde(6)
		80:
			_bild("e_bau_boss.png")
		81:
			ew.sandbox_typ = str(typen[i])
			ew.sandbox_form = 4
			spiel.starte_welle(true)
		200:
			if ew.boss != null:
				var b: Gegner = ew.boss
				b.position = spiel.karte.mitte(Vector2i(Werte.ZONE_SPALTEN + 3, int(Werte.ZEILEN / 2)))
				b.plane_neu()
		260:
			_bild("e_boss_%s.png" % str(typen[i]))
			for g in spiel.gegner.duplicate():
				spiel.gegner_entfernt(g)
			spiel._schlange = []
			spiel._wurf_schlange = []
			spiel._welle_geschafft()
			i += 1
			if i < typen.size():
				schritt = 80
			else:
				schritt = 1000
		1001:
			quit()
	return false
