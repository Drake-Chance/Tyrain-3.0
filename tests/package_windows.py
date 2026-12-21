"""Exercise portable builds with tiny fixtures. Run python3 tests/package_windows.py."""
import ctypes.util
import struct
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from tools import package


def pck(*extra):
    names = ("main.tscn.remap", "project.binary", *extra)
    header = struct.pack("<4s5I2Q", b"GDPC", 4, 4, 7, 2, 2, 112, 112)
    data = bytearray(header.ljust(112, b"\0") + struct.pack("<I", len(names)))
    for name in names:
        path = name.encode("utf-8")
        path += b"\0" * (-len(path) % 4)
        data += struct.pack("<I", len(path)) + path + bytes(36)
    return data


class WindowsArchive(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.folder = self.root / "Windows x64"
        self.folder.mkdir()
        self.exe = self.folder / "Tyrain.exe"
        self.pack = self.folder / "Tyrain.pck"
        self.out = self.folder / "download.zip"
        self.files = [self.exe, self.pack, self.root / "README.md", self.root / "GODOT-NOTICES.txt"]
        (self.root / "project.godot").write_text('config/version="0.1.0-prototype.68"\n')
        self.exe.write_bytes(b"MZ" + "Tyrain 3.0\x000.1.0.68\0".encode("utf-16-le") + bytes(3072))
        self.pack.write_bytes(pck("assets/score/updraft.ogg.import"))
        self.files[2].write_bytes(b"# README\n")
        self.files[3].write_bytes(b"Godot notices\n")
        (self.folder / "hangar-v7.json").write_text("private")
        source_root = patch.object(package, "ROOT", self.root)
        source_root.start()
        self.addCleanup(source_root.stop)

    def check_zip(self):
        with ZipFile(self.out) as archive:
            self.assertEqual(archive.namelist(), [file.name for file in self.files])
            for file in self.files:
                self.assertIn(archive.getinfo(file.name).compress_type, (ZIP_STORED, ZIP_DEFLATED))
                self.assertEqual(archive.read(file.name), file.read_bytes())

    def test_normal_zip(self):
        package.package(self.folder, self.out)
        self.check_zip()
        with ZipFile(self.out) as archive:
            self.assertEqual(archive.getinfo("Tyrain.pck").compress_type, ZIP_DEFLATED)

    @unittest.skipUnless(ctypes.util.find_library("deflate"), "optional libdeflate unavailable")
    def test_compact_zip(self):
        package.package(self.folder, self.out, compact=True)
        self.check_zip()
        with ZipFile(self.out) as archive:
            self.assertEqual(archive.getinfo("Tyrain.exe").compress_type, ZIP_DEFLATED)
            self.assertEqual(archive.getinfo("README.md").compress_type, ZIP_STORED)

    def test_oversize_retry_and_release_upload_target(self):
        self.out.write_bytes(b"previous tested version")
        with patch.object(package, "GIT_LIMIT", 100), patch("tools.pack_compact.write_compact") as retry:
            with self.assertRaisesRegex(ValueError, "under 100 bytes"):
                package.package(self.folder, self.out)
            retry.assert_called_once()
            self.assertEqual(self.out.read_bytes(), b"previous tested version")
            package.package(self.folder, self.out, release_asset=True)
            retry.assert_called_once()
            self.check_zip()

    def test_no_pilot_files(self):
        for name in ("explore-v1.json", "hangar-v7.json.bak", "nested/hangar-v1.cfg",
                     ".godot/imported/explore-v1.json-123.res", "Music/local.ogg", "tests/run.gd"):
            with self.subTest(name=name):
                self.pack.write_bytes(pck(name))
                with self.assertRaisesRegex(ValueError, "Unwanted"):
                    package.package(self.folder, self.out)
                self.assertFalse(self.out.exists())

    def test_bad_inputs(self):
        with self.assertRaisesRegex(ValueError, "overwrite"):
            package.package(self.folder, self.exe)
        self.pack.write_bytes(pck()[:-1])
        with self.assertRaisesRegex(ValueError, "Truncated"):
            package.package(self.folder, self.out)
        self.exe.write_bytes(b"MZ")
        with self.assertRaisesRegex(ValueError, "version"):
            package.package(self.folder, self.out)

    def test_unexpected_or_different_file(self):
        package.package(self.folder, self.out)
        self.pack.write_bytes(b"new pack")
        with self.assertRaisesRegex(ValueError, "does not match"):
            package.verify(self.out, self.files)
        with ZipFile(self.out, "a") as archive:
            archive.writestr("explore-v1.json", b"unexpected")
        with self.assertRaisesRegex(ValueError, "Unexpected"):
            package.verify(self.out, self.files)


if __name__ == "__main__":
    unittest.main()
