# Anomalien – Übersicht (Stand Build 23, 07.12.2026)

Alle Müllbeutel sehen gleich aus. Eine Anomalie erkennt man nur
- an ihrem **Verhalten** am Fundort,
- am **Fenster des Hauses** (Fensterszene) oder
- mit dem passenden **Scanner** (ab Tag 2 im Shop).

Was mit einer Anomalie passiert:
- **Quarantäne (gesichert):** Nachts zeigt sie hinter dem Quarantäne-Fenster ihre **wahre Gestalt**. Sie bleibt dort und kommt **nicht** mit nach Hause.
- **Presse (verdichtet):** Sie bricht über Nacht aus der Presse aus. Morgens ist eine Reparatur fällig, und sie **folgt der Crew nach Hause**.
- **Verpasst** (nicht eingesammelt, zum Beispiel der weggelaufene Sack): Sie folgt ebenfalls nach Hause.

Quellen der Werte: `src/shared/FindCatalog.luau`, `ScannerCatalog.luau`, `HomeCatalog.luau`, `DayConfig.luau` sowie `src/server/FindModels.luau`, `HouseScenes.luau` und `HomeNight.luau`.

## Gesamttabelle

| Anomalie (Fund) | Variante | Art → Scanner | Verhalten am Fundort | Hinweis im Fenster | Wahre Gestalt | Zuhause: Zeichen (Raum) | Gegenmittel (Preis) |
|---|---|---|---|---|---|---|---|
| Bag with a moving shadow | `shadow` | Spectral → **Ghost Scanner** ($60) | Der Beutel liegt still, aber sein Schatten bewegt sich. | Gestalt läuft auf und ab (`pacer`) oder bleicher Beobachter (`stare`) | **GHOST**: schwebende, schimmernde Gestalt mit leeren Augen | Schattengestalt am Ende des Flurs, Gemurmel (Flur) | **Salzlinie** an der Haustür ($10) |
| Bag with a cold spot | `cold` | Spectral → **Ghost Scanner** | Die Taschenlampe stottert, der Atem wird sichtbar, kalter Nebel am Beutel. | Bleicher Beobachter (`stare`) oder Frost am Fenster (`frost_light`) | **FROST WRAITH**: dünne Eisgestalt, weiße Augen, Eiszapfen | Frost am Wohnzimmerfenster, Wind (Wohnzimmer) | **Heizung hochdrehen** am Thermostat im Flur ($12) |
| Bag imitating the reverse beeper | `beeper` | Electronic → **Frequency Scanner** ($45) | Piept wie der Rückfahrwarner des Trucks. | Licht blinkt im Piep-Takt (`blink`, an Tag 2 schwächer: `blink_subtle`) | **MIMIC**: Tonne mit Zähnen und blinkendem rotem Auge | Etwas im Schlafzimmer piept nach (Schlafzimmer) | **White-Noise-Maschine** auf der Kommode ($10) |
| Bag broadcasting static | `radio` | Electronic → **Frequency Scanner** | Funkrauschen aus einer Tonne ohne Radio. | Fernseher zeigt Schnee (`static_tv`) | **STATIC HEAD**: Gestalt mit rauschendem Fernseher als Kopf | Der Fernseher geht von selbst an, Rauschen und eine Stimme (Wohnzimmer) | **Fernseher in Alufolie wickeln** ($6) |
| Bag that stayed in the bin | `duplicate` | Duplicate → **Mass Scale** ($40) | Nach dem Anheben liegt derselbe Beutel noch in der Tonne. Gesichert kopiert er sich noch einmal, wenn man ans Glas tritt. | Zwei Bewohner, die exakt gleich aussehen (`twins`) | **DOPPELGANGER**: Müllmann im eigenen Overall, ohne Gesicht | Das Spiegelbild im Spiegel oben ist eine Sekunde zu langsam (oberer Flur) | **Spiegel mit Laken abdecken** ($8) |
| Bag that weighs double | `heavy` | Duplicate → **Mass Scale** | Wiegt wie zwei Beutel; man läuft langsam (Tempo 7 statt 16). | Zwillinge weiter hinten im Raum (`twins_far`) | **FLESH MASS**: atmender Fleischklumpen mit einem Auge | Etwas atmet unter dem Bett, rotes Glühen (Schlafzimmer) | **Exorzismus**: Kerzen anzünden, 4 s halten ($25) |
| Bag with a faint glow | `radioactive` | Radioactive → **Geiger Counter** ($55) | Schwaches grünes Leuchten, ab und zu. | Raum in krankem Grün (`green`) | **TOXIC WASTE**: leckendes Fass, leuchtende Pfütze | Badewanne leuchtet grün, ein Geigerzähler tickt (Bad) | **Jodtabletten** aus dem Medizinschrank ($15) |
| Bag that ran away on legs | `runner` | Living → **kein Scanner** | Hat Beine und flieht, sobald jemand näher als 13 Studs kommt. Im Lichtkegel der Taschenlampe erstarrt er. Nach 4 Fluchten ist er müde. | – (liegt im Hinterhof) | **SCUTTLER** | Trippeln in den Küchenwänden (Küche) | **Falle stellen** vor dem Lüftungsgitter ($10) |

