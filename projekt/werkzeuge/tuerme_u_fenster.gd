extends SceneTree
## Bilder zu den Formtürmen im Normalmodus: Ausbaubaum und Übersicht (Sandbox, Irrtürmer), 1920×1080.
## Aufruf mit Fenster (TD_OFFLINE=1): godot --path . -s werkzeuge/tuerme_u_fenster.gd -- <Ordner> menue

var spiel: Node
var k: Karte
var ordner := "user://"
var n := 0
var platz := Karte.KEINE
## Ausbaubaum: [Art, Stufe, Wahl 2, Fähigkeit, Verwandlung]
const MENUES := [["geschuetz", 1, "", "", ""], ["lanze", 2, "dicht", "", ""], ["frost", 3, "nachfrost", "laehmung", ""], ["funk", 2, "", "", ""], ["heil", 4, "puls", "instand", "wiederaufbereiter"],
	["truppen", 3, "", "koloss", ""]]   # Truppenturm mit Nebenpfad Sturmtrupp: Zeile „verstärkt: …“


func _initialize() -> void:
	ordner = OS.get_cmdline_user_args()[0]
	OS.set_environment("TD_KARTE_NAME", "paulland")
	Zufall.gewuenscht = 4242
	Werte.setze_anfuehrer("irrtuermer")
	load("res://scripts/main.gd").set("naechster_start", "sandbox")
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	spiel.protokoll_an = false


func _bild(name: String) -> void:
	root.get_texture().get_image().save_png(ordner.path_join(name + ".png"))
	print("BILD ", name)


func _turm(z: Vector2i, w: Array) -> void:
	if k.inhalt(z) == Karte.FREI:
		k.setze(z, Karte.WALL)
	k.ausbau[z] = Karte.TURM
	k.turm_art[z] = w[0]
	k.turm_stufe[z] = w[1]
	for paar: Array in [[k.turm_wahl2, w[2]], [k.turm_faehigkeit, w[3]], [k.turm_stufe4, w[4]]]:
		(paar[0] as Dictionary).erase(z)
		if paar[1] != "":
			paar[0][z] = paar[1]


func _process(_dt: float) -> bool:
	n += 1
	if n == 20:
		k = spiel.karte
		spiel._setze_anfuehrer("irrtuermer")
		spiel.budget = 5000
		for y in range(6, Werte.ZEILEN - 5):
			for x in range(Werte.ZONE_SPALTEN + 8, Werte.SPALTEN - 8):
				if platz == Karte.KEINE and k.ist_frei(Vector2i(x, y)) and not k.pfad.has(Vector2i(x, y)):
					platz = Vector2i(x, y)
	if n > 20 and spiel._hud._pause.visible:
		spiel._hud.pause_aus()
	var i := (n - 40) / 25
	if n >= 40 and i < MENUES.size():
		if (n - 40) % 25 == 0:
			_turm(platz, MENUES[i])
			if MENUES[i][0] == "truppen":
				k.pp_neben[platz] = {"pfad": "sturm", "stufe": 1}
			spiel._oeffne_fabrikmenue(platz)
		elif (n - 40) % 25 == 22:
			_bild("menue_%d_%s" % [i + 1, MENUES[i][0]])
			spiel._schliesse_fabrikmenue()
	return n > 40 + 25 * MENUES.size()
