"""Fabrique tous les sons du jeu dans assets/audio/sons/ :

    python assets/audio/source/sons.py [nom ...]

Les machines, le métal, les portes, les moteurs et les alarmes viennent de vrais enregistrements libres (`enregistrements/`,
auteurs dans CREDITS.md), découpés, superposés et placés dans une salle. Règle du monde sonore, celle de la direction
artistique : ce que l'IA tient est régulier et net ; ce qui lui échappe grince, traîne et bat de travers.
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


# --- Outils des enregistrements ---

def pick(rng, *names, spread=0.05, speed=1.0, start=0.0, end=None):
    """Une prise au hasard, jamais tout à fait à la même hauteur."""
    return take(str(rng.choice(names)), speed * rng.uniform(1 - spread, 1 + spread), start, end)


def family(name, size=3):
    return [f"{name}_{i + 1}" for i in range(size)]


def shaped(x, points):
    """Applique une courbe de volume [seconde, valeur] à un son."""
    return x * curve(len(x) / RATE, points)[:len(x)]


def cut(name, seconds, speed=1.0, start=0.0, fade=0.12):
    """Début d'une prise, refermé en fondu : une visseuse qu'on lâche, une chaîne qu'on arrête."""
    x = take(name, speed, start)[:count(seconds)].copy()
    n = min(count(fade), len(x) // 2)
    x[-n:] *= np.linspace(1, 0, n) ** 1.5
    return x


# --- Machines : une boucle par famille, entendue de près ---

@sound(-24, loops=True)
def machine_extracteur(rng):
    """Une vraie machine à vapeur donne la cadence ; un coup sur deux, le pic s'enfonce et la roche tombe."""
    s, strokes = 5.48, 6
    beat = s / strokes
    parts = [(0, band(ring(take("machine_vapeur", 0.85, 0.3), s), 60, 5000, loops=True), 0.75),
             (0, band(bed(rng, take("machinerie_mine", 0.8), s, 1.2), high=700, loops=True), 0.35)]
    for k in range(0, strokes, 2):
        at = k * beat + 0.4  # le temps fort de la machine à vapeur
        parts += [(at, pick(rng, *family("pioche"), speed=0.75), 1.6), (at, take("porte_lourde", 0.8, 0.0, 0.5), 0.9),
                  (at + 0.02, pick(rng, *family("metal_lourd"), speed=0.65), 0.6),
                  (at + 0.14, pick(rng, "roche_1", "roche_2", "roche_3", speed=0.8), 0.7), (at + 0.3, pick(rng, "pelle_1", "pelle_3", speed=0.8), 0.5),
                  (at + beat, cut("chaine", 0.6, 0.85, 0.5), 0.45), (at + beat * 1.75, pick(rng, "loquet", speed=0.6), 0.4)]
    return room(mix(s, *parts, loops=True), "atelier", 0.15, loops=True).mean(1)


@sound(-24, loops=True)
def machine_foreuse(rng):
    """Perforatrice : la mèche tourne à vide, mord la pierre au marteau, puis se dégage et crache ses éclats."""
    s = 6.0
    bite = curve(s, [[0, 0.12], [0.5, 0.12], [0.85, 1], [4.4, 0.9], [4.75, 0.1], [6.0, 0.12]])
    motor = band(bed(rng, take("perceuse_tenue", 0.8), s, 0.55), 70, 5000, loops=True)
    hammer = band(bed(rng, take("marteau_piqueur", 0.82, 0.06, 2.1), s, 1.1), 80, 6500, loops=True)
    grit = band(bed(rng, take("scie_circulaire", 0.42, 0.1, 1.7), s, 1.2), 400, 4500, loops=True)
    parts = [(0, motor * (1 - 0.3 * bite), 0.8), (0, hammer * bite, 1.25), (0, grit * bite, 0.35),
             (4.5, take("visseuse_3", 0.6), 0.4), (0.3, take("visseuse_1", 0.6, 0.0, 0.4), 0.2), (0.82, pick(rng, *family("pioche")), 0.4)]
    parts += [(at, pick(rng, "roche_1", "roche_2", "roche_3", "pelle_3", spread=0.15), g) for at, g in ((4.62, 0.3), (4.8, 0.24), (5.02, 0.2), (5.35, 0.12), (2.1, 0.12), (3.3, 0.12))]
    return mix(s, *parts, loops=True)


@sound(-24, loops=True)
def machine_fonderie(rng):
    """Un vrai fourneau qui ronfle, le métal qui bout ; la poche cogne, la coulée siffle dans le moule."""
    s = 11.0
    fire = ring(take("fourneau", 1.0, 0.2), s, 0.5)
    boil = band(bed(rng, take("bouillon", 0.42), s, 1.6), 60, 1400, loops=True)
    parts = [(0, fire, 0.8), (0, boil, 0.55),
             (0.6, take("clang_3", 0.62), 0.6), (0.62, take("porte_lourde", 0.75, 0, 0.5), 0.8),
             (1.7, shaped(take("metal_trempe", 0.7), [[0, 0], [0.5, 1], [3.8, 0]]), 1.1), (1.9, take("jet_vapeur", 0.7), 0.25),
             (5.6, take("chaine", 0.75), 0.4), (7.2, pick(rng, *family("tole_lourde"), speed=0.65), 0.9), (7.9, take("clang_1", 0.55), 0.35),
             (8.6, take("jet_vapeur", 0.6), 0.4)]
    return room(mix(s, *parts, loops=True), "halle", 0.3, loops=True).mean(1)


@sound(-25, loops=True)
def machine_atelier(rng):
    """Poste de montage : la presse frappe, l'air s'échappe, le bras avance, la visseuse serre, le cliquet bloque."""
    s = 5.0
    parts = [(0, band(bed(rng, take("ascenseur_marche", 0.9, 0.3, 5.8), s, 1.3), 80, 3500, loops=True), 0.28),
             (0.05, take("metal_lourd_1", 0.7), 0.75), (0.05, take("porte_lourde", 0.95, 0, 0.45), 0.55), (0.06, take("tole_moyenne_2", 0.8), 0.4),
             (0.28, take("jet_vapeur", 1.25), 0.22), (1.15, take("ascenseur_depart", 1.3), 0.3),
             (1.8, take("loquet", 0.8), 0.35), (2.0, cut("visseuse_2", 0.7, 0.95), 0.34), (2.82, cut("visseuse_1", 0.45, 1.05), 0.3),
             (3.35, take("levier_1", 0.8), 0.3), (3.5, take("cliquet", 0.8, 1.38, 2.35), 0.4), (4.55, take("metal_moyen_2", 0.75), 0.25), (4.6, take("jet_vapeur", 1.7, 0, 0.6), 0.12)]
    return room(mix(s, *parts, loops=True), "atelier", 0.22, loops=True).mean(1)


@sound(-25, loops=True)
def machine_bobine(rng):
    """Bobineuse : le tambour tourne et bat à chaque tour, le moteur tire, le fil racle la filière."""
    drum = tile("ventilateur", 1.1, 2)
    s = len(drum) / RATE
    parts = [(0, drum, 0.75), (0, band(bed(rng, take("ascenseur_marche", 1.35, 0.3, 5.8), s, 1.1), 150, 6000, loops=True), 0.8),
             (0, band(bed(rng, take("scie_circulaire", 0.5, 0.1, 1.6), s, 1.0), 900, 5000, loops=True), 0.16)]
    turns = 8
    for k in range(turns):
        at = k * s / turns
        parts += [(at, pick(rng, "loquet", speed=1.1, spread=0.02), 0.2 if k % 2 else 0.32), (at + 0.2, pick(rng, *family("fer_blanc"), speed=1.2), 0.07)]
    return room(mix(s, *parts, loops=True), "atelier", 0.12, loops=True).mean(1)


@sound(-24, loops=True)
def machine_generateur(rng):
    """Un vrai groupe diesel : chaque explosion s'entend, le capot de tôle vibre avec."""
    motor = tile("moteur_tenu", 0.8, 4)
    s = len(motor) / RATE
    parts = [(0, motor, 1.0), (0, band(bed(rng, take("camion_tenu", 0.8, 0.4, 2.5), s, 1.2), high=260, loops=True), 0.35),
             (0, band(motor, 1500, 4500, loops=True), 0.8)]
    parts += [(rng.uniform(0, s), pick(rng, *family("fer_blanc"), speed=0.9), 0.05) for _ in range(5)]
    return mix(s, *parts, loops=True)


@sound(-25, loops=True)
def machine_verrerie(rng):
    """Four à verre : une flamme au gaz, tenue et claire, et des pièces qui tintent en refroidissant."""
    s = 6.0
    flame = band(noise(rng, s, 1.0), 160, 1100, loops=True) * 0.24 + band(noise(rng, s, 0.4), 2200, 5200, loops=True) * 0.018
    parts = [(0, flame, 1), (0, hum(s, 73.5, ((1, 0.2), (2, 0.1), (3, 0.05)), 0.3, 2), 1)]
    for note in rng.choice([D6, A5, D6 * 1.5, E5 * 2, D6 * 2], 7):
        parts.append((rng.uniform(0, s), strike(rng, "verre", note, 0.9, decay=0.7), rng.uniform(0.03, 0.1)))
    return mix(s, *parts, loops=True)


@sound(-26, loops=True)
def machine_sablier(rng):
    """Drague à sable : la chaîne monte, le godet racle, le sable coule dans la trémie."""
    s = 6.0
    flow = band(bed(rng, take("benne_2", 1.15, 0.15, 0.95), s, 0.4), 700, 7500, loops=True)
    pour = curve(s, [[0, 0.12], [2.3, 0.12], [2.7, 1], [4.0, 0.6], [5.0, 0.12], [6.0, 0.12]])
    parts = [(0, band(ring(take("ascenseur_marche", 0.72, 0.2), s), 60, 2500, loops=True), 0.4), (0, flow * pour, 0.5),
             (0, band(bed(rng, take("chaine", 0.8, 0.3, 1.4), s, 0.8), 300, 6000, loops=True), 0.13),
             (0.3, take("pelle_1", 0.65), 0.8), (0.75, take("pelle_5", 0.7), 0.8), (1.25, take("pelle_3", 0.6), 0.7),
             (1.75, take("tole_lourde_2", 0.75), 0.6), (2.35, take("benne_1", 0.8), 1.0), (3.2, take("benne_2", 0.75), 0.6), (4.7, take("porte_lourde", 0.9, 0, 0.45), 0.5)]
    return mix(s, *parts, loops=True)


@sound(-29, loops=True)
def convoyeur(rng):
    """Tapis en marche : le moteur, les rouleaux qui roulent, et l'agrafe de la bande qui passe à chaque tour."""
    s = 5.6
    parts = [(0, band(ring(take("ascenseur_marche", 1.0, 0.2), s, 0.25), 90, 2600, loops=True), 0.7),
             (0, band(bed(rng, take("rouages", 1.0, 0.8, 3.0), s, 1.1), 120, 3200, loops=True), 0.75)]
    for k in range(4):
        at = k * s / 4 + 0.1
        parts += [(at, band(pick(rng, "loquet", speed=0.55, spread=0.03), high=2600), 0.6), (at + 0.13, band(pick(rng, "loquet", speed=0.5, spread=0.03), high=2200), 0.4)]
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


def _chug(seconds, speed):
    """Creuse un peu plus l'intervalle entre deux explosions du diesel, pour qu'on les compte."""
    motor = np.abs(tile("moteur_tenu", speed, int(round(seconds * speed / 1.209))))
    size = count(0.02 / speed)
    beat = signal.fftconvolve(np.concatenate([motor] * 3), np.hanning(size) / np.hanning(size).sum(), "same")[len(motor):2 * len(motor)]
    return np.clip(beat / np.percentile(beat, 90), 0.45, 1.2)


@sound(-23, loops=True)
def camion(rng):
    """Vieux poids lourd au ralenti de route : un gros diesel lent dont on compte les coups, la cabine qui tremble."""
    motor = band(tile("moteur_tenu", 0.6, 3), 45, 2600, loops=True)
    s = len(motor) / RATE
    body = band(bed(rng, take("camion_tenu", 0.85, 0.4, 2.5), s, 1.3), 40, 500, loops=True)
    pull = band(bed(rng, take("camion_depart", 0.85, 1.4, 3.1), s, 1.2), 90, 1100, loops=True)
    parts = [(0, motor * _chug(s, 0.6), 1.0), (0, body * _chug(s, 0.6), 0.3), (0, pull, 0.1)]
    parts += [(at, pick(rng, *family("fer_blanc"), speed=0.7), 0.25) for at in (0.7, 0.92, 3.4, 4.6)]
    parts += [(2.2, take("panne_vehicule", 0.9, 0.5, 0.95), 0.35), (5.0, take("charniere_2", 0.8, 0.2, 0.7), 0.12)]
    return warm(mix(s, *parts, loops=True), 1.4)


@sound(-22, loops=True)
def train(rng):
    """Locomotive diesel lourde : un moteur bien plus lent que le camion, et les roues qui passent les joints des rails deux par deux."""
    motor = band(tile("moteur_tenu", 0.42, 3), 35, 1800, loops=True)
    s = len(motor) / RATE
    body = band(bed(rng, take("machinerie_mine", 0.7), s, 1.4), 40, 420, loops=True)
    roll = band(bed(rng, take("camion_depart", 0.6, 1.4, 3.1), s, 1.5), 120, 1400, loops=True)
    parts = [(0, motor, 0.9), (0, body, 0.35), (0, roll, 0.14)]
    joints = count_joints(s)
    for i in range(joints):
        for late, level in ((0.0, 0.42), (0.13, 0.34)):
            parts.append(((0.2 + i * s / joints + late) % s, pick(rng, *family("metal_sourd"), speed=0.75), level))
    return warm(mix(s, *parts, loops=True), 1.4)


def count_joints(seconds, gap=1.15):
    """Nombre entier de joints de rail dans la boucle, un toutes les `gap` secondes environ."""
    return max(1, round(seconds / gap))


# --- Construire ---

@sound(-18, variants=3)
def pose_machine(rng):
    """Une machine descend au bout de sa chaîne, se pose sur le béton, et deux écrous sont serrés."""
    made = mix(1.7, (0, cut("chaine", 0.28, 1.1, 0.6), 0.25), (0.2, pick(rng, "porte_lourde", speed=0.85), 0.9), (0.2, pick(rng, *family("tole_lourde"), speed=0.75), 0.7),
               (0.22, pick(rng, *family("metal_lourd"), speed=0.7), 0.45), (0.62, take("cliquet", 0.85, rng.choice([1.38, 2.05, 2.7]), None)[:count(0.75)], 0.45))
    return room(made, "atelier", 0.3)


@sound(-23, variants=4)
def pose_tapis(rng):
    """Un segment de tapis s'emboîte sur son châssis."""
    return room(mix(0.5, (0, pick(rng, *family("tole_legere"), speed=0.95), 0.6), (0.03, pick(rng, "metal_sourd_1", "metal_sourd_2", speed=1.15), 0.5), (0.09, pick(rng, "loquet", speed=0.9), 0.6)), "atelier", 0.18)


@sound(-21, variants=3)
def pose_legere(rng):
    """Relais, lampe, borne : le pied de métal, puis le contact qu'on enclenche."""
    return room(mix(0.8, (0, pick(rng, *family("metal_moyen"), speed=0.85), 0.6), (0, pick(rng, *family("tole_moyenne"), speed=1.1), 0.5), (0.2, pick(rng, "levier_1", "levier_2"), 0.6)), "atelier", 0.22)


@sound(-24, variants=3)
def tourner(rng):
    """Un tour de clé à cliquet."""
    click = take("cliquet", rng.uniform(0.85, 0.95), (0.33, 1.02, 2.06)[rng.integers(3)])[:count(0.3)]
    return room(mix(0.35, (0, click, 0.7), (0.02, pick(rng, "loquet", speed=0.8), 0.7)), "atelier", 0.1)


@sound(-17, variants=3)
def demolir(rng):
    """La machine s'effondre : tôle, ferraille, gravats."""
    parts = [(0, pick(rng, "fracas", speed=0.95), 0.9), (0, take("porte_lourde", 0.75), 0.6), (0.08, pick(rng, "ferraille", speed=0.9), 0.35), (0.5, pick(rng, "benne_1", "benne_2", speed=0.85), 0.5)]
    parts += [(rng.uniform(0.1, 1.0), pick(rng, *family("tole_moyenne"), *family("fer_blanc"), *family("metal_lourd"), speed=0.85), 0.35) for _ in range(5)]
    return room(mix(2.2, *parts), "atelier", 0.3)


@sound(-22)
def refus(rng):
    """Interdit : le levier bute deux fois sur son cran."""
    return room(mix(0.55, (0, take("levier_2", 0.62), 0.8), (0, take("metal_sourd_1", 0.9), 0.5), (0.15, take("levier_2", 0.55), 0.8), (0.15, take("metal_sourd_2", 0.8), 0.6)), "atelier", 0.12)


@sound(-20)
def ouvrier_parti(rng):
    """Une machine prend la place : le poste se verrouille, le moteur monte en régime."""
    return room(mix(2.2, (0, take("porte_ferme", 0.9), 0.7), (0.4, take("levier_1", 0.7), 0.6), (0.55, take("ascenseur_depart", 0.95), 0.7), (1.25, cut("ascenseur_marche", 0.8, 1.05, 0.5, 0.7), 0.5), (1.3, take("jet_vapeur", 1.3), 0.14)), "atelier", 0.25)


@sound(-20)
def ouvrier_revenu(rng):
    """Une personne revient au poste : la porte, des pas, l'outil qu'on reprend."""
    steps = [(0.75 + 0.42 * k, take(f"pas_{k + 1}", 0.95), 0.6 - 0.05 * k) for k in range(3)]
    return room(mix(2.6, (0, take("porte_ouvre", 0.95), 0.7), *steps, (2.0, take("metal_sourd_3", 1.0), 0.3), (2.05, take("loquet", 0.9), 0.4)), "atelier", 0.3)


# --- Réseau de l'IA ---

@sound(-21, variants=2)
def cable_pose(rng):
    """La fiche s'enfonce, le courant passe."""
    live = shaped(take("courant", 1.0, 0.1, 0.9), [[0, 0], [0.04, 1], [0.3, 0.4], [0.8, 0]])
    return room(mix(1.0, (0, pick(rng, "branchement", speed=0.95), 0.8), (0.16, pick(rng, "levier_1", "levier_2", speed=0.9), 0.5), (0.2, live, 0.35)), "atelier", 0.2)


@sound(-16)
def cable_coupe(rng):
    """Câble tranché : il claque et fouette, l'arc crépite, puis plus rien."""
    arc = shaped(take("courant", 1.05, 2.0, 3.2), [[0, 1], [0.5, 0.6], [1.1, 0]])
    return room(mix(1.9, (0, take("cable_casse", 0.9), 1.0), (0, take("metal_leger_1", 0.8), 0.3), (0.03, arc, 0.6), (0.05, shaped(take("arc_electrique", 1.0, 0.4, 1.2), [[0, 1], [0.25, 0.4], [0.8, 0]]), 0.35), (0.75, take("tole_legere_1", 0.8), 0.25)), "atelier", 0.3)


@sound(-19)
def noyau_eteint(rng):
    """Le disjoncteur tombe, le ventilateur s'essouffle, les relais lâchent l'un après l'autre."""
    slow = _wind(take("ventilateur"), 3.0, 1.0, 0.25)
    motor = _wind(take("ascenseur_marche", 1.0, 0.3, 5.8), 2.8, 0.95, 0.2)
    parts = [(0, take("porte_lourde", 0.7), 0.8), (0, take("levier_2", 0.55), 0.7), (0.05, slow, 0.6), (0.05, motor, 0.6)]
    parts += [(0.5 + 0.3 * k ** 1.1, take("levier_1", 0.95 - 0.07 * k), 0.4 - 0.04 * k) for k in range(6)]
    return room(mix(3.4, *parts), "halle", 0.4)


@sound(-19)
def noyau_rallume(rng):
    """On relève le disjoncteur : les relais prennent, le ventilateur et le moteur montent en régime."""
    up = _wind(take("ventilateur"), 2.6, 0.25, 1.0)
    motor = _wind(take("ascenseur_marche", 1.0, 0.3, 5.8), 2.6, 0.2, 1.0)
    parts = [(0, take("levier_2", 0.6), 0.8), (0.02, take("porte_lourde", 0.9), 0.6), (0.15, up, 0.55), (0.15, motor, 0.6)]
    parts += [(0.35 + 0.24 * k, take("levier_1", 0.75 + 0.05 * k), 0.25 + 0.03 * k) for k in range(6)]
    return room(mix(3.0, *parts), "halle", 0.4)


def _wind(x, seconds, start, end):
    """Machine qui prend ou perd sa vitesse : la prise est lue de plus en plus vite, ou de moins en moins."""
    speed = curve(seconds, [[0, start], [seconds, end]])
    at = np.cumsum(speed)
    made = x[at.astype(int) % len(x)]
    made = made * np.clip(speed, 0, 1) ** 1.3 * curve(seconds, [[0, 0], [0.05, 1], [seconds * 0.7, 1], [seconds, 0]])
    return made / np.abs(made).max()


@sound(-26, variants=2)
def signal_logique(rng):
    """Porte, compteur, minuteur : un relais qui colle."""
    return mix(0.2, (0, pick(rng, "declic", speed=0.9, start=0.07, end=0.2), 0.8), (0.0, pick(rng, "levier_1", speed=1.3), 0.35))


# --- Production ---

@sound(-25, variants=4)
def livraison(rng):
    """Une caisse tombe dans la trappe."""
    return room(mix(0.8, (0, pick(rng, "benne_1", speed=1.1, end=0.4), 0.3), (0.12, pick(rng, *family("bois_lourd"), speed=0.9), 0.7), (0.12, pick(rng, *family("planche"), speed=0.8), 0.6), (0.16, pick(rng, *family("tole_legere"), speed=0.85), 0.35)), "atelier", 0.25)


@sound(-15, variants=2)
def machine_cassee(rng):
    """Une machine casse net : l'axe cède, le moteur s'arrête, la vapeur fuit, une pièce roule au sol."""
    parts = [(0, pick(rng, "accident", speed=0.85), 0.8), (0, take("porte_lourde", 0.8), 0.7), (0.05, take("moteur_arret", 0.8), 0.6), (0.25, take("jet_vapeur", 0.6), 0.3),
             (0.9, pick(rng, "ferraille", speed=0.95, end=0.7), 0.25)]
    parts += [(1.3 + at, pick(rng, *family("fer_blanc"), speed=1.0), g) for at, g in ((0, 0.4), (0.24, 0.28), (0.42, 0.2), (0.55, 0.13), (0.64, 0.08))]
    return room(mix(2.6, *parts), "atelier", 0.3)


@sound(-19)
def machine_reparee(rng):
    """La clé à cliquet, un coup de marteau, et le moteur repart."""
    return room(mix(3.3, (0, take("cliquet", 0.9, 0.33, 1.38), 0.55), (1.2, take("marteau_1", 0.9), 0.55), (1.45, take("marteau_2", 0.9), 0.5), (1.7, shaped(take("moteur_depart", 1.0, 0.5, 2.1), [[0, 0.7], [1.1, 1], [1.6, 0]]), 0.8)), "atelier", 0.25)


@sound(-18)
def chantier_etape(rng):
    """Étape d'un grand chantier : la chaîne lève la poutre, elle se pose, trois coups de masse la calent."""
    hits = [(1.75 + 0.42 * k, take(f"marteau_{(1, 2, 1)[k]}", 0.7), 0.7) for k in range(3)] + [(1.75 + 0.42 * k, take("clang_2", 0.7), 0.22) for k in range(3)]
    return room(mix(4.6, (0, take("chaine", 0.9), 0.35), (1.15, take("porte_lourde", 0.65), 1.0), (1.15, take("tole_frappee", 0.6), 0.6), *hits), "nef", 0.35)


# --- Habitants ---

@sound(-23, variants=2)
def maison_allumee(rng):
    """Le gros interrupteur mural, puis le tube qui prend."""
    glow = shaped(take("courant", 1.3, 0.05, 1.2), [[0, 0], [0.05, 0.8], [0.12, 0.1], [0.2, 0.7], [0.8, 0]])
    return room(mix(1.0, (0, pick(rng, "interrupteur", speed=1.0), 0.9), (0, pick(rng, "levier_1", speed=1.2), 0.3), (0.08, band(glow, 150, 5000), 0.2)), "atelier", 0.3)


@sound(-21)
def maison_eteinte(rng):
    """L'ampoule grésille, éclate, et le volet se ferme."""
    dying = shaped(take("courant", 1.1, 2.0, 2.8), [[0, 0.4], [0.3, 1], [0.42, 0]])
    return room(mix(1.7, (0, dying, 0.4), (0.4, take("verre_brise", 1.2, 0, 0.5), 0.35), (0.42, take("interrupteur", 0.8), 0.5), (0.85, take("porte_ferme", 0.85), 0.8)), "atelier", 0.3)


@sound(-18, variants=3)
def coup_de_masse(rng):
    """Une masse contre une machine."""
    return room(mix(1.4, (0, pick(rng, "tole_frappee", speed=0.8, spread=0.08), 0.8), (0, pick(rng, *family("tole_lourde"), speed=0.8), 0.7), (0, pick(rng, "marteau_1", "marteau_2", speed=0.75), 0.5), (0.02, pick(rng, "ferraille", speed=0.9, end=0.35), 0.15)), "atelier", 0.25)


@sound(-19)
def intrus(rng):
    """Quelqu'un force la grille et entre : le métal grince, le loquet saute, des pas filent."""
    steps = [(1.55 + 0.27 * k, take(f"pas_{k % 4 + 1}", 1.05), 0.6 - 0.08 * k) for k in range(5)]
    return room(mix(3.2, (0, take("charniere_1", 0.8, 0.0, 1.2), 0.55), (1.2, take("loquet", 0.75), 0.6), (1.22, take("tole_moyenne_1", 0.85), 0.5), *steps), "dehors", 0.4)


@sound(-19)
def technicien(rng):
    """Le technicien arrive : la sonnette du portail, puis la caisse à outils posée au sol."""
    return room(mix(2.4, (0, shaped(take("sonnerie_passage", 1.15, 0, 1.3), [[0, 1], [0.9, 0.9], [1.1, 0]]), 0.6), (1.35, take("tole_moyenne_3", 0.9), 0.6), (1.38, take("ferraille", 1.2, 0, 0.45), 0.3), (1.36, take("metal_sourd_2", 0.9), 0.5)), "halle", 0.25)


@sound(-16)
def greve(rng):
    """Alarme d'arrêt : la sirène à vapeur de l'usine hurle deux fois sur la cloche, et les moteurs retombent."""
    blast = lambda speed: mix(2.1 / speed + 0.1, (0, take("sifflet_vapeur", speed), 0.7), (0.02, take("corne_locomotive", speed * 0.9), 0.55))
    bell = np.tile(take("sonnerie_passage", 1.35, 0.0, 1.32), 5)[:count(4.6)]
    slow = _wind(take("ascenseur_marche", 1.0, 0.3, 5.8), 3.0, 1.0, 0.15)
    return room(mix(6.6, (0, blast(0.72), 0.75), (3.0, _wind(blast(0.72), 2.6, 1.0, 0.72), 0.7), (0.1, shaped(bell, [[0, 1], [3.8, 0.8], [4.6, 0]]), 0.3), (2.6, slow, 0.55), (2.6, take("porte_lourde", 0.75), 0.5)), "dehors", 0.4)


@sound(-20)
def preavis(rng):
    """La cloche du syndicat sonne deux fois, la foule murmure."""
    crowd = shaped(take("foule", 0.95, 2, 6), [[0, 0], [1.4, 1], [3.8, 0]])
    return room(mix(4.4, (0, cut("grande_cloche", 2.6, 1.5, 0, 1.6), 0.8), (1.1, cut("grande_cloche", 3.2, 1.5, 0, 2.2), 0.75), (0.5, crowd, 0.16)), "dehors", 0.3)


@sound(-20)
def accord_signe(rng):
    """La feuille glisse, le tampon tombe, la cloche d'atelier sonne la reprise."""
    return room(mix(3.0, (0, take("page_2"), 0.35), (0.65, take("bois_lourd_1", 0.8), 0.9), (0.65, take("levier_2", 0.7), 0.4), (1.15, take("cloche_atelier", 0.8), 0.45), (1.5, take("cloche_atelier", 0.8), 0.4)), "atelier", 0.25)


@sound(-20)
def controle(rng):
    """Les ingénieurs arrivent : la porte lourde, des pas, un dossier ouvert."""
    steps = [(0.75 + 0.45 * k, take(f"pas_{k + 1}", 0.85), 0.6) for k in range(3)]
    return room(mix(3.2, (0, take("porte_ouvre", 0.75), 0.9), (0.02, take("porte_lourde", 1.0, 0, 0.5), 0.35), *steps, (2.15, take("feuillet_2", 0.95), 0.5), (2.55, take("declic", 0.8), 0.4)), "halle", 0.3)


def _stamp(speed=1.0):
    """Tampon encreur : le levier, puis le choc sur la table."""
    return mix(0.45, (0, take("levier_1", 0.9 * speed), 0.35), (0.06, take("bois_lourd_2", 0.85 * speed), 0.9), (0.06, take("machine_ecrire_3", 0.6, 0, 0.15), 0.3))


@sound(-20)
def tampon_bon(rng):
    """Contrôle réussi : un coup de tampon franc, puis la cloche du chariot de machine à écrire."""
    return room(mix(1.7, (0, _stamp(), 0.9), (0.42, take("page_1"), 0.25), (0.75, take("sonnette_comptoir", 1.0), 0.3)), "atelier", 0.2)


@sound(-19)
def tampon_mauvais(rng):
    """Contrôle raté : deux coups de tampon lourds, la feuille froissée."""
    return room(mix(1.9, (0, _stamp(0.8), 0.9), (0.38, _stamp(0.72), 1.0), (0.85, take("papier_1", 0.85), 0.5), (1.1, take("papier_3", 0.8), 0.4)), "atelier", 0.2)


@sound(-17)
def milice(rng):
    """La milice se rassemble : une troupe marche au pas, on arme, on crie."""
    parts = []
    for k in range(7):
        parts += [(k * 0.42 + rng.uniform(0, 0.045), pick(rng, "pas_1", "pas_2", "pas_3", "pas_4", speed=0.8, spread=0.12), 0.35) for _ in range(6)]
    return room(mix(4.0, *parts, (1.7, take("verrou_3", 0.85), 0.4), (2.55, take("verrou_2", 0.85), 0.35), (2.1, shaped(take("cri_de_foule", 0.92), [[0, 0], [0.5, 1], [2.2, 0]]), 0.3)), "dehors", 0.4)


def _quake(speed):
    """Le sol qui gronde puis s'apaise."""
    x = take("tremblement", speed)
    long = len(x) / RATE
    return shaped(x, [[0, 0], [0.08, 1], [long * 0.35, 0.8], [long, 0]])


@sound(-15)
def offensive(rng):
    """Toutes les villes à la fois : trois cornes énormes se répondent, le tocsin, la foule qui charge, le sol qui tremble."""
    parts = [(0, pan(take("corne_navire", 0.92), -0.5), 0.75), (1.5, pan(take("corne_ferry", 0.85), 0.5), 0.75), (3.0, pan(take("corne_navire", 0.75), 0.0), 0.85),
             (0, _quake(0.6), 0.5), (3.0, take("porte_lourde", 0.55), 0.8), (3.0, _quake(0.6), 0.6),
             (1.6, shaped(take("cri_de_foule", 0.85), [[0, 0], [0.7, 1], [2.4, 0]]), 0.35), (3.2, shaped(take("cri_de_foule", 0.78), [[0, 0], [0.6, 1], [2.6, 0]]), 0.45)]
    parts += [(0.75 * k, cut("grande_cloche", 1.6, 1.9, 0, 1.2), 0.3) for k in range(7)]
    return room(mix(6.4, *parts), "dehors", 0.5)


@sound(-18)
def vague_repoussee(rng):
    """La vague se retire : la grande porte se referme, on tire la barre, et la cloche confirme."""
    return room(mix(4.4, (0, take("charniere_3", 0.7), 0.25), (0.9, take("porte_lourde", 0.65), 1.0), (0.9, take("tole_frappee", 0.6), 0.5), (1.45, take("verrou_3", 0.6), 0.55), (2.0, cut("grande_cloche", 2.4, 1.2, 0, 1.8), 0.45)), "nef", 0.3)


@sound(-17, variants=3)
def pylone_tir(rng):
    """Décharge : l'arc claque comme un coup de feu, puis crépite."""
    tail = shaped(take("arc_electrique", rng.uniform(0.95, 1.1), 0.3 + rng.uniform(0, 1.2), 2.6), [[0, 1], [0.15, 0.6], [0.7, 0]])
    return room(mix(1.1, (0, pick(rng, "detonation", speed=1.3, start=2.02, end=2.7), 0.6), (0, pick(rng, "metal_leger_1", "metal_leger_2", speed=0.9), 0.25), (0.01, tail, 0.6), (0.02, shaped(take("courant", 1.2, 2.0, 2.9), [[0, 1], [0.7, 0]]), 0.35)), "dehors", 0.35)


@sound(-20)
def famille_en_route(rng):
    """La porte se ferme à clé, puis la charrette s'éloigne en grinçant."""
    roll = band(ring(take("rouages", 0.8, 0.6), 4.6), 80, 4000)
    creaks = [(1.9 + 0.95 * k, take(f"charniere_{k % 3 + 1}", 0.85, 0.0, 0.7), 0.3 - 0.05 * k) for k in range(4)]
    return room(mix(6.2, (0, take("porte_ferme", 0.8), 0.9), (0.55, take("verrou_1", 0.9), 0.4), (1.3, shaped(roll / np.abs(roll).max(), [[0, 0], [0.5, 1], [2.6, 0.7], [4.6, 0]]), 0.6), *creaks), "dehors", 0.3)


# --- Route ---

@sound(-19)
def camion_klaxon(rng):
    """Avertisseur pneumatique de poids lourd, deux coups."""
    return room(mix(1.7, (0, cut("corne_locomotive", 0.35, 0.95, 0.05), 0.8), (0.48, cut("corne_locomotive", 0.8, 0.95, 0.05), 0.85)), "dehors", 0.4)


@sound(-18)
def train_depart(rng):
    """Un train plein quitte la gare : un long coup de corne, les freins qui lâchent, les attelages qui se tendent."""
    parts = [(0, take("corne_locomotive", 0.82), 0.85), (1.7, shaped(take("jet_vapeur", 0.9), [[0, 0], [0.05, 1], [0.9, 0]]), 0.22)]
    parts += [(2.1 + 0.19 * i, pick(rng, *family("metal_sourd"), speed=0.7), 0.5 - 0.08 * i) for i in range(4)]
    return room(mix(3.8, *parts), "dehors", 0.45)


@sound(-18)
def camion_panne(rng):
    """Le diesel tousse, cale, quelque chose casse dessous, le radiateur siffle."""
    dying = _wind(tile("moteur_tenu", 0.7, 3), 1.9, 1.0, 0.35)
    return room(mix(4.0, (0, dying, 0.9), (0.9, take("panne_vehicule", 0.9), 0.5), (1.85, take("porte_lourde", 0.8), 0.6), (1.9, take("moteur_arret", 0.6, 0.6), 0.5), (2.2, shaped(take("metal_trempe", 0.95), [[0, 0], [0.2, 1], [1.7, 0]]), 0.3)), "dehors", 0.3)


@sound(-19)
def barrage(rng):
    """On barre la route : une grille traînée, des fûts posés, la chaîne passée autour."""
    drag = shaped(take("ferraille", 0.7), [[0, 0], [0.2, 1], [1.5, 0.7], [1.8, 0]])
    return room(mix(3.6, (0, drag, 0.4), (0.1, take("charniere_2", 0.75), 0.25), (1.5, take("tole_lourde_1", 0.7), 0.8), (2.0, take("tole_lourde_3", 0.75), 0.75), (2.35, take("chaine", 1.1), 0.35)), "dehors", 0.35)


@sound(-20)
def barrage_leve(rng):
    """La chaîne tombe, la grille s'écarte."""
    return room(mix(2.4, (0, cut("chaine", 0.6, 1.2, 0.5), 0.45), (0.45, take("tole_moyenne_1", 0.8), 0.5), (0.7, take("charniere_3", 0.85), 0.35), (1.6, take("tole_moyenne_2", 0.75), 0.6)), "dehors", 0.3)


# --- Histoire ---

@sound(-18)
def objectif(rng):
    """Objectif franchi : le grand levier s'enclenche, la cloche de l'usine sonne deux fois."""
    return room(mix(3.8, (0, take("levier_2", 0.6), 0.8), (0.01, take("porte_lourde", 0.9), 0.6), (0.35, cut("grande_cloche", 1.4, 2.0, 0, 1.1), 0.6), (0.85, cut("grande_cloche", 2.6, 2.0, 0, 2.0), 0.7)), "halle", 0.3)


@sound(-18)
def amelioration(rng):
    """Le noyau grandit : le verrou s'ouvre, les moteurs montent en régime, une masse d'acier se met en place."""
    motor = _wind(take("ascenseur_marche", 1.0, 0.3, 5.8), 2.4, 0.3, 1.5)
    return room(mix(4.0, (0, take("verrou_3", 0.7), 0.5), (0.45, motor, 0.7), (0.45, _wind(take("ventilateur"), 2.4, 0.3, 1.4), 0.4), (2.6, take("porte_lourde", 0.7), 1.0), (2.6, take("clang_2", 0.6), 0.35), (2.75, take("jet_vapeur", 0.8), 0.22)), "halle", 0.3)


@sound(-19)
def defi(rng):
    """Défi réussi : la pointeuse claque et sa cloche tinte trois fois."""
    return room(mix(2.4, (0, take("machine_ecrire_1", 0.7, 0, 0.3), 0.6), (0, take("levier_1", 0.8), 0.5), *[(0.35 + 0.19 * k, take("cloche_atelier", 1.25), 0.4 + 0.05 * k) for k in range(3)]), "atelier", 0.2)


@sound(-20)
def journal(rng):
    """Un vieux registre qu'on ouvre : la couverture craque, on tourne deux pages."""
    return room(mix(2.3, (0, take("bois_craque", 1.3, 0, 0.5), 0.12), (0.08, take("livre_ouvert", 0.75), 0.55), (0.35, take("page_3", 0.95), 0.8), (1.15, take("page_1", 0.95), 0.75), (1.65, take("papier_2", 1.0), 0.18)), "atelier", 0.1)


@sound(-20)
def journal_atteint(rng):
    """Un journal à portée : on tire un tiroir de métal, du papier dedans."""
    return room(mix(1.7, (0, take("loquet", 0.75), 0.5), (0.1, shaped(take("ferraille", 1.2, 0, 0.6), [[0, 0], [0.2, 1], [0.48, 0]]), 0.25), (0.52, take("tole_legere_2", 0.8), 0.5), (0.75, take("papier_3", 1.0), 0.55)), "atelier", 0.2)


@sound(-20)
def choix(rng):
    """Une question attend : tout s'arrête sur un coup de cloche grave, l'horloge de pointage continue."""
    ticks = [(0.9 + 0.75 * k, take("declic", 0.7, 0.07, 0.2), 0.35 - 0.06 * k) for k in range(4)]
    return room(mix(4.4, (0, cut("grande_cloche", 3.8, 1.0, 0, 3.0), 0.7), *ticks), "nef", 0.3)


@sound(-20)
def commande_proposee(rng):
    """Un bon de commande tombe : le téléscripteur frappe, puis sa clochette."""
    return room(mix(2.0, (0, take("machine_ecrire_1", 0.95), 0.55), (0.6, take("machine_ecrire_2", 0.95), 0.55), (1.15, take("sonnette_comptoir", 1.15), 0.32)), "atelier", 0.2)


@sound(-18)
def commande_tenue(rng):
    """Commande honorée : la vieille caisse sonne, le tiroir s'ouvre sur les pièces, le tampon tombe."""
    return room(mix(2.4, (0, take("caisse", 0.95), 0.9), (0.5, take("pieces", 0.95), 0.4), (1.3, _stamp(0.9), 0.6)), "atelier", 0.15)


@sound(-20)
def commande_manquee(rng):
    """Le bon est froissé, le tiroir se referme, vide."""
    return room(mix(1.7, (0, take("papier_1", 0.9), 0.6), (0.3, take("papier_3", 0.9), 0.5), (0.85, take("tole_moyenne_2", 0.8), 0.7), (0.87, take("loquet", 0.7), 0.5)), "atelier", 0.2)


@sound(-15)
def mefiance_monte(rng):
    """Un palier de méfiance : un choc d'acier énorme, le tonnerre dedans, le tocsin, et le sol qui gronde encore."""
    return room(mix(5.0, (0, take("porte_lourde", 0.5), 1.0), (0, take("tole_frappee", 0.45), 0.7), (0.02, take("tonnerre", 0.8), 0.75), (0, cut("grande_cloche", 3.6, 0.8, 0, 2.6), 0.75), (0.05, _quake(0.5), 0.6)), "nef", 0.3)


@sound(-21)
def mefiance_baisse(rng):
    """La tension retombe : une soupape relâche sa pression, le loquet se referme."""
    return room(mix(2.4, (0, take("levier_1", 0.7), 0.4), (0.08, shaped(take("metal_trempe", 1.0), [[0, 0], [0.15, 1], [1.5, 0]]), 0.5), (1.6, take("porte_ferme", 0.9), 0.55)), "halle", 0.25)


# --- Interface : les boutons d'un vieux pupitre, discrets ---

@sound(-33, variants=3)
def ui_survol(rng):
    """Le doigt effleure une touche."""
    return pick(rng, "machine_ecrire_1", speed=0.9, start=(0.0, 0.17, 0.42)[rng.integers(3)])[:count(0.06)] * fall(0.06, 0.09)[:count(0.06)]


@sound(-26, variants=2)
def ui_clic(rng):
    """Interrupteur de pupitre."""
    return mix(0.2, (0, pick(rng, "interrupteur", speed=1.15), 0.7), (0.0, pick(rng, "levier_1", speed=1.2), 0.45))


@sound(-26)
def ui_ouvre(rng):
    """Un volet de tôle s'ouvre."""
    return mix(0.6, (0, take("loquet", 0.95), 0.5), (0.05, take("tole_legere_1", 1.1), 0.5), (0.02, take("porte_ouvre", 1.3, 0.0, 0.5), 0.4))


@sound(-26)
def ui_ferme(rng):
    """Le même volet se referme."""
    return mix(0.5, (0, take("porte_ferme", 1.3), 0.6), (0.08, take("loquet", 0.85), 0.5))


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
