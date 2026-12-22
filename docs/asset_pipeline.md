# AFTERHOURS asset pipeline

## Master asset policy

Use Tripo HD H3.5 (`v3.5-20261108`) with detailed geometry and 4096 × 4096 PBR textures for newly generated master assets. Use one original concept image per asset. Preserve a high-poly master and reference image independently from the game build. Do not use Smart Mesh as the master-generation model. Use Smart Low Poly only as a downstream retopology/baking operation when appropriate.

## Batch 02: avatars and starter furniture

The three 4K master GLBs were generated from the existing original reference images (no new variants). Tripo master IDs and authoritative triangle counts:

| Asset | Tripo model ID | Master triangles |
|---|---|---:|
| Female Studio character | `01a2994a-d425-757b-be5d-8692865fbbcb` | 4,940,522 |
| Male Studio character | `01a2994a-8b63-7685-92d1-c937cfa89c05` | 4,985,928 |
| Cloud sofa | `01a2994a-86a1-7d7b-a03c-1016fc2b9999` | 4,999,312 |

Runtime derivatives use Tripo `P-v3.0-20260909` retopology with baked textures (10,000-quad request per avatar, 5,000-triangle request for sofa), then biped Mixamo-compatible auto-rig for the human meshes. The six motion presets (idle, walk, run, wave, dance, sit) are retargeted to each character; the export order is verified against the clip names from each GLB. The sofa is static. Runtime exported PBR texture maps are 2048 × 2048. The high-poly source meshes are deliberately excluded from the Android build.

| Asset | Runtime triangles | Rig joints | Retarget clips |
|---|---:|---:|---:|
| Female Studio character | 18,010 | 66 | 6 |
| Male Studio character | 18,451 | 65 | 6 |
| Cloud sofa | 4,567 | — | — |

The original GLB exports use meshopt compression and quantized attributes. See `tools/tripo-assets/README.md` for reproducible decoding, texture and rig validation, and animation-name conversion. Keep the provider originals untouched. Treat all generated art as an asset requiring visual QA. Imported model roots are aligned to the actor's −Z direction and normalized in scale. Local gameplay's controller owns translation rather than animation root motion. Godot retains generated `.import` settings for mobile ETC2 and desktop S3TC compression. The `.godot/` cache is not source.

## Integration boundaries

Studio characters are local, fixed-outfit presentations. The previous modular avatar system remains available in the wardrobe under Custom and for all online sessions. Existing profile saves keep their original customizable look. New profiles select the female Studio character when available; the player can switch models. The woman has separate clothing (batch 04 below); the man does not yet. Face morphs and proportions are not supported. The multiplayer protocol does not sync Studio model IDs in this version. Never claim these as finished character customization or online character systems.

The sofa retains the old collision envelope, editable placement and local save layout. No property purchase or ownership service was added. The existing apartment visual serves as a fallback if the imported prop is unavailable.

## Release gates

Before releasing a build, run `bash tests/check.sh`, validate both real imported avatar scenes and all six clips, and confirm the sofa interaction. Test the APK on physical Android hardware, including memory, frame rate, touch input, lighting, animation deformation and collisions. A signed local test APK is not a production or Play Store release. A production signing key, public backend, moderation, creator-content rights review, and commercial use/distribution checks remain separate requirements. Preserve keys and private data outside source control. Provider credit charges are not reported by the connected Studio service; do not infer actual charges from reference prices.

## Batch 03: city props, accessories and surfaces

Ten props were generated from text with H3.5 detailed geometry and 4K textures, then reduced with baked Smart Low Poly and exported at 1024. `tools/prepare_props.py` sets real size, pivot and facing, removes doubled faces and corrects material values (the cotton cap arrived as 80% metal). It also lengthens the palm trunk. Masters stay in the Tripo account.

| Prop | Low-poly model ID |
|---|---|
| cafe_chair | `01a29c80-5efa-749c-8ebe-d6d6ebd02ef3` |
| cafe_table | `01a29c80-1de1-7d5b-8ea7-cd2ce4e56519` |
| dj_console | `01a29c80-720a-7b27-b3e8-5af09dd6de5b` |
| mannequin | `01a29c80-a14a-7e3b-bb3f-d6270360f036` |
| palm | `01a29c80-e34e-7898-ab82-f8b79f5ac8d8` |
| shrub | `01a29c80-b9c5-7462-859d-e1285beefbef` |
| sunglasses | `01a29c80-5ff8-7dbf-bc2a-f1a8c96a56c5` |
| cap | `01a29c7f-e835-73d0-8caa-6c8b64245631` |
| headphones | `01a29c80-ba93-7ba3-a72f-8d8797c69b24` |
| backpack | `01a29c80-3737-7e12-b5f3-bc304436c538` |

