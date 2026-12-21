# Tripo GLB preparation

The H3.5 originals remain high-resolution master assets outside the mobile game. Export a separate baked, retopologized GLB from Tripo (2K PBR for mobile) and process that copy. Never put a five-million-triangle master into the Android build.

## Setup

Node.js 20+ and a package registry connection are required for the initial installation. Dependencies are locked and `node_modules/` is ignored. No Tripo account or credits are needed for local preparation.

From the repo root:

```sh
npm ci --prefix tools/tripo-assets
node tools/tripo-assets/test.mjs
```

## Decode, verify and import

```sh
node tools/tripo-assets/prepare.mjs '/path/to/raw-avatar.glb' \
  client/assets/avatars/female-avatar-mobile.glb \
  --max-triangles 20000 --max-texture 2048 --require-pbr --require-rig --require-animation \
  --animation-names idle,walk,run,wave,dance,sit --in-place-mixamo
godot --headless --path client -s ../tests/tripo_asset.gd -- \
  "$PWD/client/assets/avatars/female-avatar-mobile.glb" --rig --animation
```

For props, omit the rig and animation requirements; use a tighter triangle budget. `prepare.mjs` rejects external resources, non-triangle primitives, files above explicit budgets, missing requested data, binary-format errors and Khronos glTF validation errors. It removes `EXT_meshopt_compression` and `KHR_mesh_quantization` while checking that mesh/index counts, material map contents, joint data, inverse-bind matrices and animation sampler keyframes are retained. The output path must be fresh. It does not retopologize, reduce textures, rerig or fabricate missing animations.

If the Tripo export request specifies a known ordered list of baked animations, optionally pass `--animation-names idle,walk,...` with the exact ordered mapping to rename clips for the game's animation controller. Never guess the mapping. The verified 0.3.0 exports have raw names `idle.001`, `walk.001`, `run.001`, `wave_goodbye_01.001`, `dance_01.001`, `sit.001` in this order. The report includes old/new names and candidate root-translation track trajectories (node-local values).

`--in-place-mixamo` is optional and applies **only to the verified six-clip Mixamo export** (one `mixamorig:Hips` translation channel per animation, identity `Armature` transform). CharacterBody controls world movement, so walk/run subtract their linear XZ drift and initial offset to rest, preserving cyclic sway and all vertical motion; idle/dance pin XZ to rest. Wave/sit remain unchanged. The guard refuses unexpected rig, clip order, track layout, interpolation or large residual drift. It checks all unaffected tracks and verifies the exact permitted changes; includes before/after motion reports. The female and male raw clips traveled 1.565/1.399 units (walk) and 3.055/2.731 units (run); normalized maximum horizontal offsets are 0.035/0.031 (walk) and 0.058/0.052 (run). Original exports are not modified. Pinning dance avoids escaping the collision body but can limit the motion's ground stepping. Verify expected animations visually; skeletal deformation, scale, facing, material appearance, animation playability and performance remain separate checks.

Run Godot editor import after preparing new files, then use the game's tests. The standalone Godot asset test imports the GLB directly and reports mesh, triangle, texture, skeleton and animation counts. A successful desktop headless import is not Android performance certification.

## Android texture import

Godot extracts embedded JPEG/PNG maps on editor import. To configure Android-compatible ETC2 compression for these generated maps (and S3TC for desktop), run:

```sh
godot --headless --path client --import
python tools/tripo-assets/compress_imports.py client/assets/avatars
python tools/tripo-assets/compress_imports.py client/assets/furniture
godot --headless --path client --import
```

This resolves the actual embedded GLB material slots to extracted texture `.import` recipes (including opaque Tripo rig-export image names), enables mipmaps and distinguishes normal maps. Check that the generated recipes contain both `path.etc2` and `path.s3tc` and have `vram_texture=true`. This does not rewrite the PBR source textures. Validate runtime material references and directly load the Android ETC2 cache outputs:

```sh
for gender in female male; do
  godot --headless --path client -s ../tests/tripo_asset.gd -- \
    "$PWD/client/assets/avatars/$gender-avatar-mobile.glb" --rig --animation --mobile-textures
done
godot --headless --path client -s ../tests/tripo_asset.gd -- \
  "$PWD/client/assets/furniture/cloud-sofa-mobile.glb" --mobile-textures
```

All three assets passed this check with three unique 2048² ETC2 textures (including the normal and packed roughness/metallic maps), each asset's cache totaling 11,185,020 bytes including mipmaps. The two avatar GLBs contain respectively 18,010 and 18,451 triangles, 66 and 65 joints, and six timed clips. Blender 4.3.2 also imported both rigs and all six actions; Blender omitted one degenerate female triangle on import. Physical Android performance still needs device testing.
