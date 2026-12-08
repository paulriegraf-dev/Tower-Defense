extends SceneTree
## 02.12. (Block D2): Klänge prüfen – jede Datei in assets/ton und jeder Name im Code, Ersatz und Warnung bei fehlender
## Datei, ein UI-Klang je Klick, Überfahren, gesperrte Knöpfe, Tipp-Klang.
##
##   godot --headless --path . -s werkzeuge/tontest.gd
##
## Wie etwas klingt, prüft das nicht. Am Ende „TEST TON OK“ oder die Fehler.

const ORDNER := "res://assets/ton/"
const AUFRUF := "Ton\\.(?:spiele|am_ort|halte)\\(|BrakkHandbild\\.klang\\(|(?<![\\w.])klang\\(|kit\\.klang\\("   # 7.12. (B2): + Ton.halte, EgoKit.klang; (B3) kit.klang im Cockpit


## Ersatz für main.gd: so viel, wie Ton.am_ort braucht.
class Welt extends Node:
	func zoom_anteil() -> float:
		return 1.0
	func welt_zu_bild(p: Vector2) -> Vector2:
		return p


const RUHT := ["gold_zaehlen",   # liegt bereit, spielt auf Pauls Wunsch nicht (2.12.: Abrechnung am Rundenende ist still)
	# 8.12.: Quellen der gekürzten Cockpit-Klänge (cockpit_*_kurz) und das entfallene Sondengewehr
	"cockpit_geschuetz_schuss", "cockpit_frost_disk", "cockpit_moerser_abschuss", "sonde_sondengewehr"]
## 7.12. (B2): liegen schon da, werden erst in B3 (Cockpit) bzw. F2 (PliPlop, Normalmodus) eingebunden
const SPAETER := ["irr_grosser_plop",
	"pliplop_rollen", "pliplop_schuss", "pliplop_stuetzen", "sonde_mp_salve", "sonde_heilpuls"]

var fehler: Array[String] = []
var schritt := 0
var knopf: Button


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func leeren() -> void:
	Ton._laeuft.clear()
	Ton._stimmen.clear()
	Ton._ui_bild = -10


func klang(art: String) -> int:
	return (Ton._laeuft.get(art, []) as Array).size()


func dateien() -> Array[String]:
	var aus: Array[String] = []
	for d in DirAccess.get_files_at(ORDNER):
		if d.ends_with(".import"):
			aus.append(d.trim_suffix(".import").get_basename())
	return aus


func _process(_delta: float) -> bool:
	schritt += 1
	match schritt:
		2:
			Werte.toene = 80
			_alle_dateien()
			_alle_aufrufe()
			_ersatz()
			_stimmen()
			_tippen()
			_tonhoehen()
			leeren()
			Ton.spiele(root, "ui-fenster-auf")
			Ton.klick(root)
		3:
			pruefe(klang("ui-fenster-auf") == 1 and klang("ui-klick") == 0, "Klick, der ein Fenster öffnet: nur „Fenster auf“ (%s)" % str(Ton._laeuft.keys()))
		6:
			leeren()
			Ton.klick(root)
		7:
			pruefe(klang("ui-klick") == 1, "Klick ohne eigene Wirkung: ui-klick")
		10:
			leeren()
			Ton.knoepfe(self)
			Ton.knoepfe(self)
			knopf = Button.new()
			root.add_child(knopf)
			knopf.pressed.emit()
		11:
			pruefe(klang("ui-klick") == 1, "neuer Knopf klickt von selbst – genau einmal")
		14:
			leeren()
			knopf.disabled = true
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = true
			knopf.gui_input.emit(e)
			Ton._hover_ms = -1000
			Ton._ui_ms = -1000
			Ton._hover_maus = Vector2(-100, -100)
			knopf.mouse_entered.emit()
			pruefe(klang("ui-gesperrt") == 1 and klang("ui-hover") == 0, "gesperrter Knopf: ui-gesperrt, kein Überfahr-Klang")
			knopf.disabled = false
			Ton._ui_ms = -1000
			knopf.mouse_entered.emit()
			pruefe(klang("ui-hover") == 1, "Überfahren: ui-hover")
			leeren()
			Ton._hover_maus = Vector2(-100, -100)
			knopf.mouse_entered.emit()
			pruefe(klang("ui-hover") == 0, "Überfahren: höchstens einer je 0,08 s")
			Ton._hover_ms = -1000
			Ton._hover_maus = root.get_mouse_position()
			knopf.mouse_entered.emit()
			pruefe(klang("ui-hover") == 0, "Knopf taucht unter der ruhenden Maus auf: still")
		16:
			print("TEST TON OK" if fehler.is_empty() else "TEST TON: %d Fehler\n  %s" % [fehler.size(), "\n  ".join(fehler)])
			quit(0 if fehler.is_empty() else 1)
	return false


