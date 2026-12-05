class_name BrakkSicht
extends RefCounted
## H7a (1.12., Paul): Ruhe am Chokepoint in der Ego-Sicht (Brakk-Modus, classic und Befehl 24). hd_ansicht.gd fragt hier:
##  - welche Figur Brakk gerade anvisiert (nur über ihr und über Benannten/Bossen steht ein Lebensbalken),
##  - welche verdeckten Figuren einen Umriss bekommen (die BRAKK_UMRISSE_MAX nächsten; die übrigen nur einen Punkt).
## Das Ziel wird einmal je Bild bestimmt (wie das Holo-HUD: Strahl aus der Kamera, nächster Treffer).

static var _bild := -1
static var _ziel: Node = null


## Die Figur unter dem Fadenkreuz (in Befehl 24 die Einheit hinter dem Stellvertreter) oder null.
static func anvisiert(ego: Node) -> Node:
	var f := Engine.get_process_frames()
	if f == _bild:
		return _ziel if is_instance_valid(_ziel) else null
	_bild = f
	_ziel = null
	var e := ego as EgoModus
	if e == null or e.spiel == null or e.spiel.hd == null or e.spiel.hd.kamera == null:
		return null
	var von: Vector3 = e.spiel.hd.kamera.global_position
	var r: Vector3 = e._blick()
	var bis: float = e._strahl_bis(von, r, EgoModus.SCHUSS_WEITE)
	var naechst := INF
	for g: Variant in e.spiel.ego_gegner():
		if not is_instance_valid(g) or not g is Gegner or (g as Gegner).get("_tot") == true:
			continue
		# 5.12. (Paul, Absturz): Der Stellvertreter (TechnoZiel) kann eine schon freigegebene Einheit tragen –
		# erst prüfen, dann zuweisen („Trying to assign invalid previously freed instance“).
		var wer: Variant = g
		if g is Order24.TechnoZiel:
			wer = (g as Order24.TechnoZiel).get("einheit")
			if not is_instance_valid(wer):
				continue
		var t: float = e._treffer_weite(g as Gegner, von, r, bis, EgoModus.SCHUSS_WEITE, 0.5)
		if t > 0.0 and t < naechst:
			naechst = t
			_ziel = wer as Node
	return _ziel if is_instance_valid(_ziel) else null


## Lebensbalken in der Ego-Sicht: nur der Anvisierte und Benannte bzw. Bosse (tragen den Nemesis-Umriss).
static func balken_zeigen(ego: Node, traeger: Node) -> bool:
	return traeger.has_meta("nemesis_umriss") or traeger == anvisiert(ego)


## Aus den verdeckten Figuren des letzten Bilds ([Abstand, ID]) die nächsten BRAKK_UMRISSE_MAX als Menge.
static func naechste(verdeckt: Array) -> Dictionary:
	verdeckt.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var aus := {}
	for i in mini(Werte.BRAKK_UMRISSE_MAX, verdeckt.size()):
		aus[int(verdeckt[i][1])] = true
	return aus
