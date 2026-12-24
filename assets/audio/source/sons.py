"""Fabrique tous les sons du jeu dans assets/audio/sons/ :

    python assets/audio/source/sons.py [nom ...]

Règle du monde sonore, celle de la direction artistique : ce que l'IA tient est régulier, accordé, presque silencieux ;
ce qui lui échappe grince, traîne et bat de travers. Les sons de l'IA sont accordés sur ré, comme les musiques.
"""
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor

from atelier import *

D2, D3, A3, D4, E4, F4, A4, D5, E5, F5, A5, D6 = 73.42, 146.83, 220.0, 293.66, 329.63, 349.23, 440.0, 587.33, 659.26, 698.46, 880.0, 1174.66
SOUNDS = {}


def sound(target, loops=False, variants=1):
    """Déclare un son. `target` : volume perçu en LUFS. `variants` : versions tirées au hasard dans le jeu."""
    def keep(build):
        SOUNDS[build.__name__] = (build, target, loops, variants)
        return build
    return keep


def fit(freq, seconds):
    """Fréquence la plus proche qui fait un nombre entier de tours dans la boucle."""
    return round(freq * seconds) / seconds


def hum(seconds, base, partials, wobble=0.0, turns=1):
    """Ronflement tenu qui boucle, avec un lent battement."""
    t = clock(seconds)
    made = sum(a * np.sin(TAU * fit(base * k, seconds) * t + k * 1.7) for k, a in partials)
    return made * (1 + wobble * np.sin(TAU * turns * t / seconds))


def puff(rng, seconds, low, high, decay, attack=0.004):
    """Jet d'air ou de vapeur."""
    return band(noise(rng, seconds, 0.6), low, high) * fall(seconds, decay, attack)


def servo(rng, seconds, start, end):
    """Moteur pas à pas qui tourne puis s'arrête : engrenage et bobinage, pas un bip."""
    f = curve(seconds, [[0, start * 0.4], [seconds * 0.2, start], [seconds * 0.8, end], [seconds, end * 0.5]])
    made = tone(f, seconds, ((1, 0.4), (2, 0.5), (3, 0.25), (5.02, 0.12)))
    made = made * (0.7 + 0.3 * np.sign(np.sin(TAU * np.cumsum(f / 9) / RATE)))
    made += 0.35 * band(noise(rng, seconds), 1500, 5000)
    return band(made, 180, 4200) * curve(seconds, [[0, 0], [seconds * 0.12, 1], [seconds * 0.85, 0.9], [seconds, 0]])


def crackle(rng, seconds, rate, low=1500, loops=True):
    """Petites étincelles, ou braises : des grains de force très inégale."""
    grains = []
    for _ in range(rng.poisson(rate * seconds)):
        length = rng.uniform(0.004, 0.02)
        grains.append((rng.uniform(0, seconds), band(rng.standard_normal(count(0.03)), low) * fall(0.03, length, 0.0003), min(rng.pareto(2.2), 5) * 0.12))
    return mix(seconds, (0, np.zeros(count(0.1)), 0), *grains, loops=loops)


def rub(rng, seconds, rate, freqs, jitter=0.3, decay=0.03):
    """Frottement qui accroche et relâche : gonds, essieux, rouages secs. `rate` : courbe d'accrochages par seconde."""
    pulses = np.zeros(count(seconds))
    at = 0.0
    while at < seconds:
        i = int(at * RATE)
        pulses[i] = rng.uniform(0.4, 1)
        at += (1 + rng.normal(0, jitter)) / rate[i] if rate[i] > 1 else 0.05
        at = max(at, (i + 8) / RATE)
    t = clock(0.2)
    body = sum(g * np.sin(TAU * f * t) * np.exp(-6.9 * t / decay) for f, g in freqs)
    return signal.fftconvolve(pulses, body)[:len(pulses)]


# --- Ambiances ---

@sound(-34, loops=True)
def ambiance_dehors(rng):
    """Vent dans la friche, tôle qui travaille au loin, une corneille."""
    s = 48.0
    wind = band(noise(rng, s, 1.4), 90, 700, loops=True)
    gust = 0.55 + 0.3 * np.sin(TAU * 3 * clock(s) / s) + 0.15 * np.sin(TAU * 7 * clock(s) / s + 1)
    whistle = band(noise(rng, s), 520, 640, loops=True) * gust ** 3
    left = wind * gust + 0.25 * whistle
    right = np.roll(left, count(1.7)) * 0.7 + band(noise(rng, s, 1.4), 90, 600, loops=True) * gust * 0.5
    made = np.stack([left, right], 1) * 0.3
    far = [(at, pan(band(strike(rng, "tole", f, 2.5), high=1500), side), g) for at, f, side, g in ((7, 92, -0.6, 0.1), (21, 130, 0.5, 0.06), (37, 84, 0.2, 0.09))]
    crow = band(sample("misc_crow", 0.92), 400, 2600)
    made = mix(s, (0, made, 1), *far, (14.5, pan(crow, 0.7), 0.07), (41, pan(crow, -0.5), 0.045), loops=True)
    return room(made, "dehors", 0.4, loops=True)


@sound(-33, loops=True)
def ambiance_usine(rng):
    """Une grande halle à moitié vide : air, gouttes, métal qui se détend."""
    s = 40.0
    air = band(noise(rng, s, 1.7), 40, 420, loops=True) * 0.3
    made = [(0, np.stack([air, np.roll(air, count(3.1))], 1), 1), (0, hum(s, 50, ((1, 0.12), (2, 0.07), (3, 0.02)), 0.2, 3), 1)]
    for _ in range(9):
        t = clock(0.12)
        f = rng.uniform(900, 1700)
        drop = np.sin(TAU * (f * t + 2500 * t * t)) * fall(0.12, 0.07, 0.001)
        made.append((rng.uniform(0, s), pan(drop, rng.uniform(-0.8, 0.8)), rng.uniform(0.04, 0.12)))
    for f in (118, 171, 97, 205):
        made.append((rng.uniform(0, s), pan(band(strike(rng, "poutre", f, 3), high=1800), rng.uniform(-0.8, 0.8)), rng.uniform(0.04, 0.09)))
    return room(mix(s, *made, loops=True), "nef", 0.8, loops=True)


