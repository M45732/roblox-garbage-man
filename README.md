# Garbage Man: Do Not Compact — Prototyp (Day 1 + Day 2, 1–2 Spieler)

Horror-Prototyp in Luau: Deponie → Mülltour über Hollow Lane, ein Straßenquadrat mit abgerundeten Ecken (12 Stopps: 10 Häuser, Spielplatz, Hochhaus) → Kippkante am Müllberg → Deponie. Zwei Tage, Scanner-Shop, Ton, Koop für 2 Spieler.

Weitere Dokumente: [ROADMAP.md](ROADMAP.md) (Plan, Feature-Requests, Risiken) · [ENTSCHEIDUNGEN.md](ENTSCHEIDUNGEN.md) (festgehaltene Entscheidungen) · [ANOMALIEN.md](ANOMALIEN.md) (alle Anomalien mit Eigenschaften und Gegenmitteln) · [ZEITABLAUF.md](ZEITABLAUF.md) (Konzept: Schichtzeiten, Uhr, Tag und Nacht).

## Starten

1. Den Place in Roblox Studio öffnen. Alles ist bereits eingebaut: `Workspace.GarbageManWorld`, `ServerScriptService.GameServer`, `StarterPlayerScripts.GarbageManClient` und `ReplicatedStorage.GarbageMan`.
2. **Solo:** **Play** (F5) drücken.
3. **Koop in Studio:** Reiter *Test* → *Clients and Servers* → 2 Spieler → *Start*.
4. Falls der Place leer ist: den Inhalt von `build/build.luau` in die Studio-Befehlsleiste einfügen (oder per Plugin/MCP ausführen). Das Skript installiert alle Skripte und baut die Welt.
5. Den Place selbst speichern (Datei → Speichern). Ich habe weder gespeichert noch veröffentlicht.

## Steuerung

| Aktion | Tastatur | Gamepad | Touch |
|---|---|---|---|
| Losfahren / Aufheben / Verdichten / Ausstempeln / Shop öffnen | E | X | Prompt antippen |
| In Quarantäne legen (Container links **oder** rechts am Truck) | F | Y | Prompt antippen |
| Scanner ausrüsten | 1–4 | Backpack | Slot antippen |
| Scannen (vor dem Fundstück, max. 12 Studs) | Linksklick | R2 | Tippen |
| Weiter / Replay / Neuer Lauf | Buttons im Abschlussbericht | – | Buttons |

## Die Straße

- **Straßenquadrat:** Der Truck fährt aus der Deponie nach Norden auf das Quadrat und dann im Uhrzeigersinn die Stopps 1–12 ab. Die Grundstücke liegen außen, drei pro Seite; Spielplatz (Stopp 2) und Hochhaus (Stopp 9) stehen auf Ecken. Danach biegt er wieder in die Deponie ein.
- **Vorgärten:** Die Häuser stehen weit von der Straße zurück, mit etwa 37 Studs Vorgarten. Der Gartenweg ist von Büschen gesäumt, dazu kommen fünf Gartenleuchten pro Weg (einige kaputt, eine flackert) und ein Baum auf dem Rasen. Funktionierende Gartenleuchten beruhigen das Angst-Meter in einem kleinen Umkreis.
- **Häuser:** Jedes Haus ist hohl. Es hat ein echtes Fenster mit Rahmen und Sprossen, Innenwände mit Tapete, Bilder, Möbel, Satteldach, Schornstein, Veranda-Lampe, Briefkasten und Hecke.
- **Fensterszenen:** Was man durchs Fenster sieht, ändert sich jeden Tag (`Scene` in `DayConfig`).
- **Normale Szenen:**
  - Licht an, jemand auf dem Sofa (`lit_sofa`)
  - nur Fernsehlicht (`tv_night`)
  - dunkel (`dark`)
  - Jalousien zu, Licht an (`blinds_lit`)
  - Fenster mit Brettern vernagelt (`boarded`)
  - Küche, jemand steht am Tisch (`lit_kitchen`)

| Fenster-Anomalie | Szene | passt zu |
|---|---|---|
| Schwarze Gestalt läuft hinter geschlossenen Jalousien auf und ab | `pacer` | Spectral |
| Blasse Gestalt steht an der Scheibe, der Kopf folgt dir | `stare` | Spectral |
| Scheibe von innen vereist | `frost` | Spectral |
| Deckenlicht blinkt im Takt des Rückfahrwarners | `blink` | Electronic |
| Fernseher zur Straße gedreht, zeigt Rauschen | `static_tv` | Electronic |
| Zwei identische Bewohner nebeneinander | `twins` | Duplicate |
| Raum pulsiert kränklich grün | `green` | Radioactive |

Die Fenster-Anomalie verrät die Art der Anomalie im Müll vor dem Haus. Vernagelte oder dunkle Fenster sind nur Atmosphäre.

## Koop (2 Spieler)

- Die ersten zwei Spieler bilden die **Crew**. Jeder weitere schaut nur zu („WATCHING — the crew is full“).
- **Fahren:** Jeder aus der Crew kann losfahren. Beide fahren mit, auf Fahrer- und Beifahrersitz, egal wo sie gerade stehen.
- **Tragen:** Wer den Fund aufhebt, trägt ihn und entscheidet über ihn: Verdichter am Heck oder einer der beiden Quarantäne-Container. Der Partner sieht im HUD, wer trägt.
- **Geteilt:** Geldbeutel, Scanner und die Ladungen gehören der Crew. Beide haben jeden gekauften Scanner im Inventar, aber jeder Scanner hat nur eine Ladung pro Tag für die ganze Crew. Scan-Ergebnisse sehen beide.
- **Respawn:** Stirbt oder respawnt der Träger, liegt der Fund wieder am Bordstein. Verlässt ein Spieler das Spiel, rückt ein Zuschauer nach. Ist niemand mehr da, wird der Lauf zurückgesetzt.
- **Kamera:** Beim Start und beim Aussteigen steht sie frei hinter der Figur.
- **Spielerlimit:** Damit veröffentlichte Server nicht mehr als 2 Spieler aufnehmen, *Game Settings → Places → Max Players = 2* setzen. Das kann ich per Skript nicht.

