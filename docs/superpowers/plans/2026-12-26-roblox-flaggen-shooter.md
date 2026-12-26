# Roblox-Flaggen-Shooter Implementation Plan

> **For agentic workers:** use superpowers:executing-plans. Steps use checkbox syntax.

**Goal:** Eine Datei für Roblox Studio mit einem spielbaren Team-Shooter um Flaggen.
**Architecture:** Reine Regeln (ohne Roblox-API) in `src/shared`, hier testbar. Server entscheidet über Treffer, Flaggen und Punkte. Client zeigt an und steuert. Maps werden als Modelle erzeugt und liegen in `ServerStorage/Maps`.
**Tech Stack:** Luau, Rojo 7.4.4, luau CLI (Tests), luau-lsp (Typprüfung gegen die Roblox-API), Python (Maps).
**Spec:** `docs/superpowers/specs/2026-12-26-roblox-flaggen-shooter-design.md`

## Global Constraints
- 100 HP. Schaden: MP 15, Sturmgewehr 20, Schrotflinte 20 pro Schuss, Scharfschützengewehr 30.
- Wiedereinstieg 5 s, Schutz 3 s, Runde 480 s, 3 Flaggen, Flaggenrückkehr 20 s. Alles in `Config.luau`.
- Nur Flaggen geben Punkte. Aufsätze ändern den Schaden nicht.
- Alles unter `roblox-shooter/`, die Videos bleiben unberührt.

## Review Focus
- Träger verlässt das Spiel: Flagge fällt.
- Träger stürzt ab: Flagge kehrt heim.
- Rundenende während des Wartens: niemand steigt in die alte Runde ein.
- Gefälschte Schüsse (zu schnell, zu weit, NaN): abgelehnt.
- Ungültige Waffenauswahl: Standard statt Fehler.

### Task 1: Regeln
Files: `src/shared/{Config,Weapons,FlagRules,MatchRules,ShotRules}.luau`, `tests/run.luau`
- [ ] Tests schreiben, fehlschlagen sehen, Regeln bauen, Tests grün, Commit
### Task 2: Maps
Files: `tools/build_maps.py`, `tests/test_maps.py`, `maps/{Arena,Stadt}.model.json`
- [ ] 6 Startpunkte pro Team, je eine Flagge, nichts steckt in Wänden, Weg von Flagge zu Flagge existiert
### Task 3: Server
Files: `src/server/{Main.server,Flags,Combat}.luau`
- [ ] Abstimmung, Runde, Teams, Flaggen, Schaden; Typprüfung ohne Fehler
### Task 4: Client
Files: `src/client/{Main.client,Gun,Hud,Menu}.luau`, `src/shared/{GunModel,Texts}.luau`
- [ ] Schießen, Zielen, Nachladen, Anzeige, Waffenmenü, Handy-Knöpfe; Typprüfung ohne Fehler
### Task 5: Ausliefern
- [ ] `.rbxl` bauen, Anleitung schreiben, Map-Vorschau rendern, Commit und Push
