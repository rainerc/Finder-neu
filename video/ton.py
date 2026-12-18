"""Musik und Geräusche für den Film, vollständig berechnet, daher ohne fremde Rechte.

Aufruf (numpy kommt aus Blender):
  blender -b --factory-startup -P video/ton.py [-- cool|bebop|trio|zupf]   → build/video/ton[-<muster>].wav
Die Zeiten folgen film.py (Bildnummern je Szene) und zeiten.py (Stand- und Ruhezeiten).
"""
import pathlib
import sys
import wave

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from zeiten import EINSTIEG, LAENGE, VORSPANN, dauer, filmbild
ART = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else ""
if ART:
    import akustik
    from instrumente import spiele

R = 48000
WURZEL = pathlib.Path(__file__).resolve().parent.parent
START, t = {}, VORSPANN
for n in LAENGE:
    START[n] = t
    t += dauer(n)
DAUER = t
zufall = np.random.default_rng(7)
musik, effekte = (np.zeros((int((DAUER + 4) * R), 2)) for _ in range(2))


def zeit(szene, bild):
    return START[szene] + filmbild(szene, bild) / 30


def lege(spur, wann, ton, laut=1., seite=0.):
    """Ton an die Stelle mischen; seite −1 links … 1 rechts."""
    i = int(wann * R)
    ton = ton[:max(len(spur) - i, 0)]
    w = (seite + 1) * np.pi / 4
    links, rechts = (ton[:, 0], ton[:, 1]) if ton.ndim == 2 else (ton, ton)
    spur[i:i + len(ton), 0] += links * laut * np.cos(w)
    spur[i:i + len(ton), 1] += rechts * laut * np.sin(w)


def achse(dauer):
    return np.arange(int(dauer * R)) / R


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def zupf(midi, dauer=1.6):
    """Marimba-ähnlich: Grundton und hoher, schnell verklingender Oberton."""
    x, f = achse(dauer), hz(midi)
    ton = np.sin(2 * np.pi * f * x) * np.exp(-x * 4.2) + .28 * np.sin(2 * np.pi * 4 * f * x) * np.exp(-x * 16) + .1 * np.sin(2 * np.pi * 2 * f * x) * np.exp(-x * 7)
    return ton * np.minimum(x / .003, 1) * np.minimum((dauer - x) / .05, 1)


def flaeche(midi, dauer):
    x, f = achse(dauer), hz(midi)
    ton = sum(np.sin(2 * np.pi * f * v * k * x + k) / k ** 2 for v in (.9996, 1.0004) for k in (1, 2, 3))
    return ton * np.minimum(x / .4, 1) * np.clip((dauer - x) / .4, 0, 1)


def bass(midi, dauer):
    x, f = achse(dauer), hz(midi)
    return (np.sin(2 * np.pi * f * x) + .25 * np.sin(4 * np.pi * f * x)) * np.minimum(x / .02, 1) * np.exp(-x * .9) * np.clip((dauer - x) / .2, 0, 1)


def rauschen(dauer, tief, hoch):
    n = int(dauer * R)
    s = np.fft.rfft(zufall.normal(size=n))
    f = np.fft.rfftfreq(n, 1 / R)
    s *= np.exp(-(np.log(np.maximum(f, 1) / np.sqrt(tief * hoch)) / np.log(hoch / tief) * 1.6) ** 2)
    ton = np.fft.irfft(s, n)
    return ton / np.abs(ton).max()


def gleiten(dauer=.8):
    x = achse(dauer)
    return rauschen(dauer, 350, 2200)[:len(x)] * np.sin(np.pi * x / dauer) ** 2.2


def klick():
    x = achse(.06)
    return rauschen(.06, 1800, 6000)[:len(x)] * np.exp(-x * 130) + .4 * np.sin(2 * np.pi * 900 * x) * np.exp(-x * 150)


def taste():
    x = achse(.22)
    return rauschen(.22, 900, 4000)[:len(x)] * np.exp(-x * 70) * .6 + np.sin(2 * np.pi * 73.4 * x) * np.exp(-x * 26)


def tupf(midi):
    if ART:
        return spiele("geige" if ART == "zupf" else "gitarre_leise", midi, .35) * 1.6
    return zupf(midi, .5) * np.exp(-achse(.5) * 5)



# --- Musik ---------------------------------------------------------------------
# Einstieg: absichtlich schräge Töne, die nicht zur Ruhe kommen (so gewünscht). Mit dem Einrasten der beiden Fenster hellt sich
# alles nach D-Dur auf, der Schlussakkord fällt auf das Icon. Nur reine Dreiklänge,
# auch die Landetöne der Geräusche kommen aus dem gerade klingenden Akkord (passend()).
los, schluss = zeit(1, 258), zeit(8, 42)
if not ART:
    for i, m in enumerate(EINSTIEG):
        lege(musik, .3 + i * .56, zupf(m, .9), .26, (-1) ** i * .35)
    lege(musik, 0, flaeche(50, 7.6 + VORSPANN), .05)
