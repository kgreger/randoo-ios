# Startprompt für Claude Code

Im Terminal `cd ~/Code/randoo/randoo-ios`, dort `claude` starten und Folgendes einfügen:

---

Wir bauen heute die erste lauffähige Version der Randoo iOS App auf mein iPhone. Lies zuerst `CLAUDE.md` und die beiden Dokumente in `docs/`. Die Web-App liegt in `../randoo` (Datenformate in `frontend/src/lib/api.ts`, `plans.ts`, `geo.ts`, Schema in `supabase/schema.sql`).

Ziel für heute ist Stufe 1 in der Reihenfolge aus `CLAUDE.md`, Schritte 1 bis 7, Schritt 8 nur wenn noch Zeit bleibt. Die erste Zwischenmarke ist eine App, die auf dem iPhone startet, mich anmeldet und meine Pläne listet. Sag mir kurz Bescheid, wenn sie erreicht ist, dann machen wir weiter.

Gehe so vor:
1. Prüfe, was auf diesem Mac vorhanden ist (Xcode-Version, verbundenes iPhone mit `xcrun devicectl list devices`, `xcodegen`). Sag mir, was fehlt und was ich tun muss (zum Beispiel Entwicklermodus, Team in Xcode wählen), und frag nur, wenn du wirklich nicht weiterkommst.
2. Lege das Projekt mit XcodeGen an, initialisiere ein Git-Repo mit `.gitignore` (inklusive `Config/Secrets.xcconfig`) und arbeite auf einem Branch, nicht auf `main`.
3. Übernimm Supabase-URL und öffentlichen Schlüssel aus `../randoo/frontend/.env` in `Config/Secrets.xcconfig`. Gib die Werte nie im Chat aus und checke sie nicht ein.
4. Teste Datenzugriff und Koordinatenreihenfolge an einem echten Plan aus meinem Konto, bevor du die Karte baust. Das Passwort tippe ich selbst in der App ein.
5. Baue nach jeder größeren Änderung mit `xcodebuild`, behebe Fehler selbst und installiere die App auf dem iPhone, sobald sie läuft.

Wenn du eine Entscheidung brauchst, die nicht in den Dokumenten steht, nimm den einfachsten Weg, sag mir kurz welchen, und mach weiter.
