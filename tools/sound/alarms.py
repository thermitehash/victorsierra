#!/usr/bin/env python3
"""Station alarm sounds, made entirely by synthesis (numpy sine partials).

No recording is copied, sampled or filtered into these files. Everything you
hear is computed from the numbers in this file.

alarm-air: MATCHED to a recording of an air rescue station alarm, which was
  used for measuring only. Measured: the pitch curve, the level of harmonics
  1-8 over the sweep, the length, the loudspeaker bandwidth and the room decay.
  The recording holds a single whoop, so how often the real alarm repeats, and
  the gap between repeats, are NOT known; AIR_REPEATS and AIR_GAP are free.

alarm-boat: MATCHED to the high-low setting of a boat's electronic siren in a
  15 second video, https://youtu.be/3odob4Vj4c8, used for measuring only.
  Measured: both pitches, how long each is held, and the level of harmonics
  1-8. The video is titled as a boat's sirens, so this is the siren on a boat.
  It is NOT known that a station's own boat alarm sounds like this.
  The same video also holds, not used here: a wail (450 up to 1096 Hz and back
  down to 511 Hz in about 7.7 s) and a yelp (400 to 1100 Hz, every 0.35 s).
  Guesses: how many times it repeats, the slide between tones, and the room.

Usage:  python3 alarms.py [output folder]
Writes alarm-air and alarm-boat as mono 24 kHz .wav, and .m4a through ffmpeg.
WAVs go to a temporary folder unless --wav FOLDER is given.
"""
import argparse
import pathlib
import subprocess
import tempfile
import wave

import numpy as np

RATE = 24000
PEAK_DBFS = -3.0

