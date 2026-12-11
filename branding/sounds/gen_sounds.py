#!/usr/bin/env python3
"""Sons système VinX (ADR 0078), synthétisés ici : aucune source extérieure, sous la licence du dépôt.

Notes douces (sinus avec harmonique légère et enveloppe exponentielle), 48 kHz, mono, 16 bits.
Usage : gen_sounds.py [DOSSIER]  (défaut : ce dossier ; les WAV produits sont versionnés)
"""
import math
import os
import struct
import sys
import wave

RATE = 48000


def note(freq, start, dur, gain=0.3, decay=4.0):
    return (freq, start, dur, gain, decay)


def render(notes, total):
    n = int(total * RATE)
    buf = [0.0] * n
    for freq, start, dur, gain, decay in notes:
        s0 = int(start * RATE)
        for i in range(int(dur * RATE)):
            j = s0 + i
            if j >= n:
                break
            t = i / RATE
            attack = min(1.0, t / 0.008)
            env = attack * math.exp(-decay * t)
            v = math.sin(2 * math.pi * freq * t) + 0.18 * math.sin(4 * math.pi * freq * t)
            buf[j] += gain * env * v
    # Fin en douceur, puis normalisation à -3 dB environ.
    fade = int(0.03 * RATE)
    for i in range(fade):
        buf[n - 1 - i] *= i / fade
    peak = max(1e-9, max(abs(x) for x in buf))
    return [x / peak * 0.7 for x in buf]


def click(total=0.09):
    n = int(total * RATE)
    out = []
    seed = 1
    for i in range(n):
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
        noise = seed / 0x7FFFFFFF * 2 - 1
        t = i / RATE
        out.append((0.5 * noise * math.exp(-90 * t)) + 0.5 * math.sin(2 * math.pi * 2400 * t) * math.exp(-60 * t))
    peak = max(abs(x) for x in out)
    return [x / peak * 0.6 for x in out]


SOUNDS = {
    # Ouverture de session : accord majeur arpégé, montant (do, mi, sol, do).
    "login": lambda: render([note(523.25, 0.0, 1.2, 0.30, 2.6), note(659.25, 0.12, 1.1, 0.26, 2.8),
                             note(783.99, 0.24, 1.0, 0.24, 3.0), note(1046.5, 0.36, 0.9, 0.18, 3.4)], 1.3),
    # Notification : deux notes brèves (mi, la).
    "notification": lambda: render([note(1318.5, 0.0, 0.25, 0.3, 9.0), note(1760.0, 0.09, 0.28, 0.26, 9.0)], 0.38),
    # Capture d'écran : déclic léger.
    "screenshot": lambda: click(0.09),
    # Branchement (chargeur, appareil) : « tic » discret.
    "plug": lambda: render([note(1567.98, 0.0, 0.12, 0.3, 26.0)], 0.13),
}


def main(out):
    for name, make in SOUNDS.items():
        data = make()
        with wave.open(os.path.join(out, name + ".wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x)) * 32767)) for x in data))
    print(f"{len(SOUNDS)} sons générés dans {out}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__)))
