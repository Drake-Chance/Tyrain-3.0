"""Optional higher-ratio DEFLATE for portable builds that approach Git's cap.

Only the build machine needs libdeflate. The player gets the same ZIP method 8
used by Python and Windows Explorer. Do not alter or recompress Godot resources.
"""
import ctypes
import ctypes.util
import struct
from binascii import crc32
from pathlib import Path


def load_deflate():
    name = ctypes.util.find_library("deflate")
    if not name:
        raise RuntimeError("Compact ZIP needs libdeflate on the build host. "
                           "For a direct upload, use --release-asset without --compact.")
    lib = ctypes.CDLL(name)
    pointer = ctypes.c_void_p
    size = ctypes.c_size_t
    lib.libdeflate_alloc_compressor.argtypes = [ctypes.c_int]
    lib.libdeflate_alloc_compressor.restype = pointer
    lib.libdeflate_free_compressor.argtypes = [pointer]
    lib.libdeflate_free_compressor.restype = None
    lib.libdeflate_deflate_compress.argtypes = [pointer, pointer, size, pointer, size]
    lib.libdeflate_deflate_compress.restype = size
    return lib


def write_compact(target: Path, files):
    """Wrap raw DEFLATE streams in a small, deterministic, single-disk ZIP32."""
    lib = load_deflate()
    encoder = lib.libdeflate_alloc_compressor(11)
    if not encoder:
        raise RuntimeError("Could not start the libdeflate compressor")
    try:
        with target.open("wb") as out:
            directory = bytearray()
            for path in files:
                name = path.name.encode("ascii")
                raw = path.read_bytes()
                buf = ctypes.create_string_buffer(len(raw))
                size = lib.libdeflate_deflate_compress(encoder, raw, len(raw), buf, len(raw))
                # A zero return means the buffer was too small. Store that
                # member verbatim if DEFLATE does not reduce its size.
                offset = out.tell()
                method = 8 if size else 0
                # PKWARE APPNOTE 4.3.7 and 4.3.12 share these fields. Use
                # ZIP 2.0, no flags or extras and the DOS epoch (1980-01-01).
                fields = struct.pack("<5H3I2H", 20, 0, method, 0, 33, crc32(raw),
                                     size or len(raw), len(raw), len(name), 0)
                out.write(b"PK\x03\x04" + fields + name)
                out.write(memoryview(buf)[:size] if size else raw)
                directory += b"PK\x01\x02\x14\x00" + fields
                directory += struct.pack("<3H2I", 0, 0, 0, 0, offset) + name
            start = out.tell()
            out.write(directory)
            out.write(struct.pack("<4s4H2IH", b"PK\x05\x06", 0, 0, len(files), len(files),
                                  len(directory), start, 0))
    finally:
        lib.libdeflate_free_compressor(encoder)
