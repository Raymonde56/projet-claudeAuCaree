"""Compose et joue les musiques du jeu dans assets/audio/musique/ :

    python assets/audio/source/musiques.py [titre usine village menace fin]

Tout part de quatre notes, ré la sol mi. L'IA les dit au piano et au célesta, sur une mesure carrée ; les habitants les
chantent à la clarinette et à l'accordéon, en valse. C'est la même mélodie : le joueur est né chez eux.

« usine » est écrite en quatre couches de même longueur, que le jeu superpose : base, machines, reseau, tension.
"""
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import mido
from scipy.io import wavfile

from atelier import *

FONT = "/usr/share/sounds/sf3/MuseScore_General_Full.sf3"
TICKS = 960
STEPS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
LOUDNESS = -20.0
TAIL = 7.0

# programme General MIDI, volume visé dans le mélange (LUFS), côté, salle, part de salle, coupe-bas, coupe-haut
PLAYERS = {
    "piano": (0, -20, -0.1, "halle", 0.34, 45, 2600),  # feutre posé sur les cordes
    "celesta": (8, -29, 0.35, "nef", 0.5, 200, 7000),
    "vibraphone": (11, -26, -0.4, "halle", 0.45, 120, 6000),
    "marimba": (12, -23, 0.3, "atelier", 0.3, 90, 5000),
    "accordeon": (21, -22, 0.28, "atelier", 0.35, 150, 4200),
    "guitare": (24, -23, -0.25, "atelier", 0.35, 70, 5000),
    "violoncelle": (42, -23, 0.18, "halle", 0.38, 55, 4200),
    "tremolo": (44, -27, -0.2, "nef", 0.4, 110, 4500),
    "pizzicato": (45, -24, 0.12, "halle", 0.3, 50, 4500),
    "timbales": (47, -26, 0.0, "nef", 0.35, 35, 2500),
    "cordes": (48, -25, 0.0, "nef", 0.42, 80, 4200),
    "cors": (60, -24, -0.3, "nef", 0.5, 70, 2800),
    "clarinette": (71, -20, -0.12, "atelier", 0.42, 130, 5500),
    "nappe": (89, -28, 0.0, "nef", 0.4, 70, 2200),
    "taiko": (116, -23, 0.0, "nef", 0.32, 32, 3000),
}


def pitch(name):
    step, mark, octave = re.fullmatch(r"([A-G])([#b]?)(-?\d)", name).groups()
    return 12 * (int(octave) + 1) + STEPS[step] + {"#": 1, "b": -1, "": 0}[mark]


def line(text, start=0.0, force=70, shift=0, hold=0.97):
    """« D5:1.5 A5:1.5 G5+D5:1 | r:2 » : notes et durées en temps, r pour un silence. Rend [(temps, durée, hauteur, force)]."""
    made, at = [], start
    for word in text.replace("|", " ").split():
        names, length = word.split(":")
        if names != "r":
            made += [(at, float(length) * hold, pitch(n) + shift, force) for n in names.split("+")]
        at += float(length)
    return made


