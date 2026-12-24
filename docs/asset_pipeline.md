# AFTERHOURS asset pipeline

> The parts below about garments, shoes, hair, faces and the Studio characters are history: since round four everybody is a whole person, see `round4_people.md`. The tools named there are in the git history (before 60e2212).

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

Studio characters are local, fixed-outfit presentations. The previous modular avatar system remains available in the wardrobe under Custom and for all online sessions. Existing profile saves keep their original customizable look. New profiles select the female Studio character when available; the player can switch models. Both have separate clothing (batches 04 and 06 below). Face morphs and proportions are not supported. The multiplayer protocol does not sync Studio model IDs in this version. Never claim these as finished character customization or online character systems.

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

Limits: the characters have their original clothes modelled in, so a garment must cover at least what it replaces. Shorts, skirts and sleeveless tops need a new base body. `tools/repair_weights.py` corrected 10 hair points on the woman that were tied to distant bones.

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

Standard geometry, 2K masters, baked low poly at 1024. The arcade picture is drawn by `tools/prepare_props.py`; the water is `client/world/fountain.gdshader`. Metal/roughness maps of props and garments import at 256 and 128.

`tools/fix_motion.py <original export> <output>` rebuilds three clips in the character GLBs: the run (trunk lean reduced, calmer arms, same legs), the wave (standing idle with a waving right arm instead of the seated gesture) and sitting (upright loop with hands on the thighs). For a new export, apply `tools/repair_weights.py` first; never run fix_motion on its own output. `imported_model.gd` plays walk and run at the pace of the planted foot (1.18 and 4.25 m/s at normal playback) and keeps the stride in step when changing between them. Walking speed is 1.75 m/s; the old 2.15 made the feet skate.

## Batch 06: a wardrobe for both characters

| Item | Master | Low-poly model ID |
|---|---|---|
| denim_jacket | `01a29dd4-4afe-7a60-898e-09acfe7f7a49` | `01a29dd5-bc25-76eb-b80f-6376e1a869aa` |
| straight_jeans | `01a29dd4-066c-7536-9f24-176e99052b8a` | `01a29dd5-b011-7665-a637-3df77ca9361c` |
| varsity_jacket | `01a29ddb-1a7f-7e81-a41a-fbaa94bc987b` | `01a29ddd-3c01-7e3c-856e-10158fea335a` |
| blazer | `01a29dda-d919-78bc-94f8-83d27e7748c5` | `01a29ddc-dcee-72d4-ab55-81526b687902` |
| oxford_shirt | `01a29de0-5e15-7df8-a48d-ec6aa90456b7` | `01a29de5-750d-7009-91b7-bb9233b4d120` |
| joggers | `01a29de0-9656-7dee-8c2a-a03823e50986` | `01a29de5-54f8-75df-b1b2-a3b1e615b328` |
| beanie | `01a29deb-334d-7238-bbcd-cd7d111c34d3` | `01a29df4-b788-71b0-a70f-7a99ad98989c` |
| crossbody_bag | `01a29deb-5608-79b7-94f2-498951b9c3c4` | `01a29df4-5eea-795e-a0ea-1e7be921c169` |
| watch (rejected: dial lay on top of the strap loop) | `01a29dff-0c22-7aac-8856-2d2b7125ef7e` | `01a29e0c-9dd3-7e80-bc1f-7c720628b99d` |

`python tools/fit_garment.py <name> <decoded.glb> female|male`. Recipes are written once, in the woman's space. For the man the placed garment is carried over by matching joints (`HIS_Y`, `HIS_Z`), widened over chest and arms and pushed off his own body; `MALE` holds the few keys that differ. Fit `wide_trousers`, `cargo_trousers` and `leather_trousers` first: tops are fitted over them. New steps: `unseen` drops the lining by how much open space lies in front of it, `fine` relaxes folds and smooths shading across texture seams (this removed the specks in the sweater and the blocky hoodie cuffs), `sit` stores a seated shape as a blend shape that lies on the legs. `local_avatar.gd` blends it in while sitting, for all trousers and the long coat.

Colours: `ITEMS[id].cloth` is the colour a garment was made in and `colors` its other colourways. `client/actor/cloth.gdshader` exchanges them at draw time on the same mesh and texture and leaves other hues (cream sleeves, buttons, stitching) alone within `keep`. The choice is saved per garment id in `profile.dyes`; the key `hair` tints the Studio characters' hair inside the area painted by `tools/hair_mask.py` (`client/assets/avatars/*-hair.png`). The man's sideburns, beard and the inside of his forelock keep their natural colour.

`tools/model_accessories.py` models the round glasses, watch and necklace in Blender. The crossbody strap is made in `accessories.gd` from the outline of whatever the character wears. Under a cap or beanie the part of the head above the brim is left out, so no hair comes through; it is put back when the hat comes off.

