# Randoo Mobile: Konzept

Dec 7, 2026 · @Konstantin

## Ausgangslage und Ziel

Die mobile App beantwortet unterwegs, was der Garmin nicht zeigt: in welcher Richtung und auf welchem Weg ein POI liegt.

Am Warnpunkt meldet der Garmin nur die Distanz, etwa "170 m bis zum Aldi". Richtung und Weg fehlen, und der Hinweis ist klein und leicht zu übersehen. Je weiter ein POI von der Strecke liegen darf, desto größer wird das Problem.

Die App koppelt sich nicht mit dem Garmin. Der Plan liegt im Randoo-Konto, der Fahrer wählt "diesen Plan fahre ich gerade", und das Handy bestimmt per Standort die Position auf der Strecke. Dadurch ist sie unabhängig davon, ob am Lenker ein Garmin, Wahoo, Hammerhead oder Sigma hängt.

Die Planung bleibt in der Web-App. Die App soll am Straßenrand drei Apps ersetzen: Karte, POI-Liste und Navigation.

## Use Cases

Drei Situationen am Straßenrand bestimmen den Funktionsumfang.

1. **Weg zum geplanten POI.** Der Garmin meldet einen POI aus dem Plan. Der Fahrer öffnet die App und sieht sofort, wo er auf der Strecke steht, wo der POI liegt und wie er hinkommt.
2. **Suche unterwegs.** Der Plan enthält nur Tankstellen, gesucht wird jetzt eine Bäckerei, ein Supermarkt oder eine Unterkunft. Die App zeigt die nächste passende Stelle ab dem aktuellen Standort, den Abbiegepunkt und den Weg dorthin. Diese Suche läuft online über das Backend.
3. **Navigation zum POI.** Aus der POI-Ansicht startet eine einfache Führung, ähnlich wie bei Komoot, aber schlank: Linie auf der Karte, eigener Standort, Restdistanz. Turn-by-Turn-Navigation mit Abbiegehinweisen ist ein festes Zielfeature, gehört aber nicht in die erste Version.

Der Startbildschirm zeigt nach dem Öffnen ohne Eingabe die nächsten POIs in Fahrtrichtung mit Entfernung und Abbiegepunkt. Die freie Suche ist ein zweiter, bewusster Schritt.

## Rückkehr zur Strecke

Nach dem Abstecher zum POI bietet die App zwei Wege zurück, weil Brevets und Rennen die vollständige Strecke verlangen, Touren aber nicht.

| Modus | Ziel der Rückführung | Gedacht für |
| --- | --- | --- |
| Strikt | Genau der Punkt, an dem die Strecke verlassen wurde | Brevets, Rennen, vorgegebene Parcours |
| Flexibel | Nächstgelegener Punkt der Strecke, möglichst nicht weiter hinten | Touren und freie Fahrten |

Beim strikten Modus merkt sich die App den Abzweigpunkt. Er soll bei Brevets die Voreinstellung sein, damit keine Ecke abgekürzt wird.

Der flexible Modus braucht ein Fortschrittsmaß entlang der Strecke, den bisherigen Streckenkilometer. Die Suche nach dem nächsten Streckenpunkt beschränkt sich auf den Bereich vor und kurz hinter dem letzten bekannten Punkt. So springt die App bei Schleifen oder bei Strecken, die sich selbst kreuzen, nicht auf einen anderen Abschnitt. Die Funktion `positionOnRoute` der Web-App liefert Streckenkilometer und Abstand bereits, das Suchfenster fehlt noch.

## Offline-Umfang

Offline funktionieren der Plan, die Wege zu den geplanten POIs, die Position auf der Strecke und die Karte im Korridor. Suche und Routing brauchen Mobilfunk.

| Baustein | Offline | Anmerkung |
| --- | --- | --- |
| Plan mit Strecke, POIs und Öffnungszeiten | ja | Wird zu Hause aus dem Konto geladen |
| Wege von der Strecke zu den geplanten POIs | ja | Im Plan vorberechnet, kein Routing unterwegs |
| Position auf der Strecke, beide Rückkehr-Modi | ja | Lokale Berechnung aus dem GPS-Standort |
| Karte im Korridor um die Strecke | ja | Kacheln werden vorab geladen, siehe Karten |
| Suche unterwegs | nein | Läuft über das Backend |
| Routing zu POIs außerhalb des Plans | nein | BRouter im Backend |
| Hintergrund-Tracking | nicht vorgesehen | Das Handy läuft nicht dauernd mit |

Routing offline ist bewusst ausgeschlossen. Alle POIs im Umkreis samt Wegen vorzuberechnen würde zu viel Speicher und Rechenzeit kosten, wie sich schon in der Web-App zeigt. Eine Offline-Suche nur über POI-Positionen ohne Wege bleibt eine Notiz für später.

## Technologieentscheidung

Die iOS-App entsteht nativ in Swift mit SwiftUI, die Android-App folgt später nativ in Kotlin mit Jetpack Compose. Entschieden ist die Tendenz zu Swift, nicht der Beginn der Umsetzung.