# --- Machines : une boucle par famille, entendue de près ---

@sound(-24, loops=True)
def machine_extracteur(rng):
    """Marteau lourd dans la roche, deux coups par tour, chaîne qui remonte."""
    s = 4.0
    parts = [(0, hum(s, 41, ((1, 0.35), (2, 0.25), (3, 0.12), (5, 0.05))), 0.8), (0, band(noise(rng, s, 1), 200, 1400, loops=True), 0.05)]
    for i in range(4):
        parts += [(i, warm(strike(rng, "beton", 62, 0.4), 2), 0.9), (i, puff(rng, 0.25, 300, 2200, 0.16), 0.13),
                  (i + 0.5, strike(rng, "fonte", 115, 0.4), 0.35), (i + 0.62, puff(rng, 0.3, 1500, 6000, 0.2), 0.05)]
        parts += [(i + 0.68 + k * 0.045, strike(rng, "tole", rng.uniform(700, 900), 0.1, decay=0.15), 0.05) for k in range(6)]
    return mix(s, *parts, loops=True)


@sound(-25, loops=True)
def machine_foreuse(rng):
    """Mèche au diamant : un tour rapide qui mord, puis relâche."""
    s = 4.0
    t = clock(s)
    bite = 0.6 + 0.4 * np.sin(TAU * 2 * t / s) ** 2
    turn = 1 + 0.45 * np.sin(TAU * fit(23, s) * t)
    grit = band(noise(rng, s, 0.5), 700, 3800, loops=True) * bite * turn * 0.16
    return grit + hum(s, 92, ((1, 0.3), (2, 0.2), (3, 0.16), (4, 0.06), (7, 0.05))) * (0.7 + 0.3 * bite) + 0.12 * band(noise(rng, s, 1.6), 40, 200, loops=True)


@sound(-24, loops=True)
def machine_fonderie(rng):
    """Un feu profond qui respire, le métal qui bout, une goutte de laitier."""
    s = 6.0
    t = clock(s)
    breath = 0.75 + 0.25 * np.sin(TAU * 3 * t / s)
    fire = band(noise(rng, s, 1.6), 45, 380, loops=True) * breath * 0.35
    flutter = band(noise(rng, s), 6, 14, loops=True)
    fire = fire * (1 + 0.22 * flutter / flutter.std())
    hiss = band(noise(rng, s, 0.8), 900, 3200, loops=True) * breath * 0.025
    parts = [(0, fire + hiss, 1), (0, crackle(rng, s, 9, 900), 0.55)]
    for _ in range(26):
        b = clock(0.14)
        f = rng.uniform(75, 190)
        parts.append((rng.uniform(0, s), np.sin(TAU * (f * b + 420 * b * b)) * fall(0.14, 0.11, 0.004), rng.uniform(0.08, 0.3)))
    return mix(s, *parts, loops=True)


@sound(-26, loops=True)
def machine_atelier(rng):
    """Assembleur : bras, pince, vissage, rejet d'air. Quatre temps nets."""
    s = 4.0
    parts = [(0, hum(s, 100, ((1, 0.05), (2, 0.05), (3, 0.02))), 1)]
    for i in (0, 2):
        parts += [(i, servo(rng, 0.42, 190, 330), 0.2), (i + 0.45, strike(rng, "fonte", 420, 0.2, decay=0.4), 0.4),
                  (i + 0.6, servo(rng, 0.3, 300, 210), 0.16), (i + 0.95, puff(rng, 0.3, 1800, 7000, 0.18), 0.12),
                  (i + 1.5, strike(rng, "tole", 510, 0.25, decay=0.25), 0.22)]
        parts += [(i + 1.15 + k * 0.05, strike(rng, "tole", 1350, 0.06, decay=0.05), 0.12) for k in range(6)]
    return room(mix(s, *parts, loops=True), "atelier", 0.18, loops=True).mean(1)


@sound(-26, loops=True)
def machine_bobine(rng):
    """Tréfileuse et bobineuse : un volant qui file, le brin qui chante à peine, un tour sur deux qui frotte."""
    s = 4.0
    t = clock(s)
    turn = fit(5.5, s)
    whirr = hum(s, 110, ((1, 0.2), (2, 0.14), (3, 0.1), (4, 0.05), (6, 0.03))) * (1 + 0.25 * np.sin(TAU * turn * t))
    air = band(noise(rng, s, 0.8), 500, 2600, loops=True) * (0.6 + 0.4 * np.sin(TAU * turn * t)) ** 2 * 0.09
    tick = [(k / turn, strike(rng, "fonte", 760, 0.08, decay=0.2), 0.08 if k % 2 else 0.14) for k in range(int(s * turn))]
    return mix(s, (0, whirr + air, 1), *tick, loops=True)


@sound(-24, loops=True)
def machine_generateur(rng):
    """Groupe à piston : douze explosions sourdes par seconde, jamais deux pareilles, et l'alternateur à 50 Hz."""
    s = 4.0
    parts = [(0, hum(s, 50, ((1, 0.24), (2, 0.2), (3, 0.05), (4, 0.06), (6, 0.03))), 1), (0, band(noise(rng, s, 1.2), 150, 1500, loops=True), 0.05)]
    beats = 48
    for k in range(beats):
        at = (k + rng.normal(0, 0.03)) * s / beats
        b = clock(0.12)
        thump = np.sin(TAU * (78 * b - 160 * b * b)) * fall(0.12, 0.1, 0.002)
        parts += [(at % s, thump, (1.0 if k % 4 == 0 else 0.7) * rng.uniform(0.75, 1) * 0.55), (at % s, puff(rng, 0.06, 250, 1800, 0.05, 0.001), 0.06)]
    return warm(mix(s, *parts, loops=True), 1.4)


