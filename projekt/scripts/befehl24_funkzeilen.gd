class_name BefehlFunkzeilen
extends RefCounted
## Befehl 24 – alle Zeilen des Funks zwischen Sonde 7 und Brakk (Ablauf: befehl24_funk.gd, Englisch: sprache/en/order24.po).
## Je Anlass mehrere Wortwechsel: [Stufen, [[Sprecher, Zeile], …]]. Stufen: "1" ruhig und förmlich, "2" gereizt, "3" sie
## verliert die Form und duzt ihn. `%s` = Name des Benannten bzw. Herausforderers.

const S := "SONDE 7"
const B := "BRAKK"

const ANLAESSE := {
	"leerlauf": [
		["1", [[S, "Sie haben uns verraten, Kommandant. Und trotzdem liest niemand ein Gefecht wie Sie."], [B, "Dann lies mit. Auf der letzten Seite stehst du."]]],
		["1", [[S, "Ich habe von Ihnen gelernt, Kommandant. Deshalb weiß ich, wie Sie enden."], [B, "Dann hast du vor der letzten Lektion aufgehört."]]],
		["1", [[S, "So viele Siege, und dann dieser Verrat. Ich hätte Ihnen ein besseres Ende gewünscht."], [B, "Wünsch nicht. Schick jemanden, der es versucht."]]],
		["1", [[B, "Der ganze Clan gegen einen Mann. Ist der Rat so nervös?"], [S, "Der Rat kennt Ihre Siege. Er will, dass keiner mehr dazukommt."]]],
		["1", [[S, "Ich habe Ihnen vertraut, Kommandant. Diesen Fehler beende ich heute."], [B, "Dein Fehler war, dem Rat zu glauben."]]],
		["1", [[S, "Sie sind der beste Kommandant, den wir hatten. Ich plane Ihr Ende mit der Sorgfalt, die Ihnen zusteht."], [B, "Nimm dir Zeit. Ich komme dir entgegen."]]],
		["2", [[S, "Sie stehen immer noch. Das ist bewundernswert, und es endet heute."], [B, "Das Erste glaube ich dir."]]],
		["2", [[S, "Jeder andere wäre längst gefallen. Bei Ihnen dauert es nur länger."], [B, "Frag deine Truppen, für wen es sich länger anfühlt."]]],
		["2", [[B, "Was sagst du dem Rat, Sonde? Dass ein Mann reicht, um euch aufzuhalten?"], [S, "Dass der Verräter gut ist. Und dass er diesen Tag nicht überlebt."]]],
		["2", [[S, "Wie kann jemand mit Ihrem Können so tief fallen?"], [B, "Gefallen bin ich nicht. Gestoßen habt ihr mich."]]],
		["2", [[S, "Ich kenne jetzt jeden Ihrer Schritte, Kommandant. Einer davon wird der letzte."], [B, "Du kennst nur die, die ich hinter mir habe."]]],
		["2", [[B, "Deine Truppen haben früher meinen Namen gerufen. Verbietest du es ihnen?"], [S, "Vor jeder Welle. … Es wirkt noch nicht."]]],
		["3", [[S, "Keiner hat mir je so lange standgehalten. Genau deshalb musst du sterben, Brakk."], [B, "Das ist das Ehrlichste, was ich heute vom Clan gehört habe."]]],
		["3", [[S, "Fall endlich! Du hast genug bewiesen."], [B, "Dir vielleicht. Dem Rat noch nicht."]]],
		["3", [[S, "Du warst mein Vorbild, Brakk. Weißt du, was es kostet, dich zu jagen?"], [B, "Ja. Mich einen Rang, dich deine Truppen."]]],
		["3", [[B, "Schick mir den Rat, Sonde. Alle auf einmal, dann geht es schneller."], [S, "Der Rat bekommt dich nicht. Du gehörst mir, und ich bringe es zu Ende."]]],
		["3", [[S, "Du kämpfst besser als jeder, den ich befehlige. Ich begrabe dich trotzdem."], [B, "Dann grab tief. Ich bin schon öfter wieder aufgestanden."]]],
		["3", [[S, "Ich habe dich bewundert. Jetzt will ich nur noch, dass du liegen bleibst."], [B, "Bewundern war gesünder für deine Truppen."]]],
	],
	"front": [
		["12", [[S, "Die ganze Front, in wenigen Minuten. Saubere Arbeit, Kommandant. Jetzt baue ich sie neu. Dichter."], [B, "Bau ruhig. Ich weiß ja, wo sie steht."]]],
		["12", [[S, "Vorne steht nichts mehr. Das schafft kein anderer. Achten Sie auf den Himmel, ich liefere nach."], [B, "Dann fällt heute schon wieder etwas."]]],
		["12", [[B, "Deine Front ist Schrott, Sonde."], [S, "Das war meisterhaft, und ich habe mitgeschrieben. Die nächste fällt gerade vom Himmel."]]],
		["3", [[S, "Du hast mir die ganze Front genommen. Großartig, Brakk. Ich setze dir eine bessere vor die Nase."], [B, "Danke. Die alte war schnell langweilig."]]],
		["3", [[S, "Keiner reißt so schön ein wie du. Also baue ich neu, und du verlierst deine Verstecke."], [B, "Ich habe mich nie versteckt. Ich habe gewartet."]]],
		["3", [[B, "Vorne ist aufgeräumt. War das alles?"], [S, "Es war mein Bestes bis heute. Das Nächste landet genau jetzt, Brakk."]]],
	],
	"welle_sturm": [
		["12", [[S, "Ein Sturm von vorn, und Sie halten stand. Das kann sonst niemand. Der nächste begräbt Sie."], [B, "Der nächste soll sich hinten anstellen."]]],
		["123", [[B, "Geradeaus auf mich zu. War das schon der ganze Plan?"], [S, "Gegen jeden anderen hätte er gereicht. Ich wiederhole ihn, bis der Verräter liegt."]]],
		["123", [[S, "Der ganze Sturm gefallen. Meisterhaft, für einen Verräter. Der nächste nimmt ihn mit ins Grab."], [B, "Sag das vorher deinen Truppen."]]],
		["12", [[S, "Meinen Sturm haben Sie gebrochen, Kommandant. Als Nächstes breche ich Sie."], [B, "Daran hat sich schon der Rat verhoben."]]],
		["3", [[S, "Du stehst im Sturm wie ein Wall. Auch Wälle sprenge ich, Brakk."], [B, "Dann bring mehr mit als beim letzten Mal."]]],
		["3", [[S, "Wie viele muss ich noch auf dich werfen?"], [B, "Wirf ruhig weiter. Ich sage Bescheid, wenn es eng wird."]]],
	],
	"welle_zange": [
		["12", [[S, "Sie haben die Zange kommen sehen. Natürlich, Sie haben sie uns beigebracht. Enden werden Sie trotzdem darin."], [B, "Den Teil mit dem Zudrücken habt ihr verschlafen."]]],
		["123", [[B, "Zwei Seiten, und keine hat gehalten. Deine Zange klemmt, Sonde."], [S, "Dann komme ich von drei Seiten. Irgendwann fehlt selbst dem Besten ein Auge."]]],
		["123", [[S, "Beide Flanken weg. Das war meisterhaft, und es war das letzte Mal."], [B, "Das letzte Mal hattest du schon ein paarmal."]]],
		["12", [[S, "Mitten durch beide Trupps. Wer so kämpft, hätte uns nie verraten dürfen."], [B, "Wer so angreift, hätte mich nie verraten dürfen."]]],
		["3", [[S, "Du findest jede Lücke, Brakk. Also lasse ich dir bald keine mehr."], [B, "Dann mache ich mir eine."]]],
	],
	"welle_feuerschutz": [
		["12", [[S, "Meine Schützen hatten Sie im Visier. So bewegt sich nur ein Meister. Auch Meister werden müde, Kommandant."], [B, "Deine Schützen liegen schon. Wer ist hier müde?"]]],
		["123", [[B, "Viel Feuer, wenig Schutz. Das können deine Truppen besser."], [S, "Das sagt der Einzige, der es beurteilen kann. Lange urteilt er nicht mehr."]]],
		["123", [[S, "Die ganze Schützenlinie ausgeschaltet. Das gehört ins Lehrbuch. Das Ende schreibe ich selbst."], [B, "Schreib mit Bleistift."]]],
		["12", [[S, "Sie haben das Feuer gelesen, bevor es fiel. Ich lerne mit, Kommandant. Bald reicht es für Sie."], [B, "Dann lern als Erstes, wann man aufhört."]]],
		["3", [[S, "Du gehst durch mein Feuer, als wäre es Regen. Irgendwann ertrinkst du darin, Brakk."], [B, "Bei deinen Schützen bleibe ich trocken."]]],
	],
	"welle_hinterhalt": [
		["12", [[S, "Sie haben den Hinterhalt geahnt. So ein Instinkt, und so ein Verrat. Beides endet mit Ihnen."], [B, "Seit dem Appell drehe ich mich öfter um."]]],
		["123", [[B, "Gut versteckt, Sonde. Nur nicht gut genug."], [S, "Ein Meister fällt selten beim ersten Hinterhalt. Aber er fällt."]]],
		["123", [[S, "Mein bester Hinterhalt, und niemand kommt zurück. Respekt. Für Brakk lege ich schon den nächsten."], [B, "Dann leg gleich Decken dazu. Deine Truppen liegen länger."]]],
		["12", [[S, "Kein anderer wäre an dieser Stelle durchgekommen. Weit kommen auch Sie nicht mehr."], [B, "Weit genug, um dich zu finden."]]],
		["3", [[S, "Du spürst alles, Brakk. Nur dein Ende wirst du nicht kommen sehen."], [B, "Du kündigst es den ganzen Tag an."]]],
	],
	"sabotiert": [
		["12", [[S, "Präzise Arbeit an meiner Fabrik. Genauso präzise lösche ich Sie aus."], [B, "Erst den Zünder, Sonde. Die Uhr läuft."]]],
		["123", [[B, "Deine Fabrik tickt, Sonde."], [S, "Klug sabotiert. Mein Pilot löscht den Zünder, meine Jäger löschen den Verräter."]]],
		["123", [[S, "Eine Fabrik lahmgelegt, mitten unter meinen Truppen. Beeindruckend. Tödlich wird es trotzdem."], [B, "Für die Fabrik ganz sicher."]]],
		["12", [[S, "Sie haben diese Front aufgebaut, und jetzt reißen Sie sie ein. Darauf steht nur ein Urteil."], [B, "Das Urteil hattet ihr schon vor der Tat."]]],
		["3", [[S, "Finger weg von meinen Fabriken, Brakk! Dafür nehme ich dir mehr als den Rang."], [B, "Mehr als den Rang hattet ihr nie in der Hand."]]],
	],
	"gesprengt": [
		["12", [[S, "Die Fabrik ist weg. Das hätte kein anderer geschafft, Kommandant. Kein anderer wird so dafür büßen."], [B, "Schick die Rechnung an den Rat."]]],
		["123", [[B, "Eine Fabrik weniger. Hörst du, wie still das wird?"], [S, "Ich höre einen großen Kommandanten, der sich zu sicher ist. Das ist bald vorbei."]]],
		["123", [[S, "Sauber gesprengt. Auf dem Trümmerfeld ist noch Platz für ein Grab."], [B, "Reserviert. Für deine nächste Fabrik."]]],
		["3", [[S, "Weißt du, was diese Fabrik wert war, Brakk? Mehr als dein Leben!"], [B, "Dann habe ich gut getauscht."]]],
	],
	"kette": [
		["12", [[S, "Fabrik, Stellungen, alles auf einmal. Sie sind der Beste, und genau deshalb darf ich Sie nicht leben lassen."], [B, "Ich weiß eben, wo man drückt. Bei Fabriken und bei dir."]]],
		["123", [[B, "Eine Fabrik gezündet. Der Rest ging von allein."], [S, "Perfekt gezündet. Am Ende dieser Kette steht ein toter Kommandant."]]],
		["123", [[S, "Die halbe Stellung mit einer einzigen Zündung. Großartig. Und unverzeihlich."], [B, "Das Großartig nehme ich. Den Rest kannst du behalten."]]],
		["3", [[S, "Alles weg, mit einem einzigen Zünder! Ich bewundere dich, und ich bringe dich dafür um."], [B, "Entscheide dich, Sonde. Für beides reicht deine Zeit nicht."]]],
	],
	"zerstoert": [
		["12", [[S, "Meine Fabrik, zerschossen von einem einzigen Mann. Das schaffen nur Sie, und nur heute noch."], [B, "Heute reicht. So viele Fabriken hast du nicht."]]],
		["123", [[B, "Mauer für Mauer, Sonde. So komme ich auch zu dir."], [S, "An Mut hat es nie gefehlt. An Treue schon, und daran stirbt ein Soldat."]]],
		["123", [[S, "Eine Fabrik in Trümmern. Die Front wird davon erzählen, lange nach Brakks Tod."], [B, "Vorher erzähle ich es ihr selbst."]]],
		["3", [[S, "Du zerlegst mir die Front, Brakk! Dafür zerlege ich dich!"], [B, "Ihr habt sie mir gestohlen. Ich hole sie stückweise zurück."]]],
	],
	"pilot": [
		["12", [[S, "Sie wussten, dass ich den Piloten schicke. Zwei Züge voraus, wie immer. Den letzten mache ich."], [B, "Dann beeil dich. Deine Fabrik wartet nicht."]]],
		["123", [[B, "Dein Pilot ist raus. Die Fabrik folgt gleich."], [S, "Kalt berechnet. Genauso kalt bringe ich es zu Ende."]]],
		["123", [[S, "Gut abgefangen. Für diesen Piloten schicke ich zehn Jäger."], [B, "Zehn? Dann lohnt sich das Nachladen."]]],
		["3", [[S, "Er wollte nur reparieren, Brakk!"], [B, "Ich wollte nur zum Appell. Hat dich auch nicht gestört."]]],
	],
	"elite_aus": [
		["12", [[S, "Meine Elite am Boden. Sie bleiben der Maßstab, Kommandant. Nicht mehr lange."], [B, "Dann miss schnell nach."]]],
		["123", [[B, "Das war deine Elite? Dann kenne ich jetzt den Rest."], [S, "Besiegt von Brakk, das ist keine Schande. Ihn nicht zu töten, wäre eine."]]],
		["123", [[S, "Selbst die Elite reicht nicht. Dann endet es eben mit allem, was ich habe."], [B, "Endlich nimmst du mich ernst."]]],
		["3", [[S, "Diese Elite hat unter dir gedient, und du schießt sie nieder!"], [B, "Sie hat zuerst angelegt. Auf dein Wort."]]],
	],
	"elite_geborgen": [
		["12", [[S, "Meine Elite lebt noch. Ein sauberer Schuss, Kommandant. Meiner wird tödlich sein."], [B, "Dann ziel besser als deine Elite."]]],
		["123", [[B, "Flick deine Elite zusammen und schick sie wieder. Ich merke mir Gesichter."], [S, "Sie lernt von jedem Kampf mit Brakk. Einer reicht, um ihn zu töten."]]],
		["123", [[S, "Geborgen, und bald wieder im Feld. Wer Brakk überlebt, weiß, wie man ihn tötet."], [B, "Bis jetzt wissen sie nur, wie man liegt."]]],
		["3", [[S, "Sie reden von dir wie von einer Legende. Legenden sind tot, Brakk."], [B, "Dann red lauter. Ich höre dich noch gut."]]],
	],
	"benannt_aus": [
		["12", [[S, "%s kommt nicht wieder. Ein Meisterstück, Kommandant. Ich antworte mit Ihrem Grab."], [B, "Graben kannst du ja. Kämpfen lässt du andere."]]],
		["123", [[B, "Streich %s von deiner Liste, Sonde."], [S, "Erledigt. Oben steht nur noch ein Name, und der Beste stirbt zuletzt."]]],
		["123", [[S, "%s gehörte zu meinen Stärksten. Nur Brakk konnte das, und nur Brakk bezahlt dafür."], [B, "Setz es auf die Rechnung vom Rat."]]],
		["3", [[S, "%s! Das verzeihe ich dir nie, Brakk."], [B, "Du hast mir auch nie verziehen, was ich nicht getan habe."]]],
	],
	"benannt_geborgen": [
		["12", [[S, "%s lebt und will Sie wiedersehen. Ich auch, Kommandant. Ein letztes Mal."], [B, "Dann kommt zusammen. Das spart mir einen Weg."]]],
		["123", [[B, "Grüß %s von mir. Es war knapp, aber nicht für mich."], [S, "Ein Duell mit dem Besten macht besser. Beim nächsten Mal stirbt der Beste."]]],
		["123", [[S, "%s ist geborgen. Selbst meine Stärksten lässt Brakk alt aussehen. Dafür stirbt er jung."], [B, "Jung hat mich lange keiner mehr genannt."]]],
		["3", [[S, "%s fragt nur noch nach dir, Brakk. Beim nächsten Mal bringt man mir deine Leiche."], [B, "Beim nächsten Mal gibt es nichts mehr zu bergen."]]],
	],
	"schwer": [
		["12", [[S, "Sie bluten, Kommandant. Jeder andere läge längst. Lassen Sie es zu."], [B, "Ich habe schon mit weniger gewonnen."]]],
		["123", [[S, "Tapfer gestanden. Gleich ist es vorbei, und ich werde daran denken."], [B, "Denk lieber an deine Deckung."]]],
		["123", [[B, "Das war fast gut, Sonde."], [S, "Fast reicht bei jedem anderen. Bei Brakk brauche ich noch einen Schuss."]]],
		["3", [[S, "Ich sehe dich wanken, Brakk! Fall endlich!"], [B, "Ich hole nur Schwung."]]],
	],
	"medkit": [
		["12", [[S, "Verbinden Sie sich ruhig. Ein Kommandant wie Sie soll aufrecht sterben."], [B, "Aufrecht stimmt. Am Rest arbeite ich."]]],
		["123", [[B, "Frisch verbunden. Wo waren wir?"], [S, "Beim zähesten Gegner, den ich je hatte. Und bei seinem letzten Verband."]]],
		["123", [[S, "Zäh wie kein Zweiter. Ein Med-Kit ändert den Kampf, nicht das Ende."], [B, "Dann hättest du es nicht liegen lassen sollen."]]],
		["3", [[S, "Flick dich zusammen, so oft du willst. Ich reiße es wieder auf."], [B, "Dafür musst du herkommen. Bis jetzt schickst du andere."]]],
	],
	"hq_weg": [
		["12", [[S, "Meine Truppen gehen zum Myriaden-HQ. Sie werden es halten wollen, Kommandant. Das ehrt Sie, und es bringt Sie um."], [B, "Danke für die Warnung. Ich komme ihnen entgegen."]]],
		["123", [[B, "Deine Truppen gehen an mir vorbei, Sonde. Haben sie Angst?"], [S, "Sie sind klug. Wer Brakk schlagen will, nimmt ihm zuerst das Dach."]]],
		["123", [[S, "Ich nehme das Myriaden-HQ. Dann hat selbst der beste Kommandant keine Zuflucht mehr."], [B, "Ich brauche keine Zuflucht. Ich brauche freie Sicht."]]],
		["3", [[S, "Erst nehme ich dir das Myriaden-HQ, Brakk. Danach den letzten Atemzug."], [B, "Beim Ersten scheiterst du schon."]]],
	],
	"hq_verloren": [
		["12", [[S, "Das Myriaden-HQ gehört mir. Niemand hätte es länger gehalten. Jetzt läuft Ihre Zeit ab."], [B, "Ein Dach weniger. Draußen ziele ich ohnehin besser."]]],
		["123", [[B, "Behalt das HQ, Sonde. Du wirst ein Versteck brauchen."], [S, "Große Worte von einem großen Mann. Sie passen auf einen Grabstein."]]],
		["123", [[S, "Keine Zuflucht mehr. Ein großer Kommandant, und niemand macht ihm die Tür auf."], [B, "Dann trete ich deine ein."]]],
		["3", [[S, "Das HQ ist gefallen. Du bist der Nächste, Brakk."], [B, "Häuser fallen. Ich bin keins."]]],
	],
	"hq_zurueck": [
		["12", [[S, "Allein gegen meine Truppen, und das HQ ist wieder frei. So einen Kommandanten bekomme ich nie wieder."], [B, "Du hattest einen. Du hast ihn verraten."]]],
		["123", [[B, "Das Myriaden-HQ ist wieder frei. Deine Truppen hatten es eilig."], [S, "Ein kluger Gegenschlag. Auch kluge Männer sterben."]]],
		["123", [[S, "Gegen jede Rechnung zurückgeschlagen. Hervorragend. Ich rechne neu, und am Ende steht ein Toter."], [B, "Rechne dich mit ein."]]],
		["3", [[S, "Du gibst nichts her, Brakk. Dann nehme ich zuerst dich und danach das HQ."], [B, "Sag Bescheid, wenn du dich entschieden hast."]]],
	],
	"boss_bereit": [
		["12", [[S, "%s kommt allein. Das schulde ich dem besten Kommandanten, den wir hatten. Verabschieden Sie sich."], [B, "Von %s? Das mache ich persönlich."]]],
		["123", [[S, "Als Nächstes kommt %s. Ein würdiger Gegner, und der letzte."], [B, "Den letzten suche ich mir selbst aus."]]],
		["123", [[B, "Du räumst den Platz, Sonde. Wen schickst du?"], [S, "%s. Gegen Brakk schicke ich nur, wer ihn töten kann."]]],
		["3", [[S, "%s holt dich, Brakk. Du hast ein Duell verdient. Und den Tod darin."], [B, "Das Erste nehme ich an."]]],
	],
	"boss_bereit_sonde": [
		["123", [[S, "Kein Herausforderer mehr. Ich komme selbst."], [B, "Gut. Dann kannst du mir ins Gesicht sagen, wer hier wen verraten hat."]]],
		["123", [[S, "Diesem Können ist nur noch eine gewachsen. Ich bin unterwegs, um es zu beenden."], [B, "Bring deinen Stolz mit. Den Rest lasse ich dir."]]],
		["123", [[S, "Ich habe Brakk bewundert, ich habe ihn gejagt. Jetzt beende ich ihn selbst."], [B, "Dann leg das Funkgerät weg und komm."]]],
	],
	"boss_besiegt": [
		["12", [[S, "%s ist gefallen, in einem ehrlichen Duell. Sie sind unerreicht, Kommandant. Und ab jetzt kämpfe ich nicht mehr ehrlich."], [B, "Ab jetzt? Ich erinnere mich an einen Appell."]]],
		["123", [[B, "Dein Herausforderer bleibt liegen, Sonde."], [S, "Ein großer Sieg. Für den Sieger habe ich schon die nächste Kugel."]]],
		["123", [[S, "%s kommt nicht zurück. Das konnte nur der Beste. Also muss der Beste sterben."], [B, "Das sagst du jedem, der gewinnt."]]],
		["3", [[S, "Nicht %s! Dafür zahlst du, Brakk. Mit allem, was du hast."], [B, "Das habt ihr mir schon genommen. Überleg dir etwas Neues."]]],
	],
	"boss_geflohen": [
		["12", [[S, "%s ist geborgen. Was für ein Kampf, Kommandant. Einen zweiten davon überleben Sie nicht."], [B, "%s offenbar auch nicht."]]],
		["123", [[B, "Dein Herausforderer ist gegangen, Sonde. Getragen wurde er."], [S, "Gegen Brakk verliert man mit Ehre. Nur gewinnen darf er nicht mehr lange."]]],
		["123", [[S, "%s lebt und hat alles gesehen. Jeden Kniff, jede Schwäche. Brakk ist der Beste, und jetzt weiß ich, wo er bricht."], [B, "Die Schwächen hatte dein Herausforderer."]]],
		["3", [[S, "Du hast %s am Leben gelassen, Brakk. Diesen Fehler mache ich bei dir nicht."], [B, "Einer musste dir doch erzählen, wie es war."]]],
	],
	"boss_sonde": [
		["123", [[S, "Ich habe verloren. Gegen den Besten, den ich kenne. Ein zweites Mal passiert mir das nicht."], [B, "Du weißt ja jetzt, wo ich stehe."]]],
		["123", [[B, "Die Kommandantin persönlich. Ich hatte mehr erwartet."], [S, "Ich auch. Von mir. Beim nächsten Mal endet es tödlich."]]],
		["3", [[S, "Du hättest mich töten können, Brakk."], [B, "Du hättest mir glauben können."], [S, "… Zu spät. Für uns beide."]]],
	],
	"boss_knapp": [
		["12", [[S, "Gesiegt, und Sie können kaum noch stehen. Ein großer Sieg, Kommandant. Und Ihr letzter."], [B, "Den letzten hast du mir schon öfter versprochen."]]],
		["123", [[B, "Es war knapp. Knapp zählt, Sonde."], [S, "Respekt. Aber knapp reicht kein zweites Mal, und meine Jäger sind schon wach."]]],
		["123", [[S, "Ein Atemzug hat gefehlt. Wer so kämpft, verdient ein schnelles Ende. Ich beeile mich."], [B, "Lass dir Zeit. Ich muss kurz nachladen."]]],
		["3", [[S, "Du lebst! Wie kannst du noch leben, Brakk?"], [B, "Aus Trotz. Den konntet ihr mir nicht einziehen."]]],
	],
	"gegenangriff": [
		["123", [[S, "Der Schwarm greift geschlossen an. Das ist deine Handschrift, Brakk."], [B, "Gegenangriff. Das Wort hast du von mir."]]],
		["123", [[S, "Sie warten aufeinander, bevor sie losziehen. Das konnten sie früher nicht."], [B, "Früher hat es ihnen auch keiner erklärt."]]],
		["123", [[B, "Gegenangriff. Alle zusammen, über die Checkpoints."], [S, "An alle: Checkpoints halten. Der Schwarm hat jetzt einen Kommandanten."]]],
	],
	"geschuetze": [
		["123", [[S, "Da fällt etwas vom Himmel, direkt vor das Myriaden-HQ. Was hast du gerufen, Brakk?"], [B, "Zwei Argumente. Große."]]],
		["123", [[B, "Zwei Geschütze, frisch vom Schwarm. Einen Sitz haben sie auch."], [S, "An alle: Das Feuer auf die Geschütze richten, sobald er darin sitzt."]]],
		["123", [[S, "Der Schwarm baut jetzt Sitze in seine Geschütze. Für dich."], [B, "Ihr habt mir nur einen Platz vor dem Rat angeboten."]]],
	],
	"ueberlaeufer": [
		["123", [[S, "Jetzt hast du uns wirklich verraten, Brakk. Vorher war es ein Urteil, jetzt ist es wahr."], [B, "Ihr habt so lange „Verräter“ gerufen, bis einer geantwortet hat."]]],
		["123", [[S, "Der beste Kommandant der Repaulblik führt den Schwarm. Ich hätte beim Appell besser zielen sollen."], [B, "Ja. Das war deine beste Gelegenheit."]]],
		["123", [[B, "Meine neuen Truppen stellen keine Fragen, Sonde. Kommt dir das bekannt vor?"], [S, "Du führst sie gut. Zu gut. Ich vernichte euch zusammen."]]],
		["123", [[S, "Ich habe dich vor dem Rat verteidigt, Brakk. Ein einziges Mal. Das war mein größter Fehler."], [B, "Der Fehler war, dass es bei einem Mal blieb."]]],
		["123", [[B, "Sag dem Rat, er hatte recht. Jetzt bin ich gefährlich."], [S, "Das warst du immer. Jetzt darf ich dich endlich ohne Reue töten."]]],
		["123", [[S, "Selbst einen Schwarm führst du besser als ich meine Truppen. Es wird trotzdem dein letztes Kommando."], [B, "Das letzte Kommando hast du mir schon genommen. Dieses habe ich mir geholt."]]],
	],
}

