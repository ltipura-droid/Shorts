# Werkstatt
Sicherung von Stimme, 3D-Figuren und Drehbüchern der Shorts.

- `stimme/`: Vorlagen für Erzähler und Flüstern (KI-Stimme, erzeugt mit Qwen3-TTS; Nachsprechen mit dem Base-Modell, Referenztexte stehen in `werkzeuge/rec4.py`)
- `werkzeuge/lib.js`: Figuren, Licht, Kamera, Untertitel (three.js)
- `werkzeuge/`: `rec*.py` Aufnahme, `prev.js` Vorschauzeiten, `r2.js` Bilder rendern, `fin.sh` Video bauen, `full.py` Sprachprüfung
- `folgen/`: h = 3:07 Uhr, l = Leon will Geld, n = Ihr entscheidet. Je Folge: `lines.py` Text, `pick.py` beste Aufnahme, `build.py` Ton, `scene.js` Szenen

Ablauf: rec → pick → build → `npx esbuild <folge>/scene.js --bundle --minify --outfile=<folge>/b.js` → r2 → fin. Die Folgenordner liegen dabei neben `lib.js`.
