extends RefCounted
## Station B3: Startmenü – Titelbild, Hauptseite mit Symbolknöpfen, jede Unterseite mit jeder Zeile (Infofeld),
## Anführerwahl, Sperr- und Infotafeln, Code-Tafel.

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")

const SEITEN := ["spielen", "sandbox", "herausforderung", "szenarien", "brakk", "rogue", "phantom", "profil", "avatar",
	"einstellungen", "grafik"]


func ablauf(tour: Tour) -> void:
	tour.ignoriere("^Version ")
	# Titelbild mit festem Tipp
	Startmenue._titel_gesehen = false
	var t := Startmenue.new()
	t._titel_tipp_start = 0
	tour.root.add_child(t)
	await tour.warte(2.5)
	await tour.aufnehmen("titel")
	t.queue_free()
	await tour.warte(0.2)
	Startmenue._titel_gesehen = true
	var m := Startmenue.new()
	tour.root.add_child(m)
	await tour.warte(2.0)
	await _zeilen(tour, m, "haupt")
	for i in Startmenue.KNOEPFE.size():
		m._knopf_wahl = i
		await tour.warte(0.4)
		await tour.aufnehmen("haupt_knopf_%d" % i)
	m._knopf_wahl = -1
	for seite: String in SEITEN:
		m._zeige(seite)
		await tour.warte(1.2)
		await _zeilen(tour, m, seite)
	# Profil: Ansicht Brakk-Modus
	m._zeige("profil")
	m._profil_brakk = true
	m._baue()
	await tour.warte(0.8)
	await tour.aufnehmen("profil_brakk")
	# erster Start: Name eingeben
	m._erststart = true
	m._zeige("profil")
	await tour.warte(0.8)
	await _zeilen(tour, m, "profil_erststart")
	m._erststart = false
	# Anführerwahl
	m._zeige_anfuehrer("haupt", func() -> void: pass, false)
	await tour.warte(1.5)
	await tour.aufnehmen("anfuehrer")
	m._zeige_anfuehrer("haupt", func() -> void: pass, true)
	await tour.warte(1.5)
	await tour.aufnehmen("anfuehrer_brakk")
	# Tafeln
	m._zeige("haupt")
	await tour.warte(0.8)
	for art: String in ["brakk", "phantom", "steuerung"]:
		m._tafel_auf(art)
		await tour.warte(0.8)
		await tour.aufnehmen("tafel_" + art)
		m._tafel_zu()
		await tour.warte(0.5)
	m._code_tafel = true
	await tour.warte(0.5)
	await tour.aufnehmen("code_tafel")
	m._code_tafel = false


## Nimmt die Seite einmal je Zeile auf (das Infofeld zeigt die Unterzeile der gewählten Zeile).
func _zeilen(tour: Tour, m: Startmenue, name: String) -> void:
	for i in m._eintraege.size():
		m._wahl = i
		await tour.warte(0.15)
		await tour.aufnehmen("%s_%d" % [name, i])
