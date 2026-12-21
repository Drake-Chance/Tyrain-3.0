"""Make the portable Windows playtest ZIP from a completed Godot export."""
import argparse
import os
import re
import struct
from pathlib import Path
from tempfile import NamedTemporaryFile
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
MIB = 1 << 20
GIT_LIMIT = 100 * MIB
ASSET_LIMIT = 2 << 30
PRIVATE = re.compile(r"(?:^|/)(?:(?:hangar|explore)-v\d+\.(?:json|cfg)|user://|music/|logs/)", re.I)


def check_release_info(exe: Path):
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    match = re.search(r'^config/version="([0-9]+\.[0-9]+\.[0-9]+)-prototype\.([0-9]+)"$', project, re.M)
    if not match:
        return
    version = ".".join(match.groups())
    data = exe.read_bytes()
    for field in ("Tyrain 3.0", version):
        if (field + "\0").encode("utf-16-le") not in data:
            raise ValueError(f"Expected Windows version resource {field!r}. Check export_presets.cfg and re-export.")


def check_pack(pack: Path):
    """Check Godot 4.7's unencrypted PCK v4 directory without unpacking resources."""
    length = pack.stat().st_size
    with pack.open("rb") as src:
        def read(size):
            data = src.read(size)
            if len(data) != size:
                raise ValueError(f"Truncated game pack {pack}")
            return data

        magic, version, flags, index = struct.unpack("<4sI12xI8xQ", read(40))
        if magic != b"GDPC" or version != 4 or flags & 1 or not 40 <= index < length:
            raise ValueError(f"Expected a readable Godot 4.7 export directory in {pack}")
        src.seek(index)
        count, = struct.unpack("<I", read(4))
        # Each entry includes a padded UTF-8 path followed by offset, size,
        # checksum and flags. Scan names only, never pilot data or script contents.
        names = set()
        for _ in range(count):
            size, = struct.unpack("<I", read(4))
            if not 0 < size <= 65536:
                raise ValueError("Invalid path length in game pack")
            name = read(size).rstrip(b"\0").decode("utf-8").replace("\\", "/")
            if PRIVATE.search(name) or name.startswith(("tests/", "tools/", "exports/")):
                raise ValueError(f"Unwanted file in game pack: {name}")
            names.add(name)
            read(36)
        if not {"project.binary", "main.tscn.remap"} <= names:
            raise ValueError("Game pack is missing the Tyrain project or main scene")


def verify(archive: Path, files):
    """Read every member to EOF (including its CRC) and compare to source bytes."""
    with ZipFile(archive) as zipped:
        if zipped.namelist() != [path.name for path in files]:
            raise ValueError("Unexpected files in the Windows ZIP")
        for path in files:
            with zipped.open(path.name) as member, path.open("rb") as source:
                while True:
                    chunk = member.read(MIB)
                    if chunk != source.read(MIB):
                        raise ValueError(f"Windows ZIP does not match {path.name}")
                    if not chunk:
                        break


def package(folder: Path, output: Path, *, compact=False, release_asset=False):
    exe = folder / "Tyrain.exe"
    pack = folder / "Tyrain.pck"
    with exe.open("rb") as source:
        if source.read(2) != b"MZ":
            raise ValueError(f"Unrecognized Windows export file {exe}")
    check_release_info(exe)
    check_pack(pack)
    files = [exe, pack, ROOT / "README.md", ROOT / "GODOT-NOTICES.txt"]
    if output.resolve() in [path.resolve() for path in files]:
        raise ValueError("The archive would overwrite an input file")
    with NamedTemporaryFile(dir=output.parent, delete=False) as handle:
        temp = Path(handle.name)
    try:
        limit = ASSET_LIMIT if release_asset else GIT_LIMIT
        if not compact:
            with ZipFile(temp, "w", compression=ZIP_DEFLATED, compresslevel=9) as archive:
                for path in files:
                    archive.write(path, path.name)
        if compact or (not release_asset and temp.stat().st_size >= limit):
            if __package__:
                from .pack_compact import write_compact
            else:
                from pack_compact import write_compact
            print("Packing with libdeflate for a smaller Windows-compatible ZIP.")
            write_compact(temp, files)
        size = temp.stat().st_size
        if size >= limit:
            tip = "" if release_asset else " Use --release-asset for direct release uploads."
            raise ValueError(f"ZIP is {size} bytes. Target requires under {limit} bytes.{tip}")
        verify(temp, files)
        os.replace(temp, output)
    finally:
        temp.unlink(missing_ok=True)
    print(f"{output} ({size / MIB:.2f} MiB, {(limit-size) / MIB:.2f} MiB below the limit)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=ROOT / "exports/windows")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--compact", action="store_true",
                        help="Use system libdeflate immediately instead of retrying only at the Git limit")
    parser.add_argument("--release-asset", action="store_true",
                        help="Use the 2 GiB GitHub release asset limit instead of the 100 MiB Git file limit")
    args = parser.parse_args()
    package(args.folder, args.output or args.folder / "Tyrain-Windows-x64.zip",
            compact=args.compact, release_asset=args.release_asset)