@sound(-25, loops=True)
def machine_verrerie(rng):
    """Four à verre : une flamme au gaz, tenue et claire, et des pièces qui tintent en refroidissant."""
    s = 6.0
    flame = band(noise(rng, s, 1.0), 160, 1100, loops=True) * 0.24 + band(noise(rng, s, 0.4), 2200, 5200, loops=True) * 0.018
    parts = [(0, flame, 1), (0, hum(s, 73.5, ((1, 0.2), (2, 0.1), (3, 0.05)), 0.3, 2), 1)]
    for note in rng.choice([D6, A5, D6 * 1.5, E5 * 2, D6 * 2], 7):
        parts.append((rng.uniform(0, s), strike(rng, "verre", note, 0.9, decay=0.7), rng.uniform(0.03, 0.1)))
    return mix(s, *parts, loops=True)


@sound(-27, loops=True)
def machine_sablier(rng):
    """Sablière : le godet racle, le sable coule."""
    s = 4.0
    t = clock(s)
    pour = band(noise(rng, s), 1200, 6500, loops=True) * (0.25 + 0.75 * np.clip(np.sin(TAU * 2 * t / s), 0, 1) ** 1.5) * 0.12
    parts = [(0, pour + hum(s, 55, ((1, 0.2), (2, 0.14), (3, 0.08))), 1), (0, crackle(rng, s, 60, 2500), 0.3)]
    for i in (1.2, 3.2):
        parts += [(i, band(noise(rng, 0.5, 0.6), 300, 1900) * curve(0.5, [[0, 0], [0.12, 1], [0.5, 0]]), 0.16), (i + 0.5, strike(rng, "tole", 240, 0.4, decay=0.3), 0.3)]
    return mix(s, *parts, loops=True)


@sound(-30, loops=True)
def convoyeur(rng):
    """Tapis de caoutchouc : un souffle grave et des galets, sept par seconde."""
    s = 4.0
    parts = [(0, band(noise(rng, s, 1.4), 90, 900, loops=True), 0.2), (0, hum(s, 58, ((1, 0.08), (2, 0.06), (4, 0.03))), 1)]
    for k in range(28):
        parts.append((k * s / 28, strike(rng, "bois", 240 + 40 * (k % 3), 0.08, decay=0.5), 0.06 + 0.05 * (k % 4 == 0)))
        parts.append((k * s / 28 + 0.02, strike(rng, "tole", 1900, 0.05, decay=0.05), 0.02))
    return mix(s, *parts, loops=True)


@sound(-28, loops=True)
def noyau(rng):
    """Le noyau de l'IA : une quinte pure et grave qui respire toutes les huit secondes, jamais un souffle de trop."""
    s = 16.0
    t = clock(s)
    breath = 0.6 + 0.4 * np.sin(TAU * 2 * t / s - 1.2)
    made = hum(s, D2, ((1, 0.5), (1.003, 0.4), (2, 0.2), (3, 0.12)))
    shine = hum(s, D4, ((1, 0.05), (1.004, 0.05), (1.5, 0.05), (2.002, 0.02), (3, 0.012))) * breath ** 2
    beat = [(k * 4.0, np.sin(TAU * 36.7 * clock(0.5)) * fall(0.5, 0.45, 0.02), 0.5) for k in range(4)]
    return room(mix(s, (0, made * (0.75 + 0.25 * breath) + shine, 1), *beat, loops=True), "halle", 0.35, loops=True).mean(1)


@sound(-24, loops=True)
def camion(rng):
    """Diesel fatigué au régime de route."""
    s = 3.0
    t = clock(s)
    parts = [(0, band(noise(rng, s, 1.1), 120, 1300, loops=True) * (0.8 + 0.2 * np.sin(TAU * 2 * t / s)), 0.13),
             (0, hum(s, 34, ((1, 0.2), (2, 0.35), (3, 0.2), (4, 0.18), (6, 0.1), (8, 0.05))), 0.7)]
    for k in range(51):
        parts.append((k * s / 51, puff(rng, 0.05, 180, 900, 0.045, 0.001), rng.uniform(0.1, 0.22)))
        parts.append((k * s / 51, strike(rng, "fonte", 900, 0.03, decay=0.06), rng.uniform(0.02, 0.05)))
    return warm(mix(s, *parts, loops=True), 1.6)


# --- Construire ---

@sound(-19, variants=3)
def pose_machine(rng):
    """Une masse qui se pose sur le béton, puis deux boulons serrés."""
    f = rng.uniform(0.94, 1.06)
    made = mix(1.3, (0, warm(strike(rng, "beton", 58 * f, 0.5, decay=2.5), 2), 1), (0.004, strike(rng, "poutre", 96 * f, 1.1, decay=0.35), 0.4),
               (0.0, puff(rng, 0.4, 200, 1600, 0.25), 0.14), (0.2, strike(rng, "tole", 620 * f, 0.2, decay=0.12), 0.18), (0.31, strike(rng, "tole", 700 * f, 0.2, decay=0.12), 0.14))
    return room(made, "atelier", 0.35)


@sound(-24, variants=4)
def pose_tapis(rng):
    """Un segment qui s'emboîte : caoutchouc et cliquet."""
    f = rng.uniform(0.92, 1.08)
    return room(mix(0.35, (0, strike(rng, "bois", 190 * f, 0.2), 0.8), (0.035, strike(rng, "fonte", 540 * f, 0.15, decay=0.35), 0.45), (0, puff(rng, 0.1, 400, 2500, 0.05), 0.1)), "atelier", 0.2)


@sound(-22, variants=3)
def pose_legere(rng):
    """Relais, lampe, borne : un pied de métal et un contact."""
    f = rng.uniform(0.95, 1.05)
    return room(mix(0.8, (0, strike(rng, "fonte", 230 * f, 0.3), 0.8), (0.01, strike(rng, "tole", 380 * f, 0.6, decay=0.35), 0.3), (0.12, strike(rng, "fonte", 1250 * f, 0.06, decay=0.2), 0.3)), "atelier", 0.25)


