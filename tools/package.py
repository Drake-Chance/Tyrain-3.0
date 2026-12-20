"""Make the portable Windows playtest ZIP from a completed Godot export."""
import argparse
import os
from pathlib import Path
from tempfile import NamedTemporaryFile
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile

ROOT = Path(__file__).resolve().parents[1]


def package(folder: Path, output: Path):
    exe = folder / "Tyrain.exe"
    pack = folder / "Tyrain.pck"
    for path, header in [(exe, b"MZ"), (pack, b"GDPC")]:
        with path.open("rb") as source:
            if source.read(len(header)) != header:
                raise ValueError(f"Unrecognized Windows export file {path}")
    files = [exe, pack, ROOT / "README.md", ROOT / "GODOT-NOTICES.txt"]
    if output.resolve() in [path.resolve() for path in files]:
        raise ValueError("The archive would overwrite an input file")
    with NamedTemporaryFile(dir=output.parent, delete=False) as handle:
        temp = Path(handle.name)
    try:
        with ZipFile(temp, "w") as archive:
            for path in files:
                # Textures and music are already compressed. Preserve identical
                # spans in the game pack across versions for binary deltas.
                method = ZIP_STORED if path == pack else ZIP_DEFLATED
                archive.write(path, path.name, method)
        with ZipFile(temp) as archive:
            failed = archive.testzip()
            if failed:
                raise ValueError(f"ZIP integrity check failed for {failed}")
        os.replace(temp, output)
    finally:
        temp.unlink(missing_ok=True)
    print(f"{output} ({output.stat().st_size / 2**20:.2f} MiB)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=ROOT / "exports/windows")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    package(args.folder, args.output or args.folder / "Tyrain-Windows-x64.zip")