`client/ui/wardrobe.gd` is the wardrobe screen and `client/ui/thumbs.gd` renders its pictures from the real items, one per frame, kept for the session.

## Size and memory

`python tools/optimise_assets.py` runs after every new model, then import again; `tests/check.sh` runs it with `--check`. GLBs name the picture files beside them instead of carrying a copy, both fits of a garment share one set of pictures, everything seen in 3D is ETC2 on phones, relief is 256 (1024 on the Studio characters, 512 on the sofa), metal/roughness 256, on garments 128. Colour gets the size in `tools/picture_sizes.json`; run `python tools/optimise_assets.py --measure` after adding garments or props (needs numpy and Pillow), then the tool again without it. People made in one piece (`people/whole`) import at 1536. The files in the repository stay at full size, only the import is smaller.

Measured on 22 Dec 2026 with `godot --headless --path client --export-pack Android out.zip`: 256.7 MB of game data before, 134.2 MB after; compressed as in an APK 223.7 MB before, 88.5 MB after. Texture memory in Downtown (desktop driver, S3TC instead of ETC2, same sizes) 382 MB before, 104 MB after. The APK adds the engine for two processor types on top of this.

## Batch 07: second wardrobe set

| Item | Master | Low-poly model ID |
|---|---|---|
| ankle_boots | `01a29e9f-1afe-7e9c-ab57-d7293fed8a15` | `01a29ea0-c77c-7415-ba53-5c0fb8af8392` |
| puffer_jacket | `01a29e9f-34e6-7cbd-a2d7-2573b9b15eb6` | `01a29ea0-920f-77e6-9626-6d8adc078843` |
| turtleneck | `01a29ea9-064c-7b4b-a457-6ded70479433` | `01a29eab-69a9-7d86-b506-f55877c04a79` |
| leather_trousers | `01a29ea9-bc01-7b34-a240-dcf70e27f30f` | `01a29eb1-9019-7b26-bf9d-4fd6b2bcb31b` |
| suede_sneakers | `01a29eac-b11b-7693-b4d6-a6e6e223ff0b` | `01a29eb1-87f9-773f-ab96-bc643d626513` |
| trench_coat | `01a29eb6-c94a-73fb-b65e-321550733c41` | `01a29eb9-b968-7d67-b1ab-99ab0220e1f2` |
| bucket_hat | `01a29eb6-615a-72ea-afcf-76b30b376fd5` | `01a29eb8-c1f6-7540-9abb-eb75b9e35185` |
| shield_sunglasses | `01a29ebb-0be6-7941-b9e3-972fdfcf6e75` | `01a29ebc-bc7f-73c5-ad12-91871f9e76ac` |

Shoes are a third clothing slot. One generated shoe becomes a pair on the character's own feet; the mask leaves out the modelled-in trainers, and a boot shaft is left out under separate trousers. All sleeves now end at the wrist, so a watch sits just outside them. `closed` tops leave a necklace off. The strap of the crossbody bag is skinned like the trunk.

Street 01 was reduced from 51,716 to 20,141 triangles with `tools/lighten_street.py`; the full model is `client/actor/street.glb` at commit `62224af`.

## Checking clothes in motion

`tools/check_clipping.gd` draws a dressed character in every clip and emote (four moments, three angles) with one flat colour per layer; `tools/check_clipping.py` counts where a lower layer shows inside the cloth over it and where a hand sank into clothes, worst view first. The header of each file explains the jobs file. A patch under about 40 pixels is usually a hem or a hand lying on cloth, not a fault. The measure only points: always look at the views it lists.

Three things in the game keep layers apart: the masks (`<who>_<garment>_mask.png`), `Garments.SLIM` (what lies under a top is drawn a little thinner) and `client/actor/arm_room.gd` (turns the arm at the shoulder so hands stay outside coats and trousers).
## Batch 08: people of one's own

`client/actor/person.gd` holds the choices and builds a person: `profile.person` = `{face, skin, eyes, hair, tint, makeup, beard, shape, height, tune[6]}`, `{}` is the Studio character exactly as before. `ui/creator.gd` edits it. Everybody shares one body and one head topology (woman and man differ only in the places of the points), so masks, make-up, beards, blink, smile and the six sliders fit every face.

| Source (Tripo H3.5, 4K) | Model ID | Used for |
|---|---|---|
| woman in base layer | `01a29ee6-38c0-75fd-8dd8-0c76c6d3cda9`, quad low poly `01a29ef0-229f-75af-91bf-4da70fb76a16` | body of everybody |
| man in base layer | `01a29eeb-c5bb-75b8-99dd-d027fba93186` | the man's shape, one face |
| two women's heads | `01a29eec-3ee2-7c31-9be0-2f5dd4e63642` | head topology, faces |
| two more women's heads | `01a29ef3-58ce-75ca-882e-abe5f9855f2c` | not used yet: generated with the last credits, never exported |

