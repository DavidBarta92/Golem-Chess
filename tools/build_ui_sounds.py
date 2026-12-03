#!/usr/bin/env python3
"""Builds the synthesized UI sounds in Audio/SFX.

Each sound is played on a few simple instruments - a wooden bar (marimba), a
small glass bell, a desk bell, a mechanical tick, a dull wooden knock - in a
small room. The notes come from the music's scale: the stems sit on D, with
the Hijaz colour of its Eb, F# and Bb (D Eb F# G A Bb C).

Run from the project root:

    python tools/build_ui_sounds.py              # every sound, into Audio/SFX
    python tools/build_ui_sounds.py turn_start   # only the ones named
    python tools/build_ui_sounds.py --out DIR    # elsewhere, to listen first

A new or changed file needs Godot to import it (open the editor, or run it
with --headless --import).

Loudness: each sound is scaled so that its loudest 400 ms (K-weighted, as EBU
R128's momentary loudness) reaches TARGET_LUFS below. The game's own sounds
measured the same way: piece_placed about -26, button_click -29, the crown
points -32 (as played), win -37, codex_fold -42. To make one louder or
quieter, change its number and run this again; the code plays them at 0 dB.
"""

import argparse
import os

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "Audio", "SFX")
PEAK_CEILING_DB = -1.0

TARGET_LUFS = {
    "counter_tick_1": -40.0,
    "counter_tick_2": -40.0,
    "counter_tick_3": -40.0,
    "counter_pop": -34.0,
    "turn_start": -33.0,
    "turn_reminder": -35.0,
    "ui_deny": -33.0,
    "rank_up": -31.0,
    "rank_down": -34.0,
    "quest_complete": -31.0,
    "bourse_sale": -32.0,
    "puzzle_solved": -31.0,
    "puzzle_failed": -34.0,
}

NOTE_INDEX = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6,
              "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def note(name):
    """'D5' -> 587.33 Hz (A4 = 440)."""
    pitch, octave = name[:-1], int(name[-1])
    midi = 12 * (octave + 1) + NOTE_INDEX[pitch]
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


# --- Instruments (mono, float) ----------------------------------------------------

def partials(f0, parts, seconds, rng, attack=0.0015):
    """Damped sines: (ratio to f0, amplitude, decay time constant in s)."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for ratio, amp, decay in parts:
        f = f0 * ratio
        if f >= SR * 0.45:
            continue
        y += amp * np.exp(-t / decay) * np.sin(2 * np.pi * f * t + rng.uniform(0, 2 * np.pi))
    a = max(1, int(attack * SR))
    y[:a] *= np.linspace(0.0, 1.0, a) ** 2
    return y


def strike(seconds, low_hz, high_hz, rng):
    """The short noise of whatever hits the bar or the bell."""
    n = max(8, int(seconds * SR))
    x = rng.standard_normal(n) * np.exp(-np.arange(n) / (n / 4.0))
    sos = signal.butter(2, [low_hz, min(high_hz, SR * 0.45)], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def mix(*layers):
    n = max(len(layer) for layer in layers)
    out = np.zeros(n)
    for layer in layers:
        out[:len(layer)] += layer
    return out


def marimba(f, rng, hard=0.5, damp=1.0):
    """A wooden bar: the fundamental, its 4th and 10th partials (a tuned bar),
    and the mallet's knock. damp < 1 mutes it."""
    decay = float(np.clip(0.15 * (300.0 / f) ** 0.6, 0.04, 0.35)) * damp
    body = partials(f, [(1.0, 1.0, decay), (3.99, 0.28 * hard, decay * 0.3), (9.9, 0.10 * hard, decay * 0.1)],
                    decay * 8.0, rng)
    return mix(body, 0.15 * hard * strike(0.004, 400.0, 3500.0, rng))