## Day 1 — FIRST ROUTE

| Stopp | Nr. | Fund | Fenster |
|---|---|---|---|
| 1 | 1 | normaler Sack | Sofa, Licht an |
| 2 | Spielplatz | normaler Sack in der Tonne am Tor | – |
| 3 | 2 | Sack mit wanderndem Schatten (Spectral) | Gestalt hinter Jalousien |
| 4 | 3 | normaler Sack in der Tonne | dunkel |
| 5 | 4 | Tonne piept wie der Rückfahrwarner (Electronic) | Licht blinkt im Piep-Takt |
| 6 | 5 | Sack bleibt trotzdem in der Tonne (Duplicate) | Zwillinge |
| 7 | 6 | normaler Sack | Fernsehlicht |
| 8 | 7 | normaler Sack in der Tonne | vernagelt |
| 9 | Hollow Towers | normaler Sack in der Tonne am Bordstein (+ Säcke im 1. und 3. Stock) | – |
| 10 | 8 | eiskalter Sack (Spectral) | blasse Gestalt starrt |
| 11 | 9 | normaler Sack | Küche |
| 12 | 10 | Funkrauschen aus der Tonne (Electronic) | Fernseher mit Rauschen |

Eine verdichtete Anomalie verfälscht die Hausnummer des nächsten Stopps zu „13“. Beim letzten Stopp trifft es das Hallenschild („BAY 13“). Lohn: 60 $ Basis, +8 $ pro richtiger Entscheidung, −6 $ pro Fehlalarm, −15 $ pro verdichteter Anomalie.

## Shop & Scanner (ab Day 2)

Der **SUPPLY COUNTER** links im Depot ist nur in der Depot-Phase geöffnet. Jeder Scanner erkennt genau eine Anomalie-Art und hat **eine Ladung pro Tag**.

| Scanner | Preis | Erkennt |
|---|---|---|
| Geiger Counter | 55 $ | Radioactive |
| Ghost Scanner | 60 $ | Spectral |
| Frequency Scanner | 45 $ | Electronic |
| Mass Scale | 40 $ | Duplicate |

## Day 2 — SECOND ROUTE

| Stopp | Nr. | Fund | Fenster |
|---|---|---|---|
| 1 | 1 | doppelt schwerer Sack (Duplicate), Träger läuft langsam | Zwillinge hinten im Raum |
| 2 | Spielplatz | Sack bleibt trotzdem in der Tonne (Duplicate) | – |
| 3 | 2 | grün glühender Sack (Radioactive) | grünes Licht |
| 4 | 3 | Quietsch-Sack in der Tonne (harmlos, Köder) | Jalousien, Licht an |
| 5 | 4 | eiskalter Sack (Spectral) | nur die Fensterecken vereist |
| 6 | 5 | Funkrauschen aus der Tonne (Electronic) | Fernseher mit Rauschen |
| 7 | 6 | normaler Sack | vernagelt |
| 8 | 7 | Sack mit wanderndem Schatten (Spectral) | blasse Gestalt starrt |
| 9 | Hollow Towers | normaler Sack in der Tonne (+ 2. Stock normal, 3. Stock grün glühend) | – |
| 10 | 8 | normaler Sack in der Tonne, Deckel klemmt | Fernsehlicht |
| 11 | 9 | piepende Tonne (Electronic) | Licht blinkt jeden 2. Takt |
| 12 | 10 | normaler Sack, aufgeweicht | Küche |

Lohn: 70 $ Basis, +10 $ pro richtiger Entscheidung, −8 $ pro Fehlalarm, −20 $ pro verdichteter Anomalie. Danach: **Replay Day 2** oder **New run from Day 1**.

## Polish (Runde 1–3)

- **Truck:** Die Räder rollen mit, und der Aufbau nickt beim Anfahren und Bremsen leicht. Beim Rückwärtsfahren brennen weiße Rückfahrscheinwerfer, das Dachwarnlicht blinkt bei laufendem Motor.
- **Truck-Look (Build 17):** Weiß-roter Einsatzwagen der Firma **BAG BUSTERS** („Paranormal Waste Removal · Night Shift“). Das Firmenlogo (gelber Ring, schwarzer Müllsack, gelber Schrägstrich, schwarzes Namensband) ist aus GUI-Formen nachgebaut, es braucht also keinen Bild-Upload. Es steht auf beiden Koffer-Seiten, auf der Fahrertür über „UNIT 13“ und beleuchtet an der Wand der Abladebucht im Depot. Rot-weißer Lichtbalken auf der Kabine (blinkt im Wechsel), orange Rundumleuchte hinten, Dachträger mit Gasflaschen, Schlauchtrommel, Werkzeugkiste, Scanner-Kasten, Radarschüssel und Antennen. Hinten steht „IF IT MOVES, DON'T COMPACT IT“. Name und Slogan stehen als `COMPANY` und `TAGLINE` in `WorldBuilder.luau`, das Logo in `busterLogo()`. Hinweis: Der Name spielt auf eine bekannte Filmmarke an, das bleibt ein gewisses Risiko einer Meldung auf Roblox.
- **Kamera im Truck:** Wer in der Ich-Perspektive einsteigt, bleibt darin und schaut durch die Windschutzscheibe nach vorn. Wer in der 3rd-Person-Ansicht einsteigt, bekommt eine weite Ansicht von hinten (Zoom 28 bis 55+). Beim Aussteigen kommt der vorige Zoom zurück.
- **Tragen:** Die Figur hält die Arme nach vorn, beim schweren Sack tiefer. Der Server markiert den Träger (`GM_Carry`), jeder Client biegt die Arme nach der Laufanimation. Das funktioniert mit klassischen und mit den neuen Avatar-Gelenken.
- **Entscheidung sichtbar:** Beim Verdichten schlägt das Pressblech über dem Einfüllschacht herunter. Bei Quarantäne schwingt die Klappe auf und wieder zu. Die „QUARANTINE“-Schrift sitzt auf der Klappe selbst.
- **Tutorial:** Auf Day 1 zeigen die Stopps 1–3 Tipps, auf Day 2 erklärt Stopp 1 die Scanner (`Coach` in `DayConfig`).
- **Häuser:** Drei Formen im Wechsel: Garage mit Auto in der Einfahrt, überdachte Veranda mit Geländer, zweites Stockwerk mit Vorhang am oberen Fenster. Dazu verschiedene Dachfarben, Lattenzäune, Deko-Mülltonnen, ein Kinderfahrrad und zwei flackernde Straßenlampen.
- **Ton:** Lautstärke-Gruppen in `Sounds.Groups` (Umgebung, Effekte, Truck, Häuser). Die Grillen werden leiser, solange der Motor läuft. Durchs Fenster hörbar sind Fernsehgemurmel, Rauschen, Brummen (grüner Raum), Glühbirnen-Summen (blinkendes Licht) und Wind (vereistes Fenster).
- **Lesbarkeit:** Am kalten Sack steigt kalter Nebel auf (eingebaute Rauch-Textur). Der wandernde Schatten bewegt sich deutlicher, das radioaktive Glühen pulsiert stärker.