The tools read and write `$PEOPLE_SOURCE/raw` and `/build` (default `/home/claude/src3d/people`, outside the repository). Order: `people_fit.py` (bodies onto the Studio skeletons), `people_head.py` (head with loops round eyes and mouth, laid on every head), `people_uv.py`, `people_paint.py` (skin without its tone), `people_build.py` (weights, `people/*.glb`), `people_faces.py` + `build_people.gd` (`people.res`), `people_hair.py` + `build_hair.gd`, `people_clothes.py` (clothes cut from the body), `people_covers.py` + `build_covers.gd`. **After any garment was added or fitted anew, run the last pair again**, `tests/person.gd` notices when it is missing. Then `optimise_assets.py`.

Figures (slim, athletic, curvy, plus size) are factors per bone worked into the bind poses of the skin that body, clothes, hair and straps share. Garments with `"person": true` need the new body and are not offered to the Studio characters.

`people_thin.py` folds points together where a surface is flat, without moving the ones that stay; body, scalp and own clothes go through it while they are made, and running it alone treats the heavier bought garments once. After fitting one of those anew, run it again, then `people_covers.py` and `build_covers.gd`.

## Batch 09: clothes for people of one's own (`tools/fit_person.py`)

Recipes are in `tools/person_recipes.py`; decoded models are read from `$CLOTHES_SOURCE` (default `/home/claude/src3d/clothes`). `python tools/fit_person.py <name>` fits both bodies in a few seconds, `... <name> profile` prints the outline a recipe is written from. The man's fit follows the shared points of the two bodies. These garments are not offered to the Studio characters.

- Generated skirts are torn double layers, so everything with `skirt` in its recipe is woven anew: rays from all round pick up the shape, colour and relief, and one clean surface with even rows replaces the original. A dress keeps its bodice above `cut`.
- Skirts have two seated shapes, for a chair and for the ground (`tools/dump_pose.gd` writes the pose for the second one); `local_avatar.gd` blends them in.
- Tops with `over` stay outside the widest waistbands. `shirt` puts a plain front under an open jacket. In `garments.gd`, `skin` leaves out the top half of the base layer under a lower neckline.
- Afterwards: `people_covers.py`, import, `optimise_assets.py`, import, `build_covers.gd`.

| Party set | Master | Low-poly model ID |
|---|---|---|
| sequin_dress | `01a2a1b0-a965-7ce4-83ed-73f8e85c826e` | `01a2a1b1-ce8a-7a34-9691-687c009f4e4c` |
| velvet_jacket | `01a2a1b0-e123-7b0f-9c40-c183a2d521d5` | `01a2a1b2-1353-7edd-90fb-68bde06b70e8` |
| satin_shirt | `01a2a1b3-bea5-728f-a67f-2ef51c5b73a8` | `01a2a1b4-db47-77f1-8557-6ee2096bb3af` |
| brocade_top | `01a2a1b4-4602-7495-9e4b-354c46f14f54` | `01a2a1b5-3233-70ec-9b1b-70941f0d024c` |
| satin_skirt | `01a2a1b7-3725-7c87-bab3-acb9100deac6` | `01a2a1b9-5827-7214-a1a8-c25da027a18b` |
| evening_gown | `01a2a1b8-a6f8-796d-824a-91f1bd67a3b1` | `01a2a1b9-dce9-7aa3-8865-63b8582689a0` |
| tuxedo_trousers | `01a2a1bc-32e2-7194-bfbd-2453b4d60f11` | `01a2a1be-4d01-792f-868f-cf66a68e7435` |
| waistcoat_shirt | `01a2a1bc-9e76-7b69-9647-a850f3e1ad11` | `01a2a1be-0654-7115-80d0-2846e1d7dbf7` |

| Everyday set | Master | Low-poly model ID |
|---|---|---|
| flannel_shirt (its check is painted by the tool, the generated back was smeared) | `01a2a1c3-1a1b-718e-a186-919002a76f11` | `01a2a1c4-b894-75ef-987f-499c9fe6f8ee` |
| chunky_cardigan | `01a2a1c3-0195-7518-bca4-369e17752284` | `01a2a1c4-f3b3-7b32-b584-c0979d59d57b` |
| flared_jeans | `01a2a1c6-a022-7ac7-af60-674d678c9802` | `01a2a1c8-99e8-79cf-9cba-33d7ad79afd3` |
| corduroy_skirt | `01a2a1c9-99cd-723e-8bfe-5d6053dc3e2b` | `01a2a1cb-306f-7101-87ae-64a5f8944af5` |
| shirt_dress | `01a2a1ca-6454-7c5e-9491-c02ca28dc7f7` | `01a2a1cf-dbf2-7834-9137-31a1118afaa5` |

