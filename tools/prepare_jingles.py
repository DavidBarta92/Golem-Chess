"""Prepares the composed tunes in Audio/Jingles: cuts their digital silence
and brings them all to one loudness.

    python tools/prepare_jingles.py                  every tune in Audio/Jingles, in place
    python tools/prepare_jingles.py Audio/new.wav    a new tune, written to Audio/Jingles/new.wav

Afterwards let Godot import the new files (the editor, or a headless --import);
delete a source left outside Audio/Jingles, and its .import, by hand.

Only samples that are exactly 0 are cut: a lead-in of them, and everything from
the first run of them at least GAP_SECONDS long on. The tunes come with a long
silent tail so they can ring out; their ring-out ends where the digital silence
begins, so it is kept whole. (Two tunes once carried a stray sound after such a
run, an export leftover, and it went with the silence.)

Loudness is measured like tools/build_ui_sounds.py measures the generated
sounds: the loudest 400 ms, K-weighted (EBU R128's momentary loudness). Every
tune is set to TARGET_LUFS with a plain gain, nothing else. For reference,
piece_placed is about -26, button_click -29, the crown points -32 (as played).
Running it again changes nothing that is already in place.
"""

import argparse
import os
import sys
import wave

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_ui_sounds as ui_sounds  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
JINGLES_DIR = os.path.join(ROOT, "Audio", "Jingles")
TARGET_LUFS = -30.0
PEAK_CEILING_DB = -1.0
GAP_SECONDS = 0.5
LEAD_MIN_SECONDS = 0.02
# Closer than this to the target already, a tune is left as it is.
TOLERANCE_DB = 0.1


def read(path):
    with wave.open(path, "rb") as w:
        params = w.getparams()
        raw = w.readframes(params.nframes)
    if params.sampwidth != 2:
        raise SystemExit(f"{path}: 16-bit PCM expected, got {params.sampwidth * 8}-bit")
    if params.framerate != ui_sounds.SR:
        raise SystemExit(f"{path}: {ui_sounds.SR} Hz expected, got {params.framerate}")
    return np.frombuffer(raw, "<i2").reshape(-1, params.nchannels), params


def silence_bounds(pcm, sr):
    """First and end frame of the sound between the digital silences."""
    silent = (pcm == 0).all(axis=1)
    edges = np.flatnonzero(np.diff(np.concatenate(([0], silent.astype(np.int8), [0]))))
    runs = list(zip(edges[::2], edges[1::2]))
    start = 0
    if runs and runs[0][0] == 0 and runs[0][1] >= LEAD_MIN_SECONDS * sr:
        start = int(runs[0][1])
    end = len(pcm)
    for a, b in runs:
        if a > start and b - a >= GAP_SECONDS * sr:
            end = int(a)
            break
    return start, end


def loudness(pcm):
    x = pcm.astype(np.float64) / 32768.0
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    return ui_sounds.momentary_max_lufs(x)


def prepare(src, dst):
    pcm, params = read(src)
    sr = params.framerate
    start, end = silence_bounds(pcm, sr)
    cut = pcm[start:end]
    before = loudness(cut)
    gain_db = TARGET_LUFS - before
    peak_db = 20 * np.log10(np.abs(cut).max() / 32768.0 + 1e-12) + gain_db
    if peak_db > PEAK_CEILING_DB:
        raise SystemExit(f"{src}: at {TARGET_LUFS} LUFS its peak would reach {peak_db:.1f} dBFS")
    if abs(gain_db) >= TOLERANCE_DB:
        out = np.clip(np.round(cut.astype(np.float64) * 10 ** (gain_db / 20)), -32768, 32767).astype("<i2")
        # Made quieter, the last of the ring-out, a sample or so high, rounds
        # to 0: cut that silence now, or the next run would.
        quiet_start, quiet_end = silence_bounds(out, sr)
        out = out[quiet_start:quiet_end]
        start += quiet_start
        end = start + len(out)
    else:
        gain_db = 0.0
        out = cut
    name = os.path.basename(dst)
    if gain_db == 0.0 and len(out) == len(pcm) and os.path.abspath(src) == os.path.abspath(dst):
        print(f"{name:28s} already in place ({before:5.1f} LUFS, {len(pcm) / sr:5.2f} s)")
        return
    with wave.open(dst, "wb") as w:
        w.setnchannels(params.nchannels)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(out.tobytes())
    print(f"{name:28s} {len(pcm) / sr:6.2f} s -> {len(out) / sr:6.2f} s (lead-in {start / sr:4.2f} s, "
          f"tail {(len(pcm) - end) / sr:5.2f} s cut)  {before:5.1f} -> {TARGET_LUFS:5.1f} LUFS ({gain_db:+5.1f} dB), "
          f"peak {peak_db:5.1f} dBFS")


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("sources", nargs="*", help="new tunes to bring into Audio/Jingles (default: level those there)")
    args = parser.parse_args()
    sources = args.sources or sorted(
        os.path.join(JINGLES_DIR, f) for f in os.listdir(JINGLES_DIR) if f.lower().endswith(".wav"))
    os.makedirs(JINGLES_DIR, exist_ok=True)
    for src in sources:
        prepare(src, os.path.join(JINGLES_DIR, os.path.basename(src)))


if __name__ == "__main__":
    main()