def bell(f, rng, decay=0.4, bright=1.0, attack=0.002):
    """A small glass bell, with a slow beat from a second, slightly sharp
    fundamental. decay: the time constant (it is 60 dB down at 6.9 times it)."""
    parts = [(1.0, 1.0, decay), (1.0015, 0.25, decay), (2.0, 0.32 * bright, decay * 0.6),
             (3.01, 0.14 * bright, decay * 0.4), (4.16, 0.08 * bright, decay * 0.28), (5.43, 0.05 * bright, decay * 0.2)]
    body = partials(f, parts, decay * 8.0, rng, attack)
    return mix(body, 0.03 * bright * strike(0.002, 3000.0, 12000.0, rng))


def desk_bell(f, rng, decay=0.45):
    """A shop counter's bell: metallic, inharmonic, with a beat."""
    parts = [(1.0, 1.0, decay), (1.0021, 0.6, decay), (2.71, 0.45, decay * 0.5),
             (5.12, 0.22, decay * 0.22), (8.4, 0.08, decay * 0.1)]
    body = partials(f, parts, decay * 8.0, rng, 0.0008)
    return mix(body, 0.08 * strike(0.0015, 2000.0, 10000.0, rng))


def tick(rng, k=1.0):
    """One click of a mechanical counter: a small hard part snapping on (a few
    high modes and a little body), with a fainter second click as it settles."""
    def click():
        parts = [(2150.0 * k, 1.0, 0.009), (3420.0 * k, 0.7, 0.006), (5630.0 * k, 0.45, 0.004),
                 (8100.0 * k, 0.25, 0.0025), (420.0 * k, 0.35, 0.006)]
        body = partials(1.0, parts, 0.05, rng, 0.0002)
        return mix(body, 0.6 * strike(0.0008, 1500.0, 9000.0, rng))
    first = click()
    second = np.concatenate([np.zeros(int(0.007 * SR)), 0.25 * click()])
    y = mix(first, second)
    return signal.sosfilt(signal.butter(2, 250.0, btype="high", fs=SR, output="sos"), y)


def pop(rng):
    """A soft pop: a quick downward glide, with a little wood under it."""
    n = int(0.18 * SR)
    t = np.arange(n) / SR
    f = 330.0 + (900.0 - 330.0) * np.exp(-t / 0.012)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.035)
    a = int(0.001 * SR)
    y[:a] *= np.linspace(0.0, 1.0, a)
    return mix(y, 0.35 * marimba(note("D5"), rng, hard=0.3, damp=0.35))


def knock(f, rng):
    """A dull, muted knock on wood."""
    body = partials(f, [(1.0, 1.0, 0.035), (2.57, 0.45, 0.018), (4.08, 0.2, 0.01)], 0.3, rng, 0.001)
    return mix(body, 0.25 * strike(0.004, 150.0, 1800.0, rng))


# --- The room, and putting a sound together -----------------------------------------

def room(dry, rt60, wet, rng, predelay=0.012, tone_hz=4500.0):
    """A small room: decaying noise, darkened, with a few early reflections,
    different in each ear."""
    n = int(rt60 * 1.2 * SR)
    t = np.arange(n) / SR
    env = np.exp(-6.91 * t / rt60)
    lowpass = signal.butter(2, tone_hz, btype="low", fs=SR, output="sos")
    out_len = dry.shape[0] + n + int(predelay * SR)
    out = np.zeros((out_len, 2))
    out[:dry.shape[0]] += dry
    for channel in range(2):
        ir = signal.sosfilt(lowpass, rng.standard_normal(n) * env)
        for delay, gain in ((0.007, 0.5), (0.013, 0.35), (0.021, 0.25), (0.029, 0.18)):
            i = int((delay + 0.0017 * channel) * SR)
            ir[i] += gain * np.max(np.abs(ir))
        ir = np.concatenate([np.zeros(int(predelay * SR)), ir])
        ir /= np.sqrt(np.sum(ir ** 2))
        wet_signal = signal.fftconvolve(dry[:, channel], ir)
        out[:len(wet_signal), channel] += wet * wet_signal
    return out


