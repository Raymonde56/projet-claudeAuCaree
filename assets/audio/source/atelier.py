"""Outils communs à sons.py et musiques.py : filtres, résonateurs, salles, boucles, niveaux, écriture en Ogg.

    apt install fluidsynth musescore-general-soundfont sonic-pi-samples ffmpeg
    pip install numpy scipy

Tout son est un tableau (échantillons,) ou (échantillons, 2) de réels, à 44 100 Hz. Une graine fixe par son : refaire un son
donne le même fichier.
"""
import subprocess
from pathlib import Path

import numpy as np
from scipy import signal

RATE = 44100
OUT = Path(__file__).resolve().parent.parent
SAMPLES = Path("/usr/share/sonic-pi/samples")  # enregistrements CC0, voir CREDITS.md
TAKES = Path(__file__).resolve().parent / "enregistrements"  # vrais enregistrements libres, voir CREDITS.md
TAU = 2 * np.pi


def count(seconds):
    return int(round(seconds * RATE))


def clock(seconds):
    return np.arange(count(seconds)) / RATE


def noise(rng, seconds, color=0.0):
    """Bruit blanc (0), rose (1) ou brun (2), de valeur efficace 1. Il boucle sans raccord."""
    n = count(seconds)
    spectrum = np.fft.rfft(rng.standard_normal(n))
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 20.0)
    made = np.fft.irfft(spectrum * f ** (-color / 2), n)
    return made / made.std()


def band(x, low=None, high=None, order=2, loops=False):
    """Passe-bande, passe-haut ou passe-bas. `loops` : filtre en anneau, pour garder une boucle sans raccord."""
    if low and high:
        sos = signal.butter(order, [low, high], "bandpass", fs=RATE, output="sos")
    elif low:
        sos = signal.butter(order, low, "highpass", fs=RATE, output="sos")
    else:
        sos = signal.butter(order, high, "lowpass", fs=RATE, output="sos")
    if not loops:
        return signal.sosfilt(sos, x, axis=0)
    return signal.sosfilt(sos, np.concatenate([x] * 3), axis=0)[len(x):2 * len(x)]


def fall(seconds, decay, attack=0.002):
    """Enveloppe d'un objet frappé : montée `attack`, puis perte de 60 dB en `decay` secondes, et fin en fondu."""
    t = clock(seconds)
    e = np.minimum(t / attack, 1.0) * np.exp(-6.9 * t / decay)
    tail = min(count(0.02), len(e))
    e[-tail:] *= np.linspace(1, 0, tail)
    return e


def curve(seconds, points):
    """Courbe douce passant par des points [seconde, valeur]."""
    t = clock(seconds)
    p = np.array(points, float)
    i = np.clip(np.searchsorted(p[:, 0], t, "right") - 1, 0, len(p) - 2)
    u = np.clip((t - p[i, 0]) / np.maximum(p[i + 1, 0] - p[i, 0], 1e-9), 0, 1)
    return p[i, 1] + (p[i + 1, 1] - p[i, 1]) * u * u * (3 - 2 * u)


def tone(freq, seconds, partials=((1, 1.0),), phase=0.0):
    """Son tenu ; `freq` est un nombre ou une courbe."""
    f = np.broadcast_to(np.asarray(freq, float), (count(seconds),))
    angle = TAU * np.cumsum(f) / RATE + phase
    return sum(a * np.sin(k * angle + k * k) for k, a in partials)


# Matière -> (rapports des résonances, durée de la première, perte de durée vers l'aigu, grain du choc en Hz).
MATTERS = {
    "tole": ([1, 1.47, 2.09, 2.56, 3.39, 4.08, 5.21, 6.7, 8.3, 10.1], 0.9, 0.55, 6000),
    "poutre": ([1, 2.76, 5.4, 8.93, 13.3], 1.6, 0.7, 5000),
    "fonte": ([1, 1.62, 2.31, 3.27, 4.51, 6.03], 0.35, 0.6, 3500),
    "bois": ([1, 2.4, 3.9, 5.6, 7.9], 0.13, 0.7, 2500),
    "verre": ([1, 2.32, 4.25, 6.63, 9.38], 0.9, 0.5, 14000),
    "cloche": ([0.5, 1, 1.19, 1.5, 2, 2.51, 3.01, 4.17, 5.4], 3.0, 0.75, 9000),
    "beton": ([1, 1.7, 2.6, 3.8], 0.09, 0.5, 1400),
}


