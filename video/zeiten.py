"""Bildzahlen, Standzeiten und Ruhephasen; gemeinsam für film.py, schnitt.py und ton.py.

Eine Ruhephase (von, bis, Sekunden) dehnt die Zeit zwischen zwei Bildern einer Szene, damit
Dialoge lesbar sind. Sie bremst weich ab und läuft weich wieder an. Alle übrigen Bilder der
Szene bleiben, wie sie sind; nur die Ruhebilder rendert film.py --ruhe zusätzlich.
"""
import math

LAENGE = {1: (300, .8), 3: (312, 1.1), 4: (232, 1.2), 5: (254, 1.2), 6: (186, 1.2), 7: (186, 1.2), 8: (130, 1.5)}
RUHE = {3: [(84, 91, 2.2), (214, 221, 2.2)],     # „Kopieren“, „Verschieben“
        6: [(34, 43, 2.0), (134, 145, 1.0)],     # Muster lesen, Ergebnis lesen
        7: [(32, 40, 2.2), (63, 73, 4.0)]}       # Vergleich lesen, „Ordner synchronisieren?“

VORSPANN = 2.4                                   # Titelfrage vor Szene 1, nur im Schnitt
EINSTIEG = (62, 65, 69, 68, 62, 65, 69, 68, 62, 65, 70, 69, 62, 65, 71, 70)    # schräge Tonfolge, alle .56 s


def ruhebilder(phase):
    """Szenenzeiten (Kommazahlen) der Phase, einschließlich der vorhandenen Randbilder."""
    von, bis, dauer = phase
    n, weite = bis - von + round(dauer * 30), bis - von
    rampe = .8 * weite
    m = (weite - rampe) / (n - rampe)            # Resttempo in der Mitte
    tempo = [m + (1 - m) * (.5 + .5 * math.cos(math.pi * min(min(i + .5, n - i - .5) / rampe, 1))) for i in range(n)]
    summe, zeiten = sum(tempo), [float(von)]
    for t in tempo:
        zeiten.append(zeiten[-1] + t * weite / summe)
    return zeiten


def filmbild(szene, bild):
    """Bildnummer der Szene nach dem Einfügen der Ruhephasen."""
    plus = 0
    for von, bis, dauer in RUHE.get(szene, []):
        plus += round(dauer * 30) * min(max((bild - von) / (bis - von), 0), 1)
    return bild + plus


def dauer(szene):
    return filmbild(szene, LAENGE[szene][0]) / 30 + LAENGE[szene][1]
