extends RefCounted
## Station B2: Formationen [H] – alle neun Pläne mit Namen, Stark/Anfällig und Kennzahlen (Skizze, ohne HD-Vorschau).

const Tour := preload("res://werkzeuge/sprache/sprachtour.gd")


func ablauf(tour: Tour) -> void:
	var hd := Werte.grafik_hd
	Werte.grafik_hd = false   # Skizze statt der zweiten HD-Ansicht (headless zu schwer)
	var n := Nachschlag.new()
	tour.root.add_child(n)
	n.umschalten()
	await tour.warte(0.3)
	for i in n._namen.size():
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = n._reiter_recht(i).get_center()
		for druck: bool in [true, false]:   # Tafeln handeln beim Loslassen
			e.pressed = druck
			n._gui_input(e)
		await tour.aufnehmen("plan_%d" % i)
	n.queue_free()
	Werte.grafik_hd = hd