**Gründe für Swift.** Die gewünschten Komfortfunktionen sind auf iOS nativ am direktesten: Apple Watch, Live Activities und Dynamic Island, Siri und Kurzbefehle, Geofencing-Hinweise, Offline-Dateien und Hintergrund-Downloads. Der Code kommt von der KI nach Spezifikationen, deshalb gelten zwei Codebasen als vertretbar.

**Abgewogen und nicht gewählt.**

- React Native mit Expo: Es passt zum Web-Frontend (React 18, TypeScript, Vite) und teilt Typen, Anmeldung und Übersetzungen. Für die Watch bräuchte es trotzdem Swift.
- Capacitor: Die Web-Oberfläche wäre wiederverwendbar, die Verwaltung der Offline-Kacheln müsste aber selbst gebaut werden.
- Apple MapKit als Karte: weniger Kontrolle über den Stil und eingeschränkt offline, siehe Karten.

**Was aus der Web-App übernommen wird.** Code lässt sich nicht teilen, aber Datenformate und Dateien schon: die Kategorien (`taxonomy.json`), die Übersetzungen (`de.json`, `en.json`), die Typen für POIs und Öffnungszeiten und die Logik der Streckenposition als Spezifikation. Anmeldung und Pläne laufen weiter über Supabase, Suche und Routing über das Python-Backend.

**Risiko: doppelte Pflege.** Jede Änderung ist einmal pro Plattform nötig. Abfedern lassen sich zwei Dinge: eine gemeinsame Spezifikation für beide Apps und eine dokumentierte Backend-Schnittstelle. Kotlin Multiplatform für gemeinsame Logik wie Streckenmatching und Datenmodelle ist eine Option, aber noch nicht entschieden.

## Karten

Die Kartenquelle bleibt in der App austauschbar. Für die Beta kommen OpenFreeMap oder Stadia Maps infrage, langfristig ein eigener Kachelserver. Angezeigt wird mit MapLibre Native, das auf iOS und Android dieselben Stile und Quellen nutzt.

Die Web-App zeigt die Standard-OSM-Kacheln und dunkelt sie per CSS-Filter ab. Auf dem Handy taugt das nicht: OSM erlaubt offline und Vorladen nicht, und Rasterkacheln sind größer und auf hochauflösenden Displays unschärfer als Vektorkacheln. Besser ist ein von Haus aus gedämpfter Vektorstil, der der Web-App ähnelt.

