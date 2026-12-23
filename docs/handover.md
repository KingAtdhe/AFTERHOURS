# Handover, 23 December 2026

Read this first, then docs/agent_guide.md (rules for everybody), docs/status.md, docs/asset_pipeline.md.
Newest build: 0.7.2 (version code 19). `main` has everything.

## Round three, as it stands
- Only one session works on this now. Fetch main and read this list before generating or pushing. Garment ids must be unique: the ids below are taken.
- Clothes, set 1 "party" is finished and on main (session of 06:49): velvet_jacket, sequin_dress, satin_shirt, brocade_top, satin_skirt, evening_gown, tuxedo_trousers, waistcoat_shirt.
- Clothes, set 2 "everyday" is finished: flannel_shirt, chunky_cardigan, flared_jeans, corduroy_skirt, shirt_dress, polo_shirt, denim_skirt, dungarees.
- Clothes, set 3 "winter" is finished: parka, aviator_jacket, ski_suit, fur_coat, knit_dress, quilted_vest, corduroy_trousers.
- Clothes, set 4 "summer" is finished: camp_shirt, sun_dress, swim_shorts, swimsuit, linen_trousers, linen_vest, wrap_skirt.
- Clothes, set 5 "sport" is finished: track_jacket, track_trousers, big_tee, windbreaker, baggy_jeans; leggings and sports_top are cut from the body by tools/people_clothes.py, without Tripo.
- Clothes, set 6 "work" and "special" is finished: suit_jacket, pencil_skirt, jumpsuit, chef_jacket, long_tunic, wedding_gown, pyjama_shirt, pyjama_trousers, dressing_gown.
- **Block 1 (clothes) is complete.**
- **Block 2 (looks) is complete**, with fewer accessories than planned (26 of 35): faces, hair, 11 shoes, earrings slot, tattoos, vitiligo, freckles, nails, make-up, residents. f2 (Ama) and f3 (Mei) are the older heads. Not made: belts, scarves, gloves, items in the hand.
- **Block 3 (homes) is complete**: 23 generated and 19 hand-modelled pieces, 10 city props reused as furniture, two homes. Not made: jukebox (it came out too close to a famous real one), bonsai, a Nordic set, more rugs and pictures.
- Furniture: rows in client/world/furniture.gd (`set` names the set, for the shop later; `use` what a tap does; `seats` may have a turn). Shop pictures: tools/render_icons.gd. A home is a row in HOMES (home.gd) plus a `home_...` item; finishes that come with it are in GIFTS.
- **The style the owner wants (23 December): whole characters made from a picture.** She compared ours with a well-known avatar world: "night and day". Way that works, and that she asked for: one realistic full-body picture per person on ElevenLabs (gpt-image-2.5-sunburst, 2:3, 2K, about 595 credits, arms 45 degrees away, plain grey ground), then Tripo image_to_model HD v3.5-20261108 (geometry and texture detailed), smart low poly 20000 with bake, rig (biped, mixamo), export glb 4096. Same bone names as the Studio characters. The clips are carried over by world turns from the Studio skeleton (src3d/glamour/move.gd on source/3d-originals); idle, stance, walk, run, wave and sit look right. Never feed pictures of other games into the generator. The parts made one by one (faces f10/m11, "glam" hair, four garments, commit 7dc3ece) were a step on the way. 0.7.2 is prepared but NOT released. Rigged models: woman 01a2a4f5-eabf-72dc-a122-e16c7c156292, man 01a2a4f5-8a3c-7821-bd91-09dff7658347. Not yet in the game itself.
- **0.7.2: new bodies (the owner's choice, made with Tripo).** The first bodies had been bent to the measures of the Studio skeleton and lost their proportions. People are still put together on that first body, because all rules about hems, tucks, hats and collars know its heights; client/actor/shape.gd finish() then moves every point and joint to the second body by ready-made ways (client/assets/people/shape_<who>.res), undo() takes it back before anything changes. client/actor/build.gd (SkeletonModifier3D) puts the joints in place after each animation step and keeps the lower foot at the clip's height; bones read outside the modifier show the old skeleton, use a BoneAttachment3D. After a new garment or a changed body: tools/people_body2.py, tools/shape_clothes.gd -- dump, people_body2.py clothes, shape_clothes.gd -- pack (a garment without its ways falls back to a slower mean of the skin around it). STYLE and DROP in people_body2.py are the flattering part. tools/flannel_shirt.py sews the checked shirt. client/game/stage.gd keeps the creator's picture free of passers-by. The 0.7.1 note below about BUILD is history.
- **0.7.1: the owner said her character looked silly and weird.** Cause and cure: BUILD in client/actor/person.gd plus client/actor/build.gd (longer legs, slimmer limbs, smaller head, through binds and a skeleton modifier; bones read outside the modifier show the old skeleton, use a BoneAttachment3D to measure), lashes in head_mesh, tools/face_regions.py (the lip, cheek and lid map had been wiped: never resize an RGBA map in one go with PIL, and keep `fix_alpha_border=false` for client/assets/people), STARTS instead of random mixtures. Look at people close up, in the street, at dusk, before calling them done.
- **Next: block 4 (places).**
- Shoes: ask for "exactly one single ... only the right shoe"; "for the right foot" alone gave a pair once and a heel once. The generator invents emblems on heels: `plain` in SHOES (tools/person_recipes.py) paints them over; look at every shoe from behind.
- Heads: prompt "Single object: a realistic head and neck of a fictional ... an invented face that is nobody in particular. Shaved bald scalp ... The neck ends in a straight cut", texture detailed, face_limit 200000, no low poly, export at 2048. Say "smooth clear skin", or older-looking lumps appear.
- Hair: prompt "Single object: an empty wig of ..., hollow inside, no head and no person"; low poly 4000 to 7000. Some arrive with a pale bust (`white` in WIGS removes it) or turned round (`turn`).
- Tripo so far in this round, by estimate (30 for a generation, 35 for a low poly): about 7,650 of the 13,000 (0.7.0: 24 generations and 24 low polys; 0.6.6: 12 generations and 12 low polys; up to 0.6.5: 17 heads at 30 to 40, 14 wigs at 65; two wigs not used: ringlets and half-up; the afro gives two styles). Rejected: sequin bomber (twice), a basketball jersey that came as two blotchy shirts.
- Trousers: map the crotch of the original (where the smallest |side| reaches 0) to .42 on her body, not higher, or the seat is torn open on a chair. Look at every pair seated from the front with a light shirt.
- Prompts that work: "T-pose: both long sleeves stretched straight out horizontally to the sides". Longer wordings about sleeve length gave hanging or doubled sleeves.
- Patterns: `tools/print_cloth.py` paints stripes, checks, flowers, dots and a nordic knit by the real shape of a garment; `"prints"` in garments.gd names them. It cannot be used on white_tee and teal_tee (their picture is folded over itself).
- New clothes for people of one's own are fitted with `tools/fit_person.py` (docs/asset_pipeline.md, batch 09).

## Set up a fresh workspace
1. Clone this repository with full history (`git clone --single-branch -b main`, never --depth) to /home/claude/afterhours.
2. Godot 4.8-stable: https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip, unzip, install as /home/claude/godot/godot. Needs xvfb and Mesa for pictures.
3. `pip install --break-system-packages bpy==5.3.1 numpy scipy trimesh Pillow rtree embreex` and `-r server/requirements.txt` (Python that matches bpy).
4. `mkdir -p /tmp/gt && cd /tmp/gt && npm i @gltf-transform/cli`.
5. 3D originals: branch `source/3d-originals` of this repository. `git clone --single-branch -b source/3d-originals <repo> /tmp/orig && cp -r /tmp/orig/src3d /home/claude/`, so that /home/claude/src3d exists (tools/build_people.gd, people_fit.py, build_covers.gd and build_hair.gd read it). It also holds `_helper_scripts/`: the render and fitting helpers which the guide mentions under /tmp (copy map, ward, cl, sofa .gd back to /tmp; style/ and people/ to /tmp/style and /tmp/people).
6. `export PATH=/home/claude/godot:$PATH; godot --headless --path client --import`, then `bash tests/check.sh` must end with exit 0 before any change.
7. One git worktree per agent: `git worktree add /home/claude/wt/<name> -b agent/<name> main`, and copy client/.godot into it.

## Publishing
Lead merges agent branches one at a time (verify with `git merge-base --is-ancestor agent/X main`), runs tests/check.sh, raises version name and code in client/export_presets.cfg, updates docs/status.md and README, pushes main. GitHub Actions then publishes the APK as a release. `[skip ci]` in the message avoids a build. Only `gh api` (REST) works, not GraphQL.

## Plan for round three (owner approved: "as much content as you need")
Tripo was topped up to about 25,000 credits. Budget for this round about 11,500 (cap 13,000), about 65 per finished model; the balance cannot be read with the tools. Run one, at most two agents at a time to save the owner's usage. Publish after each finished block.

1. **Clothes** (45 models): from about 21 to 60 garments, own-person bodies first, Studio characters where their baked clothes allow it. Sets of about 8: party; everyday; winter; summer and beach; sport and street; work and special. Tasteful, adults only, nothing sheer. Loose skirts and wide trousers need good weights and seated shapes; run check_clipping on every item with all body shapes, bags and coats. Patterns (stripes, check, florals, colour blocks) through the cloth shader.
2. **Looks** (45 models): own faces for the three men that borrow from women's heads (keep ids), then about 9 faces per body with varied ages and backgrounds, never a real person; hair 10 to 20; shoes 3 to 12; hats, glasses, jewellery, belts, scarves, gloves, bags and hand items 12 to 35; nails, tattoos, freckles, vitiligo, make-up in the creator. Fix: long hair standing off the back when seated; two plus-size people overlap in hug and slow dance (client/actor/duets.gd).
3. **Homes** (50 models): furniture and decor 45 to 120 in complete sets (Nordic, industrial, boho, glam, Japandi, seventies, music and gaming, kitchen, bathroom, terrace, seasonal, pets), working seats, lamps and players, two more homes. Old layouts and server catalogue must keep working.
4. **Places** (35 models): seasons system with winter and New Year first; then a park with lake, a two-level shopping gallery whose shops open the matching screen (`game.command("shop:<tab or set>")`), and one original place of its own mood; about 6 residents, seats, 3 passport stops, sound, map entry and small working activities each.
5. **Shop** (no models): filters, search, sets, favourites and fast thumbnails for 250+ items; weekly featured set, set collections, style challenge; own boutique, café or gallery from about level 8; rebalancing by simulation; optional item packs as separate downloads (data only, SHA-256 checked, no scripts) because the APK is already 167 MB.
Later, not approved yet: store icon, pictures, privacy page and Play Store package.

ElevenLabs: about 43,700 credits at the last reading; save them, one take each. Homes at most 3,000 (images), places at most 6,000.

## Known weak points
Skirts fall behind the knees when sitting on the ground; small pale streaks in some dyed shirts; cap brim in the facepalm; bag strap end on wide coats. The return-to-game stop is much rarer, not gone (1 in 48 in the emulator). Never tested on a real phone, nobody has listened to the audio, the server's Docker and TLS files were never run, and there is no public server.
Do not export Tripo model 01a29ef3-58ce-75ca-882e-abe5f9855f2c (blocked by a permission check): generate new heads instead.

## Rules from the owner (Saba)
- Do requested work without asking first; tell her what was done. Never ask her for device tests or recordings. Never ask for keys in chat.
- Tell her at once when Tripo or ElevenLabs credits run out.
- Original designs only, no "AI slop", no dead buttons or fake features. Models always fully textured; inspect every mesh.
- APKs as a GitHub release link. Plain language, honest about what was not tested.
- Only she can: add the secret ANDROID_DEBUG_KEYSTORE (docs/android.md; without it each update deletes the save), rent a server, open a Play developer account. Open questions to her: minimum age 16, separate solo and online Credits (keep both as they are).
