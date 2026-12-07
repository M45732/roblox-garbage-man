# Zeitablauf — Konzept (abgestimmt, noch nicht umgesetzt)

Stand: 07.12.2026. Dieses Dokument legt fest, wie ein Spieltag zeitlich abläuft, ob es eine Uhr im Spiel gibt und wie Tag und Nacht ineinander übergehen. **Es ist ein Vorschlag zum Abstimmen; im Spiel ist davon noch nichts gebaut.** Die offenen Fragen stehen am Ende. Bestätigte Punkte werden in [ENTSCHEIDUNGEN.md](ENTSCHEIDUNGEN.md) übertragen.

## Ist-Zustand (Build 21)

- Der Himmel steht immer auf **00:30** (`Lighting.ClockTime = 0.5` in `WorldBuilder.setupLighting`). Es gibt keine laufende Uhr.
- Ablauf heute:
  1. Depot
  2. Tour mit 10 Stopps
  3. Ausstempeln
  4. „THAT NIGHT…“-Sequenz (8–12 s)
  5. zuhause (Titel „HOME · 03:13“, der Wecker zeigt fest 03:13, 100 s)
  6. Schlafen
  7. „MORNING“ im Bett mit Schichtbericht
  8. wieder im Depot, wieder Nacht
- Texte sprechen von „morning“ (Reparatur, Akku, Replay), obwohl es draußen dunkel ist. Das passt nicht zusammen.

## Ziel

Ein Spieltag soll sich wie ein echter Tag eines Nachtschicht-Müllmanns anfühlen:
- **Abend:** Dienstbeginn in der Dämmerung.
- **Nacht:** die Tour.
- **Spät nachts:** zuhause.
- **Morgen:** schlafen und aufwachen.
- **Tag:** im Zeitraffer, Sonne auf und wieder unter.
- **Nächster Abend:** nächste Schicht.

Die Uhr gibt Orientierung und Atmosphäre. Die Spielzeit pro Tag soll ungefähr gleich bleiben.

## Vorgeschlagener Tagesablauf

| Spielzeit | Phase (Code) | Was passiert | Himmel / Licht |
|---|---|---|---|
| **21:30** | `Depot` | Ankunft im Depot: Shop, Reparatur, Abladen, Ziele. Die Uhr steht, bis die Tour startet. | Sonne gerade untergegangen, Himmel dunkelblau, erste Laternen an |
| **22:00** | `Driving` | **Schichtbeginn** mit „Depart“. Ab hier läuft die Uhr. | Übergang in die Nacht (bis ~22:30 ganz dunkel) |
| 22:00–02:00 | `Driving` / `AtStop` | Tour über 10 Stopps, Extras zu Fuß, Hochhaus | Nacht, Mond, Nebel; Laternen sind die Lichtinseln |
| **02:00** | `Return` | **Sollende der Schicht.** Rückfahrt ins Depot, Abladen. | tiefe Nacht |
| ~02:30 | `Night` | Ausstempeln, „THAT NIGHT…“, wahre Gestalten, Ausbrüche | tiefe Nacht |
| **03:13** | `Home` | Zuhause (der Wecker zeigt dann wirklich die Uhrzeit). Gegenmittel, 100 s. | Nacht; durch die Fenster nur Dunkel |
| ~03:30 | `Home` → Schlaf | Einschlafen (Bett oder Zeit abgelaufen), danach Jumpscares | Licht aus |
| **06:45** | `Home` (Morgen) | Aufwachen im Bett, Morgenlicht durch das Schlafzimmerfenster, Schichtbericht | Sonnenaufgang, warmes, flaches Licht |
| 07:00–21:30 | Übergang | **Zeitraffer** (6–8 s): Die Sonne zieht über die Nachbarschaft und geht unter. Titel „DAY 2 — …“. | Tag → Abendrot → Dämmerung |
| **21:30** | `Depot` | nächster Tag beginnt | Dämmerung |

Folge für die Texte: Was heute „am Morgen“ passiert (Reparatur der Presse, Akku voll, Abladen vergessen, Replay „wie am Morgen“), heißt dann **„vor der Schicht“**. Der Schichtbericht bleibt am Morgen im Bett.

## Wie die Uhr läuft (Vorschlag: Mischform)

| Variante | Prinzip | Vorteil | Nachteil |
|---|---|---|---|
| A — Echtzeit-Skala | feste Rate, zum Beispiel 1 echte Minute = 20 Spielminuten | einfach, die Uhr wirkt echt | Wer langsam spielt, ist um 06:00 noch unterwegs; das schafft Zeitdruck |
| B — Fortschritt | jeder erledigte Stopp schiebt die Uhr um ~24 min | passt immer genau zu 22:00–02:00, kein Zeitdruck | Die Uhr steht, solange man nichts tut, das wirkt künstlich |
| **C — Mischform** | Die Uhr läuft mit fester Rate, aber nur während der Tour. Ein Fortschrittsziel pro Stopp bremst oder beschleunigt sie leicht, damit sie nahe 02:00 endet. | wirkt echt, kaum Zeitdruck | etwas mehr Logik |

- **Empfehlung:** C ohne harte Strafe.
- Wer deutlich überzieht, sieht „OVERTIME“, und die Uhr läuft weiter (zum Beispiel 02:40). Optional kostet das Nerven oder Geld; **das ist eine offene Entscheidung**.
- Nach Schichtende springt die Uhr in den Sequenzen auf feste Zeiten (02:30, 03:13, 06:45). So bleibt der Ablauf gleich, egal wie lange die Tour dauerte.

