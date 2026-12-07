# Anomalien – Übersicht (Stand Build 18)

Alle Müllbeutel sehen gleich aus. Eine Anomalie erkennt man nur an ihrem **Verhalten** am Fundort, am **Fenster des Hauses** oder mit dem passenden **Scanner**.

- Im Spiel landet eine Anomalie entweder in der Quarantäne (gesichert) oder in der Presse (verdichtet). Was in der Presse landet, bricht über Nacht aus.
- Nachts zeigt sich hinter dem Quarantäne-Fenster die **wahre Gestalt**.
- Seit Build 18 **folgt jede verdichtete oder verpasste Anomalie der Crew nach Hause** und braucht dort ihr **Gegenmittel**. Gesicherte Anomalien bleiben in der Quarantäne und tauchen zuhause nicht auf.

Quelle der Werte: `src/shared/FindCatalog.luau`, `ScannerCatalog.luau`, `HomeCatalog.luau`, `DayConfig.luau`, `src/server/FindModels.luau` und `HouseScenes.luau`.

## Gesamttabelle

| Anomalie (Fund) | Variante | Art / Scanner | Verhalten am Fundort | Hinweis im Fenster | Wahre Gestalt (Quarantäne) | Zuhause: Zeichen | Gegenmittel (Preis) | Vorkommen |
|---|---|---|---|---|---|---|---|---|
| Bag with a moving shadow | `shadow` | Spectral → **Ghost Scanner** ($60) | Der Beutel liegt still, aber sein Schatten bewegt sich | Eine Gestalt läuft auf und ab (`pacer`) oder ein bleicher Beobachter starrt (`stare`) | **GHOST**, schwebt | Schattengestalt am Ende des Flurs, Gemurmel | **Salzlinie** an der Haustür ($10) | Tag 1 Stopp 2 · Tag 2 Stopp 7 |
| Bag with a cold spot | `cold` | Spectral → **Ghost Scanner** | Die Taschenlampe stottert, Atem wird sichtbar, kalter Nebel am Beutel | Bleicher Beobachter (`stare`) oder Frost am Fenster (`frost_light`) | **FROST WRAITH** | Frost am Wohnzimmerfenster, Wind | **Heizung hochdrehen** am Thermostat im Flur ($12) | Tag 1 Stopp 8 · Tag 2 Stopp 4 |
| Bag imitating the reverse beeper | `beeper` | Electronic → **Frequency Scanner** ($45) | Piept wie der Rückfahrwarner des Trucks | Licht blinkt im Piep-Takt (`blink`, Tag 2 seltener: `blink_subtle`) | **MIMIC**, blinzelndes Auge | Etwas im Schlafzimmer piept nach | **White-Noise-Maschine** auf der Kommode ($10) | Tag 1 Stopp 4 · Tag 2 Stopp 9 |
| Bag broadcasting static | `radio` | Electronic → **Frequency Scanner** | Funkrauschen aus einer Tonne ohne Radio | Fernseher zeigt Schnee (`static_tv`) | **STATIC HEAD** | Fernseher geht von selbst an, Rauschen | **Fernseher in Alufolie wickeln** ($6) | Tag 1 Stopp 10 · Tag 2 Stopp 5 und Extra hinter Haus 3 (verklemmte Tonne) |
| Bag that stayed in the bin | `duplicate` | Duplicate → **Mass Scale** ($40) | Nach dem Anheben liegt derselbe Beutel noch in der Tonne | Zwei Bewohner, die exakt gleich aussehen (`twins`) | **DOPPELGANGER** | Das Spiegelbild im Flurspiegel ist eine Sekunde zu langsam | **Spiegel mit Laken abdecken** ($8) | Tag 1 Stopp 5 |
| Bag that weighs double | `heavy` | Duplicate → **Mass Scale** | Wiegt wie zwei Beutel, man läuft langsam (Tempo 7 statt 16) | Zwillinge weiter hinten im Raum (`twins_far`) | **FLESH MASS**, atmet | Etwas atmet unter dem Bett, rotes Glühen | **Exorzismus**: Kerzen anzünden, 4 s halten ($25) | Tag 2 Stopp 1 |
| Bag with a faint glow | `radioactive` | Radioactive → **Geiger Counter** ($55) | Schwaches grünes Leuchten, ab und zu | Raum in krankem Grün (`green`) | **TOXIC WASTE** | Badewanne leuchtet grün, Geigerzähler tickt | **Jodtabletten** aus dem Medizinschrank ($15) | Tag 2 Stopp 2 |
| Bag that ran away on legs | `runner` | Living → **kein Scanner** | Hat Beine und flieht, sobald jemand näher als 13 Studs kommt. Erstarrt im Taschenlampenlicht, nach 4 Fluchten ist er müde | – | **SCUTTLER** | Trippeln in den Küchenwänden | **Falle stellen** vor dem Lüftungsgitter ($10) | Extra hinter Haus 6 (Tag 1) · Extra hinter Haus 8 (Tag 2) |

