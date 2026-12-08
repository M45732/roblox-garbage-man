# Entscheidungen — Garbage Man: Do Not Compact

Festgehaltene Entscheidungen, neueste unten. Was hier steht, gilt, bis es ausdrücklich geändert wird. Offene Wünsche stehen in [ROADMAP.md](ROADMAP.md).

## Grundregeln (Start-Prompt, 06.12.2026)

| # | Entscheidung | Status |
|---|---|---|
| G1 | Spielertexte auf Englisch, Kommunikation und Doku auf Deutsch. | gilt |
| G2 | Keine fremden Places ändern; keine Toolbox-Modelle mit unbekannten Skripten. | gilt |
| G3 | Nichts veröffentlichen. Veröffentlichen macht nur der Besitzer selbst (*File → Publish to Roblox*). | gilt |
| G4 | Kein DataStore (keine dauerhafte Speicherung). | **gelockert 07.12.:** Leaderboard und gespeicherte Runs sind gewünscht (FR-4, später). Bis dahin gilt weiter nur der Speicher des laufenden Spiels. |
| G5 | Keine Verfolgungs-KI. | **aufgehoben 07.12.:** Beim Nervenzusammenbruch jagt eine Anomalie von zuhause (V1). Einfach gehalten: geradeaus, ohne Pfadsuche. |
| G6 | Kein freies Fahren, der Truck fährt per Autopilot. | gilt (bestätigt 07.12.), siehe FR-1 |
| G7 | Kein Shop, kein Koop. | **aufgehoben** am 06.12. (siehe E1) |

## Spielmechanik

| # | Datum | Entscheidung |
|---|---|---|
| E1 | 06.12. | Shop mit Scannern und Koop für 2 Spieler sind erlaubt. Geld gibt es nur pro laufendem Spiel. |
| E2 | 06.12. | ~~Angst-Leiste voll → man erstarrt, Blackout, man wacht zuhause auf.~~ **Ersetzt am 07.12. durch V1–V3** (Build 26). |
| E3 | 06.12. | Taschenlampe auf **L**, mit Akku, der jeden Morgen wieder voll ist. Extras zu Fuß und der Sack mit Beinen (erstarrt im Lichtkegel). |
| E4 | 06.12. | Roadmap-Reihenfolge: Phase C = größere Nachbarschaft, Phase D = selbst fahren als Option neben dem Autopiloten. Phase D braucht eine ausdrückliche Freigabe. |
| E5 | 07.12. | **Nacht zuhause:** Die Crew wird wirklich nach Hause teleportiert. Jede Anomalie hat dort ein Gegenmittel, das Geld kostet. Was nicht bekämpft wird, löst einen kurzen Jumpscare aus. |
| E6 | 07.12. | **Gesicherte Anomalien** (Quarantäne) kommen **nicht** mit nach Hause, nur verdichtete oder verpasste. |
| E7 | 07.12. | Beutel lassen sich an **allen** offenen Häusern zu Fuß abholen, solange der Truck parkt. Der Truck überspringt erledigte Häuser. |
| E8 | 07.12. | Normale Säcke klappern beim Tragen, Anomalien rascheln nur. Das ist ein Hinweis zum Hinhören. |

## Ringstraße (07.12.2026)

| # | Entscheidung |
|---|---|
| R1 | **Backup:** Variante (b), ein Git-Repo für `GarbageMan/`. Commit `bb5a3b4` auf `main` entspricht der Roblox-Place-Version 51. Der Umbau läuft auf Branch `ring-road`. |
| R2 | **Sonderplätze:** nur Spielplatz und Hochhaus, kein Baugrundstück. Das ergibt 12 Grundstücke. |
| R3 | Häuser bleiben **eigenständig**, es bleibt bei **10 Stopps** (keine Hauspaare). |
| R4 | **Abladen** ist eine eigene Aktion „Unload compactor“. Gezählt werden Anzahl **und Art** der abgeladenen Säcke. Eine leere Entladung zählt nicht, dieselbe Ladung nur einmal. |
| R5 | Verdichtete Anomalien kommen beim Abladen nicht mit heraus und brechen nachts wie bisher aus. Abladen geht am Ende der Schicht oder am nächsten Morgen. |
| R6 | Der Müllberg wächst pro Entladung um eine Stufe (8 Stufen). Er bleibt über die Tage eines Runs erhalten; Replay setzt auf den Morgen zurück, New Game auf 0. Keine neue dauerhafte Speicherung. |
| R7 | „Befahrbar“ heißt weiterhin **Autopilot**. |
| R8 | Hochhaus **begehbar mit 3 Etagen**; die Beutel dort laufen über das Extra-System. |
| R9 | Keine zweite Map; funktionierende Systeme werden umgebaut, nicht ersetzt. Der Original-Place wird nicht veröffentlicht. |

