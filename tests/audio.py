"""Decode the playable sound bank and check headroom, activity and loop boundaries."""
from pathlib import Path
from subprocess import check_output, run
import sys
from tempfile import TemporaryDirectory
import numpy as np

def measure(path):
    stereo = path.suffix == ".ogg"
    pcm = check_output(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-"])
    samples = np.frombuffer(pcm, dtype="<f4").reshape(-1, 2 if stereo else 1)
    peak = np.max(np.abs(samples))
    rms = np.sqrt(np.mean(samples**2))
    assert np.isfinite(peak) and peak < 1 and rms > 0.004, (path, peak, rms)
    if stereo:
        assert np.std(samples[:,0]-samples[:,1]) > .005, path
        seam = np.max(np.abs(samples[0]-samples[-1]))
        assert seam < .02, (path, seam)
        print(f"{path.name}: {len(samples)/32000:.2f}s, peak {20*np.log10(peak):.1f} dBFS, "
              f"RMS {20*np.log10(rms):.1f} dBFS, seam {seam:.4f}")

if __name__ == "__main__":
    assets = Path(__file__).resolve().parents[1] / "assets"
    tracks = sorted((assets / "score").glob("*.ogg"))
    sounds = sorted((assets / "effects").glob("*.wav"))
    assert len(tracks) >= 16 and len(sounds) >= 55
    for item in tracks + sounds:
        measure(item)
    print(f"{len(tracks)} pieces and {len(sounds)} effects verified")
    if "--playback" in sys.argv:
        with TemporaryDirectory() as folder:
            for note, name in zip((392, 494, 587), ("updraft.ogg", "crucible.mp3", "nightfall.wav")):
                run(["ffmpeg", "-v", "error", "-f", "lavfi", "-i",
                     f"sine=frequency={note}:duration=3.5:sample_rate=44100",
                     "-ac", "2", str(Path(folder) / name)], check=True)
            run(["godot", "--audio-driver", "Dummy", "--script", "tests/local_playback.gd",
                 "--", folder], cwd=assets.parent, check=True, timeout=120)