class Take:
    """A stereo sound being put together: notes placed in time and panned."""

    def __init__(self, seconds):
        self.buf = np.zeros((int(seconds * SR), 2))

    def add(self, mono, at=0.0, gain=1.0, pan=0.0):
        i = int(round(at * SR))
        need = i + len(mono)
        if need > self.buf.shape[0]:
            self.buf = np.vstack([self.buf, np.zeros((need - self.buf.shape[0], 2))])
        angle = (pan + 1.0) * np.pi / 4.0
        self.buf[i:need, 0] += mono * gain * np.cos(angle)
        self.buf[i:need, 1] += mono * gain * np.sin(angle)
        return self

    def finish(self, rng, rt60, wet):
        y = room(self.buf, rt60, wet, rng)
        # Down to silence, then a short fade so the end does not click.
        level = np.max(np.abs(y), axis=1)
        above = np.where(level > np.max(level) * 10 ** (-55 / 20))[0]
        end = min(len(y), above[-1] + int(0.02 * SR)) if len(above) else len(y)
        y = y[:end]
        fade = min(len(y), int(0.06 * SR))
        y[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None]
        return y


# --- The sounds --------------------------------------------------------------------

def counter_tick(k):
    def build(rng):
        return Take(0.08).add(tick(rng, k)).finish(rng, rt60=0.18, wet=0.05)
    return build


def counter_pop(rng):
    return Take(0.25).add(pop(rng)).finish(rng, rt60=0.25, wet=0.08)


def turn_start(rng):
    take = Take(1.6)
    take.add(marimba(note("A4"), rng, hard=0.45), 0.0, 0.8, -0.15)
    take.add(bell(note("A5"), rng, decay=0.3, bright=0.6), 0.0, 0.18, -0.15)
    take.add(marimba(note("D5"), rng, hard=0.45), 0.12, 0.9, 0.15)
    take.add(bell(note("D6"), rng, decay=0.35, bright=0.6), 0.12, 0.22, 0.15)
    return take.finish(rng, rt60=0.6, wet=0.22)


def turn_reminder(rng):
    take = Take(2.0)
    take.add(bell(note("D5"), rng, decay=0.5, bright=0.5, attack=0.03), 0.0, 0.6, -0.1)
    take.add(bell(note("A5"), rng, decay=0.45, bright=0.5, attack=0.03), 0.0, 0.35, 0.1)
    take.add(bell(note("D6"), rng, decay=0.35, bright=0.4), 0.2, 0.22, 0.25)
    take.add(bell(note("A6"), rng, decay=0.25, bright=0.3), 0.32, 0.1, -0.25)
    return take.finish(rng, rt60=0.9, wet=0.3)


def ui_deny(rng):
    take = Take(0.4)
    take.add(knock(note("Bb3"), rng), 0.0, 1.0, -0.05)
    take.add(knock(note("A3"), rng), 0.085, 0.8, 0.05)
    return take.finish(rng, rt60=0.25, wet=0.1)


def rank_up(rng):
    take = Take(1.8)
    steps = [("D5", 0.7, 0.12, 0.25), ("F#5", 0.75, 0.15, 0.25), ("A5", 0.8, 0.2, 0.3), ("D6", 0.9, 0.35, 0.5)]
    for index, (name, wood, glass, decay) in enumerate(steps):
        at = index * 0.075
        pan = -0.3 + 0.2 * index
        take.add(marimba(note(name), rng, hard=0.5), at, wood, pan)
        take.add(bell(note(name), rng, decay=decay, bright=0.7), at, glass, pan)
    return take.finish(rng, rt60=0.7, wet=0.25)