`legs` in garments.gd: a whole garment with trouser legs, so boot shafts go inside. `dye` in a recipe changes the main colour once, `him` holds keys for the man only, `hood` hides the nape under a hood, `drop` leaves out parts of the original (glove tips, a second hem). `tools/print_cloth.py [garment]` paints patterns; run it again after the garment was fitted anew. `tools/seat_boots.py` moved the shafts of the Chelsea boots over the ankles.

| Everyday and winter | Master | Low-poly model ID |
|---|---|---|
| polo_shirt | `01a2a1e4-609b-741f-9545-0318da6aaebd` | `01a2a1e6-b324-7269-a108-e810bf61ec24` |
| denim_skirt | `01a2a1ed-0171-7825-ba20-5704618b16fd` | `01a2a1f1-fe3c-7a3e-abd9-5e02f2b433fc` |
| dungarees | `01a2a1f2-040b-789f-aab0-4beadfaa34f2` | `01a2a1f3-bcac-7078-8bd6-e69426938355` |
| parka | `01a2a1f4-b90d-7c12-b834-49317bc50c73` | `01a2a1f5-e304-7b13-9d78-009f461938dc` |
| aviator_jacket | `01a2a1f6-e754-7df6-b825-8c266d2b8984` | `01a2a1f8-478d-75c1-ae5b-d6f0f658ec8c` |
| ski_suit | `01a2a1f7-923e-736e-91f9-ab4ecebe39f9` | `01a2a1f9-285b-723d-8378-96fcbb3afbe6` |
| knit_dress | `01a2a1fa-091d-77e2-b152-a6f1eb3ba62b` | `01a2a1fb-e1fc-77b6-a4b0-9b6fdb115386` |
| fur_coat | `01a2a1fc-5e5c-7664-95e6-ca2a8333a5cb` | `01a2a1fd-8c18-7839-8298-3c72826e05c0` |
| quilted_vest | `01a2a1fe-0889-779c-9a60-1373cf32d0a2` | `01a2a200-331f-7369-90d6-fbe9a5565eb6` |
| corduroy_trousers | `01a2a202-a5ee-7aea-93ca-0d53b15f31ca` | `01a2a204-7b2c-7d54-8128-d2f5af99744e` |

More recipe keys: `blocks` repaints a colour-blocked picture (pairs of old and new colour, `depth` for the folds), `lining` removes a dark lining that comes through behind the neck, `pockets` (low, high) mends seams that gape when the hip bends, `sit` on a long top gives it a seated shape. Armpits of sleeved tops are mended for all. `tools/people_covers.py` keeps the small of the back under trousers and skirts, because the waistband stands off when somebody sits.

| Summer, sport, work, special | Master | Low-poly model ID |
|---|---|---|
| camp_shirt | `01a2a212-f286-7e71-80e1-336f21ed9c7e` | `01a2a288-9d4f-7432-8fe2-ac715a7150b6` |
| sun_dress | `01a2a213-dd3d-71e1-82d9-3af6969d38f0` | `01a2a288-fb67-79dd-bc72-d13be9c8638b` |
| swim_shorts | `01a2a28a-54ef-7c66-b56b-90bfcb11c6cb` | `01a2a28d-1044-7e12-96cd-108a1a51ea45` |
| swimsuit | `01a2a28b-8791-7f2b-95ac-1c406cc5771a` | `01a2a28c-d633-78e5-b808-ad339a561e2d` |
| linen_trousers | `01a2a28e-c7bc-7228-8904-0675472ea36a` | `01a2a290-3cbf-716d-93b2-e7378dc6cd5d` |
| linen_vest | `01a2a28f-2e6c-7de7-8b1e-c888ea824420` | `01a2a28f-d4a4-7f0c-b4e6-5bb9634a80cd` |
| wrap_skirt | `01a2a294-b027-7d23-9ea7-c4f39c52a878` | `01a2a296-9916-7c50-867d-c072bd26e0d6` |
| track_jacket | `01a2a294-4cc7-7a5d-9553-9acbb1d75947` | `01a2a295-4fb2-7adb-856b-4917f51ec65b` |
| track_trousers | `01a2a298-bce1-7551-b645-8aa54fa0d703` | `01a2a29b-4706-797b-8ffc-179af529a4b1` |
| big_tee | `01a2a297-81cb-78b9-a613-2653ce498de4` | `01a2a299-5835-7bc8-8c27-d44221a2cded` |
| windbreaker | `01a2a29b-0a79-7dce-a701-c2bdd650f612` | `01a2a29c-7c50-79c3-a3b1-4678ad297661` |
| baggy_jeans | `01a2a29d-4e50-7e28-ad49-73871448f917` | `01a2a29e-6465-787a-9c94-17755d719b86` |
| suit_jacket | `01a2a2a3-8361-7776-afe3-430c354f3f66` | `01a2a2a4-a73d-74b8-b6e5-0a7b1d54611c` |
| pencil_skirt | `01a2a2a3-36da-77ca-8ce9-57b826da8990` | `01a2a2a4-92c3-788a-8463-e2402a27db5e` |
| jumpsuit | `01a2a2a6-efd5-7c91-8302-dc480394b630` | `01a2a2a7-d773-75c4-bf86-4d2368275d75` |
| chef_jacket | `01a2a2a8-925a-72a3-8db7-42a5adc217b1` | `01a2a2aa-5038-7ee6-83df-27b4c4bd6363` |
| pyjama_shirt | `01a2a2ab-2e64-710f-a841-523759031563` | `01a2a2ac-75c4-71b1-bd12-3abab46a1409` |
| pyjama_trousers | `01a2a2ad-e658-72c9-b418-96b0d4a90484` | `01a2a2af-db7b-7117-a63f-b4a46f050990` |
| long_tunic | `01a2a2ac-5559-7ad5-b0ec-f2f05abd5ac3` | `01a2a2ae-0385-7eab-8f76-6cfefd474b7c` |
| wedding_gown | `01a2a2b0-a6ad-7c1c-88fa-339b16d06907` | `01a2a2b2-1853-7e65-bf29-f086af9b41d2` |
| dressing_gown | `01a2a2b2-a366-7f15-bca5-dc7987b9d9b3` | `01a2a2b4-cd4e-7d81-acbb-b574edbe4c21` |

