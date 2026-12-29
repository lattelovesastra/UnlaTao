"""Build UnlaTao from the original UMG Linux export and local overrides."""

import argparse
import hashlib
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parent
INSTALL = Path.home() / ".local/opt/umg-0.1.1"
ORIGINAL = "6f00034345092c6c66b89f905147173e5a68529a5a42ff8bb9b338cda55fd6a2"


def read_pack(binary):
    # Godot 4.7 embedded PCK: offsets relative to pack and file data, respectively.
    length, magic = struct.unpack_from("<Q4s", binary, len(binary) - 12)
    start = len(binary) - 12 - length
    header = struct.unpack_from("<4s5IQQ", binary, start)
    if magic != b"GDPC" or header[:6] != (magic, 4, 4, 7, 2, 2):
        raise ValueError("Expected the UMG 0.1.1 Godot 4.7.2 pack")
    base, directory = header[6:]
    cursor = start + directory
    count, = struct.unpack_from("<I", binary, cursor)
    cursor += 4
    files = {}
    for _ in range(count):
        size, = struct.unpack_from("<I", binary, cursor)
        cursor += 4
        path = binary[cursor:cursor + size].rstrip(b"\0").decode()
        cursor += size
        offset, size, digest, flags = struct.unpack_from("<QQ16sI", binary, cursor)
        cursor += 36
        pos = start + base + offset
        data = binary[pos:pos + size]
        if flags or len(data) != size or hashlib.md5(data).digest() != digest:
            raise ValueError(f"Bad pack entry: {path}")
        files[path] = data
    return start, base, files


def rebrand(files):
    # ECFG entries: length-prefixed key and encoded Godot Variant.
    def field(data):
        return struct.pack("<I", len(data)) + data

    def string(data):
        return struct.pack("<I", 4) + field(data) + bytes(-len(data) % 4)

    project = files["project.binary"]
    magic, count = struct.unpack_from("<4sI", project)
    name = field(b"application/config/name")
    old = name + field(string(b"untitled momentum game"))
    if magic != b"ECFG" or not project.startswith(old, 8):
        raise ValueError("Unexpected project settings")
    # Keep user:// pointing to existing Linux profiles even on the first launch.
    files["project.binary"] = (
        struct.pack("<4sI", magic, count + 3)
        + name + field(string(b"UnlaTao"))
        + field(b"application/config/version") + field(string(b"1.0a(alpha)"))
        + field(b"application/config/use_custom_user_dir") + field(struct.pack("<II", 1, 1))
        + field(b"application/config/custom_user_dir_name") + field(string(b"godot/app_userdata/untitled momentum game"))
        + project[8 + len(old):]
    )

    # Boot reads the two PNGs directly. Discard old texture imports, mobile
    # icons and the tip, including the corresponding resource UID records.
    removed = {"tips/tip_1.png", "icons/main_192.png", "icons/adaptive_bg.png",
               "icons/adaptive_fg.png", "icons/adaptive_mono.png"}
    for path in removed | {"icons/splash.png", "icon.png"}:
        meta = files.pop(path + ".import")
        imported = meta.split(b'path="res://', 1)[1].split(b'"', 1)[0].decode()
        del files[imported]
    cache = files[".godot/uid_cache.bin"]
    entries = []
    cursor = 4
    for _ in range(struct.unpack_from("<I", cache)[0]):
        length, = struct.unpack_from("<I", cache, cursor + 8)
        end = cursor + 12 + length
        if cache[cursor + 12:end].decode().removeprefix("res://") not in removed:
            entries.append(cache[cursor:end])
        cursor = end
    if cursor != len(cache):
        raise ValueError("Unexpected resource UID cache")
    files[".godot/uid_cache.bin"] = struct.pack("<I", len(entries)) + b"".join(entries)


def build(test=False):
    original = INSTALL / "umg.original"
    if not original.exists():
        original = INSTALL / "umg"
    binary = original.read_bytes()
    if hashlib.sha256(binary).hexdigest() != ORIGINAL:
        raise ValueError(f"Expected original Linux v0.1.1 at {original}")
    start, base, files = read_pack(binary)
    rebrand(files)
    for src in (ROOT / "src").rglob("*"):
        if not src.is_file() or src.suffix not in (".gd", ".gdshader", ".ttf", ".txt", ".png"):
            continue
        path = src.relative_to(ROOT / "src").as_posix()
        if path.endswith(".gd"):
            files.pop(path + ".remap", None)
            files.pop(path + "c", None)
        files[path] = src.read_bytes()
    if test:
        files["game_main.gd"] = files["main.gd"]
        files["main.gd"] = (ROOT / "tests" / f"{test}.gd").read_bytes()

    out = bytearray(binary[:start + base])
    index = bytearray(struct.pack("<I", len(files)))
    for path, data in sorted(files.items()):
        key = path.encode()
        key += bytes(-len(key) % 4)
        index += struct.pack("<I", len(key)) + key
        index += struct.pack("<QQ16sI", len(out) - start - base, len(data), hashlib.md5(data).digest(), 0)
        out += data
        out += bytes(-len(out) % 16)
    struct.pack_into("<Q", out, start + 32, len(out) - start)
    out += index
    out += struct.pack("<Q4s", len(out) - start, b"GDPC")
    # Keep the executable's section table consistent with the new pack size.
    sections, = struct.unpack_from("<Q", binary, 40)
    stride, count = struct.unpack_from("<HH", binary, 58)
    for offset in range(sections, sections + count * stride, stride):
        if struct.unpack_from("<Q", binary, offset + 24)[0] == start:
            struct.pack_into("<Q", out, offset + 32, len(out) - start)
            break
    else:
        raise ValueError("Missing embedded PCK section")
    if read_pack(out)[2] != files:
        raise ValueError("Pack verification failed")
    dest = ROOT / "build" / ("umg-test" if test else "UnlaTao")
    dest.parent.mkdir(exist_ok=True)
    temp = dest.with_suffix(".tmp")
    temp.write_bytes(out)
    temp.chmod(0o755)
    temp.replace(dest)
    print(f"{dest}: {len(files)} entries verified")


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--test", nargs="?", const="wardrobe", choices=("wardrobe", "language", "lan", "maps", "runs", "armory", "balance"),
                      help="build a game integration test (default: wardrobe)")
    build(args.parse_args().test)
