# Randoo iOS

Native iOS-App (Swift, SwiftUI) für Randoo. Randoo findet Wasser, Essen, Tankstellen, Bike-Shops und Schlafplätze entlang einer geplanten Radstrecke. Die Planung bleibt in der Web-App (`../randoo`), die App ist die Leseansicht für unterwegs. Android folgt später als eigenes Repo (Kotlin, Jetpack Compose).

Konzept und UX stehen in `docs/randoo-mobile-konzept.md` und `docs/randoo-mobile-ux-konzept.md`. Lies beide zuerst. Dieses Dokument fasst nur zusammen, was daraus für die Umsetzung gilt, und ergänzt, was dort fehlt.

## Zusammenarbeit

- Mit Konstantin auf Deutsch sprechen. Code, Kommentare und Commit-Nachrichten auf Englisch (wie in `../randoo`).
- Keine KI-Signatur in Commits: kein `Co-Authored-By`, kein "Generated with".
- Nie direkt auf `main` arbeiten. Pro Änderung ein Branch, kleine Commits.
- Die GitHub-CLI `gh` ist nicht installiert und soll es nicht werden. Pushes und Pull Requests macht Konstantin von Hand. Gib ihm dafür die `git push`-Befehle, den Compare-Link, den PR-Titel, das Label und den PR-Text als Textdatei zum Kopieren (Vorlagen: `../pr-texts/`).
- Das GitHub-Repo für `randoo-ios` existiert noch nicht. Konstantin legt es an, bis dahin lokal committen.
- Keine Secrets einchecken. Keine bezahlten Dienste, Domains oder Konten anlegen oder vorschlagen, bevor die Beta Rückmeldung gebracht hat (bewusste Entscheidung, siehe Konzept).
- Erst bauen, dann prüfen: nach jeder Änderung `xcodebuild` ausführen. Fertig ist etwas erst, wenn es kompiliert und auf dem iPhone (oder im Simulator) läuft.

## Umfang: Stufe 1, Leseansicht

Erste lauffähige Version, in dieser Reihenfolge:

1. Projekt anlegen (XcodeGen, `project.yml`), läuft auf dem iPhone von Konstantin.
2. Anmeldung mit E-Mail und Passwort gegen Supabase, Sitzung im Schlüsselbund.
3. Pläne laden und anzeigen (Liste, Bildschirm "Pläne").
4. Plan lokal zwischenspeichern (JSON in Application Support), damit er ohne Netz öffnet.
5. "Diesen Plan fahre ich gerade": Bildschirm "Unterwegs" mit Karte, Strecke, POIs, Wegen zu den POIs und eigenem Standort.
6. Position auf der Strecke (Streckenkilometer, Abstand), Liste "Nächste POIs" mit Umschalter Voraus/Alle.
7. POI-Details als Sheet, Weg zum POI als Linie, Öffnungszeiten als 7×24-Balken (nur Anzeige).
8. Danach, wenn Zeit bleibt: "Zum POI" mit schlanker Führung (Linie, Standort, Restdistanz) und die Rückkehr zur Strecke in beiden Modi.

Nicht jetzt bauen: Suche unterwegs, Turn-by-Turn, Apple Watch, Live Activity, Siri, Geofencing, Offline-Kacheln, helle Darstellung, Android. Bei Entscheidungen im Kopf behalten, aber nicht vorbauen. Turn-by-Turn zum POI ist ein festes Zielfeature, bitte keine Architektur wählen, die es ausschließt.

## Technik

- Swift und SwiftUI, Deployment-Ziel iOS 17 (anpassen, falls Konstantins iPhone älter ist). Keine UIKit-Umwege ohne Not.
- Projekt über XcodeGen (`project.yml`), die `.xcodeproj` wird nicht eingecheckt. Falls Homebrew fehlt: `brew install xcodegen`, sonst das Projekt in Xcode von Hand anlegen.
- Bundle-ID: `net.konstantingreger.randoo`. Signing mit der kostenlosen Apple-ID (Personal Team), App läuft 7 Tage. Das Team wählt Konstantin einmal in Xcode, die Team-ID nicht in Dateien schreiben, die eingecheckt werden.
- Karte: MapLibre Native für iOS über Swift Package Manager. Stil-Adresse als Einstellung (`MAP_STYLE_URL` in der Konfiguration), nicht im Code. Start mit OpenFreeMap (kein Schlüssel). Der Dark- oder Fiord-Stil ist zu prüfen, die Adresse des Dark-Stils ist nicht bestätigt (bekannt ist `https://tiles.openfreemap.org/styles/liberty`). Die Quelle soll später austauschbar sein (Stadia, eigener Protomaps-Server).
- Namensnennung auf der Karte sichtbar: "OpenFreeMap © OpenMapTiles, Daten von OpenStreetMap" und "© OpenStreetMap contributors".
- Offline-Kacheln sind noch nicht entschieden (PMTiles-Test auf iOS steht aus). Erste Version: Karte online, Plan und Wege offline.
- Konfiguration und Schlüssel: Supabase-URL und öffentlicher (publishable) Schlüssel stehen in `../randoo/frontend/.env` (`VITE_SUPABASE_URL`, `VITE_SUPABASE_PUBLISHABLE_KEY`). Nach `Config/Secrets.xcconfig` übernehmen, diese Datei steht in `.gitignore`, dazu eine `Secrets.example.xcconfig` mit leeren Werten einchecken. Nie den Secret-Key verwenden. Das Passwort tippt Konstantin selbst in der App ein.
- Das Python-Backend wird in dieser Stufe nicht gebraucht: ein gespeicherter Plan enthält POIs und Wege schon.