def strike(rng, matter, freq, seconds=1.0, force=1.0, decay=1.0):
    """Objet frappé : un choc très court excite les résonances propres à sa matière. Crête 1 pour `force` 1."""
    ratios, length, loss, grain = MATTERS[matter]
    t = clock(seconds)
    made = np.zeros(len(t))
    for ratio in ratios:
        f = freq * ratio * (1 + rng.normal(0, 0.006))
        if f > 16000:
            continue
        d = length * decay * ratio ** -loss
        # Deux modes presque égaux battent entre eux : le métal vit au lieu de siffler.
        for detune in (-0.0015, 0.0015):
            made += rng.uniform(0.5, 1.0) * ratio ** -0.55 * np.exp(-6.9 * t / d) * np.sin(TAU * f * (1 + detune) * t + rng.uniform(0, TAU))
    made *= np.minimum(t / 0.0006, 1)
    made /= np.abs(made).max()
    hit = band(rng.standard_normal(len(t)), high=grain) * np.exp(-t / 0.004)
    made = made + 0.5 * hit / (np.abs(hit).max() + 1e-9)
    tail = count(0.03)
    made[-tail:] *= np.linspace(1, 0, tail)
    return force * made / np.abs(made).max()


def mix(seconds, *parts, loops=False):
    """Additionne des [départ en secondes, son, niveau]. `loops` : ce qui dépasse revient au début."""
    n = count(seconds)
    wide = any(p[1].ndim == 2 for p in parts)
    made = np.zeros((n, 2) if wide else n)
    for start, sound, level in parts:
        if wide and sound.ndim == 1:
            sound = np.stack([sound, sound], 1)
        at = count(start)
        while len(sound) and at < n:
            take = min(n - at, len(sound))
            made[at:at + take] += sound[:take] * level
            sound = sound[take:]
            if not loops:
                break
            at = 0
    return made


def pan(x, side):
    """De -1 (gauche) à 1 (droite), à puissance constante."""
    a = (side + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], 1) * np.sqrt(2)


