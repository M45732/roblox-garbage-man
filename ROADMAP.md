# Roadmap — Garbage Man: Do Not Compact

Stand: 08.12.2026, Build 33, Branch `ring-road`. Entscheidungen mit Datum stehen in [ENTSCHEIDUNGEN.md](ENTSCHEIDUNGEN.md), alle Anomalien in [ANOMALIEN.md](ANOMALIEN.md).

Status: ✅ fertig · 🔧 in Arbeit / offen · 💡 Idee · ⛔ ausgeschlossen (nur nach ausdrücklicher Freigabe)

## Bisher erledigt

| Phase | Inhalt | Status |
|---|---|---|
| A — Prototyp | Tag 1: Route mit 10 Stopps, Autopilot-Truck, Presse vs. Quarantäne, Fensterszenen, Schichtbericht | ✅ |
| B — Ausbau | Tag 2, Scanner-Shop, Sounds, 2-Spieler-Koop (Crew, 2 Sitze, Wiederbeleben), Angst-Leiste, Taschenlampe, Extras zu Fuß, Sack mit Beinen | ✅ |
| Nacht | wahre Gestalten hinter Glas, Ausbrüche, Reparatur | ✅ |
| Zuhause | Teleport nach Hause, Gegenmittel gegen Geld, Jumpscare, „shaken“ am Folgetag | ✅ |
| C — Größere Nachbarschaft | Ringstraße mit 12 Grundstücken, Spielplatz, begehbares Hochhaus, Depot-Einfahrt, Abladen auf den Müllberg | ✅ (Branch `ring-road`) |
| Polish 07.12. | BAG-BUSTERS-Look, Pfeilpfad, Realistic-Licht, Verfolgerkamera im Truck, Flackern behoben, Fenster im Haus, Taschenlampe in der Hand | ✅ |
| Straßenquadrat 07.12. | Quadrat mit abgerundeten Ecken, 12 Stopps (Spielplatz + Hochhaus), längere Vorgärten, Depot-Rundkurs mit Kippkante, Abladeszene, wachsender Müllberg | ✅ (Build 23, Branch `ring-road`) |
| Leben 07.12. | Müllberg aus gestapelten Säcken, Passanten, falsche Passanten, Mädchen auf der Schaukel, Startplatte ins Depot | ✅ (Build 24, Branch `ring-road`) |
| Datenbank 07.12. | PC mit Incident-Datenbank (Depot + zuhause), Abenddämmerung im Depot, Heckschild neu | ✅ (Build 25, Branch `ring-road`) |
| Verfolgung 07.12. | Zusammenbruch mit Verfolgung oder Blackout, Jumpscare, Wiederbeleben, Aufwachen im Depot, 3 Verwarnungen = Game over, Einsteigen mit Countdown, Verfolgerkamera für alle, gelbe Lichter, Scanner mit 3 Ladungen und Umriss, Musik | ✅ (Build 26, Branch `ring-road`) |
| Karten 07.12. | Hausnummern 1–10 in Fahrtrichtung, PC-Datenbank als blätterbare Anomalie-Karten (Controller), Flutlichtmasten in der Deponie | ✅ (Build 27/28, Branch `ring-road`) |
| Geräte & Haus 08.12. | Geräteleiste mit Batterie pro Gerät, Spind, Utility Belt, Untertitel-Schalter, kompaktes Handy-HUD, Haus mit zwei Etagen und Keller, Lockvögel zuhause | ✅ (Build 33, Branch `ring-road`) |

## Als Nächstes (Vorschlag, Reihenfolge offen)

1. 🔧 **Selbst ansehen und spielen:** Kamera, Taschenlampe, Fenster und Ringstraße sind nur per Skript geprüft (Studio liefert keine Screenshots).
2. 🔧 **Koop mit 2 echten Clients testen** (*Test → Clients and Servers*), auch das Wiederbeleben.
3. 🔧 **`ring-road` nach `main` übernehmen**, sobald der Stand passt.
4. 💡 **Fenster-Anomalie zuhause** (siehe unten). Das Haus ist dafür vorbereitet.
5. 💡 **Tag 3** mit neuen Mechaniken (siehe unten).
5a. 💡 **Zeitablauf und Uhr** (FR-8): Konzept in [ZEITABLAUF.md](ZEITABLAUF.md), abgestimmt (siehe ENTSCHEIDUNGEN Z1–Z6), bereit zum Bauen.
6. 💡 **Veröffentlichen** (nur durch dich: *File → Publish to Roblox*).

## Feature-Requests

### FR-1 Selbst fahren (Phase D) — ⛔ noch nicht freigegeben

Wunsch: den Müllwagen selbst steuern statt nur Autopilot. Freies Fahren ist seit dem Start-Prompt ausgeschlossen und muss ausdrücklich freigegeben werden. Bei der Ringstraße hast du am 07.12. entschieden: weiterhin Autopilot.

**Mögliche Varianten**