## Daten (Supabase)

Gelesen wird mit dem Zugriffstoken des angemeldeten Nutzers über die PostgREST-Schnittstelle, Row-Level-Security begrenzt auf eigene Zeilen. Vorlage ist `../randoo/frontend/src/lib/plans.ts`.

- Liste: Tabelle `plans`, Spalten `id, name, category_ids, radius_m, poi_count, updated_at`, dazu `routes(id, name, distance_m)`, sortiert nach `updated_at` absteigend.
- Ein Plan: `id, name, category_ids, radius_m, pois, excluded_poi_ids, hide_excluded, type_overrides`, dazu `routes(id, name, gpx)`. Das GPX liegt als Text an der Route.
- `excluded_poi_ids`: abgewählte POIs. In der Leseansicht nicht als Treffer zeigen. `type_overrides`: Zuordnung POI-id zu Typ (z. B. `control`), nur beachten, wenn nötig.
- Schema: `../randoo/supabase/schema.sql`. Plan-Zugriff haben Premium-, Beta- und Admin-Konten, Konstantins Konto ist Premium.

POI (`pois` ist ein JSON-Array dieser Objekte, Typ in `../randoo/frontend/src/lib/api.ts`):

- `id`, `osm_id`, `osm_type`, `lat`, `lon`, `category_id`, `name` (kann null sein)
- `opening_hours` (OSM-Text), `hours_week` (geparste Woche, kann fehlen oder null sein), `attributes`
- `distance_to_route_m`: Abstand zur Strecke
- `distance_along_route_m`: Streckenkilometer des POI in Metern, gemessen über alle Abschnitte
- `meeting_point` (Abzweigpunkt auf der Strecke), `connector_path` (Weg von der Strecke zum POI, POI zuletzt), `is_routed` (true: echter Fahrradweg, false: Luftlinie)

Achtung Koordinatenreihenfolge: Die Web-App (Leaflet) arbeitet mit [Breite, Länge], MapLibre und GeoJSON mit [Länge, Breite]. Beim Übergeben an die Karte tauschen, und in `meeting_point` und `connector_path` die tatsächliche Reihenfolge an echten Daten prüfen, bevor man sich darauf verlässt.

`hours_week`: `{ v, ws, days: Segment[][], ph: Segment[] | null, seasonal? }`. Die Logik zum Zeichnen steht in `../randoo/frontend/src/lib/hoursChart.ts` (Typen `HoursWeek`, `HoursSegment` in `api.ts`), als Vorlage lesen und in SwiftUI nachbauen. Listen zeigen "Heute 7–21 Uhr" und ein Zeichen für geöffnet, geschlossen oder unbekannt, die POI-Details eine Ankunftsschätzung (Logik in `Ride/OpeningHours.swift`). Feiertage: Region des POI aus gebündelten OSM-Grenzen (`Resources/Regions/regions.json`, Bundesländer, NL, BE), Regeln in `Ride/Holidays.swift`; an einem Feiertag gelten die `ph`-Zeiten, ohne Angabe ist der Zustand unbekannt und ein Hinweis erscheint. Fehlt `hours_week`, den OSM-Text zeigen.

Strecke: Das GPX der Route (`routes.gpx`) enthält einen oder mehrere `<trkseg>`. Streckenkilometer laufen über alle Abschnitte weiter. Lege die Abschnitte als Liste von Koordinatenlisten ab, wie `segments: LatLon[][]` in `../randoo/frontend/src/lib/geo.ts`. Randoo-eigene Wegpunkte (`<src>Randoo</src>`) und Wegpunkte aus der Datei nicht mit den POIs doppelt zeigen, Wegpunkte aus der Datei (Kontrollpunkte eines Brevets) sind in Stufe 1 optional.

## Position auf der Strecke

