# Flaggen-Shooter für Roblox

Rot gegen Blau: Hol die gegnerische Flagge und bring sie in deine Basis. Der Name ist noch ein Platzhalter.

## Starten
1. `Flaggen-Shooter.rbxl` herunterladen und in Roblox Studio öffnen.
2. Auf **Play** drücken. Eine Runde startet auch allein.
3. Zum Testen mit Gegnern: im Reiter **Test** einen lokalen Server mit 2 oder mehr Spielern starten.
4. Zum Veröffentlichen: **File > Publish to Roblox**. In den Spieleinstellungen die maximale Spielerzahl auf 12 setzen.

## Steuerung
| | PC | Handy |
|---|---|---|
| Schießen | linke Maustaste | Feuer (links oder rechts) |
| Zielen | rechte Maustaste halten | Zielen antippen |
| Nachladen | R | Laden |
| Waffen und Aufsätze | B | Knopf oben links |

## Anpassen (in Studio)
- **Zeiten, HP, Punkte, Sounds:** `ReplicatedStorage > Shared > Config`. Wiedereinstieg: `RespawnTime`.
- **Waffen und Aufsätze:** `ReplicatedStorage > Shared > Weapons`
- **Texte:** `ReplicatedStorage > Shared > Texts`
- **Maps:** `ServerStorage > Maps`. Zum Ansehen in den Workspace ziehen, danach zurücklegen.

### Neue Map
Eine Map in `ServerStorage > Maps` kopieren, umbenennen (ohne Komma) und umbauen. Sie braucht je ein Teil namens `RedFlag` und `BlueFlag` sowie SpawnLocations in den Teamfarben. In der Abstimmung erscheint sie von selbst.

## Für Entwickler
Änderungen in Studio landen nicht automatisch in diesem Ordner.

```
python3 tools/build_maps.py                      # Maps neu erzeugen
rojo build -o Flaggen-Shooter.rbxl               # Datei bauen (Rojo 7.4.4)
luau tests/run.luau                              # Regeln testen
python3 tests/test_maps.py                       # Maps testen
python3 tests/sim.py luau                        # Server über ganze Runden simulieren
```