- **Runde 3:**
  - **Ein- und Aussteigen:** kurze Abblende und Türgeräusch. Beim Halten zischt die Druckluftbremse.
  - **Rückwärtsfahren:** Der Truck setzt nur noch an Tonnen zurück und piept dabei. Säcke am Bordstein fährt er direkt an.
  - **Bewohner:** schlanker und mit Haaren, die vor dem Fernseher nicken ein. Anomalie-Figuren bleiben glatzköpfig und starr.
  - **Depot:** ein zweiter, abgestellter Truck, Hoflampen, Pfützen, die Schilder „DAYS WITHOUT INCIDENT: 0“ und „DO NOT COMPACT WHAT YOU CANNOT NAME“, ein Leuchtstreifen unter der Quarantänewand.
  - **Day 2 subtiler:** Die Zwillinge stehen hinten im Raum, das Licht blinkt nur jeden zweiten Takt, nur die Fensterecken sind vereist.
  - **Scanner teurer:** Geiger 55 $, Ghost 60 $, Frequency 45 $, Scale 40 $. Nach einem perfekten Day 1 (140 $) reicht es für zwei.
  - **Beim Tragen:** Der Sack raschelt beim Gehen.
  - **Bericht:** Die Zeilen werden nacheinander gestempelt. Ab Day 2 steht darunter die Bilanz des ganzen Laufs.
  - **HUD:** Die Stopp-Leiste ● ◉ ○ zeigt den Fortschritt.
  - **Shop-Karten:** ein drehendes 3D-Modell des Scanners und die passenden Fenster-Hinweise.
  - **Leistung:** Lichter in Häusern weiter als 150 Studs von der Kamera entfernt sind aus.

## Die Nacht: wahre Gestalten und Ausbrüche

Nach dem Ausstempeln folgt ein kurzes Zwischenspiel („THAT NIGHT…“, 8–12 s), erst danach kommt der Bericht. Die Kamera schwenkt auf das Quarantänefenster. Jeder gesicherte Fund zeigt dort seine wahre Gestalt:

| Anomalie | wahre Gestalt |
|---|---|
| wandernder Schatten | **GHOST**: schimmernde, schwebende Gestalt mit leeren Augen |
| kalter Sack | **FROST WRAITH**: dünne Eisgestalt mit weißen Augen, Eiszapfen und kaltem Nebel |
| piepende Tonne | **MIMIC**: die Tonne hat Zähne, ein rotes Auge blinkt |
| Funkrauschen | **STATIC HEAD**: Gestalt mit Fernseher-Kopf, der Bildschirm rauscht |
| bleibt in der Tonne | **DOPPELGANGER**: Müllmann in eurem Overall, ohne Gesicht |
| doppelt schwer | **FLESH MASS**: atmender Fleischklumpen mit einem Auge |
| grünes Glühen | **TOXIC WASTE**: leckendes Fass, leuchtende Pfütze, aufsteigende Funken |
| Fehlalarm | **JUST TRASH**: aufgerissener Sack, Dose, Bananenschale |

- **Reparatur:** Ist etwas ausgebrochen, ist der Einfüllschacht am nächsten Morgen noch aufgerissen. Erst nach der Reparatur am Heck (E halten, 35 $ plus 15 $ je weiterem Ausbrecher) kann man losfahren. Reicht das Geld nicht, zahlt die Firma und es gibt eine Verwarnung (Build 26).
- **Ausbruch:** Wurde eine Anomalie verdichtet, zeigt das Zwischenspiel danach den Truck. Der Einfüllschacht ist von innen aufgerissen, mit Kratzspuren, und eine dunkle Spur führt zum Tor. Der Bericht vermerkt den Ausbruch.
- **Am nächsten Morgen:** Die enthüllten Gestalten stehen noch hinter Glas. Die entkommenen stehen in ihrer wahren Gestalt an der Route (auf dem Rasen innen am Ring) und schauen zu. Kommt man näher als 28 Studs, sind sie weg, mit Schlag-Sound und Untertitel. Sie verfolgen niemanden.
- **Replay und neuer Lauf:** Replay eines Tages nutzt die Nacht davor. „New run“ löscht alles.

## Draußen: Taschenlampe, Angst, Zusatz-Müll