## Keine Anomalien (Köder)

| Fund | Variante | Verhalten | Wahre Gestalt |
|---|---|---|---|
| Garbage bag | `normal` | Nichts | **JUST TRASH**, aufgeplatzter Beutel |
| Bag with a squeaky toy | `squeak` | Quietscht beim Anheben. Das ist harmlos, ein Köder (Tag 2 Stopp 3) | JUST TRASH |

## Tragegeräusche

Beim Laufen mit einem Sack raschelt es im Schritttakt, mit einem schweren Sack langsamer. **Normaler Müll klappert zusätzlich** (Dosen, Flaschen), Anomalien rascheln nur. Das ist ein leiser Hinweis zum Hinhören.

## Hochhaus-Beutel (Extras zu Fuß)

- **Tag 1:** normale Säcke im 1. und 3. Stock.
- **Tag 2:** ein normaler Sack im 2. Stock, ein **leuchtender Sack (TOXIC WASTE)** im 3. Stock.

## Sonderzustände (bei jedem Fund möglich)

- **Stuck** (verklemmter Tonnendeckel): Man muss lange halten (2,6 s) und hört Klopfen von innen. Tag 2: Stopp 8 und Extra hinter Haus 3.
- **Fragile** (aufgeweichter Beutel): Wer springt, reißt ihn auf, und man läuft langsamer (Tempo 10). Tag 2: Stopp 10 und Extra im Garten von Haus 5.

## Was eine Entscheidung kostet oder bringt

| | Tag 1 | Tag 2 |
|---|---|---|
| Grundlohn | $60 | $70 |
| Richtig entschieden | +$8 | +$10 |
| Fehlalarm (normaler Beutel in Quarantäne) | −$6 | −$8 |
| Anomalie verdichtet | −$15 | −$20 |

- **Ausbruch:** Jede verdichtete Anomalie bricht über Nacht aus. Die Reparatur der Presse am nächsten Morgen kostet $35, plus $15 für jede weitere ausgebrochene Anomalie. Der Kontostand darf dabei ins Minus gehen.
- **Zuhause (neu):** Gegenmittel kosten das oben genannte Geld und gehen **nicht** ins Minus. Wer das Geld nicht hat, kann das Gegenmittel nicht nehmen.
- **Folgen:** Jede Anomalie, die beim Schlafengehen noch aktiv ist, springt dich an (Jumpscare). Am nächsten Tag steigt die Angst-Leiste schneller: **+25 % pro Anomalie, höchstens ×2**.

## Was nach Hause folgt

Nur was **verdichtet** oder **verpasst** wurde, also auch ein nicht eingesammeltes Extra wie der weggelaufene Sack. Wer alles richtig in Quarantäne legt, hat eine ruhige Nacht.

- **Schlimmster Fall Tag 1:** sechs Anomalien (GHOST, FROST WRAITH, MIMIC, STATIC HEAD, DOPPELGANGER, SCUTTLER). Alle Gegenmittel zusammen kosten **$56**.
- **Schlimmster Fall Tag 2:** sieben Anomalien (GHOST, FROST WRAITH, MIMIC, STATIC HEAD, FLESH MASS, TOXIC WASTE, SCUTTLER). Alle zusammen kosten **$88**.

Zeit zuhause: 100 Sekunden, dann schläft man von selbst ein. Gegenmittel, Preise und Zeit stehen in `src/shared/HomeCatalog.luau`.
