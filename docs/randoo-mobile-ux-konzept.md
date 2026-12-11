# Randoo Mobile: UX-Konzept und visuelle Richtung

Stand: 7. Dezember 2026. Textfassung der Design-Leinwand "Randoo Mobile: Bildschirmentwürfe" (https://claude.ai/artifact/9fv5nJWUMnm4Jqhx6F4ChZ). Die Leinwand enthält die anklickbaren Bildschirme und ist die Vorlage, dieses Dokument die lesbare Zusammenfassung. Alle Namen und Zahlen in den Entwürfen sind Beispieldaten. Die Entwürfe wurden nur aus dem Quelltext berechnet und nicht gerendert geprüft. Abstände und Umbrüche sind ungeprüft. Konstantin hat die Bildschirme gesehen und für passend befunden. Die Umsetzung folgt später am Laptop.

Grundlage ist das Dokument "Randoo Mobile: Konzept" (Use Cases, Offline-Umfang, Ausbaustufen).

## Vorgaben

- iOS zuerst in SwiftUI mit iOS-Standardkomponenten, aber erkennbar im Randoo-Look.
- Android später. Dort darf es nach Standard-Android (Material 3) aussehen. Struktur und Abläufe bleiben gleich.
- Erstes Ziel ist die Stufe 1, eine Leseansicht auf gespeicherte Pläne.
- Öffnungszeiten werden in der ersten Version nur angezeigt. Es gibt keine Anzeige "jetzt geöffnet" und keine Berechnung der Ankunftszeit. Die Listen zeigen deshalb nur die Zeiten des heutigen Tages in neutraler Form ("Heute 7–21 Uhr"). Feiertage: "keine Angabe".
- Turn-by-Turn ist ein festes Zielfeature, aber nicht in der ersten Version. Die Entwürfe zeigen nur die schlanke Führung mit Linie, Standort und Restdistanz.

## Szenarien

| Szenario | Person und Situation | Ziel | Wie die App unterstützt | Stufe |
| --- | --- | --- | --- | --- |
| A Vorbereitung am Abend | Lena, fährt Brevets. Abend vor dem 200er, zu Hause im WLAN. | Sicher sein, dass morgen alles auch ohne Netz läuft. | Sie wählt den Plan, lädt Karte und Wege und sieht je Plan den Status "Offline bereit" mit der Größe. Fehlt etwas, steht es dort. | 1 |
| B Garmin warnt am Straßenrand | Lena, Kilometer 84. Regen, Handschuhe, Handy in der Trikottasche. Der Garmin meldet "170 m bis Aldi". | In zehn Sekunden wissen, wo der Aldi liegt und wie sie hinkommt, ohne die Strecke ungewollt zu verlassen. | Die App öffnet direkt auf "Unterwegs": Standort auf der Strecke, nächste POIs in Fahrtrichtung oben. Ein Tipp zeigt Abbiegepunkt, Weg und Öffnungszeiten, "Zum POI" startet die Führung. Der strikte Modus bringt sie danach genau zum Abzweig zurück. | 1 |
| C Bäckerei gesucht | Jonas, Tourenfahrer, Kilometer 112. Sein Plan enthält nur Tankstellen, er hat Hunger und Netz. | Die nächste Bäckerei vor sich finden, mit Abbiegepunkt und Weg. | Suche im Unterwegs-Bildschirm: Kategorie wählen, Ergebnisse nach Streckenkilometer in Fahrtrichtung. Danach derselbe Ablauf wie bei einem geplanten POI. Der flexible Modus führt zum nächsten Punkt der Strecke zurück, möglichst weiter vorn. | 2 |
| D Funkloch in der Nacht | Mira, Ultra-Rennen, Kilometer 310. Ländliche Gegend, 2 Uhr, kein Mobilfunk, die Flaschen sind fast leer. | Ohne Netz die nächste Wasserstelle finden und hinkommen. | Geplante POIs, ihre Wege und die Karte im Korridor liegen auf dem Gerät. Die Suche sagt klar "Kein Netz" statt leer zu bleiben. Für POIs ohne vorberechneten Weg ist offen, ob Luftlinie mit Richtungspfeil reicht. | 1 |
| E Hinweis am Handgelenk | Tom, Bikepacker. Handy in der Rahmentasche, Apple Watch am Arm. Der Garmin-Hinweis ist ihm schon zweimal entgangen. | Gewarnt werden, ohne aufs Display zu schauen. | Meldung beim Näherkommen an einen geplanten POI, Live Activity mit Restdistanz, Watch mit Richtung, Siri für "Wo ist der nächste Supermarkt?". Später Turn-by-Turn zum POI. | 3 |

Szenario E ist noch nicht als Bildschirm entworfen.

## Bildschirme iOS

Alle fünf sind auf der Leinwand anklickbar (390 × 844 Punkte).

1. **Pläne.** Navigationsleiste mit großem Titel, gruppierte Listen, Kapsel "Unterwegs" für den aktiven Plan, Status "Offline bereit · 148 MB", Fortschrittsbalken und Schaltfläche "Laden" beim Herunterladen, Tab-Leiste unten.
2. **Unterwegs.** Karte im Vollbild mit Strecke, eigenem Standort und POIs. Oben eine Plan-Kapsel ("Brevet 200 km · km 84,2"), Schaltflächen für Suche und Zentrieren. Unten ein Sheet "Nächste POIs" mit Umschalter "Voraus" und "Alle" und vier Zeilen mit Name, Abzweig-Kilometer, Abstand zur Strecke, heutigen Öffnungszeiten und Entfernung.
3. **POI-Details.** Sheet über dem Kartenausschnitt mit Name und Kategorie, drei Kennzahlen (Bis zum Abzweig, Abseits, Weg: geroutet oder Luftlinie), Öffnungszeiten als 7×24-Stunden-Balken mit Quellenhinweis "Angaben aus OpenStreetMap", Umschalter "Rückkehr zur Strecke" mit Strikt und Flexibel (mit kurzer Erklärung je Modus) und der Schaltfläche "Zum POI".
4. **Zum POI.** Führung im Vollbild: oben eine Karte mit Restdistanz ("90 m bis Aldi Süd, nach Südosten") und Richtungspfeil, auf der Karte gefahrener und verbleibender Weg, unten eine Karte "Danach zurück zur Strecke" mit dem gewählten Modus und der Schaltfläche "Zurück zur Strecke".
5. **Suche unterwegs.** Suchfeld, Kategorie-Chips (Bäckerei, Supermarkt, Tankstelle, Trinkwasser, Unterkunft), Trefferliste "4 Treffer voraus, bis 2 km abseits der Strecke". Ein Schalter in der Entwurfsdatei zeigt den Zustand ohne Netz mit dem Hinweis "Kein Netz. Die Suche braucht Mobilfunk. Die geplanten POIs findest du weiterhin unter Unterwegs."

Ablauf: Pläne → Unterwegs → POI-Details → Zum POI → Zurück zur Strecke. Die Suche erreicht man aus Unterwegs, die Treffer führen in dieselben POI-Details.

## Bildschirme Android

Zwei Bildschirme im Material-3-Stil, 412 × 892 Punkte: Unterwegs (Suchleiste oben, Zentrieren-Schaltfläche, Standard-Bottom-Sheet mit Griff, Navigation Bar mit Indikator-Pille) und POI-Details (Bottom Sheet, segmentierte Schaltfläche, gefüllte Schaltfläche "Zum POI"). Die Karte der Android-Entwürfe ist eine skalierte Kopie der iOS-Karte.

Zuordnung iOS zu Android:

| iOS | Android |
| --- | --- |
| Navigationsleiste mit großem Titel | Top App Bar |
| Tab-Leiste | Navigation Bar mit Indikator-Pille |
| Sheet mit Detents | Bottom Sheet mit Griff |
| Segmented Control | Segmented Button |
| Gruppierte Liste | Liste auf Surface-Karten |
| Tint-Farbe Koralle | Primärfarbe |

## Visuelle Richtung

- Dunkler Violett-Grund, Koralle als Tint-Farbe, Bernstein für Ziele und Wege zu POIs.
- Schrift: Outfit für Titel und Zahlen, Systemschrift (SF Pro auf iOS, Roboto auf Android) für Listen und Fließtext.
- Linien auf der Karte wie in der Web-App: gestrichelt für Luftlinie, durchgezogen für geroutete Wege. Die Strecke ist koralle mit hellerem Halo.
- Abgeleitet aus der Web-App (`frontend/src/styles.css`) und der Marke (`brand/README.md`) im Repository `kgreger/randoo`.

Farben und Maße, die in den Entwürfen verwendet werden:

| Zweck | Wert |
| --- | --- |
| Karten- und Seitengrund | #17122a |
| Sheet-Fläche iOS | rgba(30,22,50,.97) |
| Sheet-Fläche Android | #261c38 |
| Text | #f7f1ef |
| Gedämpfter Text | #c6bcce, #a89bab |
| Koralle (Tint, Strecke, Hauptschaltfläche) | #ff8f6b |
| Bernstein (Ziel, Weg zum POI) | #ffbd6b |
| Text auf Koralle | #241a30 |
| Wasser auf der Karte | #14253a |
| Grün auf der Karte | #17302b |

Bedienbarkeit unterwegs: Trefferflächen mindestens 44 Punkte (iOS) beziehungsweise 48 dp (Android), große Zahlen für Entfernungen, wenig Text, dunkle Darstellung für die Nacht. Eine helle Variante für Sonnenlicht ist noch nicht entworfen.

## Offen

- Offline-Zustand der Karte (Download-Fortschritt, fehlende Kacheln) ist nicht entworfen.
- Watch-Ansicht und Live Activity für Stufe 3 sind nicht entworfen.
- Was die App offline für einen POI ohne vorberechneten Weg zeigt, etwa Luftlinie mit Richtungspfeil.
- Helle Variante für Sonnenlicht.
- Prüfen, ob die Entwürfe im Browser sauber rendern (Umbrüche, Abstände).