func _alle_dateien() -> void:
	var namen := dateien()
	var ohne_pegel: Array[String] = []
	var stumm: Array[String] = []
	for n in namen:
		leeren()
		Ton.spiele(root, n)
		if klang(n) != 1:
			stumm.append(n)
		if not Ton.PEGEL.has(n):
			ohne_pegel.append(n)
	pruefe(namen.size() >= 73 and stumm.is_empty(), "%d Dateien in assets/ton spielen (stumm: %s)" % [namen.size(), str(stumm)])
	pruefe(ohne_pegel.is_empty(), "jede hat einen PEGEL (ohne: %s)" % str(ohne_pegel))
	pruefe(Ton.PEGEL.keys().all(func(n: String) -> bool: return n in namen), "jeder PEGEL hat eine Datei")
	pruefe(Ton._fehlt.is_empty(), "dabei keine Warnung")


## Jeder Name in einem Klang-Aufruf hat eine Datei. Vergleiche (== "…") und Schlüssel ("…":) zählen nicht als Namen.
func _alle_aufrufe() -> void:
	var namen := dateien()
	var benutzt := {}
	var offen: Array[String] = []
	var aufrufe := 0
	var re := RegEx.create_from_string(AUFRUF)
	var wort := RegEx.create_from_string("\"([^\"]*)\"")
	var kein_name := RegEx.create_from_string("[=!]= \"[^\"]*\"|\"[^\"]*\":|has\\(\"[^\"]*\"\\)|get\\(\"[^\"]*\"(?:, \"[^\"]*\")?|begins_with\\(\"[^\"]*\"\\)|\"[^\"]*\" in |\\[\"\\w+\"\\]")
	for o in ["res://scripts/", "res://scripts/ui/"]:
		for d in DirAccess.get_files_at(o):
			if not d.ends_with(".gd") or d == "ton.gd":
				continue
			var nr := 0
			for zeile in FileAccess.get_file_as_string(o + d).split("\n"):
				nr += 1
				var t := re.search(zeile)
				if t == null or "func " in zeile:
					continue
				aufrufe += 1
				var rest := kein_name.sub(zeile.substr(t.get_start()).get_slice("   #", 0), "", true)
				for w in wort.search_all(rest):
					benutzt[w.get_string(1)] = true
					if not w.get_string(1) in namen:
						offen.append("%s:%d „%s“" % [d, nr, w.get_string(1)])
	for n: String in [Erfolge.TON, Order24.ELITE_TON, Befehl24Objekte.beam_klang(), "ui-klick", "ui-hover", "ui-tipp-a", "ui-tipp-b"]:
		benutzt[n] = true
		if not n in namen:
			offen.append("Konstante „%s“" % n)
	pruefe(aufrufe > 200 and offen.is_empty(), "%d Aufrufe, jeder Name hat eine Datei (ohne: %s)" % [aufrufe, str(offen)])
	for n: String in ["scharfschuetze", "plasmawerfer", "technogunner", "pilot", ""]:
		benutzt[Ton.fuer_truppe({"blatt": n})] = true
	var unbenutzt := namen.filter(func(n: String) -> bool: return not benutzt.has(n) and not n in RUHT and not n in SPAETER)
	pruefe(unbenutzt.is_empty(), "jede Datei wird benutzt (nicht: %s)" % str(unbenutzt))


