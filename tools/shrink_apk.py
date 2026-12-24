#!/usr/bin/env python3
"""Pack an exported APK tighter without touching the content, then align and sign it.

    python3 tools/shrink_apk.py in.apk out.apk --build-tools $ANDROID_HOME/build-tools/36.1.0 \
        --keystore debug.keystore --alias androiddebugkey --password-env KEYSTORE_PASSWORD

Godot stores textures (.ctex) uncompressed. ETC2 still holds a lot of repetition: the
same bytes take about 40 percent less room deflated, and Android unpacks them while
reading. With `pip install deflate` (libdeflate) the same format comes out about two
percent smaller; without it the zlib of Python does the work.
"""
import argparse, os, subprocess, sys, tempfile, zipfile
from pathlib import Path

try:
    from deflate import deflate_compress
except ImportError:
    deflate_compress = None


class Whole:
    """libdeflate packs a file in one go; zipfile wants a compressor it can feed."""

    def __init__(self):
        self.parts = []

    def compress(self, data):
        self.parts.append(data)
        return b""

    def flush(self):
        return deflate_compress(b"".join(self.parts), 12)

# Android maps these straight into memory; they must stay stored and aligned.
KEEP = ("resources.arsc",)


def pack(source, target):
    before = after = 0
    usual = zipfile._get_compressor
    if deflate_compress:
        zipfile._get_compressor = lambda kind, level=None: Whole() if kind == zipfile.ZIP_DEFLATED else usual(kind, level)
    with zipfile.ZipFile(source) as old, zipfile.ZipFile(target, "w") as new:
        for item in old.infolist():
            if item.filename.startswith("META-INF/") and item.filename.endswith((".SF", ".RSA", ".DSA", ".EC", "MANIFEST.MF")):
                continue
            data = old.read(item)
            entry = zipfile.ZipInfo(item.filename, (1981, 1, 1, 1, 1, 2))
            entry.external_attr = item.external_attr
            entry.compress_type = item.compress_type
            if item.compress_type == zipfile.ZIP_STORED and item.filename.startswith("assets/") and item.filename not in KEEP:
                entry.compress_type = zipfile.ZIP_DEFLATED
            new.writestr(entry, data, compresslevel=9)
            packed = new.getinfo(item.filename).compress_size
            before += item.compress_size
            after += packed
    zipfile._get_compressor = usual
    return before, after


def same(a, b):
    """Every file must come out byte for byte as it went in."""
    with zipfile.ZipFile(a) as x, zipfile.ZipFile(b) as y:
        names = {i.filename: i.CRC for i in y.infolist()}
        return y.testzip() is None and all(names.get(i.filename) == i.CRC for i in x.infolist() if not i.filename.startswith("META-INF/"))


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("source")
    ask.add_argument("target")
    ask.add_argument("--build-tools", required=True)
    ask.add_argument("--keystore", required=True)
    ask.add_argument("--alias", default="androiddebugkey")
    ask.add_argument("--password-env", default="KEYSTORE_PASSWORD", help="environment variable with the keystore password")
    args = ask.parse_args()
    if args.password_env not in os.environ:
        sys.exit("set " + args.password_env)
    tools = Path(args.build_tools)
    with tempfile.TemporaryDirectory() as folder:
        loose, aligned = Path(folder) / "loose.apk", Path(folder) / "aligned.apk"
        before, after = pack(args.source, loose)
        if not same(args.source, loose):
            sys.exit("the packed file differs from the source")
        # -P 16: libraries that are stored must suit phones with 16 KB memory pages.
        subprocess.run([tools / "zipalign", "-P", "16", "-f", "4", loose, aligned], check=True)
        subprocess.run([tools / "apksigner", "sign", "--ks", args.keystore, "--ks-key-alias", args.alias, "--ks-pass", "env:" + args.password_env,
                        "--out", args.target, aligned], check=True)
    subprocess.run([tools / "apksigner", "verify", args.target], check=True)
    print("%.1f MB -> %.1f MB" % (Path(args.source).stat().st_size / 1e6, Path(args.target).stat().st_size / 1e6))


if __name__ == "__main__":
    main()