- **Taschenlampe:** Taste **L** (Gamepad: Steuerkreuz hoch, auf dem Handy ein eigener Knopf). Sie leuchtet für beide Spieler sichtbar. Der Akku läuft beim Leuchten leer (etwa 5 Minuten) und ist jeden Morgen wieder voll. Das HUD zeigt „TORCH ON/OFF xx% [L]“.
- **Angst-Meter (NERVES)** steigt nur draußen an einem Stopp:
  - schneller im Dunkeln, also abseits der Straßenlampen und ohne Lampe
  - schneller nahe einer Anomalie oder einer ausgebrochenen Gestalt
  - schneller, wenn der Partner weit weg ist (über 45 Studs)
  - langsamer nahe am Truck und mit Lampe unter einer Laterne
  - sinkt im Fahrerhaus und im Depot
  - Ab etwa der Hälfte zieht sich der Bildrand zu und ein Herzschlag setzt ein.
- **Nervenzusammenbruch** (Balken voll): siehe „Verfolgung, Verwarnungen und Truck (Build 26)“ weiter unten. Man lässt fallen, was man trägt, und wird entweder gejagt oder hat einen kurzen Blackout.
- **Zusatz-Müll zu Fuß:** An manchen Stopps liegt zusätzlich Müll im Vorgarten oder im dunklen Hinterhof. Das Ziel zeigt „+1 extra pickup nearby on foot“. Gleiche Regeln wie beim normalen Müll und eigene Zeilen im Bericht („Extra“). Er bringt Geld, kostet aber Nerven. Losfahren geht erst, wenn niemand mehr etwas trägt.
- **Interaktive Säcke:**
  - **Sack mit Beinen** (Hinterhof): läuft weg, wenn man ihm zu nahe kommt, bis zu 4-mal. Im Lichtkegel der Taschenlampe erstarrt er. Wahre Gestalt: **SCUTTLER**.
  - **Klemmender Deckel:** lange gedrückt halten („Pry open“), von innen klopft es.
  - **Aufgeweichter Sack** („Soggy bag — don't jump“): Man trägt ihn langsamer, und wer springt, zerreißt ihn und muss ihn neu aufheben.
- **Pro Tag:**
  - Day 1: Zusatz-Sack bei Nr. 2 (Vorgarten), Sack mit Beinen hinter Nr. 7, Säcke im Hochhaus (1. und 3. Stock).
  - Day 2: klemmende Tonne mit Funkrauschen hinter Nr. 3, aufgeweichter Sack bei Nr. 5, Sack mit Beinen hinter Nr. 8, ein Sack am zweiten Mülleimer des Spielplatzes, Säcke im Hochhaus. Außerdem eine klemmende Tonne an Stopp 10 und ein aufgeweichter Sack an Stopp 12.

## Fahren und Kartenrand

- Der Truck fährt zusammenhängende Strecken in einem Zug: Er beschleunigt, fährt mit konstanter Geschwindigkeit und bremst nur vor langsameren Abschnitten und am Ziel. Das Straßenquadrat fährt er in kleinen Schritten als eine durchgehende Kurve. Rückwärts setzt er nur an Tonnen und das letzte Stück an die Kippkante.
- **Heimfahrt:** Der Truck fährt durchs Tor, schwenkt nach Westen, macht eine weite Kehre und setzt dann gerade rückwärts an die Kippkante im Süden.
- **Kartenrand:** Die Standard-Grundplatte der Vorlage wird zu dunkler Wiese, die Kachel-Textur wird unsichtbar. Hinter den unsichtbaren Wänden läuft rundum ein Waldgürtel aus Unterholz und Baumkronen. Durch den Nebel ragen ein Wasserturm („HOLLOW LANE“) und ein Funkmast mit blinkendem rotem Licht. Das sind etwa 180 Teile ohne Kollision und ohne Schatten.

## Ton

Alle IDs stehen in `src/shared/Sounds.luau`. Lange Clips werden über `Sounds.Trim` gekürzt. Musik (Build 26, Gruppe `GM_Music`, seit Build 32 auf 0,95 statt 0,6): ein hohler Hintergrundton, leise im Depot und bei der Fahrt, am lautesten am Stopp, und ein sich aufbauender Ton während einer Verfolgung. Quellen: kostenlose Creator-Store-Audios von ProSoundEffects bzw. APMOfficial (von Roblox lizenziert). Der Rückfahrpiepser stammt von Andrewdude302 (öffentlich). Das Pressgeräusch des Müllwagens ist seit Build 32 etwa halb so laut.

## Struktur

```
src/shared/   Layout (Ringstraße, Grundstücke, Route, Hochhaus, Müllberg, Startpunkte), DayConfig, FindCatalog, ScannerCatalog, Sounds
src/server/   GameServer (Crew, Remotes, Validierung, Geld/Shop/Scan), TourState, DepotPresenter,
              FindModels, TruckDriver (2 Sitze), Scanners, WorldBuilder (Ring, Häuser, Spielplatz, Hochhaus, Müllberg), HouseScenes, Ambient
src/client/   GarbageManClient (HUD, Crew-Anzeige, Shop, Untertitel, Effekte, Fenster-Animationen, Ton),
              GarbageManAmbient (Passanten, Mädchen auf der Schaukel), GarbageManDatabase (PC-Terminal)
tools/        make_build.ps1 → build/build.luau
```

Der Server ist autoritativ für Tag, Phase, Stopp, Crew, Träger, Entscheidungen, Quarantäne, Geld, Besitz und Ladungen. Alles liegt nur im Speicher des laufenden Spiels: kein DataStore, kein freies Fahren. Den Verfolger beim Zusammenbruch bewegt der Server.

Nur in Studio gibt es zum Debuggen `ServerStorage.GMDebug` (BindableFunction). Befehle:
- `state`, `crew`, `as k` (handelt als Crew-Mitglied k)
- `goto`: cab, rear, lockerR, find, house i, clock, window, shop, far
- `act`: Depart, PickUp, Compact, Quarantine, ClockOut, Continue, Replay, NewGame, OpenShop, Buy id, Scan id
- `wallet [n]`, `tools`, `plates`, `window`
- `breakdown [variant|none]` (Zusammenbruch auslösen), `chase` (Abstand des Verfolgers), `strike [Grund] [now]` (Verwarnung, `now` = bei der dritten sofort Game over)

## Bekannte offene Punkte

- **Kartengrenze:** Unsichtbare Wände (80 Studs hoch) und eine Decke umschließen Depot und Straße, über die Zäune springt man nicht mehr raus.

- **Beleuchtung (neues Lichtsystem, Build 16):** Das Spiel setzt selbst *Lighting Style = Realistic* (harte, lange Schatten, Lampen bilden Lichtinseln) und *Prioritize Lighting Quality*. Dazu kommen ein kühles, entsättigtes Color Grading (`GM_Grade`), Bloom nur für wirklich helle Lampen, keine Sonnenstrahlen und eine leichte Unschärfe in der Ferne. Von Hand muss nichts mehr eingestellt werden.
- **Kein Eigenleuchten mehr:** Die Spielfigur hat kein eigenes Licht mehr. Im Dunkeln hilft nur die Taschenlampe (L).
- **Pfeilpfad (Tutorial):** Grün leuchtende Pfeile am Boden mit einem pulsierenden Ring am Ziel. Sie führen an Tag 1 zur Kabinentür, am ersten Stopp zum Müllbeutel, dann zum Heck des Trucks und zurück zur Kabine. Später führen sie zur Ausgabetheke, sobald der Shop zum ersten Mal offen ist (bis man ihn einmal geöffnet hat), und zum Heck, wenn eine Reparatur fällig ist. Die Pfeile gibt es nur auf dem eigenen Bildschirm (Client).
- Animationen, die beim Rendern laufen (Pressblech, Klappe, Fernsehflackern, Blinken), habe ich nur im Code geprüft. Studio rendert im Hintergrund nicht, deshalb lassen sie sich über MCP nicht testen. Bitte einmal mit Studio im Vordergrund ansehen.

- **Koop mit 2 echten Clients ist nicht getestet**, auch das Wiederbeleben nicht. Über MCP kann Studio nur einen Spieler starten. Getestet sind die Crew-Logik mit einem Spieler, die Sitze, das Tragen und die beiden Quarantäne-Container. Bitte einmal mit *Clients and Servers*, 2 Spieler, durchspielen.
- Das Antippen per Touch (Prompts, Scanner) wurde nicht mit einem echten Tap geprüft.
- Der Place ist noch nicht umbenannt. Dafür fehlt der Open-Cloud-Scope `universe.place:write`.
- Nach Day 2 ist Schluss, Day 3 ist nicht gebaut.
- Die Sounds wurden auf Laden und Abspielen geprüft, aber nicht angehört.

## Nacht zuhause (Build 18)

- **Ablauf:** Nach Feierabend (oder einem Blackout) und der Nachtsequenz wird die Crew wirklich nach Hause teleportiert. Das Haus hat Schlafzimmer, Flur, Bad und Wohnzimmer mit Küchenecke (ab Build 33 zwei Etagen und Keller, siehe unten).
- **Was nach Hause folgt:** jede Anomalie des Tages, die verdichtet oder verpasst wurde. Gesicherte bleiben in der Quarantäne. Jede zeigt sich in einem Raum und hat ein Gegenmittel, das Geld kostet.
- **Tragegeräusche:** Ein getragener Sack raschelt beim Laufen. Normaler Müll klappert zusätzlich (Dosen, Flaschen), Anomalien rascheln nur.
- **HUD:** Rechts steht die Liste der Anomalien mit Zeichen, Raum, Gegenmittel und Preis, dazu ein Countdown (100 s).
- **Schlafen:** Am Bett kann man schlafen gehen (E). Spätestens nach Ablauf der Zeit schläft man von selbst ein.
- **Jumpscare:** Was dann noch aktiv ist, springt dich an. Licht aus, die wahre Gestalt stürzt auf die Kamera zu, mit Knall, Rauschen, rotem Blitz und Wackeln. Das passiert für bis zu drei Anomalien nacheinander.
- **Folge am nächsten Tag:** Die Angst-Leiste steigt +25 % schneller pro übrig gebliebener Anomalie (höchstens ×2). Das steht auch als Ziel im Depot.
- **Danach:** Morgens im Bett kommt der Schichtbericht. Er enthält jetzt die Zeile „Night at home: x / y countered ($ spent)“.
- Gegenmittel gehen nicht ins Minus. Wer das Geld nicht hat, kann das Gegenmittel nicht nehmen.
- **Dateien:** `src/shared/HomeCatalog.luau` (Anomalien, Gegenmittel, Preise, Zeit) und `src/server/HomeNight.luau` (schaltet Zeichen, Geräusche, Gegenmittel und Jumpscare-Figuren). Das Haus selbst steht in `WorldBuilder.buildHome`.
- **Test im Studio:** `GMDebug:Invoke("act", "HomeNow", "shadow", "cold")` springt direkt in die Nacht zuhause. Dazu gibt es `goto station <variante>`, `act Counter <variante>` und `act Sleep`.
- Die komplette Liste aller Anomalien mit Eigenschaften und Gegenmitteln steht in [ANOMALIEN.md](ANOMALIEN.md).

## Beutel zu Fuß an anderen Häusern

- **Abholen:** Solange der Truck steht, lässt sich der Beutel jedes noch offenen Hauses aufheben. Man trägt ihn zu Fuß zum Truck und entscheidet dort: Presse oder Quarantäne.
- **Weiterfahrt:** Der Truck überspringt Häuser, die schon erledigt sind, und fährt zum nächsten offenen Stopp. Ist alles erledigt, fährt er zurück ins Depot.
- **Anomalien:** Ein Beutel fängt erst an zu piepen, rauschen oder klopfen, wenn jemand aus der Crew näher als 30 Studs herankommt.
- **Risiko:** Weite Wege im Dunkeln lassen die Angst-Leiste steigen.
- Der Tipp an Tag 1, Stopp 3 erklärt das kurz.

## Straßenquadrat, 12 Stopps, Kippkante und Müllberg (Build 23)

- **Karte:** Hollow Lane ist ein Straßenquadrat mit abgerundeten Ecken um die Bag-Busters-Deponie (Mittellinie 192 × 192 Studs, Eckradius 30). Die Fahrbahn besteht aus 160 passgenauen Stücken ohne Spalten.
- **12 Stopps:** drei Grundstücke pro Seite, im Uhrzeigersinn ab der Einfahrt.
  - 10 Häuser. Seit Build 27 sind sie in Fahrtrichtung von 1 bis 10 durchnummeriert (vorher 3, 5, 7 … 12, 10 … 4 aus der alten geraden Straße). Die Vorgärten sind länger als vorher (etwa 37 Studs).
  - **Stopp 2 – Spielplatz** (Nordwest-Ecke): Der Sack steht in einer Tonne gleich hinter dem Tor; dazu zwei Mülleimer an Pfosten, an einem davon kann ein Extra liegen.
  - **Stopp 9 – Hochhaus „Hollow Towers“** (Südost-Ecke): eine Tonne am Bordstein, weitere Säcke auf den Treppenabsätzen.
  - Die Nordost- und die Südwest-Ecke sind kleine Wäldchen.
- **Depot-Rundkurs:** Der Truck parkt mit der Nase zum Tor. Zurück fährt er durchs Tor, schwenkt nach Westen, wendet in einer weiten Kehre und setzt dann ein kurzes, gerades Stück rückwärts an die **Kippkante** im Südzaun.
- **Abladen:** Nur an der Kippkante: am Heck „Unload compactor“ halten.
  - Die Heckklappe schwenkt hoch, die Säcke fliegen einzeln auf den Berg, Staub, Rumpeln.
  - Danach schließt die Klappe, und der Truck rollt von selbst vorwärts auf seinen Stellplatz.
  - Gezählt werden Anzahl und Art. Verdichtete Anomalien bleiben drin („Something stays inside…“) und brechen nachts aus.
  - Wer nicht ablädt, findet den Truck am nächsten Tag noch beladen an der Kippkante und kann dann abladen.
- **Müllberg:** Er liegt hinter der Kippkante in einer Grube mit Erdwällen.
  - Er **wächst mit jedem abgeladenen Sack** und besteht **nur aus gestapelten Säcken** (seit Build 24, keine Kuppel mehr):
    - Jeder Sack hat einen festen Platz. Er liegt am Boden nahe der Abwurfstelle oder auf vier Säcken darunter, je nachdem, was höher und näher ist.
    - So wächst eine Pyramide nach oben und außen, und neue Säcke kommen nur dazu.
    - Bis zu 600 Säcke werden gezeigt. Sie sind begehbar. Kein Bulldozer.
  - Zwei Tafeln zeigen „HEAP: n BAGS“ (zur Straße und zum Hof).
  - Der Stand bleibt über die Tage eines Runs erhalten. Replay setzt ihn auf den Tagesmorgen zurück, New Game auf 0. Keine dauerhafte Speicherung.
- **Backup vor dem Umbau:** Git-Commit `bb5a3b4` auf `main` (Umbau auf Branch `ring-road`) und Roblox-Place-Version 51.

## Leben in Hollow Lane (Build 24)

Nur Atmosphäre. Die Figuren sind keine Pickups, verfolgen niemanden und blockieren nichts. Sie erscheinen nur während der Tour (Driving, AtStop, Return).
- **Passanten:** Bis zu 3 Leute gehen gleichzeitig von einer Haustür zur Tür eines Hauses 1–3 Grundstücke weiter.
  - Sie gehen auf dem äußeren Gehweg zwischen Laternen und Pickups.
  - Sie tauchen nur an Türen auf, die mehr als 45 Studs von der Crew entfernt sind, und verschwinden in der Zieltür.
- **Falsche Passanten:** Höchstens einer zur Zeit. Die Chance pro Spawn liegt an Tag 1 bei 12 %, an Tag 2 bei 25 %, danach bei 35 %.
  - **Rückwärtsgänger:** geht rückwärts, die Animation läuft rückwärts.
  - **Der Große:** blass, gesichtslos, 1,45-fache Größe, Kopf schief, geht langsam. Er verschwindet, wenn man näher als 14 Studs kommt.
  - **Beobachter:** steht reglos unter einer Laterne auf der Innenseite und dreht sich zur Crew. Er verschwindet, wenn man näher als 22 Studs kommt.
- **Mädchen auf der Schaukel** (Spielplatz, gerade Schaukel):
  - **Wann:** alle 12 s eine Chance von 20 / 30 / 40 % (Tag 1 / 2 / später), wenn jemand der Crew 35–110 Studs entfernt ist. Danach 100 s Pause.
  - **Wie:** Sie ist blass, halb durchsichtig, gesichtslos, hat lange dunkle Haare und ein kaltes Leuchten. Sie schaukelt mit Quietschen.
  - **Wann sie verschwindet:** wenn jemand näher als 16 Studs kommt, eine Taschenlampe sie aus bis zu 45 Studs trifft, oder nach 50 s.
  - **Danach:** Die leere Schaukel schwingt langsam aus. In ihrer Nähe (30 Studs) steigt die Angst wie bei einer Anomalie.
- **Technik:** Der Server (`Ambient`) entscheidet, wer wann wo auftaucht, für alle Spieler gleich. Jeder Client (`GarbageManAmbient`) bewegt eigene Kopien ohne Physik.
  - Die Figuren sind R15-Rigs aus `HumanoidDescription` und enthalten keine Skripte.
  - Die Lauf-Animation ist Robloxs eigene R15-Walk-Animation.
- **Startplatte:** Die SpawnLocation der Vorlage lag nach dem Umbau in einem Vorgarten. Sie liegt jetzt unsichtbar und ohne Kollision unter dem Startpunkt im Depot.
- **Debug:** `GMDebug:Invoke("ambient", "normal" | "backwards" | "tall" | "watcher" | "ghost")`

## Incident-Datenbank und Abenddämmerung (Build 25)

- **Zwei PCs:**
  - im Depot: ein alter Röhrenmonitor auf einem Stahlschrank neben der Stempeluhr
  - zuhause: auf einem Schreibtisch im Schlafzimmer
- **Bedienung:** Mit E („Open database“) öffnet sich ein grünes Terminal. Mit [X], Q oder Rücktaste schließt es, ebenso wenn man mehr als 14 Studs weggeht.
- **Reiter:**
  - **INCIDENTS:** jede Anomalie und jeder Fehlalarm des Runs, mit Tag, Adresse, wahrem Namen und Status (CONTAINED, ESCAPED, IN COMPACTOR, MISSED, FALSE ALARM). Der Name steht erst da, wenn man die Anomalie gesehen hat (hinter Glas oder zuhause), sonst UNKNOWN.
  - **SHIFTS:** die Zahlen jedes Tages, die laufende Schicht live.
  - **RUN:** Summen über den ganzen Run, Trefferquote, Lohn, Kontostand, Reparatur und Müllberg.
  - **FILES:** eine Akte pro Anomalie-Art. Sie öffnet sich, sobald eine eingedämmt wurde: Scanner, Erkennungszeichen, was zuhause passiert, Gegenmittel und Preis.
- **Speicher:** nur der laufende Run. New Game löscht alles. Gespeicherte Runs und das Leaderboard sind geplant (ROADMAP FR-4, FR-9).
- **Abenddämmerung:**
  - Im Depot (Intro und Depot-Phase) steht die Sonne gerade unter dem Horizont: Uhr 18:45, rötlicher Dunst, wärmere Farben.
  - Nach „Depart“ wird es in etwa 50 s langsam Nacht, und die Nacht bleibt bis zur nächsten Schicht.
- **Heckschild:** „DON'T COMPACT IF IT MOVES“, einzeilig.
- **Debug:** `GMDebug:Invoke("db")` gibt die Daten der Datenbank als JSON zurück.

## Verfolgung, Verwarnungen und Truck (Build 26)

- **Nervenzusammenbruch** (NERVES voll an einem Stopp):
  - **Gejagt:** Hat man zuhause in der Nacht davor eine Bedrohung nicht abgewehrt, steht ihre wahre Gestalt 40 Studs hinter einem und kommt auf einen zu, etwas langsamer als Gehen, geradewegs durch Zäune und Häuser. Bildschirm: „RUN — THE CAB OR A STREET LAMP“, roter Puls, Verfolgungsmusik. Sicher: in die Cab steigen, oder 20 s unter einer Straßenlaterne bleiben (sie wartet am Rand des Lichts). Danach liegt die Angst bei 50.
  - **Blackout:** Gab es nichts dergleichen, wird es 3 s schwarz („BREATHE“), man kann sich nicht bewegen. Danach Angst 60.
- **Erwischt:** Jumpscare (die Gestalt springt in die Kamera, roter Blitz, ihr Name). Im Koop bleibt man liegen; der Partner belebt einen wieder (E halten, „Revive“), danach Angst 35. Liegt niemand mehr auf den Beinen oder kommt 30 s keine Hilfe, ist der Tag vorbei: „EVERYTHING GOES BLACK“, dann „YOU WAKE UP IN THE DEPOT“. Der Truck steht im Hof, das Tor ist zu. Man stempelt aus; restliche Stopps gelten als „NOT COLLECTED“, der Grundlohn wird anteilig gezahlt. Danach Nacht und Zuhause wie sonst.
- **Verwarnungen** (HUD neben dem Geld: ●○○, auch im RUN-Reiter der Datenbank):
  - erwischt (Tag verloren)
  - Reparatur am Morgen nicht bezahlbar (die Firma zahlt)
  - zwei oder mehr Anomalien an einem Tag verdichtet
  - Die dritte Verwarnung beendet den Run: „TERMINATED“ mit allen Verwarnungen und den Run-Zahlen, nur noch „New run from Day 1“. Beim Erwischtwerden und bei der Reparatur sofort, bei verdichteten Anomalien nach der Nacht. Replay stellt die Verwarnungen vom Morgen wieder her.
- **Einsteigen:** „Get in“ an der Fahrertür setzt nur einen selbst in die Cab. Solo fährt der Truck sofort. Im Koop startet ein Countdown von 10 s („TRUCK LEAVES IN 7“); sitzen alle, geht es sofort los, sonst werden die anderen danach eingeladen. Wer einen Sack trägt, wird abgewartet; geht jemand zu Boden, wird der Countdown abgebrochen. Gilt auch für die Fahrt zurück ins Depot.
- **Kamera:** In der Cab sehen alle den Truck von hinten, auch wer zu Fuß in der Ego-Perspektive spielt; beim Aussteigen geht es zurück.
- **Truck:** Scheinwerfer heller und weiter (Reichweite 70) mit Abblendlicht vor dem Truck; Dachbalken und Rundumleuchte gelb-weiß; Streifen, Kabinenseiten, Schriftzug „BAG“, „UNIT 13“ und Werkzeugkiste gelb. Rücklichter bleiben rot.
- **Scanner:** 3 Ladungen pro Nacht und Scanner. Mit einem Scanner in der Hand bekommt der Sack vor einem (bis ~11 Studs, in Blickrichtung) einen Umriss in der Scannerfarbe; ein Klick scannt genau diesen. Das geht bei jedem noch offenen Sack an jedem Haus und bei den Extras, solange der Truck parkt. Die Anzeige nennt die verbleibenden Ladungen.

## Karten am PC und Flutlicht (Build 28)

- **Incident-Datenbank als Karten:** Der PC im Depot und zuhause zeigt jetzt Kartenstapel statt Terminal-Text:
  - **FILES:** eine Karte pro Anomalie-Art mit drehendem 3D-Bild ihrer wahren Gestalt, Scanner-Art, Anzeichen zuhause und Gegenmittel. Bis eine eingedämmt ist, nur Silhouette; nie gesehen = „LOCKED FILE“ mit „?“. Rückseite: Fallakte (jeder Fund dieser Art).
  - **INCIDENTS:** eine Karte pro Anomalie oder Fehlalarm, neueste zuerst, mit Status-Stempel (CONTAINED, ESCAPED, IN COMPACTOR, MISSED, FALSE ALARM). Rückseite: Bericht.
  - **RUN:** Run-Übersicht mit Verwarnungen, dann eine Karte pro Tag (Rückseite: alle Abholungen des Tages).
  - **Bedienung:** Controller: Stick/Steuerkreuz blättert, LB/RB wechselt den Stapel, A dreht um, B schließt. Tastatur: A/D oder Pfeile, Tab oder 1–3, Leertaste, Q. Maus: Pfeile, Mausrad, Klick auf die Karte. Handy: wischen, tippen. Die Spielfigur steht still, solange der PC offen ist.
  - Die 3D-Modelle legt der Server beim Start in `ReplicatedStorage.GarbageMan.CardModels` ab.
- **Flutlicht:** vier Masten mit je zwei Strahlern in den Ecken des Depothofs (die beiden nördlichen werfen Schatten) und zwei Masten an den hinteren Ecken der Müllgrube.
- **Mondlicht (Build 29):** Nachts steht ein großer Mond etwa 45° hoch am Himmel (Uhrzeit 03:00, 2500 Sterne). Sein kaltes, bläuliches Licht wirft lange Schatten; der Dunst ist etwas dünner, damit er durchscheint. In der Dämmerung im Depot ist das Licht warm-orange und geht beim Losfahren ins Mondlicht über.

## Bewohner und Passanten (Build 30)

- **Bewohner in den Häusern bewegen sich:** Wer auf dem Sofa sitzt, schaut sich langsam um und hebt etwa alle 11 s einen Arm (Fernbedienung, Tasse); wer döst, nickt weiter ein. Wer in der Küche steht, geht hin und her, mit schwingenden Armen und Beinen. Das läuft nur auf dem Client und nur im Umkreis von 120 Studs um die Kamera.
- **Steif bleiben:** der schwarze Schatten hinter den Jalousien (läuft wie bisher), der blasse Starrende (nur der Kopf folgt dir) und die Zwillinge. Dass sie sich als Einzige nicht rühren, ist ein zusätzlicher Hinweis.
- **Passanten ohne Kopf, aber mit Gesicht (behoben in Build 32):** Beim Einblenden blieben die Figuren auf einer winzigen Rest-Transparency stehen (z. B. 0,001), weil kleine Schritte übersprungen wurden. Beim Dynamic Head der Roblox-Standardfigur reicht das, damit die Haut durchsichtig wird und nur das aufgemalte Gesicht bleibt. Jetzt endet das Ein- und Ausblenden immer genau bei 0 bzw. 1.

## Geräteleiste, Spind und neues Haus (Build 33)

- **Geräteleiste statt Roblox-Rucksack:** unten in der Mitte 3 Plätze. Platz 1 ist immer die Taschenlampe, die anderen Plätze füllt man im Depot am **Spind** („Pick equipment“, neben der Theke) mit gekauften Scannern. Der **Utility Belt** im Shop ($50) gibt einen vierten Platz.
  - Wechseln: Tasten 1–4, Platz antippen oder Steuerkreuz links/rechts.
  - **Batterie pro Gerät und pro Spieler:** Jeder Platz hat ein Batteriesymbol mit 3 Zellen. 3 = grün, 2 = gelb, 1 = rot, leer = grau und der Platz wird dunkel. Ein Scan kostet eine Zelle (3 pro Nacht). Bei der Taschenlampe zeigen die Zellen den Akku in Dritteln, die letzte Zelle blinkt, solange sie an ist.
- **Untertitel:** Alltagsgeräusche (Luftbremse, Rückfahrwarner, Motor, Presse, Spind) stehen nicht mehr als Text da. Untertitel für Geräusche sind standardmäßig **aus** und lassen sich mit **C** (oder dem CC-Knopf) einschalten. Wichtige Hinweise erscheinen immer.
- **Kompaktes HUD:** Auf kleinen Bildschirmen (Höhe unter 560) und Touch-Geräten ohne Tastatur ist das Ziel eingeklappt; Antippen klappt es auf. Tipps und Listen sind kürzer.
- **Das Haus ist größer:** zwei Etagen und ein Keller.
  - Erdgeschoss: Arbeitszimmer mit PC, Flur mit Haustür, Thermostat und Garderobe, Bad, Wohnzimmer mit Küche. Eine Tür führt ins Treppenhaus.
  - Obergeschoss: Flur mit Spiegel und Dachluke, Schlafzimmer mit dem Bett (hier endet die Nacht), Kinderzimmer mit Schaukelstuhl und Puppen, Abstellraum.
  - Keller: Heizkessel, schwingende Glühbirne, Regale, tropfendes Wasser, Sicherungskasten.
  - Schwache, flackernde Birnen; alle 6–15 s knarrt, poltert oder schlägt irgendwo im Haus eine Tür. Der leere Schaukelstuhl schaukelt.
  - Man kommt an der Haustür an, aufgewacht wird oben im Schlafzimmer. Zeit zuhause: 150 s.
- **Was man kaufen muss, steht nicht mehr da:** Alle Stationen sind jede Nacht kaufbar, auch fünf **Lockvögel**, die gegen nichts helfen (Dachluke zunageln $8, Sicherungen zurücksetzen $4, Puppen zur Wand drehen $5, Knoblauch übers Bett $6, Weihwasser auf die Kellertreppe $9). Die Liste rechts zeigt nur noch die **Anzeichen**; was hilft, steht in den Akten am PC. Nach einem Kauf kommt nur „…: done.“. Ob es geholfen hat, sieht man daran, dass das Anzeichen aufhört (in der Liste durchgestrichen: „it stopped“).
- **Test im Studio:** `GMDebug:Invoke("own", "scanner")` bzw. `("own", "belt")` gibt einen Scanner oder den Gürtel. `act HomeNow` nimmt nur bekannte Bedrohungen an.
