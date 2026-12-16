class_name HandyLeistung
extends RefCounted
## „HD-2D leicht“ am Handy/Tablet (Touch.ohne_maus()): feste Bildrate (Einstellung „Bildrate: 30 / 60“, nur am Handy),
## Boden- und Deckenbild der HD-Ansicht höchstens 30-mal je Sekunde neu (hd_ansicht._takt_an), Glühen und Tilt-Shift aus
## (wie bisher). Die 3D-Auflösung bleibt voll: viewport.scaling_3d_scale spart im Compatibility-Renderer keinen
## Grafikspeicher (gemessen +7 MB Texturen) und kostet in der Ego-Sicht eher Zeit. Am PC ändert sich nichts.

const BILDRATE := "handy_bildrate"


static func leicht() -> bool:
	return Touch.ohne_maus()


static func bildrate() -> int:
	return 60 if int(Profil.einstellung(BILDRATE, 30)) == 60 else 30


## Beim Start und nach dem Umschalten: am Handy die Bildrate deckeln.
static func anwenden() -> void:
	if leicht():
		Engine.max_fps = bildrate()


static func bildrate_wechseln() -> void:
	Profil.setze_einstellung(BILDRATE, 30 if bildrate() == 60 else 60)
	anwenden()
