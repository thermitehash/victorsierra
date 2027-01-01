"""Cuts the fog horn blasts out of a real recording.

SOURCE: "S32-01 Fog horn in LA Harbor; motor in foreground" by craigsmith, a film sound effect of the 1930s to 1960s from the
USC Cinema collection, Creative Commons 0, https://freesound.org/people/craigsmith/sounds/675696/ (the high quality preview).
Heather picked it as the closest to the real horn at Ludington.

    python3 tools/sound/foghorn.py RECORDING App/Resources/Sounds

Needs numpy, scipy and ffmpeg. Writes fog-horn-1, fog-horn-2a, fog-horn-2b and fog-horn-3, named for the length of the blast in
seconds, mono 24 kHz .m4a. The boat's motor and the hiss are taken down, and nothing sounds between the blasts.
"""
import subprocess, sys
import numpy as np
from scipy.signal import butter, istft, sosfilt, stft

R = 24000

def read(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(R), "-f", "f32le", "-"], check=True, capture_output=True).stdout
    return np.frombuffer(raw, "<f4").astype(float)

def quiet(x, noise, floor=0.06):
    """Takes down the steady background, learned from a piece without the horn."""
    k = dict(fs=R, nperseg=2048, noverlap=1536)
    _, _, N = stft(noise, **k); _, _, X = stft(x, **k)
    n = np.sqrt((abs(N) ** 2).mean(1, keepdims=True))
    g = np.clip(1 - (2.2 * n / (abs(X) + 1e-9)) ** 2, floor, 1)
    g = (g + np.roll(g, 1, 1) + np.roll(g, -1, 1)) / 3
    return istft(X * g, **k)[1][:len(x)]

def splice(x, leave, join, fade=0.25):
    """Leaves the steady note at one moment and goes on from another, where the waves line up. Shortens it, or makes it longer."""
    n, i = int(fade * R), int(leave * R); p = x[i:i + n]
    j = max(range(int(join * R), int(join * R) + R // 50), key=lambda j: float(p @ x[j:j + n]))
    w = 0.5 - 0.5 * np.cos(np.pi * np.arange(n) / n)
    return np.concatenate([x[:i], p * (1 - w) + x[j:j + n] * w, x[j + n:]])

def finish(x):
    x = x.copy(); a, b = int(0.03 * R), int(0.7 * R)
    x[:a] *= np.linspace(0, 1, a); x[-b:] *= np.linspace(1, 0, b) ** 2
    return x

def main(source, out):
    x = sosfilt(butter(4, 55, "hp", fs=R, output="sos"), read(source)[:60 * R])
    x = quiet(x, x[int(41.8 * R):int(50 * R)])
    # Halfway through each blast this horn changes its note, so a longer one only goes on with the second half.
    first, second = x[int(34.2 * R):int(37.1 * R)], x[int(38.05 * R):int(41 * R)]
    made = {"1": splice(second, 0.6, 1.6), "2a": first, "2b": second, "3": splice(splice(second, 1.9, 1.35), 1.9, 1.35)}
    made = {k: finish(v) for k, v in made.items()}; loudest = max(abs(v).max() for v in made.values())        # as loud to each other as they were
    for name, s in made.items():
        s = s / loudest * 0.8; print(name, round(len(s) / R, 2), "s, level", round(20 * np.log10(np.sqrt((s[R // 4:R] ** 2).mean())), 1), "dB")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(R), "-ac", "1", "-i", "-", "-c:a", "aac", "-b:a", "64k", "-map_metadata", "-1", f"{out}/fog-horn-{name}.m4a"], input=s.astype("<f4").tobytes(), check=True)

main(*sys.argv[1:])
