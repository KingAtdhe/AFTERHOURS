#!/usr/bin/env python3
"""Raise the baked roughness of Tripo characters so skin and cloth are not glossy.

The provider bakes a median roughness near 0.2 (wet). This shifts the green
channel of the packed metallic-roughness map inside the GLB, keeps its relative
detail, and mirrors the bytes to the map Godot extracted beside it.
Usage: python remap_roughness.py client/assets/avatars/*.glb
"""
import io, json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image

BASE, GAIN, LOW, HIGH = 0.66, 0.8, 0.55, 0.92

def remap(png: bytes) -> bytes:
    pixels = np.array(Image.open(io.BytesIO(png)).convert("RGB"))
    rough = pixels[..., 1] / 255.0
    used = rough[rough > 0.08]
    middle = float(np.median(used))
    if middle > 0.5:
        raise SystemExit("Roughness already remapped; refusing to apply twice")
    pixels[..., 1] = np.round(np.clip(BASE + GAIN * (rough - middle), LOW, HIGH) * 255)
    out = io.BytesIO()
    Image.fromarray(pixels).save(out, "PNG")
    print(f"  median roughness {middle:.2f} -> {BASE:.2f}")
    return out.getvalue()

def process(path: Path) -> None:
    raw = path.read_bytes()
    size = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + size])
    start = 20 + size + 8
    binary = raw[start:start + struct.unpack_from("<I", raw, 20 + size)[0]]
    texture = doc["materials"][0]["pbrMetallicRoughness"]["metallicRoughnessTexture"]["index"]
    image = doc["images"][doc["textures"][texture]["source"]]
    if image["mimeType"] != "image/png" or len(doc["buffers"]) != 1:
        raise SystemExit("Unexpected GLB layout")
    print(path.name)
    parts, offset, new = [], 0, b""
    for i, view in enumerate(doc["bufferViews"]):
        begin = view.get("byteOffset", 0)
        chunk = binary[begin:begin + view["byteLength"]]
        if i == image["bufferView"]:
            chunk = new = remap(chunk)
        view["byteOffset"], view["byteLength"] = offset, len(chunk)
        chunk += b"\0" * (-len(chunk) % 4)
        parts.append(chunk)
        offset += len(chunk)
    body = b"".join(parts)
    doc["buffers"][0]["byteLength"] = len(body)
    head = json.dumps(doc, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(head) + len(body))
        + struct.pack("<I4s", len(head), b"JSON") + head
        + struct.pack("<I4s", len(body), b"BIN\0") + body)
    extracted = path.with_name(f"{path.stem}_{image['name']}.png")
    if extracted.exists():
        extracted.write_bytes(new)

for name in sys.argv[1:]:
    process(Path(name))