## Batch 10: heads and hair

`tools/people_marks.py draw <name>` photographs a generated head from the front; `find <name>` (Python 3.12 with mediapipe 0.10.x, which carries its model: `uv pip install "mediapipe<0.10.30"`) finds eyes, lips and nose and writes tools/people_marks.json. `tools/people_more.py <name>:<female|male> ...` lays the shared head topology on it and paints its skin, without touching the faces already made. Add the face to FACES in people_faces.py and person.gd, run people_faces.py and build_people.gd. All men share one skull and all women another, so hair and hats fit everybody.

`tools/people_wigs.py [name ...]` sets a generated wig on the head (WIGS: size, place, opening for the face), pushes it out of head and shoulders, turns pieces that are inside out, closes small holes, thins it to 4800 triangles, adds it to hair.bin and keeps its picture without colour (`client/assets/people/wig_<name>.png`, drawn by person_wig.gdshader). Run people_hair.py first when hair.bin is missing. THICK in person.gd lists the tops under which long hair stays inside; accessories.gd presses hair to the head under a brim.

| Head | Tripo model | Head | Tripo model |
|---|---|---|---|
| kwame | `01a2a2d5-add5-751c-ab5c-85532724942e` | jun | `01a2a2d5-c709-750e-bdf6-7443aafa01ed` |
| rashid | `01a2a2d8-c1ec-77ef-8441-7a44fab4cc7b` | priya | `01a2a2da-619e-7625-b33d-191367c9f259` |
| nilda | `01a2a2db-c1d1-71ad-81d7-13b8f6ac61c8` | marco | `01a2a2dc-83c4-787e-9cd3-7fd743ea465b` |
| anton | `01a2a2dd-fc66-7038-948e-6a56f5d9ecc1` | lucia | `01a2a2df-3f25-7776-b827-f17cd19e29bf` |
| signe | `01a2a2e1-130d-7d00-b590-79ee8a0c13f4` | farah | `01a2a2e2-f966-7dbe-8ab6-347501b71a6d` |
| samuel | `01a2a2e6-90cb-78d2-9885-1079af1e1283` | ingrid | `01a2a2ea-59fb-7bf1-8987-6ba6cbfff99c` |
| arjun | `01a2a2fe-fd03-7511-823e-67d3baa15879` | mateo | `01a2a302-289a-736d-970b-2c395f954a12` |
| elias | `01a2a302-4816-70c8-9fc1-edc4face58f1` | zola | `01a2a304-9039-77aa-9505-e6641711db44` |
| tomas (shown as Manu) | `01a2a304-3de3-7667-a75a-2883b744bc88` | | |

| Wig | Low-poly model | Wig | Low-poly model |
|---|---|---|---|
| waves (long) | `01a2a2e4-c7be-79a2-b076-21edafacf6c2` | bob | `01a2a2eb-2f88-7512-91d9-ecb91019ebe3` |
| crop | `01a2a2ee-ec76-752a-b7aa-e78706013ed0` | ponytail | `01a2a2ee-c575-7683-a109-32b9a053b1da` |
| long (straight) | `01a2a2f3-008b-7d5d-95bd-68ea7b39f166` | braids | `01a2a2f6-1710-7a62-a445-ff800057685e` |
| swept | `01a2a2f6-7433-78dd-95a0-25694cb3eaf1` | bun | `01a2a2f8-e1ba-79b4-ac69-3f952cc1fbe5` |
| pixie | `01a2a2f9-8b30-7775-8395-39ac8ee001e0` | locs | `01a2a2fc-4f5e-72e0-a2f9-cc162745c534` |
| taper (gent) | `01a2a2ff-4a2d-76b4-bbf7-562479ba7257` | curls (afro) | `01a2a312-fc89-788a-ac46-ed62bcf6a8c6` |