Surface images in `art/surfaces` were generated in ElevenLabs. `python tools/build_surfaces.py` writes the tiling textures and relief maps in `client/assets/surfaces`. `client/world/surface.gdshader` projects them in world space, so any box in the city shows them at real scale; `SURFACES` in city.gd maps colours to materials. Street furniture from `tools/model_street_assets.py` is now committed instead of being built during the APK export.

## Batch 04: clothing test

| Garment | Master | Low-poly model ID | Triangles in game |
|---|---|---|---|
| biker_jacket | `01a29cad-9c6a-7be2-9787-5b60b8859dda` | `01a29cb1-1c31-7ad4-9545-cf6931d02f0e` | 6,978 |
| wide_trousers | `01a29cae-414b-78ab-ad80-c992e1d437f0` | `01a29cb1-3cd2-794e-b4dd-cfc91682a07f` | 5,171 |

Generated as empty garments with standard geometry and 2K textures, then baked Smart Low Poly at 1024. `python tools/fit_garment.py <name> <decoded.glb>` places the garment, pushes it off the body, copies skin weights and writes the mask of body triangles it covers. `client/actor/garments.gd` leaves those triangles out while the garment is worn. The generated jacket arrived with a hole in the upper back; the tool closes it with a leather panel.

Limits: the characters have their original clothes modelled in, so a garment must cover at least what it replaces. Shorts, skirts and sleeveless tops need a new base body. Each garment is fitted to one character. `tools/repair_weights.py` corrected 10 hair points on the woman that were tied to distant bones.

### Second set

| Garment | Master | Low-poly model ID |
|---|---|---|
| hoodie | `01a29d31-4148-7d3b-ab9f-ff3c392d38f7` | `01a29d34-2d3f-7afd-b3c1-80edabcce801` |
| long_coat | `01a29d31-acbf-748b-b711-fba5791f71bc` | `01a29d34-6ed7-768f-9bcd-26880e0fb5e3` |
| cargo_trousers | `01a29d31-9b8c-7d04-b530-d2d64aa7dea8` | `01a29d33-fbc5-7cff-8f13-8e1361128879` |
| knit_sweater | `01a29d31-940a-7651-8aee-1404995da576` | `01a29d34-702e-77c2-bf79-e564a64fe2c0` |

The fitting tool now also straightens drooping sleeves and splayed trouser legs onto the limbs, removes the inside layer of generated clothes, fits tops over both trousers one layer at a time and lets a coat hang from both thighs. Under the hoodie and sweater her long hair is worn inside the collar.

## Batch 05: map models and rebuilt motion

| Prop | Low-poly model ID |
|---|---|
| coffee_machine | `01a29d5e-d83c-7e61-84d3-9549fc741e36` |
| bar_counter | `01a29d5d-e9e4-7153-9355-e1cd324637d1` |
| food_cart | `01a29d5f-0d17-76f7-9983-45607d008b07` |
| scooter | `01a29d5f-258e-793c-9814-e44d0f6c0f35` |
| fountain | `01a29d5e-cd21-7a74-a480-38b6131a0fd5` |
| arcade_machine | `01a29d5e-58ba-7491-9d1d-499a187cc770` |

Standard geometry, 2K masters, baked low poly at 1024. The arcade picture is drawn by `tools/prepare_props.py`; the water is `client/world/fountain.gdshader`. Metal/roughness maps of props and garments import at 512.

`tools/fix_motion.py <original export> <output>` rebuilds three clips in the character GLBs: the run (trunk lean reduced, calmer arms, same legs), the wave (standing idle with a waving right arm instead of the seated gesture) and sitting (upright loop with hands on the thighs). For a new export, apply `tools/repair_weights.py` first; never run fix_motion on its own output. `imported_model.gd` plays walk and run at the pace of the planted foot (1.18 and 4.25 m/s at normal playback) and keeps the stride in step when changing between them. Walking speed is 1.75 m/s; the old 2.15 made the feet skate.