D_DUR, H_MOLL, G_DUR, A_DUR = (38, (62, 66, 69, 74)), (35, (62, 66, 71, 74)), (43, (62, 67, 71, 74)), (33, (61, 64, 69, 73))
FOLGE = akustik.FOLGEN[ART] if ART else [D_DUR, H_MOLL, G_DUR, A_DUR] * 5 + [G_DUR, A_DUR]
TAKTE = len(FOLGE)
takt = (schluss - los) / TAKTE


def passend(wann, stufe):
    """Ton des Akkords, der zu dieser Zeit klingt, eine Oktave höher."""
    toene = FOLGE[min(max(int((wann - los) / takt), 0), TAKTE - 1)][1] if wann < schluss else D_DUR[1]
    return toene[stufe % 3] + 12 * (1 + stufe // 3)




def heimelig():
    """Erste Fassung: Marimba und Flächen."""
    MUSTER = (0, 2, 1, 3, 2, 1, 3, 2)
    for k in range(TAKTE):
        grund, toene = FOLGE[k]
        wann = los + k * takt
        for j, m in enumerate(toene):
            lege(musik, wann, flaeche(m, takt + .35), .028, (j - 1.5) * .4)
        lege(musik, wann, bass(grund, takt * .95), .2)
        if k >= 2:
            lege(musik, wann + takt * .625, bass(grund + 12, takt * .35), .09)
        for j, m in enumerate(MUSTER):
            if k < 2 and j % 2:
                continue
            lege(musik, wann + j * takt / 8, zupf(toene[m] + (12 if k % 8 > 3 else 0)), .17 if j % 4 == 0 else .12, (-1) ** j * .3)
        if k >= 4:
            for j in range(8):
                x = achse(.05)
                lege(musik, wann + (j + .5) * takt / 8, rauschen(.05, 5000, 11000)[:len(x)] * np.exp(-x * 90), .022, .25)

if ART:
    akustik.stueck(ART, lambda wann, ton, laut, seite: lege(musik, wann, ton, laut, seite), los, schluss, DAUER)
else:
    heimelig()
    for j, m in enumerate((50, 57, 62, 66, 69, 74)):
        lege(musik, schluss + j * .05, zupf(m, 4), .2, (j - 2.5) * .2)
        lege(musik, schluss, flaeche(m, DAUER - schluss + 1), .035, (j - 2.5) * .2)

# --- Geräusche -------------------------------------------------------------------
for s, f, laut in ((1, 5, .5), (1, 46, .9), (1, 84, .7), (1, 102, .9), (1, 168, 1.), (1, 198, 1.), (3, 108, .8), (3, 116, .7), (3, 238, .8), (4, 54, .7), (4, 102, .6), (4, 150, .6),
                   (5, 42, .5), (5, 88, .5), (5, 134, .5), (5, 192, .8), (7, 92, .7), (7, 108, .6), (8, 8, 1.)):
    lege(effekte, zeit(s, f), gleiten(), .075 * laut)
for s, f in ((1, 22), (3, 92), (3, 222), (5, 181), (6, 147), (7, 41), (7, 74)):
    lege(effekte, zeit(s, f), klick(), .16)
for f in (56, 190):
    lege(effekte, zeit(3, f), taste(), .42)
for s, f, stufe in ([(3, 142 + 6 * i, i) for i in range(3)] + [(3, 270, 2)] + [(4, b, i) for i, b in enumerate((50, 98, 146))] + [(5, b + 27, i) for i, b in enumerate((40, 86, 132))]
                    + [(5, 223 + 7 * i, i) for i in range(3)] + [(6, 80 + 17 * i, i) for i in range(4)] + [(7, 124 + 9 * i, i) for i in range(4)]):
    lege(effekte, zeit(s, f), tupf(passend(zeit(s, f), stufe)), .13)
lege(effekte, los, taste(), .3)

# --- Mischung ------------------------------------------------------------------------
x = achse(1.8)
hall = np.stack([rauschen(1.8, 300, 5000)[:len(x)] * np.exp(-x * 3.4) for _ in range(2)], 1)
hall /= np.sqrt((hall ** 2).sum(0))
alles = musik + effekte
n = len(alles) + len(hall)
nass = np.fft.irfft(np.fft.rfft(musik + .6 * effekte, n, axis=0) * np.fft.rfft(hall, n, axis=0), n, axis=0)[:len(alles)]
alles = (alles + (.13 if ART else .22) * nass)[:int(DAUER * R)]
ende = np.arange(len(alles)) / R
alles *= np.clip((DAUER - ende) / 1.2, 0, 1)[:, None]
alles = np.tanh(alles / np.abs(alles).max() * 1.1) * .7
ziel = WURZEL / f"build/video/ton{'-' + ART if ART else ''}.wav"
with wave.open(str(ziel), "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(R)
    w.writeframes((alles * 32767).astype("<i2").tobytes())
print(f"TON: {DAUER:.2f} s → {ziel}")