class Score:
    def __init__(self, name, tempo, bars, beats=4, sway=0.0, tail=None, mixing=None):
        self.name, self.tempo, self.bars, self.beats, self.sway, self.tail = name, tempo, bars, beats, sway, tail
        self.rng = np.random.default_rng(sum(map(ord, name)))
        self.seconds = bars * beats * 60 / tempo
        self.mixing = mixing or {}  # volumes propres au morceau ; « chocs » : les percussions de métal
        self.parts = {}
        self.hits = {}
        self.swells = {}

    def play(self, player, notes, layer="base"):
        self.parts.setdefault((layer, player), []).extend(notes)

    def swell(self, player, points, layer="base"):
        """Souffle de l'archet : [(temps, 0 à 1), ...]"""
        self.swells[(layer, player)] = points

    def hit(self, layer, beat, x, gain):
        self.hits.setdefault(layer, []).append((max(self.when(beat) + self.rng.normal(0, 0.003), 0), x, gain))

    def when(self, beat):
        """Temps en secondes. `sway` : le jeu respire de quelques centièmes sur quatre mesures, et retombe juste."""
        turn = 4 * self.beats
        return beat * 60 / self.tempo + self.sway * np.sin(TAU * beat / turn) + self.sway * 0.4 * np.sin(TAU * 2 * beat / turn)

    def _write(self, key, notes, path):
        layer, player = key
        program = PLAYERS[player][0]
        rng = np.random.default_rng(sum(map(ord, self.name + layer + player)))
        events = [(0, 0, mido.Message("program_change", program=program)), (0, 0, mido.Message("control_change", control=7, value=100))]
        pps = TICKS * 2  # tempo de 120 : une seconde fait deux noires
        spread = 0.011 if player not in ("cordes", "nappe", "tremolo") else 0.02
        for beat, length, note, force in notes:
            start = max(self.when(beat) + rng.normal(0, spread), 0.0)
            stop = max(start + 0.05, self.when(beat + length))
            velocity = int(np.clip(force + rng.normal(0, 4), 8, 120))
            events += [(int(start * pps), 2, mido.Message("note_on", note=int(note), velocity=velocity)), (int(stop * pps), 1, mido.Message("note_off", note=int(note)))]
        points = self.swells.get(key)
        if points:
            end = self.bars * self.beats
            for beat in np.arange(0, end, 0.25):
                value = np.interp(beat, [p[0] for p in points], [p[1] for p in points])
                events.append((int(self.when(beat) * pps), 0, mido.Message("control_change", control=11, value=int(127 * np.clip(value, 0, 1)))))
        events.append((int((self.seconds + TAIL) * pps), 3, mido.Message("control_change", control=1, value=0)))
        track, last = mido.MidiTrack(), 0
        for tick, _, message in sorted(events, key=lambda e: (e[0], e[1])):
            track.append(message.copy(time=tick - last))
            last = tick
        book = mido.MidiFile(ticks_per_beat=TICKS)
        book.tracks.append(track)
        book.save(path)

    def _perform(self, key):
        """Joue une partie, la filtre et la place dans sa salle. Ce qui dépasse la fin revient au début."""
        _, target, side, hall, wet, low, high = PLAYERS[key[1]]
        with tempfile.TemporaryDirectory() as folder:
            self._write(key, self.parts[key], f"{folder}/p.mid")
            subprocess.run(["fluidsynth", "-niq", "-R", "0", "-C", "0", "-g", "0.6", "-r", str(RATE), "-F", f"{folder}/p.wav", FONT, f"{folder}/p.mid"], check=True, capture_output=True)
            x = wavfile.read(f"{folder}/p.wav")[1].astype(float) / 32768
        loops = self.tail is None
        length = self.seconds + (self.tail or 0)
        x = mix(length, (0, x, 1), loops=loops)
        x = band(x, low, high, loops=loops)
        angle = (side + 1) * np.pi / 4
        x = x * np.array([np.cos(angle), np.sin(angle)]) * np.sqrt(2)
        return self._set(room(x, hall, wet, loops=loops)[:count(length)], self.mixing.get(key, self.mixing.get(key[1], target)))

    @staticmethod
    def _set(x, target):
        return x * 10 ** ((target - loudness(x)) / 20)

    def render(self):
        """Rend {couche: son}, toutes à la même longueur et sur le même réglage de volume."""
        length = self.seconds + (self.tail or 0)
        with ThreadPoolExecutor(4) as pool:
            played = dict(zip(self.parts, pool.map(self._perform, self.parts)))
        layers = {}
        for (layer, player), x in played.items():
            layers[layer] = layers.get(layer, 0) + x
        for layer, hits in self.hits.items():
            x = room(mix(length, (0, np.zeros((10, 2)), 0), *hits, loops=self.tail is None), "halle", 0.3, loops=self.tail is None)[:count(length)]
            x = self._set(x, self.mixing.get("chocs", -24))
            layers[layer] = layers.get(layer, 0) + x
        gain = 10 ** ((LOUDNESS - loudness(sum(layers.values()))) / 20)
        return {layer: x * gain for layer, x in layers.items()}


