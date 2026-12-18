"""Stücke für echte Instrumente: cool, bebop, trio, zupf. ton.py ruft stueck() auf.

Ein Takt hat acht Achtel. Melodien stehen als (Achtel, MIDI-Ton, Länge in Achteln).
Akkorde: (Basston, Griff). Der Griff kommt ohne Grundton aus, den spielt der Bass.
"""
import numpy as np

from instrumente import R, schlagwerk, spiele
from zeiten import EINSTIEG

zufall = np.random.default_rng(11)

# --- Cool-Jazz: 32 Takte AABA in D ------------------------------------------------
Em9, A13, Dmaj, Hm7 = (40, (55, 59, 62, 66)), (33, (55, 59, 61, 66)), (38, (54, 57, 61, 64)), (35, (54, 57, 59, 62))
Gmaj, C9, Fism7, H7, E9 = (43, (54, 57, 59, 62)), (36, (55, 58, 62, 64)), (42, (52, 57, 59, 64)), (35, (51, 57, 61, 66)), (40, (56, 59, 62, 66))
TEIL_A = [Em9, A13, Dmaj, Hm7, Em9, A13, Dmaj, A13]
TEIL_B = [Gmaj, C9, Fism7, H7, Em9, E9, Em9, A13]
TEIL_C = [Em9, A13, Fism7, H7, Em9, A13, Em9, A13]
LIED_A = [[(1, 71, 1), (2, 74, 1), (3, 71, 1.5), (5, 67, 3)], [(1, 69, 1), (2, 73, 1), (3, 69, 1.5), (5, 66, 3)], [(1, 66, 1), (2, 69, 1), (3, 73, 1), (4, 76, 4)], [(3, 74, 1), (4, 73, 1), (5, 71, 1), (6, 69, 2)],
          [(0, 67, 2), (3, 71, 1), (4, 74, 1), (5, 71, 1.5), (7, 66, 2)], [(2, 64, 1), (3, 67, 1), (4, 71, 1), (5, 73, 1), (7, 69, 5)], [(5, 66, 1), (6, 64, 2)], [(0, 62, 3)]]
LIED_B = [[(0, 74, 3), (3, 73, 1), (4, 71, 2), (6, 69, 2)], [(0, 70, 3), (3, 69, 1), (4, 67, 2), (6, 64, 2)], [(0, 73, 3), (3, 71, 1), (4, 69, 2), (6, 66, 2)], [(0, 69, 2), (2, 66, 2), (4, 63, 3)],
          [(1, 64, 1), (2, 67, 1), (3, 71, 1), (4, 74, 4)], [(1, 66, 1), (2, 68, 1), (3, 71, 1), (4, 74, 3)], [(1, 67, 1), (2, 71, 1), (3, 74, 1), (4, 78, 4)], [(0, 76, 2), (2, 73, 2), (4, 71, 1), (5, 69, 2)]]
LIED_C = LIED_A[:2] + [[(1, 69, 1), (2, 73, 1), (3, 76, 1), (4, 73, 3)], [(2, 69, 1), (3, 73, 1), (4, 71, 3)]] + LIED_A[4:6] + [[(1, 71, 1), (2, 74, 1), (3, 78, 1), (4, 79, 3)], [(1, 76, 1), (2, 73, 1), (3, 71, 2), (5, 69, 2)]]

