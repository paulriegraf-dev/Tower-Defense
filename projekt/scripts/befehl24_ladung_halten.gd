class_name BefehlLadungHalten
extends RefCounted
## Überläufer in Befehl 24 (`o24.ladung_halten`): [C] tippen wirft das Ringfeld (ego_modus), [C] halten vor einem
## Erdwall setzt eine Sprengladung (Order24.ladung_setzen, Regeln wie vor dem Zusammenschluss). Ohne Ladung oder
## ohne Wall vor Brakk geht [C] sofort ans Ringfeld; vor einem Wall fliegt es beim Loslassen. Touch geht über
## EgoModus._aktion und damit denselben Weg.

const SEK := 0.35          # so lange halten, dann Sprengladung statt Ringfeld
const FARBE := Color("ff9a3d")

var o24: Order24
var halten := -1.0         # Sekunden, die [C] vor einem Erdwall gehalten wird (-1 = nicht)


func _init(e: Order24) -> void:
	o24 = e


## Aus Order24.ego_taste. true = erledigt (sonst macht ego_modus das Ringfeld).
func taste(ego: EgoModus, gedrueckt: bool) -> bool:
	if gedrueckt:
		halten = -1.0
		if ego.ringwerk._feld_zielt or o24.ladungen <= 0 or wall(ego) == Karte.KEINE:
			return false
		halten = 0.0
		return true
	if halten < 0.0:
		return false
	halten = -1.0
	ego.ringwerk._wirf_feld()   # kurz getippt
	return true


## Der Erdwall vor Brakk, auf den eine Sprengladung käme (sonst Karte.KEINE).
func wall(ego: EgoModus) -> Vector2i:
	var v: Vector3 = ego._vorne()
	var z := o24.wall_fuer_ladung(ego._fuss2d(), ego.ziel_welt(), Vector2(v.x, v.z))
	return z if z != Karte.KEINE and o24.karte.inhalt(z) == Karte.WALL else Karte.KEINE


## Jeden Schritt (Order24._process): lange genug gehalten → Sprengladung setzen.
func weiter(echt: float) -> void:
	if halten < 0.0:
		return
	var ego: EgoModus = o24.spiel.ego
	if ego == null or not o24.geheim:
		halten = -1.0
		return
	halten += echt
	if halten < SEK:
		return
	halten = -1.0
	var grund := o24.ladung_setzen(wall(ego))
	if grund != "":
		o24.spiel.melde(grund, 2.0)


## Füllring am Fadenkreuz, solange gehalten wird.
func male(bild: Control, g: Vector2, Stil: GDScript) -> void:
	if halten < 0.0:
		return
	var mitte := g / 2.0
	bild.draw_arc(mitte, 26.0, 0.0, TAU, 40, Color(0.02, 0.02, 0.05, 0.6), 6.0, true)
	bild.draw_arc(mitte, 26.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(halten / SEK, 0.0, 1.0), 40, FARBE, 4.0, true)
	Stil.schreibe_mittig(bild, mitte + Vector2(0, 46), o24.tr("Sprengladung"), 14, FARBE)
