Ordenshalle 1.0.1 – Dungeonbrowser

Ausgangsbasis: Ordenshalle(1).zip (Version 1.0.0, TOC-Autor NvrKill).
Die Dungeonbrowser-Logik und die integrierte Oberfläche aus dem zuvor
entwickelten Stand 0.3.4 wurden gezielt in diese Basis übernommen.
Ursprüngliches Projekt: Gildenhalle von Robin.

Installation: WoW schließen, Ordenshalle-Ordner sichern und ersetzen.
SavedVariables unverändert lassen. Keine zusätzliche Datenmigration nötig.

/oh dungeon, /oh dungeons, /oh browser und /oh gruppe öffnen den neuen
Hauptreiter. Auch über Hauptfenster und Minimap-Rechtsklick erreichbar.
/oh gruppe <Text> bleibt die schnelle Gruppensuchmeldung.

Unteransichten: Gruppen finden, Gruppe erstellen, Meine Gruppe.
Rollenwahl, mehrere Dungeons, Levelbereiche, Spielstil, Voicechat,
Gruppendetails, Bewerbungen, Zusagen/Ablehnungen, Teilnehmerverwaltung,
Profilzugriff, Scrolllisten und Benachrichtigungen bei neuen Bewerbungen.
Hauptreiter mit Anzahl aktiver Gruppen und Hinweis auf offene Bewerbungen.
Herauslösen/integrieren nutzt denselben Inhaltsframe; Eingaben bleiben erhalten.

Protokoll 3 bleibt unverändert. Dungeonbrowser-Nachrichten sind kompatibel
mit 0.3.3/0.3.4; Mitglieder ohne Browser können diese nicht verarbeiten.
Dungeon-Katalog ist lokal, Levelbereiche sind Richtwerte. Bestätigte
Bewerbungen sind keine echten WoW-Gruppeneinladungen. Gruppengröße bezieht
sich auf die Ausschreibung, nicht auf die tatsächliche WoW-Gruppe.
Ausschreibungen werden alle 45 Sekunden aktualisiert und laufen nach
180 Sekunden ohne Aktualisierung ab.

Tests: logic.lua 124, transport.lua 22, rename.lua 13, dungeon.lua 27,
dungeon_ui.lua 40; zusammen 226 Prüfungen. 47 Lua-Dateien syntaktisch
geprüft mit texluac. UI-Tests mit simulierten Frames, kein WoW-Livetest.
