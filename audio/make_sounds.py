#!/usr/bin/env python3
"""Render Quattroids' sound bank to WAV.

Every sound in the game is synthesised by the generators below rather than
sampled from anything. QtMultimedia plays files and cannot synthesise, so the
synthesis happens here, once, and the plugin ships the results.

    ./make_sounds.py            # writes *.wav next to this script

Re-run after changing a generator. The WAVs are tracked in git so a fresh
clone plays sound without Python.
"""

import math
import os
import random
import struct
import sys
import wave

SAMPLE_RATE = 44100


def render(path, duration, generator):
    """Sample `generator(t, p)` over `duration` into a 16-bit mono WAV.

    `t` is seconds elapsed and `p` is progress 0..1, so a generator can shape
    both a waveform and its envelope from the same two numbers.
    """
    count = int(SAMPLE_RATE * duration)
    frames = bytearray()
    for i in range(count):
        value = generator(i / SAMPLE_RATE, i / count)
        value = max(-1.0, min(1.0, value))
        frames += struct.pack("<h", int(value * 32767))

    with wave.open(path, "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(SAMPLE_RATE)
        out.writeframes(bytes(frames))
    return count


def noise():
    return random.random() * 2 - 1


# ---------------------------------------------------------------- generators

def beat1(t, p):
    return math.sin(2 * math.pi * 80 * t) * (1 - p) ** 4 * 0.5


def beat2(t, p):
    return math.sin(2 * math.pi * 100 * t) * (1 - p) ** 4 * 0.5


def thrust(t, p):
    # Loops, so it must not fade -- steady rumble plus hiss, cross-faded at the
    # seam by the loop-safe envelope below.
    low = math.sin(2 * math.pi * 40 * t) * 0.2
    return (noise() * 0.3 + low) * 0.4


def fire(t, p):
    return math.sin(2 * math.pi * (1500 - p * 1100) * t) * (1 - p) ** 2 * 0.35


def explode_large(t, p):
    env = (1 - p) ** 1.5
    sine = math.sin(2 * math.pi * (50 + 30 * (1 - p)) * t) * 0.5
    return (sine + noise() * 0.5) * env * 0.5


def explode_medium(t, p):
    env = (1 - p) ** 2
    sine = math.sin(2 * math.pi * (80 + 40 * (1 - p)) * t) * 0.4
    return (sine + noise() * 0.4) * env * 0.45


def explode_small(t, p):
    env = (1 - p) ** 3
    sine = math.sin(2 * math.pi * 150 * t) * 0.3
    return (sine + noise() * 0.5) * env * 0.4


def saucer_large(t, p):
    freq = 200 + math.sin(2 * math.pi * 5 * t) * 50
    return math.sin(2 * math.pi * freq * t) * 0.25


def saucer_small(t, p):
    freq = 350 + math.sin(2 * math.pi * 8 * t) * 80
    return math.sin(2 * math.pi * freq * t) * 0.25


def extra_life(t, p):
    freq = 400 if p < 0.33 else (600 if p < 0.66 else 800)
    env = 0.7
    if p < 0.05:
        env = p / 0.05 * 0.7
    if p > 0.9:
        env = (1 - p) / 0.1 * 0.7
    return math.sin(2 * math.pi * freq * t) * env * 0.35


def ship_explode(t, p):
    freq = 500 * (1 - p * 0.7)
    env = (1 - p) ** 0.8
    sine = math.sin(2 * math.pi * freq * t) * 0.4
    pulse = 0.7 + math.sin(2 * math.pi * 4 * t) * 0.3
    return (sine + noise() * 0.3 * p) * env * pulse * 0.5


def looped(generator, fade=0.01):
    """Wrap a generator so its ends meet.

    The three looping sounds (thrust, both saucers) are restarted end-to-end
    by SoundEffect, so a discontinuity at the seam is audible as a tick on
    every repeat. A short cross-fade of the head over the tail removes it.
    """
    def wrapped(t, p):
        value = generator(t, p)
        if p > 1 - fade:
            edge = (1 - p) / fade
            value *= edge
        elif p < fade:
            value *= p / fade
        return value
    return wrapped


# The bank. Duration in seconds, then the generator.
BANK = {
    "beat1":          (0.08, beat1),
    "beat2":          (0.08, beat2),
    "thrust":         (0.30, looped(thrust)),
    "fire":           (0.05, fire),
    "explode_large":  (0.50, explode_large),
    "explode_medium": (0.30, explode_medium),
    "explode_small":  (0.15, explode_small),
    "saucer_large":   (0.40, looped(saucer_large)),
    "saucer_small":   (0.40, looped(saucer_small)),
    "extra_life":     (0.30, extra_life),
    "ship_explode":   (1.00, ship_explode),
}


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    random.seed(20260818)  # reproducible noise: same input, same WAVs
    total = 0
    for name, (duration, generator) in sorted(BANK.items()):
        path = os.path.join(here, name + ".wav")
        samples = render(path, duration, generator)
        total += samples
        print("%-16s %5.2fs  %6d samples  %s" % (name, duration, samples, path))
    print("%d sounds, %.2fs of audio" % (len(BANK), total / SAMPLE_RATE))
    return 0


if __name__ == "__main__":
    sys.exit(main())