| Variante | Beschreibung | Aufwand | Einschätzung |
|---|---|---|---|
| A — Optionaler Fahrmodus | Autopilot bleibt Standard. Der Fahrer kann auf „Manuell“ schalten (Gas, Bremse, Lenken); zum Einparken an Tonne und Bucht übernimmt eine Einparkhilfe. | mittel–hoch | **Empfehlung**: geringstes Risiko für die bestehende Spielmechanik |
| B — Spurgebunden | Der Truck bleibt auf der Ring-Spur. Der Spieler steuert nur Tempo, Halten und Rückwärtsfahren; Lenken übernimmt das Spiel. | mittel | sicher, aber weniger „echtes Fahren“ |
| C — Volles freies Fahren | physikalisches Fahrzeug (VehicleSeat oder Constraints), überall frei | hoch | größte Freiheit, größtes Risiko |

**Risiken**

- **Physik und Stabilität:** Der Truck ist heute verankert und wird per CFrame bewegt. Mit Physik kann er an Bordsteinen hängen bleiben, kippen, durch Teile rutschen oder in Häuser fahren. Nötig wären ein Reset-Knopf, ein Tempolimit, unsichtbare Leitplanken und ein niedriger Schwerpunkt.
- **Spielmechanik hängt am Einparken:** Abholen, Rückwärtssetzen an Tonnen, Quarantäne-Container links und rechts, Entladebucht und Heck-Aktionen gehen alle von einer exakten Parkposition aus. Mit freiem Fahren braucht jeder Stopp eine Zone mit Einschnappen oder Einparkhilfe, sonst sind Aktionen unerreichbar.
- **Koop und Netzwerk:** Der Fahrer braucht die Netzwerk-Ownership. Der Beifahrer sieht den Truck dann mit Verzögerung; Ruckeln und Abstand zwischen Figur und Sitz sind möglich. Offen ist auch, was passiert, wenn der Fahrer aussteigt, ins Spiel kommt oder geht oder erstarrt.
- **Kamera:** Die neue Verfolgerkamera ist für den Autopiloten gebaut. Beim Selbstfahren braucht es eine andere Dämpfung, sonst wird einem übel und die Sicht nach hinten beim Rückwärtsfahren ist schlecht.
- **Balance und Angst:** Die Angst-Leiste sinkt im Fahrerhaus. Wer langsam fährt, kann sich ausruhen. Die Route ist nicht mehr festgelegt, Tipps und Pfeilpfad müssten angepasst werden.
- **Horror-Tempo:** Der Autopilot erzwingt ruhige Fahrten, freie Steuerung kann Spannung und Timing der Szenen zerstören (Fensterszenen, Ausbrüche am Morgen).
- **Steuerung:** Tastatur, Gamepad und Touch brauchen je eigene Belegung. Auf dem Handy ist Lenken plus Kamera schwer.
- **Aufwand und Folgefehler:** TruckDriver, Route (Layout), Abhol- und Stopp-Logik (TourState) und Tests müssten umgebaut werden. Der funktionierende Autopilot darf nicht kaputtgehen.

**Vorschlag:** zuerst Variante B oder A als Prototyp auf eigenem Branch, nur auf dem Ring, mit Einparkhilfe an Stopps und Bucht. Autopilot bleibt Standard und Fallback.

### FR-2 Fenster-Anomalie zuhause — 💡

Etwas steht nachts draußen vor einem der 6 Fenster und schaut herein. Gegenmittel zum Beispiel: Vorhang zuziehen, ohne hinzusehen.

- **Vorbereitet:** Tag `GM_HomeWindow` mit `WindowId` und `OutsideCF`, dazu ein versteckter `WindowCurtain` je Fenster (WorldBuilder.buildHome).
- **Noch offen:**
  - Spur am Fundort
  - Art und Scanner (neue Art oder Spectral?)
  - Hinweis im Fenster eines Hauses an der Route
  - wahre Gestalt
  - Preis
  - an welchem Tag sie vorkommt
- **Risiken:**
  - Die Fenster liegen außen, jemand muss sie aktiv anschauen. Der Hinweis muss deutlich genug sein, ohne den Schreck vorwegzunehmen.
  - Die Gestalt draußen braucht Licht (Mondlicht oder Lampe), sonst sieht man sie in Realistic nicht.

### FR-3 Tag 3 — 💡

Ideen aus früheren Runden:
- **Lügende Fenster:** Die Fensterszene passt nicht zum Beutel.
- **Doppel-Anomalien:** zwei Arten in einem Sack, nur ein Scanner zeigt sie.
- **Wiederkehrende Anomalien:** Ausgebrochene sitzen wieder in einer Tonne.
- **Verschobene Straße:** ein Haus steht plötzlich woanders, oder die Hausnummer stimmt nicht.

Risiko: Mehr Täuschung kann sich unfair anfühlen. Jede neue Regel braucht einen lesbaren Hinweis.