## Braucht es eine Uhr im Spiel? — Ja, aber dezent

- **HUD:** kleine Digitalanzeige oben neben „DAY 1 · STOP 3/10“, etwa „23:41“. Optional erscheint sie nur beim Blick auf die Armbanduhr (Taste) für mehr Immersion; **offene Entscheidung**.
- **Uhren in der Welt:**
  - Wanduhr im Depot
  - Uhr im Armaturenbrett des Trucks
  - der Wecker zuhause (zeigt dann die echte Spielzeit statt fest 03:13)
- **Für den Horror nutzbar** (Idee für später, passt zu Tag 3):
  - Uhren in der Nähe einer Anomalie bleiben stehen oder springen auf **03:13**.
  - Die Hausnummer-„13“-Verfremdung gibt es schon.
  - Eine Uhr läuft rückwärts.

## Himmel und Licht

- `Lighting.ClockTime` folgt der Spieluhr.
  - Zwischen etwa 22:30 und 05:30 bleibt es voll dunkel. Das heutige Realistic-Licht mit Nebel, Grading und Laternen bleibt der Nacht-Look.
  - Dämmerung und Morgen bekommen eigene Werte (Ambient, Nebelfarbe, Atmosphere), damit es nicht einfach heller wird, sondern die Stimmung kippt.
- **Laternen:** bleiben nachts an. Sie gehen ab ~06:00 aus und um 21:30 an (in der Dämmerung flackern sie an).
- **Mond:** in der Nacht sichtbar. Er hilft auch der Fenster-Anomalie (FR-2), damit man draußen eine Gestalt erkennt.
- **Zeitraffer:** wird auf allen Clients lokal abgespielt (der Server setzt nur Start- und Zielzeit). Zuhause sieht man ihn durch das Schlafzimmerfenster, danach folgt ein Schwenk über die Nachbarschaft.

## Koop, Replay, Sonderfälle

- **Eine Uhr für alle:** Der Server führt die Zeit, die Clients zeigen sie nur an.
- **Replay:** zurück auf 21:30 desselben Tages. **New Game:** Tag 1, 21:30.
- **Blackout** (alle erstarrt): Die Uhr springt auf die „THAT NIGHT…“-Zeit, dann weiter wie gewohnt.
- **Ausbrüche:** Sie stehen „vor der Schicht“ in der Dämmerung am Ring statt am „Morgen“.

## Technische Umsetzung (später)

- Neues Shared-Modul `TimeCatalog`: Uhrzeiten der Phasen, Rate, Lichtwerte pro Tageszeit.
- **Server** (`GameServer`): Attribut `GM_Clock` (Minuten seit Mitternacht) und `GM_ClockRate` an einem Objekt in ReplicatedStorage; setzt `Lighting.ClockTime` und schaltet die Laternen.
- **Client:** interpoliert die Uhr flüssig zwischen den Updates; HUD-Anzeige, Weltuhren, Zeitraffer-Sequenz.
- **WorldBuilder:** Wanduhr im Depot, Uhr im Armaturenbrett, Wecker mit dynamischem Text, Mond.
- **Texte:** „morning“ → „before the shift“, wo es um das Depot geht.
- Kein DataStore nötig; alles läuft wie bisher nur im laufenden Spiel.

## Entscheidungen (07.12.2026)

| # | Frage | Antwort |
|---|---|---|
| 1 | Schichtzeiten 22:00–02:00, Depot ab 21:30 | **passt erstmal so** |
| 2 | Zeitdruck | **Ja:** Ist die Schichtzeit (02:00) abgelaufen, kann man **keine Müllsäcke mehr einsammeln**. Sobald alle einsteigen, **fährt der Truck direkt nach Hause** (ins Depot). Was nicht eingesammelt ist, gilt als verpasst (folgt also nach Hause, falls es eine Anomalie war). |
| 3 | Uhr | **im HUD** (erstmal kein Armbanduhr-Blick) |
| 4 | Zeitraffer | **über der Nachbarschaft** |
| 5 | Wochentage | **ja** (zum Beispiel „MONDAY NIGHT“) |
| 6 | Uhren als Anomalie-Hinweis | **ja, später**: für eine eigene Anomalie oder als Erweiterung einer bestehenden; noch offen |

Folgen für die Umsetzung:
- Die Mischform (Variante C) bleibt. **02:00 ist jetzt eine harte Grenze.** Ab dann sind die Abhol-Prompts aus, Extras inklusive.
- Der Truck fährt nur noch zurück, wenn alle drin sind. Die HUD-Uhr warnt vorher (zum Beispiel ab 01:30 gelb, ab 01:50 rot).
- Das Depot-Tor ist vor und nach der Schicht verschlossen (umgesetzt in Build 22, siehe [ENTSCHEIDUNGEN.md](ENTSCHEIDUNGEN.md) T10).

## Ursprüngliche Fragen (beantwortet)

1. Passen die Schichtzeiten **22:00–02:00** (Depot ab 21:30)?
2. **Zeitdruck:** keine Strafe, nur Atmosphäre, oder Überstunden mit Folgen (Nerven, Lohnabzug)?
3. **Uhr im HUD** immer sichtbar, oder nur per Blick auf die Armbanduhr?
4. **Zeitraffer** im Schlafzimmer durchs Fenster, über der Nachbarschaft, oder beides?
5. **Wochentage** anzeigen (zum Beispiel „MONDAY NIGHT“) oder nur „DAY 1, 2, …“?
6. Sollen Uhren als **Anomalie-Hinweis** genutzt werden (stehen bleiben, 03:13)?