# --- Bebop: vier Blues-Durchgänge in D ----------------------------------------------
D9, G13, Am7, GisV, H7b, Em7, A7 = (38, (54, 60, 64)), (31, (53, 59, 64)), (33, (55, 60, 64)), (32, (53, 59, 62)), (35, (51, 57, 60)), (40, (55, 59, 62)), (33, (55, 61, 66))
BLUES = [D9, G13, D9, Am7, G13, GisV, D9, H7b, Em7, A7, D9, A7]
THEMA = [[(1, 66, 1), (2, 69, 1), (3, 72, 1), (4, 74, 1), (5, 72, 1), (6, 69, 1), (7, 71, 2)], [(1, 74, 1), (2, 77, 1), (3, 74, 1), (4, 71, 2)], [(1, 66, 1), (2, 69, 1), (3, 72, 1), (4, 74, 1), (5, 72, 1), (6, 69, 1), (7, 66, 1)],
         [(0, 67, 1), (1, 69, 1), (2, 72, 1), (3, 76, 1), (4, 74, 1), (5, 72, 1), (6, 69, 1)], [(0, 71, 2), (3, 74, 1), (4, 77, 1), (5, 76, 1), (6, 74, 1), (7, 72, 1)], [(0, 71, 2), (3, 74, 1), (4, 77, 1), (5, 74, 1), (6, 71, 1), (7, 68, 1)],
         [(0, 69, 1), (1, 72, 1), (2, 74, 3)], [(1, 75, 1), (2, 72, 1), (3, 69, 1), (4, 66, 1), (5, 63, 1)], [(0, 64, 1), (1, 67, 1), (2, 71, 1), (3, 74, 1), (4, 78, 1), (5, 76, 1), (6, 74, 1), (7, 71, 1)],
         [(0, 73, 1), (1, 71, 1), (2, 69, 1), (3, 67, 1), (4, 66, 1), (5, 64, 1), (6, 61, 1)], [(0, 62, 2), (3, 66, 1), (4, 69, 3)], []]

# --- Trio und Zupforchester: reine Dreiklänge ------------------------------------------
D, H, G, A, E, FIS = (38, (62, 66, 69, 74)), (35, (62, 66, 71, 74)), (31, (62, 67, 71, 74)), (33, (61, 64, 69, 73)), (40, (64, 67, 71, 76)), (42, (61, 66, 70, 73))

FOLGEN = {"cool": TEIL_A + TEIL_A + TEIL_B + TEIL_C, "bebop": BLUES * 4,
          "trio": [H, G, D, A] * 6 + [G, A], "zupf": [H, H, E, FIS] * 6 + [G, G, A, A]}
JAZZ = ("cool", "bebop")


def linie(folge, von, bis):
    """Bebop-Solo: auf den Schlägen Akkordtöne, dazwischen Durchgänge; Atempausen nach zwei Takten."""
    takte, ton, richtung = [], 71, 1
    for k in range(von, bis):
        grund, griff = folge[k]
        ziele = sorted({t % 12 for t in (*griff, grund)})
        toene = [t for t in range(62, 82) if t % 12 in ziele]
        takt = []
        for schlag in range(4):
            pause = (k - von) % 4 == 3 and schlag >= 2 or (k - von) % 4 == 0 and schlag == 0 or zufall.random() < .06
            if ton >= 77:
                richtung = -1
            elif ton <= 65:
                richtung = 1
            elif zufall.random() < .22:
                richtung = -richtung
            kommend = [t for t in toene if 0 < (t - ton) * richtung <= 5] or [min(toene, key=lambda t: abs(t - ton - 3 * richtung))]
            ton = kommend[0] if richtung > 0 else kommend[-1]
            if zufall.random() < .35 and len(kommend) > 1:
                ton = kommend[1] if richtung > 0 else kommend[-2]
            if not pause:
                takt.append((2 * schlag, ton, 1))
                takt.append((2 * schlag + 1, ton + richtung * (2 if (ton + 2 * richtung) % 12 in (2, 4, 6, 7, 9, 11, 0) else 1), 1))
        takte.append(takt)
    return takte


# Nach Messung abgestimmt: Melodie vor Bass, Schlagwerk deutlich hörbar
PEGEL = {"bass": .62, "gitarre": 1.35, "geige": 1.5, "bratsche": 1.15, "snap": 1.9, "Snare2": 2., "susCymb1": 1.8, "handclap": 1.8, "chestthump": 1.6, "bellyside": 1.9}