## Aussehen und Technik

| # | Datum | Entscheidung |
|---|---|---|
| T1 | 07.12. | Firmenname **BAG BUSTERS · Paranormal Waste Removal · Night Shift** mit eigenem Logo, trotz Hinweis auf die Ähnlichkeit zu einer bekannten Marke. |
| T2 | 07.12. | Licht: `LightingStyle = Realistic`, kühles Color Grading. Die Spielfigur leuchtet nicht selbst, nur die Taschenlampe gibt Licht. |
| T3 | 07.12. | Pfeilpfad als Wegweiser am Anfang: einsteigen, erster Beutel, erster Shopbesuch. |
| T4 | 07.12. | Kamera im Truck: In der Ego-Sicht bleibt man in der Ego-Sicht und schaut nach vorn. In der 3rd-Person übernimmt eine eigene Verfolgerkamera hinter dem Truck (Zoom 16–60, drehen mit der rechten Maustaste). |
| T5 | 07.12. | Die Taschenlampe ist ein Modell in der rechten Hand; der Arm hebt sich und zielt in Blickrichtung. |
| T6 | 07.12. | Das Haus hat 6 Fenster, vorbereitet für eine spätere Fenster-Anomalie (FR-2). |
| T7 | 07.12. | Code-Backup auf GitHub (privat): https://github.com/M45732/roblox-garbage-man, Branches `main` und `ring-road`. Gepusht wird nur auf Wunsch. |
| T8 | – | Gespeichert wird nur auf Wunsch (*Save to Roblox*, neue Place-Version), veröffentlicht wird nie automatisch. |
| T9 | 07.12. | Der Zeitablauf (Schichtzeiten, Uhr, Tag/Nacht-Übergang) wird erst **definiert und festgehalten**, noch nicht gebaut. Konzept: [ZEITABLAUF.md](ZEITABLAUF.md). |
| T10 | 07.12. | **Depot-Tor** ist vor und nach der Schicht verschlossen und nur offen, während der Truck unterwegs ist (ab „Start route“ bis er wieder in der Bucht steht). Der Zaun ist ausbruchsicher (unsichtbare Wände bis 22 Studs Höhe). Umgesetzt in Build 22. |
| T11 | 07.12. | Taschenlampe: Lichtkegel und Lampe hängen beim Einschalten an einem ruhigen Punkt an der Schulter (wackeln nicht beim Laufen), zielen ~10° unter die Blickrichtung, breiterer Kegel (72°). |

## Zeitablauf (07.12.2026)

| # | Entscheidung |
|---|---|
| Z1 | Schicht 22:00–02:00, Depot ab 21:30 (erstmal). |
| Z2 | Nach 02:00 kann man keine Säcke mehr einsammeln; beim Einsteigen fährt der Truck direkt zurück ins Depot. |
| Z3 | Uhr im HUD. |
| Z4 | Tagesübergang als Zeitraffer über der Nachbarschaft. |
| Z5 | Wochentage werden angezeigt. |
| Z6 | Uhren als Anomalie-Hinweis: später, Form noch offen. |

| Z7 | Die Schicht beginnt im Depot in der **Abenddämmerung**. Erst nach der Abfahrt wird es in ~50 s langsam Nacht (umgesetzt in Build 25). |

Details: [ZEITABLAUF.md](ZEITABLAUF.md). Uhr, Zeitraffer und Wochentage sind noch nicht gebaut.

## Straßenquadrat und Abladen (07.12.2026)

