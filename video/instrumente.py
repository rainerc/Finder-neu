"""Spielt aufgenommene Instrumente (alle CC0) aus build/video/klaenge.

Die Dateinamen nennen den Ton; die wirkliche Tonhöhe wird gemessen und beim Abspielen
ausgeglichen, damit alle Instrumente sauber zusammen stimmen.
Quellen: github.com/sfzinstruments/{dsmolken.double-bass, karoryfer.emilyguitar, body_percussion},
github.com/sgossner/VSCO-2-CE.
"""
import functools
import pathlib
import re
import subprocess

import numpy as np

R = 48000
KLAENGE = pathlib.Path(__file__).resolve().parent.parent / "build/video/klaenge"
STUFEN = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}
# Name: (Ordner, Muster der Dateien, Muster des Tons im Namen)
SAETZE = {
    "bass": ("bass/pizz", r"pizz_\w+_m\w\.wav", r"pizz_([a-g]b?)(\d)"),
    "gitarre": ("gitarre/notes", r"\w+_mf_rr\d\.wav", r"^([a-g]b?)(\d)"),
    "gitarre_leise": ("gitarre/notes", r"\w+_mp_rr\d\.wav", r"^([a-g]b?)(\d)"),
    "cello": ("vsco/Strings/Cello Section/pizzT", r".*_v2_.*\.wav", r"_([A-G]#?)(\d)"),
    "bratsche": ("vsco/Strings/Viola Section/pizz", r".*_v2_.*\.wav", r"_([A-G]#?)(\d)"),
    "geige": ("vsco/Strings/Violin Section/Pizz", r".*_v2_.*\.wav", r"_([A-G]#?)(\d)"),
    "glocke": ("vsco/Percussion/Glock", r".*\.wav", r"_([A-G]#?)(\d)"),
    "klavier": ("vsco/Keys/Upright Nr1", r".*_mf_.*\.wav", r"_([A-G]#?)(\d)"),
}


@functools.lru_cache(None)
def lade(datei):
    """Aufnahme in Stereo, vorn auf den Anschlag geschnitten, Spitze 1."""
    roh = subprocess.run(["ffmpeg", "-v", "error", "-i", str(datei), "-f", "f32le", "-ac", "2", "-ar", str(R), "-"], capture_output=True, check=True).stdout
    ton = np.frombuffer(roh, "<f4").reshape(-1, 2).astype(float)
    ton = ton - ton.mean(0)
    laut = np.abs(ton).max(1)
    an = max(int(np.argmax(laut > .06 * laut.max())) - int(.002 * R), 0)
    return ton[an:] / laut.max()


def grundton(ton, erwartet):
    """Gemessene Tonhöhe (MIDI, mit Komma) in der Nähe von erwartet + ganze Oktaven; dazu die Güte."""
    s = ton[int(.06 * R):int(.56 * R)].mean(1)
    s = s * np.hanning(len(s))
    n = 2 ** int(np.ceil(np.log2(2 * len(s))))
    ac = np.fft.irfft(np.abs(np.fft.rfft(s, n)) ** 2)[:len(s)]
    ac /= ac[0]
    funde = []
    for okt in (-12, 0, 12, 24):
        f = 440 * 2 ** ((erwartet + okt - 69) / 12)
        a, b = int(R / f * 2 ** (-.8 / 12)), int(R / f * 2 ** (.8 / 12)) + 2
        if a < 8 or b >= len(ac) - 1:
            continue
        i = a + int(np.argmax(ac[a:b]))
        u, v, w = ac[i - 1:i + 2]
        if v <= 0:
            continue
        i += float(np.clip(.5 * (u - w) / (u - 2 * v + w), -.5, .5)) if u - 2 * v + w else 0
        funde.append((69 + 12 * np.log2(R / i / 440), v, okt))
    beste = max(g for _, g, _ in funde)
    return max((x for x in funde if x[1] > .88 * beste), key=lambda x: x[2])


@functools.lru_cache(None)
def satz(name):
    """Liste (gemessener Ton, Datei), Ausreißer verworfen."""
    ordner, muster, ton = SAETZE[name]
    roh = []
    for d in sorted((KLAENGE / ordner).iterdir()):
        if re.fullmatch(muster, d.name):
            t = re.search(ton, d.name)
            n = t[1].lower()
            midi = 12 * (int(t[2]) + 1) + STUFEN[n[0]] + (n[1:] == "#") - (n[1:] == "b")
            roh.append((midi, d, *grundton(lade(d), midi)))
    oktave = int(np.median([x[4] for x in roh]))     # manche Bibliotheken zählen Oktaven anders
    ergebnis = []
    for midi, d, gemessen, guete, okt in roh:
        stimmt = okt == oktave and abs(gemessen - midi - okt) < .6
        ergebnis.append((gemessen if stimmt else float(midi + oktave), d, stimmt))
    gut = [abs(x[0] - round(x[0])) for x in ergebnis if x[2]]
    print(f"{name}: {len(roh)} Töne {min(x[0] for x in ergebnis):.0f}–{max(x[0] for x in ergebnis):.0f}, Oktave {oktave:+d}, gemessen {len(gut)}, größte Verstimmung {max(gut, default=0) * 100:.0f} Cent")
    return ergebnis


zaehler = {}


def spiele(name, midi, dauer, ausklang=.07):
    """Ton eines Instruments, stimmt genau auf midi; wechselt zwischen den Aufnahmen."""
    alle = satz(name)
    naechster = min(abs(t - midi) for t, *_ in alle)
    wahl = [x for x in alle if abs(x[0] - midi) < naechster + .7]
    k = zaehler[name] = zaehler.get(name, -1) + 1
    ton, datei, _ = wahl[k % len(wahl)]
    q = lade(datei)
    n = min(int((dauer + ausklang) * R), int((len(q) - 2) / 2 ** ((midi - ton) / 12)))
    ort = np.arange(n) * 2 ** ((midi - ton) / 12)
    i = ort.astype(int)
    b = (ort - i)[:, None]
    aus = np.clip((n - np.arange(n)) / (ausklang * R), 0, 1)[:, None]
    return (q[i] * (1 - b) + q[i + 1] * b) * aus ** 1.5


def schlagwerk(muster, dauer=.6):
    """Eine von mehreren Aufnahmen eines Schlags, reihum."""
    dateien = sorted(KLAENGE.glob(muster))
    if not dateien:
        raise FileNotFoundError(muster)
    k = zaehler[muster] = zaehler.get(muster, -1) + 1
    q = lade(dateien[k % len(dateien)])[:int(dauer * R)]
    return q * np.clip((len(q) - np.arange(len(q))) / (.05 * R), 0, 1)[:, None]
