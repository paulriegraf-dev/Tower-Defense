class_name BrakkElitebild
extends RefCounted
## Block H2 (1.12., Paul): Elite-Aussehen der Myriaden im Brakk-Modus classic – ein eigenes Blatt `<blatt>_elite.png`
## neben dem normalen, gleicher Aufbau (Zelle, Zeilen, Bilder je Zeile): kupferne Panzerplatten und ein roter
## Leuchtkern. Der Glutring am Fuß bleibt per Code (gegner.gd), das Krönchen und die Tönung entfallen.
## Fehlt das Blatt (oder läuft die klassische Grafik), bleibt das alte Aussehen.


## Tauscht das Blatt der Figur gegen die Elite-Fassung. true = Elite-Blatt gesetzt.
static func anziehen(f: Figur) -> bool:
	if f == null or f.texture == null:
		return false
	var pfad := f.texture.resource_path
	if not pfad.ends_with(".png"):
		return false
	var elite := pfad.get_basename() + "_elite.png"
	if not ResourceLoader.exists(elite):
		return false
	var tex := load(elite) as Texture2D
	if tex == null or tex.get_size() != f.texture.get_size():
		return false   # anderer Aufbau: lieber das alte Aussehen
	f.texture = tex
	f._normal["tex"] = tex
	return true