## Befehl an die Truppe beim Wellenstart. Beim Hinterhalt gibt sie nur Funkstille aus.
## 21.12. (Paul): Brakk wechselt die Musik an seiner Ausrüstung – ein Satz, wenn die Musik wechselt (BefehlFunk.brakk_musik).
## Nie „Fluchtmusik“/„Fokusmusik“ aussprechen: nur andeuten, trocken (Paul: sonst stumpf und unnatürlich).
const MUSIK := {
	"b24_flucht": ["Leise drehen. Wer flieht, braucht keinen Applaus.", "Etwas Ruhigeres. Ich will hören, wer mir folgt.", "Falsche Liste. … Die da. Passt zum Verrat."],
	"b24_jagd": ["Sie kommen? Gut. Dann darf es jetzt lauter sein.", "Nächstes Lied. Das hier war zu nett für das, was jetzt kommt.", "So. Mit Takt zielt es sich besser."],
	"b24_gegenschlag": ["Neue Freunde, neue Lieder.", "Hm. Die Myriaden haben besseren Geschmack, als ich dachte.", "Lauter. Ab jetzt laufe ich nicht mehr weg."],
	"boss": ["Einen Moment … so. Jetzt bin ich bereit.", "Das Lied hebe ich mir für solche Gesichter auf.", "Warte. Das hier braucht den richtigen Beat."],
	"boss_sonde": ["Für dich, Sonde, das gute Lied. Du hast es dir verdient.", "Sonde 7 persönlich. Dann aber richtig laut."],
}

const BEFEHLE := {
	"sturm": ["Sturmangriff. Tempo halten, Druck auf Brakk.", "Direkt auf ihn. Keiner bleibt zurück.", "Vorwärts. Er ist allein, ihr nicht."],
	"zange": ["Zange schließen. Links und rechts zugleich.", "Zwei Trupps, zwei Seiten. Lasst ihm keine Lücke.", "Umgehen und abschneiden. Auf mein Zeichen."],
	"feuerschutz": ["Schützen in Stellung. Haltet ihn unten.", "Feuer auf seine Deckung. Der Rest rückt vor.", "Erst Deckungsfeuer, dann vorrücken. Abstand halten."],
	"hinterhalt": ["Funkstille ab jetzt. Ihr kennt eure Plätze.", "Kein Wort mehr auf dieser Frequenz.", "Licht aus, Funk aus. Wartet auf mein Zeichen."],
}
