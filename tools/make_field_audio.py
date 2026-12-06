"""Generate EXODUS's first offline sounds from periodic noise and oscillators."""
from array import array
from math import exp, sin, tau
from pathlib import Path
from random import Random
from tempfile import TemporaryDirectory
import subprocess
import wave

RATE = 22050
DURATION = 8
OUT = Path(__file__).resolve().parents[1] / "assets" / "audio"

def ambience(ice):
    rng = Random(82913 if ice else 37049)
    noise = [rng.uniform(-1, 1) for _ in range(RATE * DURATION)]
    low = mid = 0.0
    # Warm the filters for one whole period to remove a seam at wraparound.
    for sample in noise:
        low += (sample - low) * .007
        mid += (sample - mid) * .075
    for i, sample in enumerate(noise):
        low += (sample - low) * .007
        mid += (sample - mid) * .075
        t = i / RATE
        gust = (.69 + .21 * sin(tau * (2 * t / DURATION + .35))
                + .10 * sin(tau * 3 * t / DURATION))
        if ice:
            yield .47 * low * gust + .105 * (mid - low) * gust + .018 * sin(tau * 67 * t)
        else:
            chirp = .009 * (.5 + .5 * sin(tau * 6 * t / DURATION)) ** 9
            yield .32 * low + .14 * (mid - low) + chirp * sin(tau * 1350 * t + sin(tau * t / DURATION))
def cue(secured):
    for i in range(round(RATE * (.42 if secured else .20))):
        t = i / RATE
        tone = 550 if secured else 760
        base = sin(tau * tone * t) + .36 * sin(tau * (tone + 260) * t)
        env = min(1, t * 225) * exp(-t * (13 if secured else 25))
        if secured and t > .09:
            u = t - .09
            base = base * .72 + .62 * min(1, u * 220) * sin(tau * 880 * u)
        yield base * env * .23
def shield_loss():
    for i in range(round(RATE * .22)):
        t = i / RATE
        sweep = sin(tau * (640 * t - 730 * t * t))
        overtone = .28 * sin(tau * (1010 * t - 930 * t * t))
        yield .24 * (sweep + overtone) * min(1, t * 170) * exp(-t * 19)

def encode(name, samples, folder):
    raw = folder / (name + ".wav")
    samples = array("h", (max(-32768, min(32767, round(s * 32767))) for s in samples))
    import sys
    if sys.byteorder != "little":
        samples.byteswap()
    with wave.open(str(raw), "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        file.writeframes(samples.tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(raw), "-map_metadata", "-1",
                    "-c:a", "libvorbis", "-q:a", "2", str(OUT / (name + ".ogg"))], check=True)

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    with TemporaryDirectory() as work:
        for name, samples in [
            ("eridan_forest", ambience(False)), ("eridan_ice", ambience(True)),
            ("cargo_pickup", cue(False)), ("cargo_secured", cue(True)), ("shield_loss", shield_loss()),
        ]:
            encode(name, samples, Path(work))