| # | Entscheidung |
|---|---|
| Q1 | Die Ringstraße wird zum **Quadrat mit abgerundeten Ecken** (ersetzt R-Geometrie; R3–R9 gelten sinngemäß weiter). |
| Q2 | **Spielplatz und Hochhaus sind echte Stopps** (Stopp 2 und 9): 12 Stopps pro Tag. Am Spielplatz stehen Mülleimer. |
| Q3 | Der Weg zu den Häusern ist länger (Vorgarten ~37 statt ~27 Studs). |
| Q4 | **Neues Abladen:** Rundkurs im Depot mit einer weiten Kehre und nur einem kurzen geraden Rückwärtsstück an die Kippkante; Heckklappe schwenkt hoch, Säcke fliegen auf den Berg; danach rollt der Truck vorwärts auf seinen Stellplatz (Nase zum Tor). Abladen geht nur an der Kippkante. |
| Q5 | Der Müllberg **wächst mit jedem Sack**. **Kein Bulldozer.** |
| Q6 | Der Müllberg besteht **nur aus gestapelten Säcken** (statt Kuppel); jeder Sack behält seinen Platz (Build 24). |
| Q7 | **Mehr Leben draußen:** wenige Passanten (Tür zu Tür), ab und an ein falscher (rückwärts, zu groß, Beobachter) und ab und an ein Geistermädchen auf der Schaukel. Nur Atmosphäre, keine Verfolgung (FR-5 bleibt ausgeschlossen). |
| Q8 | Die Template-SpawnLocation wird unsichtbar unter den Depot-Startpunkt gelegt (lag im Vorgarten). |
| Q9 | **Incident-Datenbank auf einem PC** im Depot (neben der Stempeluhr) und zuhause (Schreibtisch im Schlafzimmer), mit den Reitern INCIDENTS, SHIFTS, RUN und FILES (Build 25). |
| Q10 | Heckschild: „DON'T COMPACT IF IT MOVES“, immer einzeilig. |
| Q11 | Statistik nach dem Game Over, Leaderboard und gespeicherte Runs: gewünscht, kommen nach dem PC (FR-4, FR-9). |

## Zusammenbruch, Einsteigen, Game over (07.12.2026, Build 26)

