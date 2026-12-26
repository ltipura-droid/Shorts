# Roblox-Flaggen-Shooter: Konzept

Status: Entwurf, wartet auf Freigabe. Der Name ist noch offen.

## Ziel
Ein Team-Shooter für Roblox, ähnlich wie Capture the Flag. Mehrere Maps, später leicht erweiterbar.

## Vom Auftraggeber entschieden
- Team-Shooter: Teams schalten sich gegenseitig aus.
- Nur eroberte Flaggen zählen, Abschüsse geben keine Punkte.
- 100 HP pro Spieler.
- Verschiedene Waffen mit unterschiedlichem Schaden pro Treffer, Richtwerte 15, 20 und 30 HP.
- Wiedereinstieg nach 5 Sekunden, eventuell 10. Entscheidung im Test.
- Mehrere Maps, später mehr.

## Vorschläge (noch zu bestätigen)
| Waffe | Schaden | Treffer bis zum Ausschalten | Eigenart |
|---|---|---|---|
| Maschinenpistole | 15 | 7 | sehr schnell, kurze Reichweite |
| Sturmgewehr | 20 | 5 | ausgewogen |
| Scharfschützengewehr | 30 | 4 | langsam, große Reichweite |

- Rot gegen Blau, bis 6 gegen 6, automatisch ausgeglichen. Kein Schaden am eigenen Team.
- 3 Flaggen gewinnen. Nach 8 Minuten gewinnt das Team mit mehr Flaggen, sonst Unentschieden.
- Ausgeschaltete Träger lassen die Flagge fallen. Berührt das eigene Team sie, kehrt sie zurück, sonst nach 20 Sekunden von selbst.
- Alle Waffen sind von Anfang an frei. Nach dem Wiedereinstieg 3 Sekunden unverwundbar, bis man selbst schießt.
- Zwei Maps zum Start: kleine Arena und größere Stadt. Abstimmung vor jeder Runde.
- Bunter Comicstil, kein Blut.
- Anzeige: Punkte, Zeit, HP, Munition, Zustand der Flaggen.
- PC und Handy.

## Nicht in Version 1
Shop, Käufe mit Robux, Level, gespeicherte Statistiken, weitere Spielmodi.

## Technik
- Eigener Ordner, getrennt von den Videos.
- Ergebnis ist eine Datei zum Öffnen in Roblox Studio.
- Der Server entscheidet über Treffer, Schaden, Flaggen und Punkte, damit Schummeln schwerer wird.
- Schaden, Wiedereinstiegszeit, Rundenlänge und Punkteziel stehen in einer Einstellungsdatei.
- Jede Map ist ein eigener Baustein mit Startpunkten und Flaggenplätzen.
- Hier lässt sich Studio nicht starten. Spielgefühl und Mehrspielerbetrieb müssen in Studio getestet werden.

## Umsetzungswege
1. **Code als Dateien, daraus eine Studio-Datei bauen (gewählt vom Entwickler, noch zu bestätigen).** Versioniert und leicht erweiterbar. Nachteil: Änderungen aus Studio müssen zurück ins Repo übernommen werden.
2. Einzelne Skripte zum Einfügen in Studio. Kein Bauschritt, aber viel fehleranfällige Handarbeit.
3. Fertige Roblox-Vorlage anpassen. Schneller Start, aber Regeln und Maps sind schwerer frei zu gestalten.