func _ersatz() -> void:
	leeren()
	Ton._fehlt.clear()
	for i in 3:
		Ton.spiele(root, "gibt-es-nicht", 0.0, 0.0, "hit-boom")
	pruefe(klang("hit-boom") == 1 and klang("gibt-es-nicht") == 0, "fehlende Datei: der Ersatz klingt")
	pruefe(Ton._fehlt.size() == 1, "fehlende Datei: eine Warnung je Name")
	leeren()
	Ton.spiele(root, "gibt-es-nicht")
	Ton.spiele(root, "gibt-es-nicht", 0.0, 0.0, "auch-nicht")
	pruefe(Ton._laeuft.is_empty() and Ton._fehlt.size() == 2, "fehlt auch der Ersatz: still, je Name eine Warnung")
	leeren()
	var welt := Welt.new()
	root.add_child(welt)
	Ton.am_ort(welt, "batterie", Vector2(50, 50), "tc-arc")
	Ton.am_ort(welt, "gibt-es-nicht", Vector2(50, 50), "tc-heavy")
	Ton.am_ort(welt, "frost", Vector2(-500, 50))
	pruefe(klang("batterie") == 1 and klang("tc-arc") == 0 and klang("tc-heavy") == 1 and klang("frost") == 0, "am_ort: mit Datei, mit Ersatz, außerhalb des Bilds still")
	welt.queue_free()
	leeren()
	BrakkHandbild.klang(root, "gibt-es-nicht", "tc-arc", -4.0)
	BrakkHandbild.klang(root, "klinge", "tc-arc", -4.0)
	pruefe(klang("tc-arc") == 1 and klang("klinge") == 1, "BrakkHandbild.klang: eigener Klang, sonst Ersatz")
	Ton._fehlt.clear()


func _stimmen() -> void:
	leeren()
	for i in Ton.STIMMEN:
		Ton._stimmen.append(Time.get_ticks_msec() / 1000.0 + 5.0)
	Ton.spiele(root, "frost")
	Ton.spiele(root, "wellenstart")
	pruefe(klang("frost") == 0 and klang("wellenstart") == 1, "alle Stimmen belegt: nur Klänge aus IMMER")
	leeren()
	for i in 4:
		Ton.spiele(root, "frost")
	pruefe(klang("frost") == 1, "gleicher Klang: 0,09 s Abstand")


func _tippen() -> void:
	var text := "Ab c. De"
	leeren()
	Ton.tippe(root, text, 0, 1)
	var sp: AudioStreamPlayer = Ton._tipp
	pruefe(sp != null and sp.stream == Ton._strom("ui-tipp-a") and is_equal_approx(sp.pitch_scale, 1.15), "Tippen: 1. Zeichen ui-tipp-a, Sonde 7 in 1,15")
	var nr := Ton._tipp_nr
	Ton.tippe(root, text, 2, 3)
	pruefe(Ton._tipp_nr == nr, "Tippen: Leerzeichen still")
	Ton.tippe(root, text, 1, 2)
	Ton.tippe(root, text, 3, 4)
	pruefe(sp.stream == Ton._strom("ui-tipp-b"), "Tippen: 3. Zeichen ui-tipp-b im Wechsel")
	Ton.tippe(root, text, 4, 5, "brakk")
	pruefe(is_equal_approx(sp.pitch_scale, 0.9 * 0.944), "Tippen: Satzende einen Halbton tiefer, Brakk in 0,9")
	pruefe(Ton._laeuft.is_empty() and Ton._stimmen.is_empty(), "Tippen: belegt keine Stimme")
	Ton.tippe(root, "x".repeat(60), 5, -1)
	pruefe(not sp.playing, "Tippen: Überspringen ist sofort still")


## 2.12. (Block Q2): „reiter“ tief und fast ohne Streuung, alles andere wie bisher.
func _tonhoehen() -> void:
	leeren()
	var sp: Array[float] = []
	var rest: Array[float] = []
	for i in 200:
		sp.append(Ton._tonhoehe("reiter"))
		rest.append(Ton._tonhoehe("ui-klick"))
	pruefe(sp.min() >= 0.73 and sp.max() <= 0.77, "Tonhöhe „reiter“ 0,75 ± 0,02 (%.3f–%.3f)" % [sp.min(), sp.max()])
	pruefe(rest.min() >= 0.94 and rest.max() <= 1.06 and rest.max() - rest.min() > 0.08, "Tonhöhe sonst 0,94–1,06 (%.3f–%.3f)" % [rest.min(), rest.max()])