@sound(-24, variants=3)
def tourner(rng):
    """Cran de clé à cliquet."""
    f = rng.uniform(0.95, 1.05)
    return mix(0.25, *[(k * 0.028, strike(rng, "fonte", (900 + 60 * k) * f, 0.06, decay=0.2), 0.5 + 0.15 * k) for k in range(4)])


@sound(-18, variants=3)
def demolir(rng):
    """Structure qui cède : craquement, tôles qui tombent, poussière."""
    parts = [(0, warm(strike(rng, "beton", 52, 0.6, decay=3), 2), 1), (0, puff(rng, 1.4, 150, 2200, 1.1, 0.01), 0.16)]
    for k in range(9):
        parts.append((rng.uniform(0.02, 0.75), strike(rng, rng.choice(["tole", "fonte", "poutre"]), rng.uniform(110, 520), 0.8, decay=0.4), rng.uniform(0.12, 0.45) * (1 - k * 0.05)))
    return room(mix(1.6, *parts), "atelier", 0.4)


@sound(-24)
def refus(rng):
    """Interdit : un relais qui claque deux fois sans prendre."""
    return mix(0.4, *[(at, strike(rng, "bois", f, 0.12), 0.9) for at, f in ((0, 210), (0.11, 168))], *[(at, tone(D3 * 1.0595, 0.12, ((1, 0.5), (2, 0.2), (3, 0.12))) * fall(0.12, 0.12, 0.004), 0.45) for at in (0, 0.11)])


@sound(-21)
def ouvrier_parti(rng):
    """Un robot prend la place : le moteur monte, la pince se verrouille."""
    return room(mix(1.2, (0, servo(rng, 0.6, 130, 300), 0.4), (0.62, strike(rng, "fonte", 330, 0.3), 0.6), (0.66, tone(D4, 0.5, ((1, 0.4), (2, 0.1))) * fall(0.5, 0.5, 0.02), 0.25)), "atelier", 0.3)


@sound(-21)
def ouvrier_revenu(rng):
    """Une personne revient au poste : deux pas, le levier, un souffle."""
    parts = [(at, strike(rng, "beton", 95, 0.15), 0.6) for at in (0, 0.36)] + [(at + 0.06, strike(rng, "bois", 240, 0.08), 0.18) for at in (0, 0.36)]
    return room(mix(1.2, *parts, (0.72, strike(rng, "fonte", 260, 0.3), 0.6), (0.8, puff(rng, 0.3, 500, 2500, 0.3, 0.05), 0.05)), "atelier", 0.3)


# --- Réseau de l'IA ---

@sound(-22, variants=2)
def cable_pose(rng):
    """Le cuivre prend le courant : contact, puis une quinte qui s'installe."""
    rise = curve(0.9, [[0, 0], [0.12, 1], [0.35, 0.6], [0.9, 0]])
    chord = tone(D3, 0.9, ((1, 0.4), (1.5, 0.3), (2, 0.25), (3, 0.12), (4, 0.06))) * rise
    return room(mix(1.0, (0, strike(rng, "fonte", 700, 0.1, decay=0.25), 0.5), (0.0, crackle(rng, 0.12, 60, 3000, False), 0.4), (0.03, chord, 0.5)), "halle", 0.25)


@sound(-17)
def cable_coupe(rng):
    """Câble tranché : un claquement sec, l'arc, puis la corde qui fouette et le silence."""
    whip = band(noise(rng, 0.35), 800, 5000) * curve(0.35, [[0, 0], [0.05, 1], [0.2, 0.3], [0.35, 0]])
    arc = tone(100, 0.4, tuple((k, 1 / k) for k in range(1, 26))) * (rng.random(count(0.4)) > 0.3) * fall(0.4, 0.35, 0.001)
    drop = tone(curve(0.9, [[0, D3], [0.9, D2 * 0.6]]), 0.9, ((1, 0.5), (2, 0.3), (3, 0.2))) * fall(0.9, 0.9, 0.01)
    return room(mix(1.4, (0, strike(rng, "tole", 940, 0.4, decay=0.3), 0.8), (0.0, band(arc, 300, 7000), 0.4), (0.02, whip, 0.18), (0.05, drop, 0.5), (0.05, crackle(rng, 0.6, 40, 2500, False), 0.6)), "atelier", 0.4)


@sound(-20)
def noyau_eteint(rng):
    """Tout retombe : la quinte du noyau glisse vers le bas, les relais lâchent un à un."""
    f = curve(3.0, [[0, 1], [0.4, 0.96], [3.0, 0.28]])
    body = sum(tone(D3 * k * f, 3.0, ((1, a),)) for k, a in ((0.5, 0.6), (1, 0.4), (1.5, 0.25), (2, 0.12))) * curve(3.0, [[0, 1], [1.2, 0.8], [3.0, 0]])
    return room(mix(3.2, (0, body, 0.7), *[(0.15 + 0.23 * k ** 1.15, strike(rng, "fonte", 420 - 35 * k, 0.2), 0.45 - 0.04 * k) for k in range(8)]), "halle", 0.45)


@sound(-20)
def noyau_rallume(rng):
    """Retour du courant : les relais s'enclenchent, la quinte remonte et tient."""
    f = curve(2.6, [[0, 0.3], [1.5, 1], [2.6, 1]])
    body = sum(tone(D3 * k * f, 2.6, ((1, a),)) for k, a in ((0.5, 0.6), (1, 0.4), (1.5, 0.3), (2, 0.2), (3, 0.08))) * curve(2.6, [[0, 0], [1.4, 1], [1.8, 0.8], [2.6, 0]])
    return room(mix(2.8, (0, body, 0.7), *[(0.1 + 0.2 * k, strike(rng, "fonte", 260 + 40 * k, 0.2), 0.2 + 0.05 * k) for k in range(7)]), "halle", 0.45)