def stueck(art, lege_roh, los, schluss, dauer_film):
    """Spielt Einstieg, Stück und Schlussakkord. lege_roh(wann, ton, laut, seite)."""
    def lege(wann, ton, laut, seite, name=""):
        lege_roh(wann, ton, laut * next((v for k, v in PEGEL.items() if name.split("/")[-1].startswith(k)), 1), seite)

    folge = FOLGEN[art]
    takt = (schluss - los) / len(folge)
    achtel = takt / 8
    swing = {"cool": .30, "bebop": .22, "trio": .16}.get(art, 0)      # Verspätung der zweiten Achtel

    def bei(k, n):
        ganz = int(n)
        return los + k * takt + (n + (swing if ganz % 2 else 0)) * achtel + zufall.normal() * .004

    def note(instrument, k, n, midi, laenge, laut, seite=0.):
        lege(bei(k, n), spiele(instrument, midi, laenge * achtel), laut * (1 + zufall.normal() * .07), seite, instrument)

    def schlag(muster, k, n, laut, seite=0., dauer=.5):
        lege(bei(k, n), schlagwerk(muster, dauer), laut * (1 + zufall.normal() * .1), seite, muster)

    def griff(instrument, k, n, toene, laenge, laut, seite, abstand=.006):
        w = bei(k, n)
        for j, m in enumerate(toene):
            lege(w + j * abstand, spiele(instrument, m, laenge * achtel), laut, seite, instrument)

    # Einstieg: die schräge Tonfolge, hier auf Klavier bzw. Gitarre
    vorn = {"trio": "gitarre", "zupf": "bratsche"}.get(art, "klavier")
    for i, m in enumerate(EINSTIEG):
        lege(.3 + i * .56, spiele(vorn, m, .7), .2, (-1) ** i * .25, vorn)
        if i % 4 == 0:
            lege(.3 + i * .56, spiele("bass", 38, 1.6), .26, 0, "bass")
        if i % 2:
            lege(.3 + i * .56, schlagwerk("koerper/Samples/body/snap_r_*.wav"), .07, .3, "koerper/Samples/body/snap_r_*.wav")

    if art in JAZZ:
        gehen(art, folge, note)
        for k in range(len(folge)):
            ruhig = k < (8 if art == "cool" else 4)
            for n in (2, 6):                                       # 2 und 4: Fingerschnippen, später Besen auf der Snare
                schlag("koerper/Samples/body/snap_[lr]_*.wav", k, n, .15 if ruhig else .1, .25)
                if not ruhig:
                    schlag("vsco/Percussion/Snare2-taps_v2_*.wav", k, n, .08, -.1)
            if not ruhig:
                for n in (0, 2, 3, 4, 6, 7):
                    schlag("vsco/Percussion/susCymb1-hitstick_mp*.wav", k, n, {2: .1, 6: .1}.get(n, .065), .35, .5)
                muster = ((0, 3), (3, 7), (1, 4), (3,), (2, 5), (0, 5))[int(zufall.integers(6))]
                for n in muster:                                  # kurze Einwürfe, kein Teppich
                    griff("klavier", k, n, folge[k][1], .9 if n % 2 else 1.6, .085, -.35)
        if art == "cool":
            for k, t in enumerate(LIED_A + LIED_A + LIED_B + LIED_C):
                for n, m, l in t:
                    note("gitarre", k, n, m, l, .26, .12)
                    if 16 <= k < 24 and l >= 3:                  # Mittelteil: Klavier legt eine Oktave dazu
                        note("klavier", k, n, m + 12, l, .07, -.3)
        else:
            for k, t in enumerate(THEMA + linie(folge, 12, 24) + linie(folge, 24, 36) + THEMA):
                for n, m, l in t:
                    note("klavier" if 12 <= k < 24 else "gitarre", k, n, m, l, .2 if 12 <= k < 24 else .24, .12)
    elif art == "trio":
        for k, (grund, toene) in enumerate(folge):
            for n, h, l in ((0, 0, 2.5), (3, 0, 1), (4, 7 if k % 2 else 12, 1.5), (5.5, 12, .8), (7, 0, 1)):
                if k >= 2 or n == 0:
                    note("bass", k, n, grund + h - (12 if grund + h > 48 else 0), l, .42)
            for n, l in ((2, .8), (3, .6), (6, .8)) if k % 2 == 0 else ((2, .8), (5, .7), (6, .8)):
                griff("gitarre", k, n, toene[:3], l, .1, -.3, .011)
            if k >= 2:
                schlag("koerper/Samples/body/chestthump_l_vl2_*.wav", k, 0, .3)
                schlag("koerper/Samples/body/chestthump_l_vl1_*.wav", k, 5, .22)
                schlag("koerper/Samples/body/snap_[lr]_*.wav", k, 2, .16, .3)
                schlag("koerper/Samples/body/snap_[lr]_*.wav", k, 6, .16, .3)
            if k >= 8:
                schlag("koerper/Samples/body/handclap_vl1_*.wav", k, 6, .12, -.2)
                for n in range(1, 8, 2):
                    schlag("koerper/Samples/body/bellyside_[lr]_vl1_*.wav", k, n, .06, .4)
            if k >= 4 and k % 4 in (2, 3):
                for n, st in ((1, 2), (2, 3), (3, 2), (4, 1), (6, 0)) if k % 4 == 2 else ((1, 1), (3, 2), (5, 3)):
                    note("gitarre", k, n, toene[st] + (12 if toene[st] < 66 else 0), 1.6, .2, .3)
    else:
        for k, (grund, toene) in enumerate(folge):
            for v, stufe in enumerate((0, 7, 12, 7)):
                if k >= 2 or v == 0:
                    note("bass", k, 2 * v, grund + stufe - (12 if grund + stufe > 50 else 0), 1.6, .34)
                    if k >= 12:
                        note("cello", k, 2 * v, grund + 12 + stufe - (12 if stufe == 12 else 0), 1.2, .12, .3)
            for n, st in ((0, 0), (1.5, 1), (3, 2), (4, 3), (5.5, 2), (7, 1)):
                if k >= 1:
                    note("bratsche", k, n, toene[st], 1.1, .16, -.3)
            if k >= 4:
                for n in (2, 6):
                    schlag("koerper/Samples/body/snap_[lr]_*.wav", k, n, .13, .25)
            if k >= 8:
                for n in (1, 2.5, 3.5, 5, 6.5):
                    schlag("vsco/Percussion/LogDrumHi_MedM_v1_*.wav", k, n, .05, .5)
                for n, st in ((0, 3), (3, 2), (6, 3)) if k % 2 else ((1, 0), (1.5, 1), (2, 2), (5, 1)):
                    note("geige", k, n, toene[st] + 12 if toene[st] < 73 else toene[st], 1.1, .19, .35)

    # Schluss auf dem Icon: im Jazz ein weicher Sechs-Neun-Akkord, sonst reines D-Dur
    ende = dauer_film - schluss
    lege(schluss, spiele("bass", 38, ende, .8), .45, 0, "bass")
    for j, m in enumerate((54, 57, 59, 64, 69) if art in JAZZ else (50, 57, 62, 66, 69, 74)):
        lege(schluss + j * .035, spiele(vorn if vorn != "bratsche" else "klavier", m, ende, .8), .16, (j - 2.5) * .12, vorn if vorn != "bratsche" else "klavier")
    if art in JAZZ:
        lege(schluss + .22, spiele("gitarre", 74, ende, .8), .18, .2, "gitarre")
        lege(schluss, schlagwerk("vsco/Percussion/susCymb1-hit_mp_*.wav", 4), .12, .3, "vsco/Percussion/susCymb1-hit_mp_*.wav")
    return folge