| # | Entscheidung |
|---|---|
| V1 | **Nervenzusammenbruch** (Angst 100 an einem Stopp): Wurde zuhause in der Nacht davor eine Bedrohung nicht abgewehrt, jagt einen ihre wahre Gestalt. Sie erscheint 40 Studs hinter einem und ist etwas langsamer als Gehen (13,5 statt 16). Sicher ist man in der Cab oder 20 s unter einer Straßenlaterne (sie wartet am Rand des Lichts). Gab es keine solche Bedrohung, folgt nur ein Blackout von 3 s, danach Angst 60. |
| V2 | **Erwischt:** Jumpscare. Im Koop bleibt man an der Stelle liegen und kann wiederbelebt werden (30 s). Liegt niemand mehr auf den Beinen, ist der Tag vorbei: Man wacht in der verschlossenen Deponie neben dem Truck auf und stempelt dort aus. Restliche Stopps gelten als verpasst. |
| V3 | **Einsteigen im Koop:** Jeder steigt selbst ein, niemand wird sofort hineinteleportiert. Der Erste startet einen Countdown von 10 s, danach werden die anderen eingeladen (wer gerade einen Sack trägt, wird abgewartet). Solo fährt der Truck sofort. |
| V4 | **Letzte Fahrt heim:** dieselbe Regel. Bedingung für das Weitergehen ist, dass der Truck in der Deponie steht, nicht wo die Spieler sind. Das trägt auch einen späteren Ausfall des Trucks (zu Fuß hin oder Abschlepper). |
| V5 | **Game over = drei Verwarnungen.** Eine Verwarnung gibt es fürs Erwischtwerden (Tag verloren), für eine Reparatur, die man nicht bezahlen kann (die Firma zahlt), und für zwei oder mehr verdichtete Anomalien an einem Tag. Bei der dritten: „TERMINATED“ mit Run-Bericht, nur noch „New run“. Alle Tage überstanden = Vertrag erfüllt. |
| V6 | **Kamera:** In der Cab sehen alle den Truck von hinten (auch aus der Ego-Perspektive); beim Aussteigen geht es zurück in die Ego-Perspektive. |
| V7 | **Truck:** hellere Scheinwerfer mit Abblendlicht, Dachbalken, Rundumleuchte und Akzente gelb statt rot. Rücklichter bleiben rot. |
| V8 | **Scanner:** 3 Ladungen pro Nacht. Liegende Säcke sind scanbar, wenn man davor steht; mit Scanner in der Hand bekommt der Sack vor einem einen Umriss in der Scannerfarbe. |
| V9 | **Musik:** zwei Tonflächen von ProSoundEffects: ein hohler Hintergrundton (9114228148) und ein sich aufbauender Ton während einer Verfolgung (9114226992). |
| V10 | **Hausnummern** in Fahrtrichtung von 1 bis 10 (Build 27). Die alte Folge 3, 5 … 12 … 4 stammte von der geraden Straße mit zwei Seiten. |
| V11 | **PC als Karten statt Terminal** (Build 28): Stapel FILES (eine Karte pro Anomalie-Art mit drehendem 3D-Bild der wahren Gestalt, Silhouette bis eingedämmt, „?“ bis gesehen), INCIDENTS (eine Karte pro Fund) und RUN (Run, jeder Tag, Verwarnungen). Mit Controller blätterbar; Karte umdrehen zeigt die Rückseite mit Details. |
| V12 | **Flutlicht in der Deponie** (Build 28): vier Masten in den Hofecken, zwei am Müllberg. |
| V13 | **Mondlicht** (Build 29): Die Nacht steht auf 03:00, der Mond etwa 45° hoch und groß am Himmel, mit kaltem, bläulichem Licht und langen Schatten. In der Dämmerung ist das Licht warm-orange. |
| V14 | **Bewohner bewegen sich** (Build 30): Sitzende schauen sich um und heben ab und zu einen Arm, Stehende gehen in der Küche hin und her. Die falschen Bewohner (Schatten, Starrender, Zwillinge) bleiben steif, das ist Teil des Hinweises. |
| V15 | **Passanten ohne Kopf, aber mit Gesicht** (Build 32): Ursache war ein Fehler beim Einblenden. `setAlpha` übersprang Schritte unter 0,01, deshalb blieben die Figuren auf einer Rest-Transparency (z. B. 0,001) statt auf genau 0 stehen. Beim Dynamic Head der Standardfigur macht schon dieser Rest die Haut durchsichtig, nur das aufgemalte Gesicht blieb sichtbar. Jetzt werden 0 und 1 immer genau gesetzt. Die Umwege aus Build 30 (Ersatzkopf) und Build 31 (Kopf nur an/aus, Gesichtstextur weg) sind wieder entfernt; das Geistermädchen ist unverändert. |
| V16 | **Geräteleiste** (Build 33): eigene Leiste statt Roblox-Rucksack, 3 Plätze (Platz 1 Taschenlampe). Scanner wählt man am Spind im Depot aus; der Utility Belt ($50) gibt +1 Platz. |
| V17 | **Batterie pro Gerät und pro Spieler:** Batteriesymbol mit 3 Zellen (grün/gelb/rot, leer = grau). Scanner: 1 Zelle pro Scan. Taschenlampe: Akku in Dritteln, die letzte Zelle blinkt. |
| V18 | **Untertitel:** Schalter (C), Standard aus. Alltagsgeräusche ohne Text. Wichtige Hinweise sind immer zu sehen. |
| V19 | **Mobiles HUD:** kompakt bei kleiner Höhe oder Touch ohne Tastatur; Ziel zum Aufklappen antippen. |
| V20 | **Zuhause: zwei Etagen und Keller**, gruseliger (schwache flackernde Birnen, Geräusche aus anderen Räumen, Schaukelstuhl, schwingende Birne, Tropfen). Ankunft an der Haustür, Bett oben. 150 s. |
| V21 | **Kaufen zuhause ist nicht offensichtlich:** alle Stationen jede Nacht kaufbar, dazu 5 Lockvögel ohne Wirkung. Die Liste zeigt nur Anzeichen; was hilft, steht in den Akten am PC. Rückmeldung nach dem Kauf ist neutral. |