@sound(-27, variants=2)
def signal_logique(rng):
    """Porte, compteur, minuteur : un relais télégraphique."""
    return mix(0.12, (0, strike(rng, "fonte", rng.uniform(1300, 1500), 0.06, decay=0.2), 0.8), (0.03, strike(rng, "bois", 700, 0.05), 0.4))


# --- Production ---

@sound(-26, variants=4)
def livraison(rng):
    """Une caisse glisse dans la trappe."""
    f = rng.uniform(0.92, 1.08)
    slide = band(noise(rng, 0.2, 0.8), 300, 1800) * curve(0.2, [[0, 0], [0.1, 1], [0.2, 0]])
    return room(mix(0.55, (0, slide, 0.1), (0.17, strike(rng, "bois", 130 * f, 0.25), 0.9), (0.18, strike(rng, "tole", 260 * f, 0.3, decay=0.25), 0.25)), "atelier", 0.3)


@sound(-16, variants=2)
def machine_cassee(rng):
    """Une machine s'arrête net : l'axe casse, la vapeur s'échappe, une pièce roule."""
    parts = [(0, warm(strike(rng, "beton", 70, 0.5, decay=2), 2.5), 1), (0, strike(rng, "poutre", 150, 1.6), 0.7), (0.05, strike(rng, "tole", 330, 1.0), 0.5),
             (0.12, band(noise(rng, 1.6, 0.4), 900, 6500) * curve(1.6, [[0, 0], [0.06, 1], [0.6, 0.35], [1.6, 0]]), 0.14)]
    at, gap = 0.5, 0.26
    while gap > 0.03:
        parts.append((at, strike(rng, "tole", 780, 0.3, decay=0.2), 0.35 * gap / 0.26))
        at, gap = at + gap, gap * 0.78
    return room(mix(2.4, *parts), "atelier", 0.4)


@sound(-20)
def machine_reparee(rng):
    """Trois coups de clé, puis le moteur reprend."""
    turns = [(k * 0.2 + j * 0.03, strike(rng, "fonte", 800 + 90 * k, 0.07, decay=0.2), 0.4) for k in range(3) for j in range(4)]
    return room(mix(1.5, *turns, (0.7, servo(rng, 0.6, 90, 210), 0.35), (0.7, strike(rng, "fonte", 190, 0.4), 0.6)), "atelier", 0.3)


@sound(-19)
def chantier_etape(rng):
    """Étape d'un grand chantier : trois masses sur la charpente, puis la poutre qui résonne."""
    hits = [(k * 0.42, strike(rng, "poutre", f, 2.0), 0.7) for k, f in enumerate((D2 * 2, D2 * 2, D2 * 1.5))]
    return room(mix(3.2, *hits, *[(k * 0.42, strike(rng, "beton", 60, 0.4, decay=2), 0.6) for k in range(3)]), "nef", 0.5)


# --- Habitants ---

@sound(-24, variants=2)
def maison_allumee(rng):
    """L'interrupteur, l'ampoule qui chauffe, une tierce douce."""
    glow = tone(D4, 1.2, ((1, 0.3), (1.26, 0.22), (1.5, 0.18), (2, 0.08))) * curve(1.2, [[0, 0], [0.25, 1], [1.2, 0]])
    return room(mix(1.3, (0, strike(rng, "bois", 900, 0.06), 0.4), (0.03, strike(rng, "bois", 620, 0.06), 0.25), (0.05, glow, 0.35), (0.06, strike(rng, "verre", D6, 0.6, decay=0.6), 0.1)), "atelier", 0.4)


@sound(-22)
def maison_eteinte(rng):
    """L'ampoule lâche : un grésillement, un claquement, plus rien."""
    dying = tone(100, 0.5, tuple((k, 1 / k) for k in range(1, 14))) * (rng.random(count(0.5)) > 0.45) * curve(0.5, [[0, 0.8], [0.3, 0.5], [0.5, 0]])
    return room(mix(0.9, (0, band(dying, 200, 5000), 0.3), (0.42, strike(rng, "verre", 2100, 0.3, decay=0.25), 0.4), (0.42, strike(rng, "bois", 300, 0.1), 0.5)), "atelier", 0.35)


@sound(-19, variants=3)
def coup_de_masse(rng):
    """Masse contre une machine."""
    f = rng.uniform(0.9, 1.1)
    return room(mix(1.2, (0, strike(rng, "tole", 210 * f, 1.0, decay=0.8), 0.8), (0, strike(rng, "poutre", 128 * f, 0.9, decay=0.5), 0.5), (0, warm(strike(rng, "beton", 75, 0.3), 2), 0.7)), "atelier", 0.35)


@sound(-20)
def intrus(rng):
    """Quelqu'un entre : une grille qui grince, un pas dans le gravier."""
    creak = rub(rng, 0.9, curve(0.9, [[0, 30], [0.3, 95], [0.6, 60], [0.9, 25]]), ((310, 1), (740, 0.6), (1260, 0.4), (2050, 0.25))) * curve(0.9, [[0, 0], [0.1, 1], [0.7, 0.7], [0.9, 0]])
    creak /= np.abs(creak).max()
    steps = [(1.0 + 0.38 * k + rng.uniform(0, 0.09), band(rng.standard_normal(count(0.03)), 900, 5500) * fall(0.03, 0.02, 0.001), rng.uniform(0.05, 0.14)) for k in range(2) for _ in range(26)]
    return room(mix(1.8, (0, creak, 0.7), *steps, (1.0, strike(rng, "beton", 90, 0.15), 0.35), (1.38, strike(rng, "beton", 84, 0.15), 0.3)), "dehors", 0.5)


@sound(-20)
def technicien(rng):
    """On sonne à la porte de service : une sonnette électrique, courte."""
    hits = [(k * 0.047, strike(rng, "cloche", 1050, 0.5, decay=0.25), rng.uniform(0.5, 0.7)) for k in range(12)]
    return room(mix(1.4, *hits), "halle", 0.35)