def gehen(art, folge, note):
    """Gehender Bass: Grundton, Akkordtöne, zum Schluss ein Halbton- oder Ganztonschritt ins Ziel."""
    for k, (grund, griff) in enumerate(folge):
        ziel = folge[k + 1][0] if k + 1 < len(folge) else 38
        nah = [t for t in range(28, 51) if t % 12 in {x % 12 for x in griff} | {(grund + 7) % 12 if (grund + 7) % 12 in {x % 12 for x in griff} else grund % 12}]
        hinauf = ziel >= grund if abs(ziel - grund) > 1 else k % 2 == 0
        zwei = min((t for t in nah if (t > grund) == hinauf and t != grund), key=lambda t: abs(t - grund - (4 if hinauf else -4)), default=grund + 12)
        drei = min((t for t in nah if t != zwei and t != grund), key=lambda t: abs(t - (zwei + (3 if hinauf else -3))) + (3 if t == ziel else 0))
        vier = ziel + (1 if drei > ziel else -1)
        if art == "cool" and k < 8:                               # erster Durchgang nur in Halben
            note("bass", k, 0, grund, 3.6, .46)
            note("bass", k, 4, zwei, 3.4, .4)
            continue
        for n, m in enumerate((grund, zwei, drei, vier)):
            note("bass", k, 2 * n, m, 1.85, .44 if n % 2 == 0 else .4)
