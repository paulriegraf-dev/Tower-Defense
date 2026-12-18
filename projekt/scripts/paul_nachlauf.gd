class_name PaulNachlauf
extends RefCounted
## Pauls Aufträge nach dem Kampf in Ruhe zeigen, als eine Warteschlange (gebucht ist alles schon in Auftraege.pruefe):
## Abrechnungskarte → Pause → Stempel nacheinander, je mit Münzflug → Pause → Beförderung → Gabelung → Koffer.
## Klick oder Leertaste überspringt die laufende Stufe; eine Welle startet dabei nicht (PaulTafel._input).
## Die Reihe zeigt nur: Ein Spielstand mitten darin verliert und verdoppelt nichts (Lohn, Marken und Stufe sind gebucht,
## Beförderung und Koffer warten nach dem Laden hinter [K], Zeile in der Auftragsliste).

## Zeiten in Tafelzeit (Werte.SPIELTEMPO): 0,7 = eine echte Sekunde.
const KARTE_SEK := 0.9          # so lange steht die Abrechnungskarte allein (ihre Summe ist dann gerade hochgezählt)
const PAUSE_VOR := 0.15         # danach bis zum ersten Stempel (die Karte blendet aus)
const STEMPEL_TEMPO := 2.2      # so viel schneller als ein einzelner Stempel (PaulTafel.STEMPEL_SEK)
const STEMPEL_ABSTAND := 1.3    # zwischen zwei Stempeln bei Tempo 1: der nächste kommt, wenn der vorige wegfliegt
const STEMPEL_TEIL_MAX := 2.4   # alle Stempel zusammen höchstens; ab vier Aufträgen laufen sie noch schneller
const PAUSE_NACH := 0.05        # nach dem letzten Stempel bis zur Beförderung bzw. zum Koffer

const GLOCKE_AB := 4            # ab so vielen erledigten Aufträgen klingt eine Glocke mit, am Stempel steht „×4“ …
const ABSCHLUSS_AB := 6         # … und ab hier schließt ein kleiner Klang die Reihe ab

var tafel: PaulTafel
var stufe := ""                 # "", "karte", "vor", "stempel", "nach"
var _t := 0.0
var _reihe: Array = []          # [Stempel-Argumente (leer = nur Geld), Geld]
var _gezeigt := 0
var _serie := 0                 # erledigte Aufträge, die schon gezeigt sind
var _danach := ""               # was paul.bauphase() öffnen wollte: "perks", "gabel" oder "koffer" (der Rest schließt an, PaulTafel.zu)


func _init(t: PaulTafel) -> void:
	tafel = t


func laeuft() -> bool:
	return stufe != ""


## Rundenende: Auftraege.pruefe("ende") beginnt die Reihe, bevor es Stempel und Lohn verteilt.
func beginn() -> void:
	stufe = "karte"
	_t = 0.0
	_reihe.clear()
	_gezeigt = 0
	_serie = 0
	_danach = ""


## Tonhöhe des `nr`-ten erledigten Auftrags (ab 1): je Auftrag einen Halbton höher, höchstens eine Oktave.
static func halbton(nr: int) -> float:
	return pow(2.0, clampi(nr - 1, 0, 12) / 12.0)


## Klingt beim `nr`-ten Auftrag die Glocke mit? (Die Münzen werden dafür leiser, die Reihe soll nicht lauter werden.)
static func glocke(nr: int) -> bool:
	return nr >= GLOCKE_AB


func stempel(args: Array) -> void:
	_reihe.append([args, 0])


## Lohn eines Auftrags: fliegt mit seinem Stempel (Auftraege._zahle ruft erst erfuellt, dann das Geld).
func geld(betrag: int) -> void:
	if not _reihe.is_empty() and int(_reihe[-1][1]) == 0 and _gezeigt < _reihe.size():
		_reihe[-1][1] = betrag
	else:
		_reihe.append([[], betrag])


## paul.bauphase(): Beförderung und Koffer erst am Ende der Reihe.
func danach(art: String) -> void:
	_danach = art


## Tempo der Stempel: so schnell, dass alle zusammen in STEMPEL_TEIL_MAX passen (nie langsamer als STEMPEL_TEMPO).
func _tempo() -> float:
	var n := _stempel_zahl()
	return maxf(STEMPEL_TEMPO, (STEMPEL_ABSTAND * float(maxi(0, n - 1)) + PaulTafel.STEMPEL_SEK) / STEMPEL_TEIL_MAX)


func _abstand() -> float:
	return STEMPEL_ABSTAND / _tempo()


func _stempel_zahl() -> int:
	return _reihe.filter(func(r: Array) -> bool: return not (r[0] as Array).is_empty()).size()


func takt(delta: float) -> void:
	if stufe == "":
		return
	_t += delta
	match stufe:
		"karte":
			if _t >= KARTE_SEK:
				_nach_karte()
		"vor":
			if _t >= PAUSE_VOR:
				stufe = "stempel"
				_t = _abstand()   # der erste sofort
		"stempel":
			if _gezeigt < _reihe.size():
				if _t >= _abstand():
					_zeige(_gezeigt)
					_gezeigt += 1
					_t = 0.0
			elif not tafel.stempel_laufen():
				stufe = "nach"
				_t = 0.0
				if _serie >= ABSCHLUSS_AB:
					Ton.spiele(tafel.paul.spiel, "paul_serie_ende", 0.0, 0.0, "", 0.0, 1.0)
		"nach":
			if _t >= PAUSE_NACH:
				_ende()


func _nach_karte() -> void:
	tafel.abrechnung_weg()
	if _reihe.is_empty():
		_ende()
		return
	stufe = "vor"
	_t = 0.0


func _zeige(i: int) -> void:
	var args: Array = _reihe[i][0]
	if not args.is_empty():
		var erledigt := str(args[0]) == tafel.tr("ERLEDIGT")
		if erledigt:
			_serie += 1
		tafel.stempel_jetzt(args, _tempo(), _serie if erledigt else 0)
	if int(_reihe[i][1]) > 0:
		PaulGeldflug.zeige(tafel.paul.spiel, int(_reihe[i][1]), _serie)


## Klick oder Leertaste: die laufende Stufe überspringen.
func ueberspringen() -> void:
	match stufe:
		"karte":
			_nach_karte()
		"vor":
			stufe = "stempel"
			_t = _abstand()
		"stempel":
			var rest := 0
			for i in range(_gezeigt, _reihe.size()):
				rest += int(_reihe[i][1])
			_gezeigt = _reihe.size()
			tafel.stempel_leeren()
			if rest > 0:
				PaulGeldflug.zeige(tafel.paul.spiel, rest)
			stufe = "nach"
			_t = 0.0
		"nach":
			_ende()


func _ende() -> void:
	stufe = ""
	_reihe.clear()
	var art := _danach
	_danach = ""
	if art != "":
		tafel.moment(art, true)