@sound(-18)
def greve(rng):
    """Sirène d'usine à main qui retombe : le travail s'arrête."""
    f = curve(4.6, [[0, 90], [1.3, 392], [2.4, 400], [4.6, 120]])
    horn = tone(f, 4.6, tuple((k, 1 / k ** 1.1) for k in range(1, 12)))
    horn = band(horn, 180, 2600) * curve(4.6, [[0, 0], [1.0, 1], [2.6, 0.9], [4.6, 0]]) * (1 + 0.12 * tone(f / 12, 4.6))
    return room(horn * 0.4, "dehors", 0.6)


@sound(-21)
def preavis(rng):
    """Cloche de la maison du syndicat, deux coups."""
    return room(mix(3.4, (0, strike(rng, "cloche", 330, 2.8), 0.8), (0.75, strike(rng, "cloche", 330, 2.6), 0.6)), "dehors", 0.4)


@sound(-20)
def accord_signe(rng):
    """Le tampon sur le papier, puis la cloche, une fois, plus haut."""
    return room(mix(2.6, (0, puff(rng, 0.2, 1500, 6000, 0.12), 0.08), (0.2, strike(rng, "bois", 120, 0.25), 0.9), (0.6, strike(rng, "cloche", 440, 2.0, decay=0.7), 0.45)), "atelier", 0.35)


@sound(-21)
def controle(rng):
    """Les ingénieurs arrivent : téléphone à cadran."""
    ring = [(b * 0.5 + k / 22, strike(rng, "cloche", 1320 if k % 2 else 1560, 0.35, decay=0.14), 0.4) for b in (0, 1.0) for k in range(9)]
    return room(mix(1.8, *ring), "atelier", 0.3)


@sound(-21)
def tampon_bon(rng):
    """Contrôle réussi : un tampon franc, deux notes qui montent."""
    return room(mix(1.5, (0, strike(rng, "bois", 130, 0.25), 0.9), (0.02, puff(rng, 0.1, 800, 3500, 0.06), 0.1), (0.25, strike(rng, "cloche", A4, 1.0, decay=0.35), 0.3), (0.4, strike(rng, "cloche", D5, 1.1, decay=0.4), 0.35)), "atelier", 0.35)


@sound(-20)
def tampon_mauvais(rng):
    """Contrôle raté : deux coups secs, une note qui baisse."""
    low = tone(curve(0.9, [[0, F4 / 2], [0.4, F4 / 2], [0.9, D4 / 2]]), 0.9, ((1, 0.5), (2, 0.35), (3, 0.2), (4, 0.1))) * fall(0.9, 0.9, 0.02)
    return room(mix(1.4, (0, strike(rng, "bois", 118, 0.25), 0.9), (0.2, strike(rng, "bois", 105, 0.25), 1), (0.3, low, 0.35)), "atelier", 0.35)


@sound(-18)
def milice(rng):
    """La milice se rassemble : pas cadencés et caisse claire voilée."""
    parts = []
    for k in range(6):
        parts += [(k * 0.36 + rng.uniform(0, 0.03), strike(rng, "beton", rng.uniform(80, 110), 0.2), 0.45) for _ in range(5)]
        parts.append((k * 0.36, puff(rng, 0.12, 600, 4000, 0.09, 0.001), 0.14))
    drum = band(sample("drum_snare_soft", 0.72), 90, 4200)
    return room(mix(2.8, *parts, *[(at, drum, g) for at, g in ((0, 0.35), (0.72, 0.35), (1.44, 0.4), (1.62, 0.2), (1.71, 0.25), (1.8, 0.5))]), "dehors", 0.5)


@sound(-16)
def offensive(rng):
    """Toutes les villes à la fois : cornes graves qui se répondent, foule au loin."""
    parts = []
    for at, f, side in ((0, D2 * 2, -0.5), (0.7, D2 * 2 * 1.189, 0.5), (1.5, D2 * 1.5, 0)):
        bend = curve(2.4, [[0, f * 0.93], [0.3, f], [2.0, f], [2.4, f * 0.95]])
        horn = warm(tone(bend, 2.4, tuple((k, k ** -0.8) for k in range(1, 14))), 1.6) * curve(2.4, [[0, 0], [0.25, 1], [1.9, 0.9], [2.4, 0]])
        parts.append((at, pan(band(horn, 90, 1700), side), 0.35))
    crowd = band(noise(rng, 4.4, 0.8), 250, 1300) * (1 + 0.5 * band(noise(rng, 4.4), high=6) * 3) * curve(4.4, [[0, 0], [2, 1], [4.4, 0]])
    return room(mix(4.6, *parts, (0, crowd, 0.06)), "dehors", 0.7)


@sound(-18)
def vague_repoussee(rng):
    """La vague se retire : un grand métal grave, puis la quinte du noyau, intacte."""
    fifth = tone(D3, 2.6, ((0.5, 0.4), (1, 0.4), (1.5, 0.3), (2, 0.15), (3, 0.06))) * curve(2.6, [[0, 0], [0.7, 1], [2.6, 0]])
    return room(mix(3.4, (0, strike(rng, "poutre", D2, 3.0), 0.8), (0.4, fifth, 0.5)), "nef", 0.45)


@sound(-17, variants=3)
def pylone_tir(rng):
    """Arc électrique : charge brève, claquement, traîne qui crépite."""
    arc = tone(100, 0.35, tuple((k, 1 / k ** 0.7) for k in range(1, 40))) * (rng.random(count(0.35)) > 0.35)
    return room(mix(0.9, (0, tone(curve(0.1, [[0, 300], [0.1, 1400]]), 0.1, ((1, 0.4), (2, 0.2))) * curve(0.1, [[0, 0], [0.1, 1]]), 0.3), (0.09, band(noise(rng, 0.1), 500) * fall(0.1, 0.05, 0.0005), 0.45),
                (0.09, band(arc, 400, 9000) * fall(0.35, 0.3, 0.001), 0.45), (0.12, crackle(rng, 0.6, 70, 2500, False), 0.6)), "dehors", 0.5)