| Quelle | Regeln für Offline | Kosten | Für die Beta |
| --- | --- | --- | --- |
| [OSM-Standardkacheln](https://operations.osmfoundation.org/policies/tiles/) | Offline-Nutzung, Vorladen und Massen-Download verboten | kostenlos | nein |
| [MapTiler](https://www.maptiler.com/terms/cloud/) | Nur temporärer Geräte-Cache, Massen-Download und Export ohne schriftliche Vereinbarung verboten | Gratis nur nicht kommerziell, [Flex 30 USD/Monat](https://www.maptiler.com/cloud/pricing/) | nein |
| [Stadia Maps](https://stadiamaps.com/faqs/) | Bis 100 MB Kacheln pro Gerät mit aktivem Abo | [Starter 20 USD/Monat](https://stadiamaps.com/pricing/), Gratis nur Entwicklung und Tests | ja |
| [Thunderforest](https://www.thunderforest.com/terms/) | Vorladen erst ab Tarif Small Business | [255 USD/Monat](https://thunderforest.com/pricing) | nein, zu teuer |
| [OpenFreeMap](https://openfreemap.org/tos/) | Downloads bis 3.000 Kacheln und 50 MB, 4 parallel, eigener User-Agent, mehrere Downloads je Strecke erlaubt, keine Betriebsgarantie | kostenlos | ja, mit Ausfallrisiko |
| [Selbst gehostet (Protomaps)](https://docs.protomaps.com/basemaps/downloads) | Keine Einschränkung, ODbL und Namensnennung von OpenStreetMap | Hosting, z. B. bei netcup | später |

Bei einem eigenen Server ist der Planet rund 120 GB groß, mit dem `pmtiles`-Werkzeug lässt sich ein Gebiet extrahieren ([Anleitung](https://docs.protomaps.com/pmtiles/cli)). Ob MapLibre Native auf iOS PMTiles-Dateien lokal einbindet, ist nicht bestätigt. Laut [MapLibre-Dokumentation für Android](https://maplibre.org/maplibre-native/android/examples/data/PMTiles/) unterstützen PMTiles-Quellen keine Offline-Pakete, die App müsste also pro Plan eine fertige Datei laden. Das braucht einen kleinen Test.

Stand der Angaben: 7. Dezember 2026, von den Anbieterseiten gelesen. Die Bedingungen von Mapbox wurden nicht geprüft. Ob die Beta mit Premium-Testkonten bei Stadia schon als kommerziell gilt, ist vor dem Abschluss zu klären.

## Ausbaustufen

Die erste Version ist eine Leseansicht auf gespeicherte Pläne, danach folgen Suche und Navigation, zuletzt die iOS-Komfortfunktionen. Die Technologiewahl richtet sich nach allen drei Stufen.

1. **Leseansicht.** Plan wählen, "diesen fahre ich gerade", Standort auf der Strecke, nächste POIs in Fahrtrichtung mit Entfernung und Abbiegepunkt, Offline-Karte im Korridor, vorberechneter Weg zum POI als Linie, beide Rückkehr-Modi. Getestet mit dem eigenen Premium-Konto. Beta-Tester haben ebenfalls Premium und können Pläne speichern.
2. **Suche und Navigation.** Suche unterwegs entlang der Reststrecke (z. B. Bäckerei) über das Backend, dazu die schlanke Führung zum POI mit Linie, Standort und Restdistanz.
3. **Komfortfunktionen.** Apple Watch mit Richtung und Navigation zum nächsten POI, Live Activity und Dynamic Island mit Restdistanz, Siri und Kurzbefehle ("Wo ist der nächste Supermarkt?"), Geofencing-Hinweise in der Nähe geplanter POIs.

Die Hinweise der Stufe 3 sollen die leicht zu übersehende Garmin-Meldung ersetzen. Das Geofencing weicht vom Grundsatz ab, dass das Handy nicht mitläuft, und bleibt deshalb optional. Bei der Watch ist offen, ob die Daten auf der Uhr liegen oder das iPhone dabei sein muss.

**Zielfeature: Turn-by-Turn zum POI.** Langfristig lässt sich der Fahrer in der App mit Abbiegehinweisen zum POI navigieren, nicht nur über eine Linie auf der Karte. Das bleibt bei jeder Entscheidung im Blick, vor allem bei der Wahl der Karten- und Routing-Bausteine. Vorab zu prüfen ist, ob das Routing im Backend Abbiegehinweise liefert.

## Konten, Kosten und Verteilung

Zum Entwickeln auf dem eigenen iPhone braucht es noch kein bezahltes Konto, für die Beta über TestFlight schon. Die Angaben stammen aus dem Gespräch und wurden nicht auf den Seiten von Apple und Google geprüft, bitte vor der Anmeldung nachsehen.

|  | Apple | Google |
| --- | --- | --- |
| Programmgebühr | ca. 99 USD pro Jahr | ca. 25 USD einmalig |
| Entwickeln und Testen auf eigenem Gerät | ohne Mitgliedschaft möglich, installierte Apps verfallen nach 7 Tagen | kostenlos |
| Beta-Verteilung | TestFlight, nur mit Mitgliedschaft, für Tester kostenlos | Geschlossener Test, kostenlos |
| Besonderheit | Xcode läuft nur auf macOS | Persönliche Konten, die nach dem 13. November 2023 angelegt wurden, brauchen vor der Veröffentlichung einen geschlossenen Test mit mindestens 12 Testern über 14 Tage |
| Entwicklungsumgebung | Xcode mit Swift | Android Studio mit Kotlin, kostenlos auf Mac, Windows und Linux |

Die Mitgliedschaft bei Apple lohnt sich erst, wenn die ersten Tester die App installieren sollen. Das passt zum Grundsatz, vor der Beta wenig auszugeben. Die Anforderung bei Google passt zu einer Beta mit 15 bis 30 Testern, sobald Android ansteht.

Xcode kann keine Android-Apps bauen. Auch die Android-App schreibt die KI, Android Studio dient dann vor allem zum Bauen, Testen und Veröffentlichen.

## Offene Fragen und nächste Schritte

Vor dem Start der Umsetzung sind die Kartenquelle und der Offline-Test auf iOS zu klären.

**Offene Fragen**

- Bindet MapLibre Native auf iOS PMTiles-Dateien lokal ein, oder braucht es Offline-Pakete einer Kachel-API?
- OpenFreeMap (kostenlos, keine Garantie) oder Stadia Starter (20 USD/Monat)? Gilt die Beta mit Premium-Testkonten bei Stadia schon als kommerziell?
- Soll der Backend-Endpunkt für die Suche unterwegs den bestehenden `/api/analyze` erweitern oder neu angelegt werden? Er nimmt bisher eine GPX-Datei, die App bräuchte Standort, Reststrecke und Kategorie.
- Was zeigt die App offline für einen POI ohne vorberechneten Weg, etwa Luftlinie mit Richtungspfeil?
- Reicht eine gemeinsame Spezifikation für iOS und Android, oder kommt Kotlin Multiplatform für die gemeinsame Logik dazu?
- Soll die Watch eigenständig mit Daten auf der Uhr arbeiten oder mit dem iPhone in der Tasche?

**Nächste Schritte**

- [ ] Kartenquelle für die Beta festlegen und den PMTiles-Test auf iOS machen
- [ ] Spezifikation für Stufe 1 schreiben: Bildschirme, Datenformat des Plans, Positionslogik, Rückkehr-Modi
- [ ] Schnittstelle für die Suche unterwegs im Backend entwerfen
- [ ] Apple-Entwicklerkonto abschließen, sobald TestFlight gebraucht wird