# ---- alarm-air: measured --------------------------------------------------
AIR_REPEATS = 3          # not measurable, see above. One was over in a second and easily missed, so three
AIR_GAP = 0.25           # s between whoops if repeated; not measurable
AIR_STEP = 0.02003       # s between the columns of the tables below
AIR_PITCH = [            # Hz
    369.0, 382.7, 395.8, 408.5, 420.7, 432.5, 443.9, 455.0, 465.7, 476.0, 486.1, 495.8,
    505.3, 514.6, 523.6, 532.4, 541.0, 549.4, 557.6, 565.6, 573.5, 581.3, 588.9, 596.5,
    603.9, 611.2, 618.4, 625.5, 632.5, 639.4, 646.3, 653.1, 659.9, 666.6, 673.2, 679.8,
    686.3, 692.7, 699.2, 705.5, 711.9, 718.1, 724.4, 730.5, 736.7, 742.8, 748.8, 754.8,
    760.7, 766.6, 772.4, 778.2, 783.9, 789.5, 795.1, 800.6, 806.1, 811.5, 816.8, 822.1,
    827.3, 832.4, 837.4, 842.4, 847.3, 852.1, 856.9, 861.5, 866.1,
]
AIR_LEVELS = [            # dB, one row per harmonic
    [-48, -26, -22, -18, -20, -20, -18, -16, -14, -16, -20, -13, -22, -17, -27, -17,
     -15, -16, -13, -8, -6, -12, -16, -12, -9, -14, -14, -19, -26, -14, -14, -13, -12,
     -16, -17, -16, -18, -24, -31, -11, -11, -24, -15, -18, -20, -16, -26, -19, -13,
     -13, -10, -10, -11, -14, -20, -12, -13, -12, -12, -18, -15, -16, -15, -18, -23,
     -24, -22, -22, -18],
    [-38, -23, -19, -24, -27, -33, -26, -30, -29, -26, -27, -29, -21, -18, -19, -23,
     -24, -20, -15, -13, -10, -14, -26, -22, -22, -15, -20, -14, -27, -26, -22, -20,
     -18, -15, -40, -23, -22, -19, -33, -22, -31, -26, -33, -23, -17, -19, -26, -23,
     -24, -17, -19, -16, -18, -24, -28, -33, -31, -25, -21, -26, -27, -23, -20, -22,
     -24, -22, -30, -24, -60],
    [-44, -17, -24, -24, -27, -29, -24, -23, -30, -28, -40, -26, -26, -21, -21, -29,
     -43, -30, -26, -26, -25, -30, -60, -36, -55, -46, -60, -49, -46, -39, -36, -31,
     -32, -39, -36, -41, -29, -22, -22, -23, -30, -37, -32, -29, -31, -26, -28, -32,
     -30, -31, -24, -21, -32, -31, -30, -27, -27, -23, -32, -34, -26, -25, -23, -26,
     -23, -25, -40, -31, -49],
    [-45, -28, -27, -35, -31, -33, -42, -43, -56, -42, -44, -39, -39, -32, -24, -29,
     -42, -36, -33, -28, -34, -29, -37, -34, -30, -29, -30, -26, -34, -32, -32, -24,
     -20, -21, -34, -32, -26, -24, -25, -28, -40, -32, -34, -40, -31, -29, -38, -38,
     -37, -35, -34, -32, -43, -38, -35, -31, -32, -44, -44, -43, -48, -47, -42, -50,
     -44, -39, -57, -57, -59],
    [-48, -58, -41, -39, -32, -42, -34, -31, -28, -38, -39, -35, -29, -32, -25, -24,
     -39, -34, -29, -32, -32, -34, -43, -38, -36, -37, -35, -43, -42, -37, -40, -44,
     -41, -46, -55, -52, -52, -55, -41, -44, -60, -60, -57, -49, -54, -60, -60, -59,
     -53, -48, -58, -44, -46, -57, -47, -50, -52, -41, -44, -46, -47, -48, -49, -34,
     -39, -51, -44, -44, -60],
    [-50, -34, -36, -38, -36, -36, -27, -31, -28, -41, -43, -42, -38, -39, -39, -36,
     -48, -50, -53, -48, -50, -53, -53, -60, -57, -60, -60, -55, -60, -54, -52, -45,
     -46, -50, -56, -48, -47, -46, -44, -37, -53, -42, -42, -37, -45, -33, -56, -41,
     -56, -48, -42, -43, -49, -52, -44, -50, -48, -38, -38, -46, -53, -60, -48, -46,
     -50, -57, -60, -60, -56],
    [-53, -30, -34, -40, -45, -45, -44, -33, -48, -53, -58, -60, -48, -58, -55, -60,
     -60, -55, -52, -46, -47, -51, -52, -55, -41, -46, -37, -43, -51, -44, -41, -52,
     -42, -46, -53, -46, -58, -42, -41, -44, -60, -57, -51, -53, -58, -56, -57, -60,
     -60, -60, -60, -55, -57, 0, 0, 0, 0, -18, -3, -5, 0, 0, 0, 0, -26, 0, -18, -33, -38],
    [-49, -44, -40, -53, -56, -57, -54, -55, -60, -60, -60, -54, -52, -47, -50, -43,
     -49, -48, -45, -38, -59, -48, -56, -48, -55, -41, -44, -60, -55, -60, -59, -54,
     -53, -60, -60, -60, -56, 0, 0, 0, 0, -23, -40, 0, -28, -33, -29, -35, -32, -18, 0,
     0, 0, 0, 0, -19, -38, -27, -20, -43, -31, -10, -12, -3, 0, -6, -37, -36, -29],
]
AIR_ATTACK = 0.012       # s
AIR_RELEASE = 0.012      # s
AIR_BAND = 5500.0        # Hz, nothing above this in the recording
AIR_RT60 = 0.8           # s, room decay
AIR_WET_DB = -18.0       # room level against the direct sound
AIR_TAIL = 0.45          # s kept after the whoop, faded to silence

# ---- alarm-boat: tones, times and harmonics measured, the rest guessed -----
BOAT_TONES = [(577.0, 0.57), (413.0, 0.57)]  # (Hz, s), played in turn
BOAT_CYCLES = 3          # a guess: about the length of the old sound
BOAT_GLIDE = 0.012       # s to slide from one tone to the next; a guess
BOAT_HARMONICS_DB = [0, -23, -11, -22, -34, -36, -45, -40]  # mean of both tones
BOAT_ATTACK = 0.012
BOAT_RELEASE = 0.015
BOAT_BAND = 5500.0
BOAT_RT60 = 0.6
BOAT_WET_DB = -16.0
BOAT_TAIL = 0.45


