"""Erzeugt nahtlose PBR-Texturen aus Rauschen. Start: python3 tools/build_textures.py

Je Material: _color, _normal (OpenGL, wie Roblox es erwartet), _roughness, _metalness.
Die Farbkarten sind hell und fast grau, weil Roblox sie mit der Teilfarbe multipliziert."""
import pathlib
import numpy as np
from PIL import Image

N = 512
OUT = pathlib.Path(__file__).resolve().parent.parent / "texturen"
rng = np.random.default_rng(7)
Y, X = np.mgrid[0:N, 0:N] / N


def noise(beta, low=1, high=N):
    """Nahtloses Rauschen ueber die Fouriertransformation. Grosses beta = weicher."""
    f = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None]) * N
    amp = np.where((f >= low) & (f <= high), 1 / np.maximum(f, 1) ** beta, 0)
    n = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * amp).real
    return (n - n.min()) / (n.max() - n.min())


def step(v, a, b):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, color, height, rough, metal, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    img = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    img(color).save(OUT / f"{name}_color.png", optimize=True)
    img(n / 2 + 0.5).save(OUT / f"{name}_normal.png", optimize=True)
    img(rough).save(OUT / f"{name}_roughness.png", optimize=True)
    img(np.broadcast_to(metal, (N, N))).save(OUT / f"{name}_metalness.png", optimize=True)
    print(name)


def tint(v, dark, light):
    return np.array(dark) * (1 - v[..., None]) + np.array(light) * v[..., None]


def mix(a, b, m):
    return a * (1 - m[..., None]) + b * m[..., None]


def build():
    OUT.mkdir(exist_ok=True)
    big, fine, grain = noise(1.6), noise(1.0, 4), noise(0.3, 40)

    # Beton: Flecken, Poren, Risse, Schalungsfugen
    pores = step(noise(0.6, 25, 120), 0.72, 0.8)
    cracks = 1 - step(np.abs(noise(1.5, 2) - 0.5), 0.0, 0.007)
    seam = np.maximum(1 - step(np.minimum(X, 1 - X), 0.002, 0.007), 1 - step(np.minimum(Y, 1 - Y), 0.002, 0.007))
    v = 0.62 * big + 0.25 * fine + 0.13 * grain
    c = tint(v, (0.58, 0.57, 0.55), (0.95, 0.94, 0.92)) * (1 - 0.45 * np.maximum.reduce([pores, cracks, seam]))[..., None]
    save("Beton", c, 0.4 * fine + 0.12 * grain - 0.5 * pores - 0.6 * cracks - 0.8 * seam, 0.72 + 0.25 * fine, 0, 5)

    # Lackiertes Metall mit Rost und Kratzern
    rust = step(0.7 * noise(1.4) + 0.3 * noise(0.8, 8), 0.6, 0.7)
    streak = noise(0.2, 30).mean(axis=0, keepdims=True).repeat(N, 0)
    scratch = step(np.abs(np.sin((X * 3 + Y * 5) * np.pi * 2 + 6 * noise(2))), 0, 0.004) < 0.5
    paint = tint(0.7 * big + 0.3 * grain, (0.72, 0.72, 0.72), (0.96, 0.96, 0.96)) * (0.92 + 0.16 * (streak - streak.min()) / np.ptp(streak))[..., None]
    c = mix(paint, tint(noise(0.9, 6), (0.24, 0.1, 0.04), (0.66, 0.33, 0.14)), rust)
    c = np.where(scratch[..., None], 0.55, c)
    save("Lackmetall", c, 0.05 * grain - 0.5 * rust + 0.5 * rust * grain, 0.42 + 0.5 * rust + 0.08 * grain, 0.55 * (1 - rust), 4)

    # Rohes Metall, gebuerstet
    brushed = noise(0.1, 20).mean(axis=1, keepdims=True).repeat(N, 1)
    brushed = (brushed - brushed.min()) / np.ptp(brushed)
    c = tint(0.5 * brushed + 0.5 * big, (0.6, 0.61, 0.63), (0.92, 0.93, 0.95))
    save("Metall", mix(c, tint(grain, (0.35, 0.2, 0.12), (0.55, 0.36, 0.22)), step(noise(1.3), 0.7, 0.8)), 0.4 * brushed + 0.1 * grain, 0.3 + 0.3 * brushed + 0.2 * big, 0.85, 2)

    # Asphalt: Koernung, Risse, abgefahrene Stellen
    stones = noise(0.15, 60, 200)
    cracks = 1 - step(np.abs(noise(1.4, 2) - 0.5), 0.0, 0.008)
    c = tint(0.45 * stones + 0.55 * big, (0.5, 0.5, 0.5), (0.98, 0.97, 0.95)) * (1 - 0.6 * cracks)[..., None]
    save("Asphalt", c, 0.7 * stones - 0.9 * cracks, 0.95 - 0.35 * step(big, 0.5, 0.75), 0, 4)

    # Grober Stoff fuer Sandsaecke und Planen
    weave = 0.5 + 0.25 * np.sin(X * np.pi * 2 * 128) * np.sign(np.sin(Y * np.pi * 2 * 64)) + 0.25 * np.sin(Y * np.pi * 2 * 128)
    c = tint(0.4 * weave + 0.4 * big + 0.2 * grain, (0.52, 0.5, 0.46), (0.98, 0.96, 0.9))
    save("Stoff", c, 0.12 * weave + 1.2 * big, 0.93 + 0.05 * grain, 0, 3)


if __name__ == "__main__":
    build()
