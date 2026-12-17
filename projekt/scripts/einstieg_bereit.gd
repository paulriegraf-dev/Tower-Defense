class_name EinstiegBereit
## Ist der Einstieg in den Brakk-Modus fertig vorbereitet? Ladebild und Landung (brakk_landung.gd) warten darauf,
## damit der erste Schuss, Zauber oder Effekt nicht mitten im Spiel übersetzt oder geladen werden muss.
## Bereit heißt: kein Shader-Vorwärmen offen (ShaderHalter) und die Heldenbilder vorbereitet (VorwaermenHelden).
## Weitere Vorbereitungen melden sich mit `anmelden(prüfer)` an: ein Callable ohne Argumente, das 0..1 liefert.

const MAX_SEK := 10.0          # Sicherheit: so lange wartet der Einstieg höchstens, dann geht es trotzdem los

static var _ego: Node = null
static var _helden_gesamt := 0
static var _pruefer: Array[Callable] = []


## Die Ego-Sicht ist da (ego_modus.starten → brakk_landung.starten).
static func ego_da(e: Node) -> void:
	_ego = e
	_helden_gesamt = 0
	_pruefer = _pruefer.filter(func(c: Callable) -> bool: return c.is_valid())


## Läuft der Einstieg schon (Ego-Sicht da)? Vorher sagt `fortschritt()` noch nichts.
static func gestartet() -> bool:
	return _ego != null and is_instance_valid(_ego)


## Weitere Vorbereitung anmelden (z. B. Trockenlauf der Fähigkeiten): `pruefer.call()` liefert 0..1.
static func anmelden(pruefer: Callable) -> void:
	if not _pruefer.has(pruefer):
		_pruefer.append(pruefer)


## 0..1: wie weit ist alles vorbereitet?
static func fortschritt() -> float:
	var teile: Array[float] = [ShaderHalter.fortschritt() if ShaderHalter.laeuft() else 1.0, _helden()]
	for c: Callable in _pruefer:
		if c.is_valid():
			teile.append(clampf(float(c.call()), 0.0, 1.0))
	var summe := 0.0
	for t: float in teile:
		summe += t
	return summe / float(teile.size())


static func bereit() -> bool:
	return fortschritt() >= 0.999


## Heldenbilder: VorwaermenHelden arbeitet eine Liste ab (je Bild eine Aufgabe).
static func _helden() -> float:
	if _ego == null or not is_instance_valid(_ego):
		return 1.0
	var v := _ego.get_node_or_null("VorwaermenHelden")
	if v == null:
		return 1.0
	var offen: Variant = v.get("_aufgaben")
	if not (offen is Array):
		return 1.0
	var n := (offen as Array).size()
	_helden_gesamt = maxi(_helden_gesamt, n)
	return 1.0 if _helden_gesamt <= 0 else 1.0 - float(n) / float(_helden_gesamt)
