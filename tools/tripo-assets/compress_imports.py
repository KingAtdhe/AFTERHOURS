#!/usr/bin/env python3
"""Prepare Godot-generated Tripo texture import recipes for mobile VRAM compression.
Run an editor import first to extract embedded maps, then run this tool on the
specific asset folder, then import again. Does not resample or modify image bytes.
"""
from pathlib import Path
import argparse
import json
import re
import struct


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path, help='Asset directory with extracted PBR maps')
    args = parser.parse_args()
    root = args.directory
    # Resolve each embedded GLB image from its actual material slot. Rig exports
    # can use opaque provider image names, while props typically use suffixes.
    pattern = re.compile(r'_(basecolor|normal|rm)\.(?:jpg|jpeg|png)\.import$', re.IGNORECASE)
    roles = {}
    for glb in sorted(root.glob('*.glb')):
        with glb.open('rb') as f:
            header = f.read(20)
            if len(header) != 20 or header[:4] != b'glTF' or header[16:20] != b'JSON':
                parser.error(f'Malformed GLB {glb}')
            data = json.loads(f.read(struct.unpack_from('<I', header, 12)[0]))
        for material in data.get('materials', []):
            pbr = material.get('pbrMetallicRoughness', {})
            for role, info in [('basecolor', pbr.get('baseColorTexture')),
                               ('normal', material.get('normalTexture')),
                               ('rm', pbr.get('metallicRoughnessTexture'))]:
                if info is None:
                    continue
                image = data['images'][data['textures'][info['index']]['source']]
                ext = {'image/jpeg': 'jpg', 'image/png': 'png'}.get(image.get('mimeType'))
                if not ext or not image.get('name') or not re.fullmatch(r'[A-Za-z0-9_\-.]+', image['name']):
                    parser.error(f'Unknown material image naming or format in {glb}: {image.get("name")}')
                recipe = root / f'{glb.stem}_{image["name"]}.{ext}.import'
                if not recipe.is_file():
                    parser.error(f'Missing extracted map {recipe}. Run Godot editor import first.')
                if recipe in roles and roles[recipe] != role:
                    parser.error(f'{recipe}: conflicting material roles')
                roles[recipe] = role
    for p in root.iterdir():
        match = pattern.search(p.name)
        if p.is_file() and match and p not in roles:
            roles[p] = match.group(1).lower()
    recipes = list(roles.items())
    if not recipes:
        parser.error('No Tripo PBR texture import files found. Run Godot editor import first.')
    pending = []
    for recipe, channel in sorted(recipes):
        image = recipe.with_suffix('')
        if not image.is_file():
            parser.error(f'Missing extracted texture {image}')
        original = recipe.read_text()
        settings = {'compress/mode': '2', 'compress/high_quality': 'false',
                    'compress/normal_map': '1' if channel == 'normal' else '2',
                    'mipmaps/generate': 'true', 'detect_3d/compress_to': '0'}
        edited = original
        for key, value in settings.items():
            edited, count = re.subn(r'^' + re.escape(key) + r'=.*$', key + '=' + value,
                                    edited, flags=re.MULTILINE)
            if count != 1:
                parser.error(f'{recipe}: expected exactly one {key} recipe setting')
        pending.append((recipe, image, original, edited))
    for recipe, image, original, edited in pending:
        if original != edited:
            recipe.write_text(edited)
            image.touch()  # trigger reimport while preserving texture contents
        status = 'updated' if original != edited else 'already configured'
        print(f'{recipe} {status}')
    print('Run godot --headless --path client --import, then verify both path.etc2 and path.s3tc.')


if __name__ == '__main__':
    main()
