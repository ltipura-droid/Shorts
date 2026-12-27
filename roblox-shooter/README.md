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
| Sprinten | Shift halten | Stick ganz nach vorn |
| Hauptmenü | M | Knopf oben links |
| Waffen und Aufsätze | B | Hauptmenü, Reiter Waffen |

## Anpassen (in Studio)
- **Zeiten, HP, Punkte, Sounds:** `ReplicatedStorage > Shared > Config`. Wiedereinstieg: `RespawnTime`.
- **Waffen und Aufsätze:** `ReplicatedStorage > Shared > Weapons`
- **Grafik an/aus:** `Graphics` in derselben Datei. Licht, Nebel und Leuchten: `Lighting` im Explorer
- **Texte:** `ReplicatedStorage > Shared > Texts`
- **Maps:** `ServerStorage > Maps`. Zum Ansehen in den Workspace ziehen, danach zurücklegen.

- **Uniformen, Preise und Münzen:** `ReplicatedStorage > Shared > Catalog` (`Reward`: Münzen je Abschuss, Flagge und Sieg)

### Menü, Shop und Rangliste
- Münzen gibt es nur durchs Spielen. Sie zählen, wenn beide Teams Spieler haben, beim Testen in Studio immer.
- **Speichern:** Münzen, Uniformen und Rangliste bleiben nur in einem veröffentlichten Spiel erhalten. Zum Testen in Studio zusätzlich **File > Experience Settings > Security > Enable Studio Access to API Services** einschalten. Sonst zeigt das Menü „Fortschritt wird gerade nicht gespeichert“.
- **Muster einbauen:** `modelle/Uniformen.glb` genauso importieren wie die Soldaten, das Modell muss `Uniformen` heißen. Ohne die Datei tragen die Soldaten immer die normale Uniform.

### Neue Map
Eine Map in `ServerStorage > Maps` kopieren, umbenennen (ohne Komma) und umbauen. Sie braucht je ein Teil namens `RedFlag` und `BlueFlag` sowie SpawnLocations in den Teamfarben. In der Abstimmung erscheint sie von selbst.

## Echte Soldaten einbauen (am PC, einmalig)
Ohne diesen Schritt laufen die einfachen Figuren aus Einzelteilen herum. Mit ihm sind andere Spieler ein durchgehendes Menschenmodell.
1. In Studio **Import 3D** öffnen (Menü „Datei“ oder Reiter „Avatar“) und `modelle/SoldatRot.glb` wählen.
2. Einstellungen so lassen und **Import** drücken. Danach dasselbe mit `modelle/SoldatBlau.glb`.
3. Beide Modelle müssen genau `SoldatRot` und `SoldatBlau` heißen. Sie dürfen im Workspace liegen bleiben, das Spiel holt sie sich beim Start.
4. Zum Ansehen im Reiter **Test** einen lokalen Server mit 2 Spielern starten. Sich selbst sieht man nicht.

Körper, Haut, Jacke, Hose und Schuhe stammen aus MakeHuman (CC0: frei nutzbar, auch kommerziell). Helm, Weste, Taschen und Tarnmuster sind eigene Arbeit.

## Echte Waffen einbauen (am PC, einmalig)
Ohne diesen Schritt bestehen Waffen und eigene Arme aus Einzelteilen.
1. **Import 3D** öffnen, `modelle/Waffen.glb` wählen, Einstellungen so lassen, **Import** drücken. Die Netze nicht zusammenfassen lassen („Merge Meshes“ aus).
2. Das Modell muss genau `Waffen` heißen. Es darf im Workspace liegen bleiben, das Spiel holt es sich beim Start.
3. Die Datei enthält alle fünf Waffen, die Aufsätze und die Arme. Namen und Lage der Teile nicht ändern, das Spiel erkennt sie daran.

Neu bauen: `MH_DATA=<MakeHuman-Daten> python3 tools/build_waffen.py` (Formen in `tools/waffen_formen.py`, Arme in `tools/waffen_arme.py`).

## Eigene Texturen einbauen (am PC)
Ohne diesen Schritt nutzt das Spiel Robloxs eingebaute Materialien. Die Vorschaubilder zeigen schon die eigenen Texturen.

1. Den Ordner `texturen` herunterladen.
2. In Studio den **Material Manager** öffnen und für jede Zeile eine Variante anlegen:

| Name | Basismaterial |
|---|---|
| Beton | Concrete |
| Lackmetall | CorrodedMetal |
| Metall | Metal |
| Asphalt | Asphalt |
| Stoff | Fabric |

3. Die Bilder `_color`, `_normal`, `_roughness` und `_metalness` der Variante zuweisen, Studio lädt sie dabei hoch. Studs per Tile: 10.
4. Die Variante als Ersatz (Override) für ihr Basismaterial setzen.

Alternative: Die IDs der hochgeladenen Bilder in `texturen/ids.json` eintragen, dann werden sie beim Bauen fest eingesetzt:
`{"Beton": {"color": 1, "normal": 2, "roughness": 3, "metalness": 4}}`

## Grafik
- **Effekte:** Realistic-Licht mit Umgebungsverdeckung, weiche Schatten, Dunst, Bodennebel, Bloom, Kontaktschatten, Pfützen mit gespiegelter Map (ohne Spieler), Lichtkante in Teamfarbe.
- **Waffen:** Rückstoß, Laufwackeln, Nachladen mit Magazinbewegung, Mündungsfeuer, Hülsen, Einschläge, Zielfernrohr.
- **Figuren:** Alle haben denselben menschlichen Körper mit Helm und Weste; Farben für Haut, Kleidung und Ausrüstung stehen oben im Skript, das Team erkennt man an der Armbinde (`Uniform`). Beim Tod sackt die Figur zusammen.
- **Klang:** Es sind nur Sounds, die Roblox mitbringt. Bessere Schüsse: IDs aus der Toolbox in `Config > Sounds` eintragen.
- **Falls es ruckelt:** `Graphics` in der Config einzeln abschalten.

In eigenen Maps wirken diese Namen: `Pool` (Wasser), `Lamp` (Licht), `Slab` (Fläche für den Bodennebel).

## Für Entwickler
Änderungen in Studio landen nicht automatisch in diesem Ordner.

```
python3 tools/build_maps.py                      # Maps neu erzeugen
rojo build -o Flaggen-Shooter.rbxl               # Datei bauen (Rojo 7.7.0)
luau tests/run.luau                              # Regeln testen
python3 tests/test_maps.py                       # Maps testen
python3 tests/sim.py luau                        # Server über ganze Runden simulieren
python3 tests/client_sim.py luau                 # Spieler-Seite ausführen, PC und Handy
MH_DATA=<ara3d-data>/package/assets python3 tools/build_soldat.py  # Soldaten neu bauen (numpy, scipy, trimesh, embreex, xatlas; Daten: npm pack ara3d-data)
python3 tools/build_textures.py                  # Texturen neu erzeugen (numpy, pillow)
```