def rank_down(rng):
    take = Take(1.5)
    steps = [("Bb4", 0.8, 0.6), ("A4", 0.75, 0.6), ("F#4", 0.7, 0.6), ("D4", 0.75, 1.0)]
    for index, (name, gain, damp) in enumerate(steps):
        take.add(marimba(note(name), rng, hard=0.3, damp=damp), index * 0.11, gain, 0.2 - 0.13 * index)
    return take.finish(rng, rt60=0.5, wet=0.18)


def quest_complete(rng):
    take = Take(2.2)
    take.add(marimba(note("D5"), rng, hard=0.5), 0.0, 0.7, -0.2)
    take.add(bell(note("D5"), rng, decay=0.3), 0.0, 0.2, -0.2)
    take.add(marimba(note("A5"), rng, hard=0.5), 0.12, 0.5, 0.1)
    for name, gain, pan in (("D5", 0.35, -0.2), ("F#5", 0.3, 0.0), ("A5", 0.3, 0.15), ("D6", 0.4, 0.25)):
        take.add(bell(note(name), rng, decay=0.55, bright=0.8), 0.12, gain, pan)
    for name, at, gain, pan in (("A6", 0.2, 0.08, 0.4), ("D7", 0.27, 0.06, -0.35), ("F#6", 0.34, 0.05, 0.3)):
        take.add(bell(note(name), rng, decay=0.22, bright=0.4), at, gain, pan)
    return take.finish(rng, rt60=0.9, wet=0.25)


def bourse_sale(rng):
    take = Take(1.8)
    take.add(desk_bell(note("A6"), rng), 0.0, 1.0, -0.1)
    take.add(desk_bell(note("A6"), rng), 0.13, 0.75, 0.1)
    return take.finish(rng, rt60=0.6, wet=0.2)


def puzzle_solved(rng):
    take = Take(2.6)
    for index, (name, gain) in enumerate((("D5", 0.7), ("A5", 0.75), ("D6", 0.8))):
        take.add(marimba(note(name), rng, hard=0.55), index * 0.07, gain, -0.25 + 0.15 * index)
    take.add(marimba(note("D4"), rng, hard=0.4), 0.26, 0.5, 0.0)
    for name, gain, pan in (("D5", 0.3, -0.25), ("F#5", 0.28, -0.05), ("A5", 0.28, 0.1), ("D6", 0.4, 0.25)):
        take.add(bell(note(name), rng, decay=0.6, bright=0.8), 0.26, gain, pan)
    for name, at, gain, pan in (("A6", 0.33, 0.07, 0.4), ("D7", 0.40, 0.05, -0.35)):
        take.add(bell(note(name), rng, decay=0.25, bright=0.4), at, gain, pan)
    return take.finish(rng, rt60=1.0, wet=0.26)


def puzzle_failed(rng):
    take = Take(1.6)
    for index, (name, gain, damp) in enumerate((("A4", 0.75, 0.7), ("Eb4", 0.7, 0.7), ("D4", 0.8, 1.1))):
        take.add(marimba(note(name), rng, hard=0.3, damp=damp), index * 0.17, gain, 0.15 - 0.15 * index)
    return take.finish(rng, rt60=0.55, wet=0.18)


SOUNDS = {
    "counter_tick_1": counter_tick(1.0),
    "counter_tick_2": counter_tick(0.94),
    "counter_tick_3": counter_tick(1.06),
    "counter_pop": counter_pop,
    "turn_start": turn_start,
    "turn_reminder": turn_reminder,
    "ui_deny": ui_deny,
    "rank_up": rank_up,
    "rank_down": rank_down,
    "quest_complete": quest_complete,
    "bourse_sale": bourse_sale,
    "puzzle_solved": puzzle_solved,
    "puzzle_failed": puzzle_failed,
}


# --- Loudness and writing ----------------------------------------------------------