@sound(-21)
def famille_en_route(rng):
    """Une porte qu'on ferme, puis la charrette : l'essieu de bois gémit à chaque tour."""
    s = 5.5
    parts = [(0, sample("perc_door", 0.85) * 1.0, 0.35)]
    for k in range(4):
        w = 0.75
        creak = rub(rng, w, curve(w, [[0, 45], [0.35, 110], [w, 40]]), ((420, 1), (880, 0.6), (1500, 0.3)), 0.2) * curve(w, [[0, 0], [0.2, 1], [w, 0]])
        parts.append((1.3 + k * 1.0, creak / np.abs(creak).max(), 0.22 * (1 - 0.18 * k)))
    roll = band(noise(rng, 4.4, 1.2), 90, 900) * curve(4.4, [[0, 0], [0.6, 1], [2.8, 0.7], [4.4, 0]])
    bumps = [(1.2 + rng.uniform(0, 3.6), strike(rng, "bois", rng.uniform(110, 260), 0.15), rng.uniform(0.05, 0.18)) for _ in range(16)]
    return room(mix(s, *parts, (1.1, roll, 0.1), *bumps), "dehors", 0.4)


# --- Route ---

@sound(-20)
def camion_klaxon(rng):
    """Avertisseur à air, deux notes un peu fausses."""
    env = curve(0.8, [[0, 0], [0.05, 1], [0.6, 0.95], [0.8, 0]])
    return room(warm(sum(tone(f, 0.8, tuple((k, 1 / k) for k in range(1, 12))) for f in (233, 294)) * 0.25, 1.8) * env, "dehors", 0.6)


@sound(-19)
def camion_panne(rng):
    """Le moteur tousse, cale, et la vapeur sort."""
    parts, at, gap = [], 0.0, 0.07
    while at < 1.3:
        b = clock(0.14)
        parts += [(at, np.sin(TAU * (70 * b - 120 * b * b)) * fall(0.14, 0.12, 0.002), rng.uniform(0.5, 1)), (at, puff(rng, 0.09, 200, 1500, 0.07), 0.12)]
        at, gap = at + gap * rng.uniform(0.8, 1.5), gap * 1.13
    return room(mix(3.2, *parts, (1.35, strike(rng, "fonte", 140, 0.5), 0.9), (1.45, band(noise(rng, 1.7, 0.3), 1300, 6500) * curve(1.7, [[0, 0], [0.1, 1], [1.7, 0]]), 0.09)), "dehors", 0.4)


@sound(-20)
def barrage(rng):
    """Une grille traînée sur la route, puis un bidon qu'on pose."""
    drag = rub(rng, 1.1, curve(1.1, [[0, 60], [0.5, 170], [1.1, 70]]), ((260, 1), (610, 0.7), (1430, 0.5), (2600, 0.3)), 0.4) * curve(1.1, [[0, 0], [0.15, 1], [0.95, 0.8], [1.1, 0]])
    return room(mix(2.4, (0, drag / np.abs(drag).max(), 0.5), (1.1, strike(rng, "poutre", 120, 1.0, decay=0.5), 0.7), (1.5, strike(rng, "tole", 98, 0.9, decay=0.6), 0.7)), "dehors", 0.5)


@sound(-21)
def barrage_leve(rng):
    """La grille s'écarte : le même métal, plus court, et l'air libre."""
    return room(mix(1.5, (0, strike(rng, "poutre", 160, 0.9, decay=0.4), 0.6), (0.18, strike(rng, "tole", 210, 0.7, decay=0.4), 0.4), (0.2, puff(rng, 1.0, 300, 1500, 0.9, 0.2), 0.08)), "dehors", 0.5)


# --- Histoire ---

def _bells(rng, notes, seconds, decay=0.5, gap=0.14, low=True):
    """Notes de verre et de cloche, la voix de l'IA quand elle est satisfaite."""
    parts = []
    for i, f in enumerate(notes):
        parts += [(i * gap, strike(rng, "verre", f, 1.6, decay=1.6), 0.26), (i * gap, tone(f, 1.4, ((1, 0.5), (2, 0.12))) * fall(1.4, 1.2, 0.006), 0.4)]
    if low:
        parts.append((len(notes) * gap - gap, tone(notes[0] / 4, 2.2, ((1, 0.6), (2, 0.4), (3, 0.2))) * curve(2.2, [[0, 0], [0.2, 1], [2.2, 0]]), 0.35))
    return room(mix(seconds, *parts), "halle", decay)


@sound(-19)
def objectif(rng):
    """Objectif franchi : les quatre notes du thème, ré la sol mi, sur du verre."""
    return _bells(rng, (D5, A5, D5 * 4 / 3, E5), 3.0)


@sound(-19)
def amelioration(rng):
    """Le noyau grandit : une montée, puis un grave qui s'installe."""
    return room(mix(3.2, (0, _bells(rng, (D4, A4, D5, F5, A5), 2.6, 0.3, 0.09), 0.8), (0.4, strike(rng, "poutre", D2, 2.4), 0.45)), "halle", 0.2)


@sound(-20)
def defi(rng):
    """Défi réussi : trois notes vives."""
    return _bells(rng, (A4, D5, A5), 2.4, 0.4, 0.1, False)


@sound(-22)
def journal(rng):
    """Vieux papier qu'on déplie."""
    parts = []
    for at, long in ((0, 0.28), (0.32, 0.4), (0.8, 0.22)):
        grain = band(noise(rng, long, 0.2), 1100, 7500) * curve(long, [[0, 0], [long * 0.3, 1], [long, 0]])
        parts.append((at, grain * np.clip(band(noise(rng, long), high=45) * 1.2, 0, 2), 0.3))
        parts.append((at, crackle(rng, long, 90, 1800, False), 0.5))
    return room(mix(1.2, *parts), "atelier", 0.2)