## Batch 11: shoes, small things, skin

`tools/fit_shoes.py <name>` makes a pair out of one generated shoe on the bare feet of both bodies (SHOES in tools/person_recipes.py: size, height, `heel` flattens a heel, `plain` paints over an invented emblem, `half` takes one shoe of a pair that arrived together). Then people_covers.py, optimise_assets.py, import, build_covers.gd. `tight` in garments.gd: legs that go into tall boots, `tall`: where those legs end.

`tools/model_accessories.py` also models the square, cat-eye and pilot glasses, earrings, bead necklace, bold chain, bracelets and the sport watch. `tools/prepare_props.py` turns the straw hat the right way up with a new ribbon, and levels the beret.

`tools/people_skin.py` draws tattoos, nails, freckles and the field of vitiligo as masks (body_marks, head_marks, ink_a, ink_b). MARKS, INK and NAILS in person.gd name them; three new keys of a person (`marks`, `ink`, `nails`), empty in older saves.

| Model | Master | Low-poly model ID |
|---|---|---|
| loafers | `01a2a377-2acb-7016-8dd8-114ea4228b52` | `01a2a378-fef4-7967-a7d0-1e4da0dacdab` |
| runners | `01a2a377-6d12-7aaf-a380-626e4af9092c` | `01a2a379-0b56-77ae-87e2-9d4a1ef3b646` |
| high_tops | `01a2a37b-954d-78a6-800a-f95102efe374` | `01a2a37d-3245-7032-bcad-83dd408149e2` |
| hiking_boots | `01a2a37b-a848-7d0a-b725-ecb6426225a2` | `01a2a37d-7909-7bd6-be0e-bf74a705b43f` |
| ballet_flats | `01a2a380-b03b-7149-b41d-377e387636e2` | `01a2a382-074c-7a36-b325-e41d3dbb56f0` |
| knee_boots | `01a2a387-9c1c-71cd-be67-d3f634299d8a` | `01a2a389-3e7f-7c99-9f62-6985da638e35` |
| oxfords | `01a2a390-070e-7a6a-941d-1f796947bf06` | `01a2a391-9df0-7056-adc0-e6a33350df29` |
| sun_hat | `01a2a386-d373-7084-bf96-09abdb8eda89` | `01a2a388-1501-727a-bb92-fb1f7a0ac93b` |
| fedora | `01a2a386-ddce-795b-bf85-f2e7a9fc95d3` | `01a2a389-2933-774e-bead-34177181c499` |
| beret | `01a2a38c-3010-71f6-bcda-2a2ae038f5ea` | `01a2a38d-a12a-7598-9225-ec286017e869` |
| moon_bag | `01a2a38b-9c04-7870-b1fb-9425bd5de805` | `01a2a38d-9365-7eed-8b50-c6d26c5c565b` |

## Batch 12: homes

Generated pieces go through `tools/prepare_props.py <folder> [names]` (PROPS: size; TURN; HIGH; PLAIN paints over invented lettering; FILL puts a sheet behind woven panels with holes; `finish_furniture` for single repairs such as the star of the festive tree). Nineteen pieces are modelled by `tools/model_home.py` on the shared atlas. Seat heights: measure the cushion, tests/home.gd compares. Then import, `tools/render_icons.gd`, `tools/export_catalogue.gd`. `tools/make_piano.py` synthesises the piano phrases and the purring; `world/screen.gdshader` holds the television channels, `world/peaks.gdshader` the mountains.