`positionOnRoute(segments, point)` in `../randoo/frontend/src/lib/geo.ts` liefert `{ alongM, offM }` (Streckenkilometer und Abstand). Als Swift nachbauen und mit denselben Eingaben gegen die TypeScript-Version testen (Unit-Tests mit festen Beispielen). Zusätzlich braucht die App ein **Suchfenster**: gesucht wird nur im Bereich vor und kurz hinter dem zuletzt bekannten Streckenkilometer, damit die Position bei Schleifen und bei Strecken, die sich selbst kreuzen, nicht auf einen anderen Abschnitt springt. Beim ersten Fix (kein bisheriger Kilometer) über die ganze Strecke suchen. Die Fensterbreite als benannte Konstante, später abstimmbar.

"Nächste POIs voraus": POIs mit `distance_along_route_m` größer als der eigene Streckenkilometer, aufsteigend sortiert, mit Entfernung bis zum Abzweig (Differenz der Kilometer) und Abstand zur Strecke. "Alle" zeigt auch bereits passierte. Auf einer Schleife kann ein POI am Hin- und am Rückweg stehen, dort steht er bisher nur einmal im Plan, das ist bekannt und wird später mit dem Routing überarbeitet. Bis dahin ignorieren.

## Rückkehr zur Strecke (Schritt 8)

Strikt: genau zum gemerkten Abzweigpunkt (`meeting_point`) zurück, keine Abkürzung. Voreinstellung bei Brevets. Flexibel: zum nächstgelegenen Streckenpunkt, möglichst nicht weiter hinten, mit dem Suchfenster von oben. Kein Routing unterwegs: In Stufe 1 zeigt die App für die Rückkehr den Weg des POI (`connector_path`) rückwärts.

## Gestaltung

Dunkle Darstellung, erkennbar im Randoo-Look, aber mit iOS-Standardkomponenten (Navigationsleiste mit großem Titel, Tab-Leiste, Sheets mit Detents, Segmented Control, gruppierte Listen).

| Zweck | Wert |
| --- | --- |
| Karten- und Seitengrund | #17122a |
| Sheet-Fläche | rgba(30,22,50,.97) |
| Text | #f7f1ef |
| Gedämpfter Text | #c6bcce, #a89bab |
| Koralle (Tint, Strecke, Hauptschaltfläche) | #ff8f6b |
| Bernstein (Ziel, Weg zum POI) | #ffbd6b |
| Text auf Koralle | #241a30 |
| Wasser auf der Karte | #14253a |
| Grün auf der Karte | #17302b |

- Schrift: Outfit für Titel und Zahlen (Lizenz OFL, dieselbe Schrift wie die Web-App, prüfe `../randoo/frontend`), Systemschrift für Listen und Fließtext.
- Karte: Strecke koralle mit hellerem Halo, Weg zum POI in Bernstein, durchgezogen wenn `is_routed`, gestrichelt bei Luftlinie.
- Marke: Logo und Symbol in `../randoo/brand/` (SVG und PNG). Die Dateien sind urheberrechtlich geschützt und dürfen nur für Randoo selbst genutzt werden. App-Symbol: `app-icon.svg`, als 1024-px-PNG ins Asset-Katalog exportieren.
- Bedienung unterwegs: Trefferflächen mindestens 44 pt, große Zahlen für Entfernungen, wenig Text, Handschuhe und Regen mitdenken.
- Kategorien und Symbole: `../randoo/frontend/src/lib/taxonomy.json` (6 Gruppen, 31 Arten von Orten). Die Web-App nutzt Lucide-Icons, für iOS passende SF Symbols zuordnen.
- Texte: Deutsch und Englisch über ein String Catalog. Übernimm Schlüssel und Wortlaut aus `../randoo/frontend/src/i18n/locales/de.json` und `en.json`, wo sie passen.

## Befehle

- Projekt erzeugen: `xcodegen` im Repo-Ordner.
- Bauen für das iPhone: `xcodebuild -project Randoo.xcodeproj -scheme Randoo -destination 'id=<UDID>' build` (UDID mit `xcrun devicectl list devices` ermitteln).
- Installieren und starten: `xcrun devicectl device install app --device <UDID> <Pfad zur .app>` und `xcrun devicectl device process launch --device <UDID> net.konstantingreger.randoo`.
- Tests: `xcodebuild test -scheme Randoo -destination 'platform=iOS Simulator,name=iPhone 15'` (Gerätename anpassen).
- Das iPhone muss entsperrt sein und per Kabel am Mac hängen.

## Offene Punkte, die nicht blockieren

PMTiles-Test für Offline-Karten, Kartenquelle für die Beta (OpenFreeMap oder Stadia), Anzeige für POIs ohne vorberechneten Weg offline, Backend-Schnittstelle für die Suche unterwegs. Details im Konzept.