@sound(-21)
def journal_atteint(rng):
    """Un journal à portée : une boîte à musique fatiguée, deux notes."""
    return room(mix(2.2, *[(at, strike(rng, "cloche", f, 1.4, decay=0.3), g) for at, f, g in ((0, F5, 0.5), (0.34, D5 * 0.996, 0.45))], (0, strike(rng, "bois", 800, 0.05), 0.08)), "atelier", 0.4)


@sound(-21)
def choix(rng):
    """Une question attend : un piano lointain, une seule note qui reste ouverte."""
    return room(mix(3.0, (0, tone(D3, 2.8, ((1, 0.5), (2, 0.35), (3, 0.2), (4, 0.12), (5, 0.05))) * fall(2.8, 2.6, 0.004), 0.5), (0.02, tone(E4, 2.6, ((1, 0.4), (2, 0.15), (3, 0.06))) * fall(2.6, 2.2, 0.004), 0.35)), "nef", 0.45)


@sound(-20)
def commande_proposee(rng):
    """Le marché appelle : clochette de comptoir."""
    return room(strike(rng, "cloche", 1480, 1.6, decay=0.45), "atelier", 0.3)


@sound(-19)
def commande_tenue(rng):
    """Tiroir-caisse ancien."""
    return room(mix(1.6, (0, sample("perc_till", 0.92), 0.7), (0.05, strike(rng, "bois", 150, 0.25), 0.3)), "atelier", 0.2)


@sound(-21)
def commande_manquee(rng):
    """Le tiroir se referme, vide."""
    return room(mix(0.9, (0, band(noise(rng, 0.25, 0.8), 300, 1500) * curve(0.25, [[0, 0], [0.2, 1], [0.25, 0]]), 0.12), (0.25, strike(rng, "bois", 105, 0.3), 1), (0.25, strike(rng, "tole", 190, 0.4, decay=0.2), 0.2)), "atelier", 0.35)


@sound(-18)
def mefiance_monte(rng):
    """Un palier de méfiance : un grave qui gronde et une seconde mineure qui frotte."""
    rub_ = tone(D3, 3.0, ((0.5, 0.5), (1, 0.4), (1.0595, 0.38), (2, 0.12), (2.119, 0.12))) * curve(3.0, [[0, 0], [0.5, 1], [3.0, 0]])
    return room(mix(3.2, (0, warm(strike(rng, "beton", 45, 0.9, decay=7), 2), 0.9), (0, rub_, 0.45)), "nef", 0.4)


@sound(-23)
def mefiance_baisse(rng):
    """La tension retombe d'un palier."""
    return room(tone(D3, 2.4, ((1, 0.4), (1.5, 0.3), (2, 0.12), (2.5, 0.08))) * curve(2.4, [[0, 0], [0.4, 1], [2.4, 0]]), "halle", 0.4)


# --- Interface : le plus discret, jamais un bip ---

@sound(-34, variants=3)
def ui_survol(rng):
    return strike(rng, "bois", rng.uniform(1500, 1700), 0.04, decay=0.35)


@sound(-28, variants=2)
def ui_clic(rng):
    """Bouton de pupitre : le contact, puis le ressort."""
    return mix(0.12, (0, strike(rng, "bois", 760, 0.06, decay=0.6), 0.8), (0.045, strike(rng, "fonte", 1500, 0.04, decay=0.12), 0.3))


@sound(-28)
def ui_ouvre(rng):
    """Un volet de tôle glisse."""
    return mix(0.35, (0, band(noise(rng, 0.2, 0.6), 500, 3200) * curve(0.2, [[0, 0], [0.15, 1], [0.2, 0]]), 0.12), (0.17, strike(rng, "fonte", 520, 0.12, decay=0.35), 0.5))


@sound(-29)
def ui_ferme(rng):
    return mix(0.3, (0, strike(rng, "fonte", 610, 0.1, decay=0.3), 0.4), (0.02, band(noise(rng, 0.18, 0.6), 400, 2400) * curve(0.18, [[0, 0], [0.03, 1], [0.18, 0]]), 0.12))


def balance(x, share, most=4.0):
    """Relève ce qui dépasse 300 Hz jusqu'à `share` de l'énergie : un petit haut-parleur ne rend pas les graves.

    Le filtre travaille en anneau : une boucle reste une boucle."""
    spectrum = np.fft.rfft(x, axis=0)
    freqs = np.fft.rfftfreq(len(x), 1 / RATE)
    high = 1 / (1 + (300 / np.maximum(freqs, 1)) ** 4)
    power = (np.abs(spectrum) ** 2).reshape(len(freqs), -1).sum(1)
    up, down = (power * high).sum(), (power * (1 - high)).sum()
    gain = np.clip(np.sqrt(share / (1 - share) * down / up), 1, most)
    high = 1 + (gain - 1) * high
    return np.fft.irfft(spectrum * (high[:, None] if x.ndim == 2 else high), len(x), axis=0)


def build(job):
    name, variant = job
    make, target, loops, variants = SOUNDS[name]
    x = make(np.random.default_rng(zlib.crc32(f"{name}{variant}".encode())))
    x = x - x.mean(0)
    if not loops:
        x = trim(x)
    x = level(balance(x, 0.22 if loops else 0.15), target)
    save(x, f"sons/{name}{f'_{variant + 1}' if variants > 1 else ''}.ogg", 5 if loops else 4)
    seam = np.abs(x[0] - x[-1]).max() / np.percentile(np.abs(np.diff(x, axis=0)), 99) if loops else 0
    return f"{name:20} {variant + 1}  {len(x) / RATE:5.2f} s  {loudness(x):6.1f} LUFS  crête {20 * np.log10(np.abs(x).max()):5.1f} dB" + (f"  raccord {seam:.2f}" if loops else "")


if __name__ == "__main__":
    jobs = [(name, v) for name in SOUNDS if len(sys.argv) < 2 or name in sys.argv[1:] for v in range(SOUNDS[name][3])]
    with ProcessPoolExecutor() as pool:
        for line in pool.map(build, jobs):
            print(line, flush=True)