### FR-4 Dauerhafter Fortschritt (DataStore) — 💡 gewünscht (07.12.), noch nicht gebaut

Geld, Scanner, Müllberg und die Incident-Datenbank liegen nur im Speicher eines laufenden Spiels. Gewünscht sind jetzt (Entscheidung Q11):
- **gespeicherte Runs:** abgeschlossene Runs mit allen Statistiken, auch pro Tag
- **Leaderboard** (FR-9)

Das braucht einen DataStore (G4 ist dafür gelockert).

Risiken, falls doch gewünscht:
- Datenverlust oder Duplikate bei Abstürzen
- API-Limits
- eine Migration bei jeder Änderung am Spielstand
- Testen braucht veröffentlichte Places

### FR-9 Leaderboard und Run-Statistik — 💡 gewünscht

- **Nach dem Game Over:** ein Bildschirm „Run Report“ mit allen Statistiken, mit denselben Daten wie die Incident-Datenbank.
- **Leaderboard:** zum Beispiel nach eingedämmten Anomalien, Trefferquote, Lohn und überstandenen Tagen. Eine Bestenliste im Spiel (Tafel im Depot) und/oder eine Roblox-Leaderstats-Spalte.
- **Offen:**
  - Wonach wird gerankt?
  - Pro Spieler oder pro Crew (Koop)?
  - Gibt es ein Wochen-Leaderboard?
- **Risiken:**
  - DataStore-Limits und Datenverlust (siehe FR-4)
  - Cheaten über manipulierte Clients ist kaum möglich, weil der Server alles zählt
  - Testen braucht einen veröffentlichten Place mit aktivierten API-Diensten

### FR-5 Verfolgungs-KI — ✅ einfach umgesetzt (Build 26, V1)

Nur beim Nervenzusammenbruch und nur durch eine Bedrohung, die man zuhause nicht abgewehrt hat. Der Verfolger läuft geradeaus durch Zäune und Häuser (keine Pfadsuche) und meidet das Licht der Straßenlaternen. Die ausgebrochenen Gestalten aus dem Müllwagen schauen weiter nur zu.

Offen:
- Pfadsuche, falls das Durch-Wände-Laufen stört
- mit 2 echten Clients testen (Liegen, Wiederbeleben, Countdown)

### FR-6 Mehr als 2 Spieler — 💡

Truck, Sitze, Quarantäne-Container, Wiederbeleben und Balance sind für 2 Spieler gebaut.

Risiken:
- Mit mehr Spielern sind Stopps sofort erledigt, die Angst verliert an Wirkung.
- Es braucht mehr Sitze.

### FR-7 Taschenlampe beim Partner aimt nach oben und unten — 💡

Die Neigung des eigenen Arms folgt der Kamera. Beim Partner zeigt der Arm fest leicht nach unten, weil die Blickrichtung nicht übertragen wird.

Lösung: Neigung als Attribut mit wenigen Updates pro Sekunde senden.

Risiko: etwas mehr Netzwerkverkehr.

### FR-8 Zeitablauf, Uhr, Tag und Nacht — 💡 abgestimmt (Z1–Z6), noch nicht gebaut

Die Schicht hat feste Uhrzeiten (Vorschlag 22:00–02:00). Danach geht es nach Hause (03:13) und schlafen. Morgens ist Sonnenaufgang, dann folgt ein Zeitraffer durch den Tag, und mit Sonnenuntergang beginnt die nächste Schicht. Dazu kommen eine dezente Uhr im HUD und Uhren in der Welt. Details und offene Fragen: [ZEITABLAUF.md](ZEITABLAUF.md).

Risiken:
- **Zeitdruck** verändert das Spielgefühl. Deshalb lautet der Vorschlag: Mischform ohne harte Strafe.
- **Licht:** Tag- und Dämmerungslicht müssen für Realistic eigens abgestimmt werden. Sonst wirkt der Horror-Look tagsüber flach, oder der Zeitraffer sieht billig aus.
- **Texte und Logik:** Alles mit „morning“ (Reparatur, Akku, Replay, Ausbrüche) muss auf „vor der Schicht“ umgestellt werden.
- **Prüfen:** Visuelles lässt sich über MCP kaum prüfen. Du musst es dir ansehen.

## Bekannte offene Punkte und Risiken

- Visuelles (Kamera, Animationen, Fenster, Taschenlampe) ist nur per Skript geprüft.
- Koop mit 2 Clients und Touch-Bedienung sind ungetestet.
- Der Name **BAG BUSTERS** ist bewusst gewählt. Hinweis: Er erinnert an eine bekannte Marke. Vor einer Veröffentlichung prüfen.
- Der Place ist nicht umbenannt (Open-Cloud-Scope `universe.place:write` fehlt).
- `build/build.luau` (Installer) wird mit `tools/make_build.ps1` erzeugt (zuletzt Build 23).
- Ein Kommentar in `DayConfig.luau` beschreibt noch die alte gerade Straße.