def sample(name, speed=1.0):
    """Enregistrement CC0, en mono, crête 1. `speed` : hauteur et durée changent ensemble."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(SAMPLES / f"{name}.flac"), "-f", "f32le", "-ac", "1", "-ar",
                          str(int(RATE / speed)), "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)
    return x / np.abs(x).max()


_takes = {}


def _read(name):
    if name not in _takes:
        path = next(TAKES.glob(f"{name}.*"))
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", str(RATE), "-"],
                             capture_output=True, check=True).stdout
        _takes[name] = np.frombuffer(raw, np.float32).astype(float)
    return _takes[name]


def take(name, speed=1.0, start=0.0, end=None):
    """Extrait d'un vrai enregistrement, en mono, crête 1. `start` et `end` : secondes du fichier d'origine.
    `speed` : hauteur et durée changent ensemble ; en dessous de 1, l'objet devient plus gros."""
    x = _read(name)[count(start):count(end) if end else None]
    if speed != 1.0:
        x = signal.resample_poly(x, 1000, int(round(1000 * speed)))
    x = x - x.mean()
    x = x / np.abs(x).max()
    n = min(count(0.004), len(x) // 4)
    tail = min(count(0.03), len(x) // 4)
    x[:n] *= np.linspace(0, 1, n)
    x[-tail:] *= np.linspace(1, 0, tail)
    return x


def even(x, rms=0.2):
    """Même force pour tous les fonds, quel que soit le micro d'origine."""
    return x * rms / x.std()


def tile(name, speed, turns):
    """Répète une prise qui boucle déjà, comme un moteur au ralenti. La durée obtenue contient `turns` tours exacts."""
    x = _read(name).copy()
    x[-220:] += np.linspace(0, x[0] - x[-1], 220)  # ramène la fin sur le début, sans claquement
    n = int(round(len(x) * turns / speed))
    return even(np.interp(np.arange(n) * len(x) * turns / n, np.arange(len(x) + 1), np.append(x, x[0]), period=len(x)))


def ring(x, seconds, fade=0.3):
    """Boucle sans raccord prise dans un enregistrement régulier : la suite de la prise se fond dans son début."""
    n, f = count(seconds), count(fade)
    made = x[:n].copy()
    up = np.linspace(0, np.pi / 2, f)
    made[:f] = x[:f] * np.sin(up) + x[n:n + f] * np.cos(up)
    return even(made)


def bed(rng, x, seconds, grain=0.7):
    """Fond continu et sans raccord tiré d'une prise courte : des morceaux pris au hasard, fondus l'un dans l'autre."""
    size = min(count(grain), len(x) * 2 // 3)
    n = count(seconds)
    steps = int(np.ceil(n / (size / 2)))
    window = np.sin(np.pi * (np.arange(size) + 0.5) / size)
    made = np.zeros(n)
    for k in range(steps):
        at = int(k * n / steps)
        cut = rng.integers(0, len(x) - size + 1)
        np.add.at(made, (at + np.arange(size)) % n, x[cut:cut + size] * window)
    return even(made)


_rooms = {}
# Salle -> (durée de l'écho en secondes, premier retour en ms, coupure des aigus, graves gardés).
ROOMS = {"atelier": (0.9, 11, 4500, 150), "halle": (2.6, 23, 3800, 120), "nef": (4.8, 34, 3200, 140), "dehors": (0.7, 45, 2200, 200)}


def _get_room(name):
    if name not in _rooms:
        decay, first, high, low = ROOMS[name]
        rng = np.random.default_rng(len(name) * 7 + first)
        t = clock(decay * 1.15)
        sides = []
        for _ in range(2):
            tail = np.zeros(len(t))
            for f0, f1, share in ((None, 500, 1.1), (500, 2000, 1.0), (2000, None, 0.5)):  # l'aigu meurt plus vite
                tail += band(rng.standard_normal(len(t)), f0, f1) * np.exp(-6.9 * t / (decay * share))
            tail *= np.minimum(t / (first / 1000 * 2), 1)
            for _ in range(7):
                tail[count(first / 1000 * rng.uniform(1, 3.5))] += rng.choice([-1, 1]) * rng.uniform(1, 3)
            tail = band(band(tail, low), high=high, order=1)
            sides.append(tail / np.sqrt((tail ** 2).sum()))
        _rooms[name] = np.stack(sides, 1)
    return _rooms[name]


def room(x, name, wet, loops=False):
    """Place un son dans une salle ; il ressort en stéréo, plus long, sauf une boucle, dont l'écho revient au début."""
    dry = np.stack([x, x], 1) if x.ndim == 1 else x
    echo = signal.fftconvolve(dry, _get_room(name), axes=0)
    if loops:
        n = len(dry)
        folded = np.zeros_like(dry)
        for at in range(0, len(echo), n):
            part = echo[at:at + n]
            folded[:len(part)] += part
        return dry * (1 - wet * 0.4) + folded * wet
    made = np.zeros_like(echo)
    made[:len(dry)] += dry * (1 - wet * 0.4)
    return made + echo * wet


def warm(x, drive=1.5):
    """Légère saturation : arrondit les crêtes et ajoute du corps."""
    return np.tanh(x * drive) / np.tanh(drive)


def loudness(x):
    """Volume perçu en LUFS (ITU-R BS.1770), avec ses deux seuils."""
    x = x[:, None] if x.ndim == 1 else x
    b, a = [1.53084, -2.65098, 1.16907], [1.0, -1.66365, 0.71260]
    y = signal.lfilter(b, a, x, axis=0)
    y = signal.lfilter([1.0, -2.0, 1.0], [1.0, -1.98917, 0.98920], y, axis=0)
    size, hop = count(0.4), count(0.1)
    if len(y) < size:
        y = np.concatenate([y, np.zeros((size - len(y), y.shape[1]))])
    power = np.array([(y[i:i + size] ** 2).mean(0).sum() for i in range(0, len(y) - size + 1, hop)]) + 1e-12
    if x.shape[1] == 1:
        power = power * 2  # un son mono sort des deux côtés
    db = -0.691 + 10 * np.log10(power)
    kept = power[db > -70]
    if not len(kept):
        return -70.0
    kept = power[db > max(-70, -0.691 + 10 * np.log10(kept.mean()) - 10)]
    return -0.691 + 10 * np.log10(kept.mean())


def level(x, target, peak=-1.5):
    """Règle le volume perçu, sans jamais dépasser `peak` dB en crête."""
    x = x * 10 ** ((target - loudness(x)) / 20)
    limit = 10 ** (peak / 20)
    top = np.abs(x).max()
    if top <= limit:
        return x
    if top < limit * 2:  # quelques crêtes : arrondies plutôt que tout baisser
        knee = limit * 0.7
        over = np.abs(x) > knee
        x = x.copy()
        x[over] = np.sign(x[over]) * (knee + (limit - knee) * np.tanh((np.abs(x[over]) - knee) / (limit - knee)))
        return x
    return x * limit / top


def trim(x, floor=-58):
    """Coupe le silence de la fin, puis la ferme en fondu."""
    env = np.abs(x).max(1) if x.ndim == 2 else np.abs(x)
    loud = np.nonzero(env > env.max() * 10 ** (floor / 20))[0]
    x = x[:loud[-1] + 1].copy()
    n = min(count(0.05), len(x) // 4)
    fade = np.linspace(1, 0, n)
    x[-n:] *= fade[:, None] if x.ndim == 2 else fade
    return x


def save(x, path, quality=5):
    path = OUT / path
    path.parent.mkdir(parents=True, exist_ok=True)
    channels = 1 if x.ndim == 1 else 2
    # Les métadonnées et le numéro de flux restent fixes : le même son donne le même fichier.
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", str(channels), "-ar", str(RATE), "-i", "-", "-c:a", "libvorbis",
                    "-q:a", str(quality), "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-serial_offset", "1", str(path)],
                   input=x.astype(np.float32).tobytes(), check=True)
