extends SceneTree
## Feedback 13.–16.12.: Elite-Boss-CC (Betäubung/Halten/Rückwärts × ELITE_BOSS_CC, Ablaufen ungedämpft, Rausch-Deckel),
## Truppenklang nach Truppenart (auch Stufe-2-Blätter), Turmleben wächst je Runde, lahmer Turm startet nach TURM_LAHM_SEK
## mit halbem Leben neu, Sonde 7 „+1 Truppe“ (Limit 1 → 2).
##   godot --headless --path . --fixed-fps 60 --audio-driver Dummy -s werkzeuge/feedback1612test.gd
var fehler: Array[String] = []
var spiel: Node


func pruefe(ok: bool, text: String) -> void:
	print("%s %s" % ["OK  " if ok else "FEHL", text])
	if not ok:
		fehler.append(text)


func _initialize() -> void:
	_los()


func _los() -> void:
	Online.gesperrt = true
	var main: GDScript = load("res://scripts/main.gd")
	main.ohne_spuren = true
	spiel = load("res://main.tscn").instantiate()
	root.add_child(spiel)
	for i in 10:
		await process_frame
	spiel._normales_spiel()
	spiel._welle = {"leben_faktor": 1.0}
	var zelle := Vector2i(14, 6)
	# 3.1 CC an Bossen
	var b: Gegner = spiel._neuer_gegner("sphaere", zelle, 0)
	b.boss = true
	b.betaeubt = maxf(b.betaeubt, 2.0)
	pruefe(is_equal_approx(b.betaeubt, 2.0 * Werte.ELITE_BOSS_CC), "Boss betäubt %.2f s (soll %.2f)" % [b.betaeubt, 2.0 * Werte.ELITE_BOSS_CC])
	b.betaeubt = maxf(0.0, b.betaeubt - 0.25)
	pruefe(is_equal_approx(b.betaeubt, 2.0 * Werte.ELITE_BOSS_CC - 0.25), "Ablaufen ungedämpft")
	b.angehalten = 1.0
	pruefe(is_equal_approx(b.angehalten, Werte.ELITE_BOSS_CC), "Boss angehalten %.2f" % b.angehalten)
	b.rausch_faktor = 2.0
	pruefe(is_equal_approx(b.rausch_faktor, Werte.ELITE_BOSS_RAUSCH_MAX), "Rausch-Deckel %.2f" % b.rausch_faktor)
	var n: Gegner = spiel._neuer_gegner("hund", zelle, 0)
	n.betaeubt = 2.0
	pruefe(is_equal_approx(n.betaeubt, 2.0), "normaler Gegner voll betäubt")
	# 1.4 Klang nach Truppenart
	pruefe(Ton.fuer_truppe({"blatt": "res://x/sni_2.png"}, "scharfschuetze").contains("rail"), "Scharfschütze Stufe 2 klingt nach Railgun")
	pruefe(Ton.fuer_truppe({"blatt": "res://x/pla_2.png"}, "plasmawerfer").contains("plasma"), "Plasmawerfer Stufe 2 klingt nach Plasma")
	# 4 Turmleben und Neustart
	var k: Karte = spiel.karte
	var t := Vector2i(10, 3)
	k.ausbau[t] = Karte.TURM
	spiel.welle = 1
	var l1: float = k.turm_leben(t)
	spiel.welle = 15
	var l15: float = k.turm_leben(t)
	pruefe(is_equal_approx(l15 / l1, 1.0 + Werte.TURM_LEBEN_JE_RUNDE * 14.0), "Turmleben R15 ×%.2f" % (l15 / l1))
	k.turm_schaden[t] = l15 * 2.0
	pruefe(k.turm_lahm(t), "Turm lahm")
	var schritte := int(ceil(Werte.TURM_LAHM_SEK / 0.1)) + 1
	for i in schritte:
		spiel.turmfeuer._neustarts(0.1)
	pruefe(not k.turm_lahm(t) and is_equal_approx(float(k.turm_schaden[t]), l15 * (1.0 - Werte.TURM_NEUSTART_LEBEN)), "Neustart nach %.0f s mit halbem Leben" % Werte.TURM_LAHM_SEK)
	# 5.2 Sonde 7: +1 Truppe
	Werte.setze_anfuehrer("sonde7")
	var f := Vector2i(16, 2)
	spiel.fabriken[f] = {"timer": 0.0, "einheiten": [], "typ": "technogunner", "stufe": 0}
	pruefe(spiel.truppen_limit(f) == 1, "Sonde 7: 1 Truppe")
	spiel.budget = 1000
	spiel.fabriken[f]["plus_truppe"] = true
	pruefe(spiel.truppen_limit(f) == 2, "Sonde 7 mit Ausbau: 2 Truppen")
	print("TEST FEEDBACK1612 OK" if fehler.is_empty() else "TEST FEEDBACK1612 FEHLER: %s" % ", ".join(fehler))
	quit(0 if fehler.is_empty() else 1)