| Model | Master | Low-poly model ID |
|---|---|---|
| chesterfield | `01a2a3b6-920e-70ec-992d-c70acdcdea08` | `01a2a3b8-9c0f-72f0-a0e3-0ee6930a740e` |
| peacock_chair | `01a2a3b6-f2c0-7a8c-99ff-8d20b230d272` | `01a2a3b8-9eb4-75ab-a40b-203fc1cc6529` |
| piano | `01a2a3bb-399a-735e-bf10-11cfdde41e1a` | `01a2a3bc-4095-714d-93ba-7f64e5b1ab29` |
| bathtub | `01a2a3ba-d319-7074-ba5d-4be137797585` | `01a2a3bc-4b56-74a2-b2cd-8ea55d2d0cf6` |
| gaming_desk | `01a2a3be-1a25-7e50-b84e-2f4c837559e1` | `01a2a3be-aded-7105-ab28-2982823ff981` |
| gaming_chair | `01a2a3be-5d0e-77d1-ae9d-a069b13b22b5` | `01a2a3c0-aae5-77ca-ab8e-f0a40051ce46` |
| fridge | `01a2a3bf-c5f3-7c53-a135-073233b86808` | `01a2a3c2-30df-7478-84c2-64db2e9a08a6` |
| stove | `01a2a3c1-1fcf-72f8-a33e-d58535682bd8` | `01a2a3c2-285e-70f7-a70f-d00f63f97370` |
| ladder_shelf | `01a2a3c3-ae87-7254-916b-1e7a553b91ad` | `01a2a3c6-0cc7-74d9-b84a-b2849f37157e` |
| washstand | `01a2a3c5-9562-776d-9fb4-9ff3c682a3d2` | `01a2a3c6-bedc-765f-aec0-f697629a5783` |
| fireplace | `01a2a3c8-4033-7442-8c64-04a03d5d6491` | `01a2a3cb-8a44-7f25-b38e-b542248c629b` |
| shell_chair | `01a2a3cb-2d97-739a-bf5c-1c4b5c93cd4d` | `01a2a3cc-e5e6-790b-adc6-16a21df86e2a` |
| glam_bed | `01a2a3cc-db9f-7ef2-a7e9-98efd6476dbc` | `01a2a3cf-62d1-71e3-a0da-adaf8dba86f6` |
| snow_fir | `01a2a3cf-f89c-7aab-b343-58c81dc10e8e` | `01a2a3d1-17ed-71f9-b517-495d6cf04540` |
| xmas_tree | `01a2a3d2-4fe4-7615-a25e-d5487ce0c269` | `01a2a3d3-d0cb-7e66-ab2c-ec6d81200ba2` |
| drum_kit | `01a2a3d6-7c29-7c16-980f-1c05531f7959` | `01a2a3d8-31b4-72c9-9104-e0ba72226aad` |
| orange_sofa | `01a2a3d4-3986-7a9c-aeb6-7f4ff30ef846` | `01a2a3d7-bf76-7929-837d-f930b5eb5c12` |
| ball_chair | `01a2a3db-4cd4-7623-a84a-15649f2f715b` | `01a2a3dd-873c-75c9-bd69-739bef35a586` |
| sleeping_dog | `01a2a3db-1dd3-747f-a31d-7248a6ed92c2` | `01a2a3dd-899a-72e7-8435-e7c686459ea3` |
| sleeping_cat | `01a2a3df-52f0-73c1-b3a4-5ef03e8f4d0e` | `01a2a3e1-0d82-70ed-bfa7-bf52b17b7b32` |
| egg_chair | `01a2a3df-9f9c-7be2-abeb-84e20858f82c` | `01a2a3e0-50d7-7319-a062-58590ca4c088` |
| hammock | `01a2a3e4-da83-774b-93cc-edbb925c9fc8` | `01a2a3e7-681d-7527-b78c-a061830ff324` |
| guitar | `01a2a3ea-3e5e-7455-95c7-b91480a7be4d` | `01a2a3eb-f552-7f3f-8043-773cba242359` |
| monstera | `01a2a3eb-013d-7ada-9a46-de359795547b` | `01a2a3ec-9a56-71e0-bea5-a5a5febb384a` |

## Batch 13: the look of the people

`tools/face_regions.py head.json` paints lips, cheeks and eyelids of head_regions.png; the dump is made by `tools/dump_head.gd`. No generated models in this batch.

## Batch 14: bodies

Two detailed generations, no low poly; the shared surface is laid on them by `tools/people_body2.py`.

| Body | Model |
| --- | --- |
| woman | `01a2a485-0e20-7895-a4f1-b19b7da3e3ed` |
| man | `01a2a485-34a3-7ccb-8b72-794352390992` |

## Batch 15: whole people

One picture each (ElevenLabs flow fODlGuFwUEUQPdcW7AnZ, gpt-image-2.5-sunburst, 2:3, 2K, our own first style picture as reference for the rendering only), then image to model (HD v3.5-20261108, texture detailed), smart low poly 20000 with bake, rig (biped, mixamo), export at 4096. `tools/whole_people.py`, `tools/pack_whole.gd`.