Gemeinsame Regeln für alle Anomalien:
- Ein Beutel fängt erst an zu piepen, zu rauschen oder zu klopfen, wenn jemand aus der Crew näher als 30 Studs herankommt.
- In der Nähe einer Anomalie steigt die Angst-Leiste schneller.
- Beim Tragen raschelt jeder Sack. **Normaler Müll klappert zusätzlich** (Dosen, Flaschen), Anomalien rascheln nur. Das ist ein leiser Hinweis zum Hinhören.

## Keine Anomalien (Köder)

| Fund | Variante | Verhalten | Wahre Gestalt |
|---|---|---|---|
| Garbage bag | `normal` | nichts; klappert beim Tragen | **JUST TRASH**: aufgerissener Sack, Dose, Bananenschale |
| Bag with a squeaky toy | `squeak` | quietscht beim Anheben, harmlos | JUST TRASH |

## Sonderzustände (bei jedem Fund möglich)

- **Stuck** (verklemmter Tonnendeckel): lange halten (2,6 s, „Pry open“), von innen klopft es.
- **Fragile** (aufgeweichter Beutel): Man trägt ihn langsamer (Tempo 10). Wer springt, reißt ihn auf und muss ihn neu aufheben.

## Wo was liegt

Stopp = Reihenfolge im Uhrzeigersinn auf dem Straßenquadrat; Nr. = Hausnummer am Haus. Stopp 2 ist der Spielplatz, Stopp 9 das Hochhaus.

### Tag 1 — FIRST ROUTE (Shop geschlossen)

| Stopp | Nr. | Fund | Ort | Fensterszene |
|---|---|---|---|---|
| 1 | 1 | normal | Bordstein | `lit_sofa` |
| 2 | Spielplatz | normal | Tonne am Tor | – |
| 3 | 2 | **shadow** | Bordstein | `pacer` |
| 4 | 3 | normal | Tonne | `dark` |
| 5 | 4 | **beeper** | Tonne | `blink` |
| 6 | 5 | **duplicate** | Tonne | `twins` |
| 7 | 6 | normal | Bordstein | `tv_night` |
| 8 | 7 | normal | Tonne | `boarded` |
| 9 | Hollow Towers | normal | Tonne am Bordstein | – |
| 10 | 8 | **cold** | Bordstein | `stare` |
| 11 | 9 | normal | Bordstein | `lit_kitchen` |
| 12 | 10 | **radio** | Tonne | `static_tv` |

Extras zu Fuß: normaler Sack im Vorgarten von Nr. 2 · **Sack mit Beinen** im Hinterhof von Nr. 7 · Hochhaus: normale Säcke im 1. und 3. Stock.

### Tag 2 — SECOND ROUTE (Shop offen)

| Stopp | Nr. | Fund | Ort | Fensterszene |
|---|---|---|---|---|
| 1 | 1 | **heavy** | Bordstein | `twins_far` |
| 2 | Spielplatz | **duplicate** | Tonne am Tor | – |
| 3 | 2 | **radioactive** | Bordstein | `green` |
| 4 | 3 | squeak (Köder) | Tonne | `blinds_lit` |
| 5 | 4 | **cold** | Bordstein | `frost_light` |
| 6 | 5 | **radio** | Tonne | `static_tv` |
| 7 | 6 | normal | Bordstein | `boarded` |
| 8 | 7 | **shadow** | Bordstein | `stare` |
| 9 | Hollow Towers | normal | Tonne am Bordstein | – |
| 10 | 8 | normal, **Stuck** | Tonne | `tv_night` |
| 11 | 9 | **beeper** | Tonne | `blink_subtle` |
| 12 | 10 | normal, **Fragile** | Bordstein | `lit_kitchen` |

Extras zu Fuß: **radio** in verklemmter Tonne hinter Nr. 3 · normaler, aufgeweichter Sack im Vorgarten von Nr. 5 · **Sack mit Beinen** hinter Nr. 8 · normaler Sack am zweiten Mülleimer des Spielplatzes · Hochhaus: normaler Sack im 2. Stock, **leuchtender Sack (TOXIC WASTE)** im 3. Stock.

## Scanner (Shop, ab Tag 2)

| Scanner | Erkennt | Preis | Fensterhinweise derselben Art |
|---|---|---|---|
| Geiger Counter | Radioactive | $55 | Raum in krankem Grün |
| Ghost Scanner | Spectral | $60 | Gestalt läuft auf und ab, bleicher Beobachter, Frost |
| Frequency Scanner | Electronic | $45 | Licht blinkt wie ein Piepser, Schnee im Fernseher |
| Mass Scale | Duplicate | $40 | zwei gleich aussehende Bewohner |