def broken(chords, low, pattern, step=0.5, force=52, start=0.0, beats=4):
    """Accords égrenés : `pattern` donne les rangs des notes, l'octave au-delà de la dernière."""
    made = []
    for i, chord in enumerate(chords):
        notes = [pitch(n + str(low)) if not n[-1].isdigit() else pitch(n) for n in chord.split()]
        for k in range(1, len(notes)):
            while notes[k] <= notes[k - 1]:
                notes[k] += 12
        for j, rank in enumerate(pattern):
            if rank is not None:
                note = notes[rank % len(notes)] + 12 * (rank // len(notes))
                made.append((start + i * beats + j * step, step * 1.9, note, force + (8 if j == 0 else 0) - 3 * (j % 2)))
    return made


def held(chords, bars=1, beats=4, force=60, start=0.0):
    """Accords tenus, écrits « D3 A3 F4 »."""
    return [(start + i * bars * beats, bars * beats * 0.99, pitch(n), force) for i, chord in enumerate(chords) for n in chord.split()]


THEME = """D5:1.5 A5:1.5 G5:1 | F5:2 D5:1 E5:1 | C5:1.5 A5:1.5 G5:1 | E5:3 r:1 |
           D5:1.5 A5:1.5 G5:1 | Bb5:1.5 A5:0.5 F5:2 | G5:1 F5:1 D5:1 A4:1 | D5:2 C#5:2 |"""


def titre():
    """Le couloir du menu : piano feutré, violoncelle, tôles lointaines. Lent, large, jamais triste tout à fait."""
    s = Score("titre", 66, 32, sway=0.05, mixing={"chocs": -36})
    a = ["D A E F", "Bb1 F2 D3 A3", "A1 F2 C3 G3", "C E G D", "D A E F", "Bb1 F2 D3 A3", "G1 D2 Bb2 A3", "A1 E2 D3 A3"]
    b = ["Bb1 F2 D3 A3", "C2 G2 E3 G3", "D2 A2 F3 A3", "C2 A2 F3 A3", "G1 D2 Bb2 F3", "A1 E2 C3 G3", "Bb1 F2 D3 A3", "A1 E2 D3 G3"]
    wave = (0, 1, 2, 3, 5, 3, 2, 1)
    s.play("piano", broken(a, 2, wave, force=46) + broken(a, 2, wave, force=50, start=32) + broken(b, 2, (0, 2, 3, 2, 5, 3, 2, 1), force=46, start=64) + broken(a, 2, wave, force=54, start=96))
    s.play("piano", line(THEME, 0, 66) + line(THEME, 32, 72) + line("r:2 A5:1 D6:1 | r:4 | r:2 F5:1 A5:1 | r:4 | r:2 D5:1 F5:1 | r:4 | r:2 A5:1 D6:1 | r:2 E5:2", 64, 48) + line(THEME, 96, 78))
    s.play("piano", line("r:32 " + "D6:1.5 A6:1.5 G6:1 | F6:4 | r:8 | D6:1.5 A6:1.5 G6:1 | Bb6:4 | r:8", 64, 40))
    s.play("violoncelle", line("D3:8 A2:4 G2:4 D3:8 G2:4 A2:4", 32, 62) + line("""D4:3 F4:1 | E4:2 G4:2 | A4:3 G4:0.5 F4:0.5 | E4:2 F4:1 E4:1 |
        D4:3 Bb3:1 | C4:2 E4:2 | F4:2 D4:1 E4:1 | E4:2 C#4:2""", 64, 78) + line("A3:4 F3:4 C4:4 G3:4 A3:4 D4:4 Bb3:4 A3:4", 96, 66))
    s.swell("violoncelle", [(0, 0.5), (32, 0.45), (40, 0.75), (48, 0.6), (62, 0.7), (64, 0.75), (72, 1), (80, 0.8), (88, 1), (95, 0.7), (104, 0.85), (120, 0.7), (128, 0.4)])
    pads = ["D3 A3 E4", "Bb2 F3 D4", "A2 F3 C4", "C3 G3 E4", "D3 A3 F4", "Bb2 F3 D4", "G2 D3 Bb3", "A2 E3 D4"]
    high = ["F3 A3 D4", "E3 G3 C4", "F3 A3 D4", "F3 A3 C4", "D3 G3 Bb3", "E3 A3 C4", "F3 A3 D4", "E3 A3 D4"]
    s.play("nappe", held(pads, force=48) + held(pads, force=52, start=32) + held(high, force=50, start=64) + held(pads, force=54, start=96))
    s.play("cordes", held(high, force=56, start=64) + held([p + " " + q for p, q in zip(pads, ("A4", "D5", "A4", "G4", "A4", "F4", "D4", "C#5"))], force=62, start=96))
    s.swell("cordes", [(0, 0), (64, 0.25), (80, 0.6), (92, 0.75), (96, 0.6), (112, 0.95), (122, 0.7), (128, 0.3)])
    s.play("celesta", line("r:2 D6:0.5 A6:0.5 G6:0.5 E6:0.5", 28, 42) + line("r:2 D6:0.5 A6:0.5 G6:0.5 E6:0.5", 60, 44) + line("r:2 D6:0.5 A6:0.5 G6:0.5 E6:0.5", 92, 46))
    for beat, freq, side, gain in ((15.5, 73.4, -0.7, 0.05), (47, 110, 0.6, 0.04), (79.5, 73.4, 0.7, 0.05), (111, 98, -0.5, 0.045)):
        s.hit("base", beat, pan(band(strike(s.rng, "poutre", freq, 4.0), high=1400), side), gain)
    return s


def usine():
    """Le cœur du jeu, en quatre couches. Seule la base joue dans une usine à l'arrêt."""
    s = Score("usine", 84, 48, mixing={"piano": -22, ("reseau", "nappe"): -33, ("tension", "violoncelle"): -22, "cors": -26})
    chords = ["D A E F", "Bb1 F2 D3 A3", "A1 F2 C3 G3", "C G D E", "G1 D2 Bb2 A3", "F1 D2 A2 F3", "Eb2 Bb2 G3 D4", "A1 E2 D3 G3"]
    pads = ["D3 A3 E4 F4", "Bb2 F3 A3 D4", "A2 F3 G3 C4", "C3 G3 D4 E4", "G2 D3 Bb3 A4", "F2 D3 A3 F4", "Eb3 Bb3 D4 G4", "A2 E3 G3 D4"]
    for turn in range(3):
        at = turn * 64
        s.play("nappe", held(pads, 2, force=50 + 3 * turn, start=at))
        # Piano : trois façons de poser la même phrase, de la plus vide à la plus chantée.
        s.play("piano", line(("""r:4 | D5:1.5 A5:1.5 G5:1 | E5:4 | r:8 | r:1 C5:1 E5:2 | r:4 | r:4 | r:4 | D5:1.5 Bb5:1.5 A5:1 | F5:4 | r:8 | r:1 Eb5:1 G5:2 | D5:4 | r:4 | r:2 A4:1 C#5:1""",
            """D5:1.5 A5:1.5 G5:1 | F5:2 E5:2 | D5:3 r:1 | r:2 F5:1 A5:1 | G5:3 r:1 | r:4 | E5:1.5 G5:1.5 D5:1 | r:4 | Bb5:1.5 A5:1.5 G5:1 | F5:2 D5:2 | A5:3 r:1 | r:4 | G5:1.5 F5:1.5 D5:1 | Eb5:3 r:1 | D5:4 | E5:2 C#5:2""",
            """r:4 | r:2 A4:1 D5:1 | F5:4 | r:4 | r:2 G4:1 C5:1 | A5:4 | r:4 | r:2 D5:1 E5:1 | D5:1.5 A5:1.5 G5:1 | E5:2 D5:2 | F5:4 | r:4 | r:2 G5:1 Bb5:1 | D6:4 | A5:2 G5:2 | E5:4""")[turn], at, 58 + 4 * turn))
        s.play("piano", [(at + i * 8, 7.8, pitch(c.split()[0] + ("2" if not c.split()[0][-1].isdigit() else "")), 50) for i, c in enumerate(chords)])
        s.play("violoncelle", line(("r:32 | Bb2:8 | A2:8 | G2:8 | A2:8", "D3:8 F3:8 E3:8 G3:8 A3:6 G3:2 | F3:8 | G3:8 | E3:6 C#3:2", "A3:8 D3:8 C3:8 E3:8 D3:6 Bb2:2 | D3:8 | Bb2:8 | A2:8")[turn], at, 60))
        # Machines : un rythme de presse, trois trois deux, jamais tout à fait le même d'un tour à l'autre.
        for i, chord in enumerate(chords):
            tones = [pitch(n if n[-1].isdigit() else n + "2") for n in chord.split()]
            root, third = tones[0] % 12 + 48, [t % 12 + 60 for t in tones[1:]]
            for bar in range(2):
                base = at + i * 8 + bar * 4
                cells = (0, 3, 6, 8, 11, 14) if turn != 1 else (0, 3, 6, 7, 8, 11, 13, 14)
                s.play("marimba", [(base + c / 4, 0.3, (root if c in (0, 8) else third[(k + bar) % 3]), 58 + (14 if c in (0, 8) else 0) + 3 * turn) for k, c in enumerate(cells)], "machines")
                s.play("pizzicato", [(base + b, 0.6, root - 12 + (7 if b == 2.5 else 0), 68) for b in ((0, 1.5, 2.5) if bar == 0 else (0, 1.5, 3))], "machines")
        s.play("vibraphone", broken([c for c in chords for _ in range(2)], 3, (0, 2, 4, 5, 3, 4, 6, 5) if turn != 1 else (4, 2, 5, 3, 6, 4, 5, 2), force=48 + 3 * turn, start=at), "reseau")
        s.play("celesta", line("r:12 D6:0.75 A6:0.75 G6:0.5 E6:2 | r:12 C6:0.75 G6:0.75 E6:0.5 D6:2 | r:12 D6:0.75 A6:0.75 F6:0.5 D6:2 | r:12 E6:0.75 A6:0.75 G6:0.5 C#6:2", at, 50), "reseau")
        # Tension : la seconde mineure (mi bémol contre ré) que la base évite.
        s.play("tremolo", held(["D4 Eb4", "D4 F4", "C4 Db4", "C4 Eb4", "D4 Eb4", "D4 E4", "Eb4 D5", "C#4 D4 G4"], 2, force=58, start=at), "tension")
        ost = "D2:0.5 D2:0.5 Eb2:0.5 D2:0.5 r:0.5 D2:0.5 F2:0.5 Eb2:0.5 "
        s.play("violoncelle", line(ost * 8, at, 74, hold=0.55) + line((ost * 4).replace("Eb2", "Ab2").replace("D2", "G2").replace("F2", "Bb2") + (ost * 2).replace("F2", "G2") + "A1:0.5 A1:0.5 Bb1:0.5 A1:0.5 r:0.5 A1:0.5 C#2:0.5 Bb1:0.5 " * 2, at + 32, 78, hold=0.55), "tension")
        s.play("cors", line("r:8 | D3:3 Eb3:5 | r:8 | C3:3 Db3:5 | r:8 | F3:3 E3:5 | r:4 G3:4 Eb3:4 | A3:3 G3:5", at, 66), "tension")
    s.swell("violoncelle", [(0, 0.5), (36, 0.75), (60, 0.6), (64, 0.55), (100, 0.9), (126, 0.6), (128, 0.6), (164, 0.9), (192, 0.45)])
    s.swell("tremolo", [(b, 0.45 if (b // 8) % 2 == 0 else 0.95) for b in range(0, 193, 8)], "tension")
    s.swell("cors", [(b, 0.4 if (b // 4) % 2 == 0 else 0.9) for b in range(0, 193, 4)], "tension")
    s.play("nappe", held([p.split()[0] for p in pads] * 3, 2, force=44), "reseau")
    rng = s.rng
    press = warm(mix(0.7, (0, strike(rng, "beton", 55, 0.4, decay=3), 1), (0, band(sample("drum_heavy_kick", 0.85), high=1800), 0.5)), 1.5)
    plate = [band(strike(rng, "tole", f, 0.7, decay=0.25), 250, 6000) for f in (330, 392, 294)]
    pin = [strike(rng, "fonte", f, 0.12, decay=0.15) for f in (1500, 1750, 1320)]
    air = band(noise(rng, 0.3), 2500, 9000) * fall(0.3, 0.16, 0.01)
    for bar in range(48):
        at, turn = bar * 4, bar // 16
        for b in (0, 2.5) if bar % 2 else (0, 2):
            s.hit("machines", at + b, press, 0.42)
        s.hit("machines", at + 1, pan(plate[bar % 3], -0.25), 0.1)
        s.hit("machines", at + 3, pan(plate[(bar + 1) % 3], 0.3), 0.12)
        for k in range(16):
            if turn == 1 or k % 2 == 0 or bar % 4 == 3:
                s.hit("machines", at + k / 4, pan(pin[(k * 5 + bar) % 3], 0.45 * (-1) ** k), rng.uniform(0.012, 0.03) + (0.025 if k % 4 == 2 else 0))
        if bar % 2:
            s.hit("machines", at + 3.5, pan(air, 0.5), 0.025)
        for b, g in ((0, 0.5), (0.75, 0.2), (1.5, 0.35), (3, 0.4), (3.5, 0.25)) if bar % 4 != 3 else ((0, 0.5), (1.5, 0.35), (2.5, 0.25), (2.75, 0.3), (3, 0.38), (3.25, 0.42), (3.5, 0.5)):
            s.play("taiko", [(at + b, 0.5, 45 if b in (0, 3) else 50, int(40 + 90 * g))], "tension")
    return s


def village():
    """Les habitants : une valse de bal, la même mélodie que celle de l'IA."""
    s = Score("village", 96, 48, beats=3, sway=0.035)
    a = ["D2 F3+A3+D4", "D2 F3+A3+D4", "G2 G3+Bb3+D4", "C2 G3+C4+E4", "F2 A3+C4+F4", "Bb1 F3+Bb3+D4", "E2 G3+Bb3+D4", "A1 G3+C#4+E4",
         "D2 F3+A3+D4", "F#2 A3+C4+D4", "G2 G3+Bb3+D4", "C2 G3+C4+E4", "A2 A3+C4+F4", "Bb1 F3+Bb3+D4", "A1 G3+C#4+E4", "D2 F3+A3+D4"]
    b = ["F2 A3+C4+F4", "E2 G3+C4+E4", "D2 F3+A3+D4", "A1 E3+A3+C4", "Bb1 F3+Bb3+D4", "A1 F3+A3+C4", "G1 F3+Bb3+D4", "A1 G3+C#4+E4"] * 2
    for i, chord in enumerate(a + b + a):
        bass, top = chord.split()
        notes = [pitch(n) for n in top.split("+")]
        s.play("guitare", [(i * 3, 2.7, pitch(bass) + 12 * (pitch(bass) < 38), 74)])
        for beat, force in ((1, 50), (2, 46)):
            s.play("guitare", [(i * 3 + beat + 0.02 * k, 0.8, n, force - 2 * k) for k, n in enumerate(notes)])
        if i % 4 == 3:
            s.play("guitare", [(i * 3 + 2.5, 0.5, notes[1], 44)])
    song = """D5:2 A5:1 | G5:1.5 F5:0.5 E5:1 | D5:2 Bb4:1 | E5:3 | C5:2 A5:1 | G5:1.5 F5:0.5 D5:1 | E5:2 G5:1 | C#5:3 |
              D5:2 A5:1 | C6:2 A5:1 | Bb5:1.5 A5:0.5 G5:1 | E5:2 G5:1 | A5:1.5 G5:0.5 F5:1 | D5:1 F5:1 G5:1 | E5:1.5 F5:0.5 C#5:1 | D5:2.5 r:0.5 |"""
    dance = """A4:1 C5:1 F5:1 | E5:2 D5:1 | D5:1.5 E5:0.5 F5:1 | E5:3 | D5:1 F5:1 Bb5:1 | A5:2 G5:1 | F5:1.5 E5:0.5 D5:1 | E5:2 C#5:1 |
               A4:1 C5:1 F5:1 | G5:2 E5:1 | F5:1.5 E5:0.5 D5:1 | C5:3 | D5:1 F5:1 Bb5:1 | C6:2 A5:1 | Bb5:1.5 A5:0.5 G5:1 | A5:2 r:1 |"""
    s.play("clarinette", line(song, 0, 70, -12) + line("r:9 | A4:1 C5:1 E5:1 | r:9 | G4:1 A4:1 C#5:1 | r:9 | E4:1 A4:1 C5:1 | r:9 | r:3", 48, 54) + line(song, 96, 78))
    s.swell("clarinette", [(b, v) for i in range(24) for b, v in ((i * 6, 0.62), (i * 6 + 3, 0.95), (i * 6 + 5.7, 0.6))])
    s.play("accordeon", held(["D4 F4 A4", "D4 F4 A4", "D4 G4 Bb4", "C4 E4 G4", "C4 F4 A4", "D4 F4 Bb4", "D4 G4 Bb4", "C#4 E4 G4"], beats=3, force=44, start=24)
           + line(dance, 48, 72)
           + held(["F4 A4", "F4 A4", "G4 Bb4", "G4 C5", "F4 A4", "F4 Bb4", "G4 Bb4", "G4 A4", "F4 A4", "F#4 A4", "G4 Bb4", "G4 C5", "F4 C5", "F4 Bb4", "E4 A4", "F4 A4"], beats=3, force=50, start=96))
    s.swell("accordeon", [(b, v) for i in range(24) for b, v in ((i * 6, 0.6), (i * 6 + 3, 0.9), (i * 6 + 5.8, 0.55))])
    s.play("violoncelle", line("D3:6 G2:3 C3:3 F3:3 Bb2:3 E3:3 A2:3 D3:3 F#3:3 G3:3 C3:3 A2:3 Bb2:3 A2:3 D3:3", 96, 58))
    return s


def menace():
    """On vient pour le noyau : le thème aux cors, élargi, sur un ostinato qui ne lâche pas."""
    s = Score("menace", 112, 32, mixing={"violoncelle": -21, "cors": -20, "cordes": -21, "taiko": -20, "chocs": -27})
    cells = {"D": "D2 D3 Eb2 D2 F2 D2 Eb2 C#2", "Eb": "Eb2 Eb3 F2 Eb2 G2 Eb2 F2 D2", "Bb": "Bb1 Bb2 C2 Bb1 D2 Bb1 C2 A1", "A": "A1 A2 Bb1 A1 C#2 A1 Bb1 G#1", "G": "G1 G2 A1 G1 Bb1 G1 A1 F#1"}
    road = ["D", "D", "D", "D", "Bb", "Bb", "A", "A", "D", "D", "Eb", "Eb", "G", "G", "A", "A"] * 2
    for i, name in enumerate(road):
        force = 70 + (i // 8) * 6
        s.play("violoncelle", line(" ".join(f"{n}:0.5" for n in cells[name].split()), i * 4, force, hold=0.6))
        s.play("pizzicato", line(" ".join(f"{n}:0.5" for n in cells[name].split()), i * 4, force - 6, hold=0.5))
        for b, note, g in ((0, 41, 105), (1.5, 45, 78), (2, 45, 60), (3, 41, 92), (3.5, 48, 66)) if i % 4 != 3 else ((0, 41, 105), (1, 45, 70), (1.5, 45, 76), (2, 45, 82), (2.5, 45, 88), (2.75, 48, 74), (3, 41, 98), (3.25, 45, 84), (3.5, 41, 106)):
            s.play("taiko", [(i * 4 + b, 0.6, note, g)])
        if i % 2 == 0:
            s.play("timbales", [(i * 4, 1.5, pitch({"D": "D2", "Eb": "Eb2", "Bb": "Bb1", "A": "A1", "G": "G2"}[name]), 92)])
        s.hit("base", i * 4 + 1, pan(strike(s.rng, "tole", 300 + 40 * (i % 3), 0.8, decay=0.35), 0.35), 0.1)
        s.hit("base", i * 4 + 3, pan(strike(s.rng, "poutre", 190, 1.0, decay=0.4), -0.35), 0.13)
    s.play("cors", line("D3+D4:3 A3+A4:3 G3+G4:2 | F3+F4:4 E3+E4:4 | D3+D4:3 F3+F4:3 Bb3+Bb4:2 | A3+A4:8", 32, 88) + line("D3+D4:3 A3+A4:3 G3+G4:2 | Bb3+Bb4:4 G3+G4:4 | D3+D4:3 Bb3+Bb4:3 A3+A4:2 | C#4+E4:4 E4+A4:4", 96, 96))
    s.swell("cors", [(0, 0.5), (32, 0.7), (56, 0.95), (64, 0.5), (96, 0.8), (120, 1), (128, 0.6)])
    s.play("tremolo", held(["D4 A4", "D4 Eb4 A4", "D4 F4 Bb4", "C#4 E4 A4", "D4 F4 A4", "Eb4 G4 Bb4", "D4 G4 Bb4", "C#4 E4 G4"] * 2, 2, force=66))
    s.swell("tremolo", [(b, 0.4 if (b // 8) % 2 == 0 else 1.0) for b in range(0, 129, 8)])
    s.play("cordes", line("r:64 A4+A5:4 G4+G5:2 F4+F5:2 | E4+E5:6 D4+D5:2 | F4+F5:4 D4+D5:4 | E4+E5:4 C#4+C#5:4 | D4+D5:3 A4+A5:3 G4+G5:2 | Bb4+Bb5:4 G4+G5:4 | D5+D6:4 Bb4+Bb5:4 | A4+A5:8", 0, 82))
    return s


def fin():
    """Fin de chapitre : le thème seul, puis tout le monde le rejoint, et la dernière note reste ouverte."""
    s = Score("fin", 63, 9, sway=0.05, tail=5.0, mixing={"cordes": -22, "violoncelle": -21})
    s.play("piano", line("D5:1.5 A5:1.5 G5:1 | F5:2 D5:1 E5:1 | D5:1.5 A5:1.5 G5:1 | Bb5:1.5 A5:0.5 F5:2 | A5:1.5 D6:1.5 C6:1 | A5:2 G5:1 F5:1 | E5:3 D5:1 | D5+A5:8", 0, 74))
    s.play("piano", broken(["D A E F", "Bb1 F2 D3 A3", "D A E F", "G1 D2 Bb2 A3", "F1 C2 A2 F3", "Bb1 F2 D3 A3", "A1 E2 D3 G3"], 2, (0, 1, 2, 3, 5, 3, 2, 1), force=50) + line("D2+A2:8", 28, 56))
    s.play("cordes", held(["D3 A3 F4", "G2 D3 Bb3 F4", "F2 C3 A3 F4", "Bb2 F3 D4 A4", "A2 E3 A3 E4", "D3 A3 E4 A4", "D3 A3 E4 A4"], force=66, start=8))
    s.swell("cordes", [(0, 0.1), (8, 0.2), (20, 0.85), (28, 0.95), (36, 0.1)])
    s.play("violoncelle", line("A2:4 Bb2:4 | A3:3 C4:1 | D4:3 F4:1 | E4:3 C#4:1 | D4:7", 8, 76))
    s.swell("violoncelle", [(0, 0.5), (16, 0.7), (26, 1), (36, 0.3)])
    s.play("celesta", line("r:2 D6:0.5 A6:0.5 G6:0.5 E6:4", 30, 48))
    s.play("timbales", [(28, 4, pitch("D2"), 60)])
    return s


PIECES = {"titre": titre, "usine": usine, "village": village, "menace": menace, "fin": fin}

if __name__ == "__main__":
    for name in sys.argv[1:] or PIECES:
        score = PIECES[name]()
        for layer, x in score.render().items():
            if score.tail:
                x = trim(x, -65)
            path = f"musique/{name}{'' if layer == 'base' and name != 'usine' else '_' + layer}.ogg"
            save(x, path, 5)
            print(f"{path:32} {len(x) / RATE:6.2f} s  {loudness(x):6.1f} LUFS  crête {20 * np.log10(np.abs(x).max()):5.1f} dB", flush=True)