| Person | HD model | Rigged low poly |
| --- | --- | --- |
| yuna | `01a2a509-8219-7aee-8975-0347462c83e6` | `01a2a50e-28ce-748b-a07c-46d6d2d1b007` |
| kai | `01a2a509-74f0-70c0-a390-bb5758f6afb1` | `01a2a50f-dda3-76a0-bd77-fd1903a3cadb` |
| leon | `01a2a50f-7820-750e-a716-bbf51f6480af` | `01a2a512-4d1d-7693-a8ac-d6a23ed7fddf` |
| nadia | `01a2a50f-ddad-7aea-b0a0-e8d84100ed4d` | `01a2a512-4330-7ee6-aefd-0b5695925523` |
| scarlet | `01a2a515-213a-7356-8d2e-565d1920a80e` | `01a2a518-8b1e-7131-b2f6-670861a26b89` |
| rio | `01a2a515-1ee7-7907-9424-a799d9aba028` | `01a2a518-b03b-7b97-8e18-89de20d857c2` |
| selene | `01a2a51b-0ca7-75f0-955f-e928fe5c5cd4` | `01a2a51f-1619-74fa-aef4-200ae0406f0f` |
| finn | `01a2a51b-206a-7e44-9c2b-1d8c8f21460f` | `01a2a51f-36a8-7006-9119-01c2939b5604` |
| mara | `01a2a523-0c8a-7a4f-a60f-8547861355a5` | `01a2a528-2913-7757-946e-3e7c60997158` |
| theo | `01a2a523-2bf2-7ba0-89be-89725772f3b1` | `01a2a528-5b1c-7017-970f-8dfdd66aac44` |
| ines | `01a2a52e-05c8-702e-b54d-71ac3f5ad1ac` | `01a2a537-9b4d-7dbe-9486-3e4dbdcf736f` |
| kofi | `01a2a52e-5245-7090-b214-fb7b3f6395eb` | `01a2a537-7602-7113-bc42-d8654373247e` |
| lena | `01a2a53d-f247-7129-a335-459a4cf42401` | `01a2a543-b614-7e4e-bcaf-00778df795b8` |
| rafael | `01a2a53d-fa0c-7322-a5d1-39f45c05a3df` | `01a2a543-a175-7571-9ac4-a02e2c0fc54b` |
| noor | `01a2a549-00f4-7d75-adae-910b8ebbb93f` | `01a2a54e-064a-79ba-9f58-8e3eef958dbd` |
| tomas | `01a2a54a-de5e-77a0-9f2c-a230f0a51afe` | `01a2a554-73a2-791d-867d-a02b891a99ad` |
| yuki | `01a2a55b-1e9b-7623-8ef3-6f91c44169d8` | `01a2a563-2931-78d2-a880-23c94759d7b9` |
| andre | `01a2a55b-15fb-7bcc-89fa-7fea124ca37f` | `01a2a562-f1ee-7c8b-b7e9-1ff50feaffb1` |
| bea | `01a2a56c-5f70-7d3b-90ac-f793524608b5` | `01a2a575-1dce-7354-8059-85ea86556a03` |
| elio | `01a2a56c-9513-7e16-9131-b947dca337eb` | `01a2a575-2012-7c60-a11d-7857660bde4d` |
| salome | `01a2a57e-2130-795e-888a-4c578b79ad61` | `01a2a587-e013-78fd-8eea-2f81e6aec065` |
| marcus | `01a2a57e-3400-7c4f-89ec-5a7626fe4413` | `01a2a587-c231-76ea-acb7-ff7359c9f3ca` |
| juno | `01a2a590-fbb7-7e36-80ae-13d99ae0b360` | `01a2a596-913b-7981-a9b6-0e5ed73780ff` |
| dario | `01a2a590-f29a-7755-a657-e8e2c5e86949` | `01a2a596-5c4f-7228-aa86-1ed4b7c1c4dc` |
| owen | `01a2a59d-ac79-7ec4-b761-962507726f6b` | `01a2a5a6-f9eb-76f3-888d-eb66f552bd2a` |
| priya | `01a2a59d-923e-7b19-a9ba-5eb888c04512` | `01a2a5a7-0c8d-7a45-a576-a33346c9b9c0` |
| celeste | `01a2a5b5-b592-7391-8cc5-975cc6d8b137` | `01a2a5c2-cd83-7178-9c58-862333090cb4` |
| amara | `01a2a502-045e-7339-b339-717364c8ce97` | `01a2a507-af98-77c1-b121-52baaaeff4d5` |
| malik | `01a2a502-0ead-7555-a283-d275eee0a62a` | `01a2a507-a142-71bb-b7fd-cbd63af963ee` |
| bella | `01a2a4ef-c39c-7b29-9697-b61482f4dca9` | `01a2a4f5-eabf-72dc-a122-e16c7c156292` |
| dante | `01a2a4ef-246d-7dd6-90c7-cc702387fcb3` | `01a2a4f5-8a3c-7821-bd91-09dff7658347` |

### Living faces and manners of the whole people

No generated models. After `tools/whole_people.py` (it now also turns palms that looked forward in the picture, and keeps sleeve, forearm and hand in one piece): `python tools/whole_faces.py draw <name>`, `find` (needs mediapipe 0.10.21 on Python 3.12, see the header; writes `tools/whole_faces.json`), `lay`, then `tools/pack_whole.gd`. Look at `build/marked_whole_<name>.png` before going on. OWN in whole_faces.py: glasses right over the lashes, closed lips taken for open ones, a badly painted half of a face. `client/actor/whole.gdshader` moves lids, lips and brows, `client/actor/life.gd` decides when.

Standing, talking and listening: `tools/manner_moves.py`, `make_emotes.py ... manners`, `build_emotes.gd -- <folder> manners` make `client/assets/avatars/<who>-manners.res`.