Jeder Scanner hat **drei Ladungen pro Tag für die ganze Crew** (Build 26). Mit dem Scanner in der Hand bekommt der Sack vor einem einen Umriss; ein Klick scannt ihn. Für Living (Sack mit Beinen) gibt es keinen Scanner, nur die Taschenlampe.

## Was eine Entscheidung kostet oder bringt

| | Tag 1 | Tag 2 |
|---|---|---|
| Grundlohn | $60 | $70 |
| Richtig entschieden | +$8 | +$10 |
| Fehlalarm (normaler Beutel in Quarantäne) | −$6 | −$8 |
| Anomalie verdichtet | −$15 | −$20 |

- **Ausbruch:** Jede verdichtete Anomalie bricht über Nacht aus. Die Reparatur der Presse am nächsten Morgen kostet $35, plus $15 für jede weitere ausgebrochene Anomalie. Der Kontostand darf dabei ins Minus gehen. Ausgebrochene stehen am nächsten Morgen in wahrer Gestalt am Ring und verschwinden, wenn man näher als 28 Studs kommt.
- **Abladen** (nur an der Kippkante): Verdichtete Anomalien kommen beim „Unload compactor“ nicht mit heraus („Something stays inside…“), sie brechen trotzdem aus.

## Nacht zuhause

- Es folgt nur, was **verdichtet** oder **verpasst** wurde. Gleiche Varianten zählen nur einmal.
- Zeit zuhause: 150 Sekunden, danach schläft man von selbst ein.
- Alle Stationen sind jede Nacht kaufbar, auch wenn dort nichts ist. Dazu kommen fünf **Lockvögel** ohne Wirkung: Dachluke zunageln ($8, oberer Flur), Sicherungen zurücksetzen ($4, Keller), Puppen zur Wand drehen ($5, Kinderzimmer), Knoblauch übers Bett ($6, Schlafzimmer), Weihwasser auf die Kellertreppe ($9). Die HUD-Liste zeigt nur die Anzeichen.
- Räume ab Build 33: Bett, Ritualbuch und White-Noise-Maschine im Schlafzimmer oben, Spiegel im oberen Flur, Fernseher und Falle im Wohnzimmer, Thermostat und Haustür im Flur unten, Medizinschrank im Bad.
- Gegenmittel gehen nicht ins Minus. Wer das Geld nicht hat, kann das Gegenmittel nicht nehmen.
- Was beim Einschlafen noch aktiv ist, springt dich an (Jumpscare). Am nächsten Tag steigt die Angst-Leiste schneller: **+25 % pro übrig gebliebener Anomalie, höchstens ×2**.
- **Schlimmster Fall Tag 1:** sechs Anomalien (GHOST, FROST WRAITH, MIMIC, STATIC HEAD, DOPPELGANGER, SCUTTLER). Alle Gegenmittel zusammen kosten **$56**.
- **Schlimmster Fall Tag 2:** acht Anomalien (GHOST, FROST WRAITH, MIMIC, STATIC HEAD, DOPPELGANGER, FLESH MASS, TOXIC WASTE, SCUTTLER). Alle zusammen kosten **$96**.

## Umgebung (nur Atmosphäre, Build 24)

Sie zählen nicht als Funde. Man muss nichts entscheiden, und sie kosten nichts. Details in [README.md](README.md), Abschnitt „Leben in Hollow Lane“.

| Erscheinung | Wo | Verschwindet | Wirkung |
|---|---|---|---|
| Rückwärtsgänger | äußerer Gehweg, Tür zu Tür | in der Zieltür | keine |
| Der Große (1,45×, gesichtslos, Kopf schief) | äußerer Gehweg | Abstand < 14 Studs | keine |
| Beobachter (reglos, dreht sich mit) | Innenseite, unter einer Laterne | Abstand < 22 Studs oder nach 40 s | keine |
| Mädchen auf der Schaukel | Spielplatz | Abstand < 16, Taschenlampe ≤ 45 Studs, oder nach 50 s | Angst wie nahe einer Anomalie (30 Studs) |

## Vorbereitet, noch nicht im Spiel

- **Fenster-Anomalie zuhause** (siehe [ROADMAP.md](ROADMAP.md)): Das Haus hat 11 Fenster (`study`, `study_back`, `hall`, `bath`, `kitchen`, `living`, `stairs`, `bedroom`, `kids`, `landing_west`, `landing_east`).
  - Jede Scheibe trägt das Tag `GM_HomeWindow` und die Attribute `WindowId` und `OutsideCF` (ein Punkt direkt vor dem Fenster, Blick ins Haus).
  - Jedes Fenster hat einen versteckten Vorhang `WindowCurtain`, als mögliches Gegenmittel.
  - Eine Spur am Fundort, ein Scanner, ein Fensterhinweis und ein Preis sind noch nicht festgelegt.
