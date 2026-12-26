# Roblox-Flaggen-Shooter: Konzept

Status: freigegeben am 2026-12-26, mit Schrotflinte und Waffen-Aufsätzen. Der Name ist noch offen.

## Ziel
Ein Team-Shooter für Roblox, ähnlich wie Capture the Flag. Mehrere Maps, später leicht erweiterbar.

## Vom Auftraggeber entschieden
- Team-Shooter: Teams schalten sich gegenseitig aus.
- Nur eroberte Flaggen zählen, Abschüsse geben keine Punkte.
- 100 HP pro Spieler.
- Verschiedene Waffen mit unterschiedlichem Schaden pro Treffer, Richtwerte 15, 20 und 30 HP.
- Wiedereinstieg nach 5 Sekunden, eventuell 10. Entscheidung im Test.
- Mehrere Maps, später mehr.
- Die Schrotflinte ist dabei, mit 20 HP Schaden. Gleicher Schaden wie beim Sturmgewehr ist in Ordnung.
- Waffen lassen sich mit Aufsätzen verbessern, zum Beispiel Schalldämpfer und größeres Magazin.
- Upgrades für die Rüstung kommen später.

## Ausgestaltung durch den Entwickler
| Waffe | Schaden | Treffer bis zum Ausschalten | Eigenart |
|---|---|---|---|
| Maschinenpistole | 15 | 7 | sehr schnell, kurze Reichweite |
| Sturmgewehr | 20 | 5 | ausgewogen |
| Schrotflinte | 20 pro Schuss | 5 | breiter Streukegel, verzeiht ungenaues Zielen, kurze Reichweite |
| Scharfschützengewehr | 30 | 4 | langsam, große Reichweite |

- Rot gegen Blau, bis 6 gegen 6, automatisch ausgeglichen. Kein Schaden am eigenen Team.
- 3 Flaggen gewinnen. Nach 8 Minuten gewinnt das Team mit mehr Flaggen, sonst Unentschieden.
- Ausgeschaltete Träger lassen die Flagge fallen. Berührt das eigene Team sie, kehrt sie zurück, sonst nach 20 Sekunden von selbst.
- Alle Waffen sind von Anfang an frei. Nach dem Wiedereinstieg 3 Sekunden unverwundbar, bis man selbst schießt.
- Aufsätze: ein Platz für den Lauf, einer für das Magazin, einer für das Visier. Zum Start Schalldämpfer (Schuss leiser, etwas weniger Reichweite), langer Lauf (mehr Reichweite), großes Magazin (mehr Schuss, längeres Nachladen), Schnellmagazin (schnelleres Nachladen), Visier (stärkerer Zoom).
- Aufsätze ändern den Schaden nicht. In Version 1 sind alle frei wählbar, Freischalten kann später kommen.
- Drei Maps: Depot (Militärgelände), kleine Arena und größere Stadt. Abstimmung vor jeder Runde.
- Kein Blut. Stil seit dem 26.12.: realistischer Militär-Look in Richtung Frontlines statt buntem Comicstil.
- Anzeige: Punkte, Zeit, HP, Munition, Zustand der Flaggen.
- PC und Handy.

## Nicht in Version 1
Rüstung und Rüstungs-Upgrades, Shop, Käufe mit Robux, Level, gespeicherte Statistiken, weitere Spielmodi.

## Technik
- Eigener Ordner, getrennt von den Videos.
- Ergebnis ist eine Datei zum Öffnen in Roblox Studio.
- Der Server entscheidet über Treffer, Schaden, Flaggen und Punkte, damit Schummeln schwerer wird.
- Schaden, Wiedereinstiegszeit, Rundenlänge und Punkteziel stehen in einer Einstellungsdatei.
- Jede Map ist ein eigener Baustein mit Startpunkten und Flaggenplätzen.
- Hier lässt sich Studio nicht starten. Spielgefühl und Mehrspielerbetrieb müssen in Studio getestet werden.

## Umsetzungswege
1. **Code als Dateien, daraus eine Studio-Datei bauen (vom Auftraggeber freigegeben).** Versioniert und leicht erweiterbar. Nachteil: Änderungen aus Studio müssen zurück ins Repo übernommen werden.
2. Einzelne Skripte zum Einfügen in Studio. Kein Bauschritt, aber viel fehleranfällige Handarbeit.
3. Fertige Roblox-Vorlage anpassen. Schneller Start, aber Regeln und Maps sind schwerer frei zu gestalten.