def tone(pitch, levels_db, band, attack, release):
    """Sum of harmonics of a per-sample pitch, with per-sample levels in dB."""
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    out = np.zeros(len(pitch))
    for k, level in enumerate(levels_db, 1):
        # Fade each harmonic out as it reaches the top of the speaker's band.
        inside = np.clip((band - k * pitch) / 150.0, 0, 1)
        out += 10 ** (level / 20) * inside * np.sin(k * phase)
    for n, edge in ((int(attack * RATE), slice(None)),
                    (int(release * RATE), slice(None, None, -1))):
        out[edge][:n] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(n) / n)
    return out


def room(dry, rt60, wet_db, tail, band):
    """Add a made-up room: a decaying burst of band-limited noise as echo."""
    n = int(rt60 * RATE)
    decay = 10 ** (-3 * np.arange(n) / n)
    echo = np.random.default_rng(7).standard_normal(n) * decay
    echo[:int(0.008 * RATE)] = 0
    spectrum = np.fft.rfft(echo)
    spectrum[np.fft.rfftfreq(n, 1 / RATE) > band] = 0
    echo = np.fft.irfft(spectrum, n)
    echo *= 10 ** (wet_db / 20) / np.sqrt(np.sum(echo ** 2))
    total = len(dry) + int(tail * RATE)
    size = len(dry) + n
    wet = np.fft.irfft(np.fft.rfft(dry, size) * np.fft.rfft(echo, size), size)
    out = np.zeros(max(total, size))
    out[:len(dry)] = dry
    out[:size] += wet
    out = out[:total]
    fade = int(0.2 * RATE)
    out[-fade:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(1, fade + 1) / fade)
    return out


def air():
    points = np.arange(len(AIR_PITCH)) * AIR_STEP
    t = np.arange(int(points[-1] * RATE)) / RATE
    whoop = tone(np.interp(t, points, AIR_PITCH),
                 [np.interp(t, points, row) for row in AIR_LEVELS],
                 AIR_BAND, AIR_ATTACK, AIR_RELEASE)
    gap = np.zeros(int(AIR_GAP * RATE))
    dry = np.concatenate([whoop] + [gap, whoop] * (AIR_REPEATS - 1))
    return room(dry, AIR_RT60, AIR_WET_DB, AIR_TAIL, AIR_BAND)


def boat():
    steps = [np.full(int(s * RATE), hz) for hz, s in BOAT_TONES] * BOAT_CYCLES
    pitch = np.concatenate(steps)
    n = int(BOAT_GLIDE * RATE)
    padded = np.pad(pitch, (n // 2, n - n // 2 - 1), mode="edge")
    pitch = np.convolve(padded, np.ones(n) / n, mode="valid")
    dry = tone(pitch, [np.full(len(pitch), float(db)) for db in BOAT_HARMONICS_DB],
               BOAT_BAND, BOAT_ATTACK, BOAT_RELEASE)
    return room(dry, BOAT_RT60, BOAT_WET_DB, BOAT_TAIL, BOAT_BAND)


def write_wav(path, samples):
    samples = samples * 10 ** (PEAK_DBFS / 20) / np.abs(samples).max()
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(np.round(samples * 32767).astype("<i2").tobytes())


def main():
    here = pathlib.Path(__file__).resolve()
    parser = argparse.ArgumentParser(description="Synthesize the station alarms.")
    parser.add_argument("out", nargs="?", type=pathlib.Path,
                        default=here.parents[2] / "App/Resources/Sounds")
    parser.add_argument("--wav", type=pathlib.Path, help="folder to keep the WAVs in")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as scratch:
        wavs = args.wav or pathlib.Path(scratch)
        wavs.mkdir(parents=True, exist_ok=True)
        for name, make in (("alarm-air", air), ("alarm-boat", boat)):
            write_wav(wavs / f"{name}.wav", make())
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wavs / f"{name}.wav"),
                            "-map_metadata", "-1", "-c:a", "aac", "-b:a", "96k",
                            str(args.out / f"{name}.m4a")], check=True)
            print(args.out / f"{name}.m4a")


if __name__ == "__main__":
    main()