def _biquad_k_weighting():
    # BS.1770: a high shelf (+4 dB above about 1.5 kHz), then a high-pass at 38 Hz.
    gain_db, q, fc = 4.0, 1 / np.sqrt(2), 1500.0
    a_ = 10 ** (gain_db / 40)
    w0 = 2 * np.pi * fc / SR
    alpha = np.sin(w0) / (2 * q)
    b1 = [a_ * ((a_ + 1) + (a_ - 1) * np.cos(w0) + 2 * np.sqrt(a_) * alpha), -2 * a_ * ((a_ - 1) + (a_ + 1) * np.cos(w0)),
          a_ * ((a_ + 1) + (a_ - 1) * np.cos(w0) - 2 * np.sqrt(a_) * alpha)]
    a1 = [(a_ + 1) - (a_ - 1) * np.cos(w0) + 2 * np.sqrt(a_) * alpha, 2 * ((a_ - 1) - (a_ + 1) * np.cos(w0)),
          (a_ + 1) - (a_ - 1) * np.cos(w0) - 2 * np.sqrt(a_) * alpha]
    fc, q = 38.0, 0.5
    w0 = 2 * np.pi * fc / SR
    alpha = np.sin(w0) / (2 * q)
    b2 = [(1 + np.cos(w0)) / 2, -(1 + np.cos(w0)), (1 + np.cos(w0)) / 2]
    a2 = [1 + alpha, -2 * np.cos(w0), 1 - alpha]
    return (np.array(b1) / a1[0], np.array(a1) / a1[0]), (np.array(b2) / a2[0], np.array(a2) / a2[0])


def momentary_max_lufs(y):
    (b1, a1), (b2, a2) = _biquad_k_weighting()
    k = signal.lfilter(b2, a2, signal.lfilter(b1, a1, y, axis=0), axis=0)
    power = np.sum(k ** 2, axis=1)
    window, hop = int(0.4 * SR), int(0.1 * SR)
    if len(power) < window:
        power = np.concatenate([power, np.zeros(window - len(power))])
    total = np.concatenate([[0.0], np.cumsum(power)])
    loudest = max((total[s + window] - total[s]) / window for s in range(0, len(power) - window + 1, hop))
    return -0.691 + 10 * np.log10(loudest + 1e-20)


def write_wav(path, y, rng):
    dither = (rng.uniform(-0.5, 0.5, y.shape) + rng.uniform(-0.5, 0.5, y.shape)) / 32768.0
    pcm = np.clip(np.round((y + dither) * 32767.0), -32768, 32767).astype(np.int16)
    wavfile.write(path, SR, pcm)


def build(name, out_dir):
    # Seeded by the name, so a sound comes out the same every run.
    rng = np.random.default_rng(sum(map(ord, name)) * 7919)
    y = SOUNDS[name](rng)
    target = TARGET_LUFS[name]
    y *= 10 ** ((target - momentary_max_lufs(y)) / 20)
    peak_db = 20 * np.log10(np.max(np.abs(y)) + 1e-12)
    if peak_db > PEAK_CEILING_DB:
        y *= 10 ** ((PEAK_CEILING_DB - peak_db) / 20)
        peak_db = PEAK_CEILING_DB
    path = os.path.join(out_dir, name + ".wav")
    write_wav(path, y, rng)
    print(f"{name:16} {len(y) / SR:5.2f} s  {momentary_max_lufs(y):6.1f} LUFS (target {target:.0f})  peak {peak_db:5.1f} dBFS  -> {path}")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", help="only these sounds (default: all)")
    parser.add_argument("--out", default=OUT_DIR, help="output folder (default: Audio/SFX)")
    args = parser.parse_args()
    names = args.names or list(SOUNDS)
    unknown = [name for name in names if name not in SOUNDS]
    if unknown:
        parser.error("unknown sound(s): " + ", ".join(unknown) + "; known: " + ", ".join(SOUNDS))
    os.makedirs(args.out, exist_ok=True)
    for name in names:
        build(name, args.out)


if __name__ == "__main__":
    main()
