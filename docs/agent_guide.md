# AFTERHOURS: working guide for every agent

Original 3D social life sim (Android first, landscape, Godot 4.8 GDScript, GL Compatibility), in the genre of IMVU and Avakin Life. Never copy their names, logos, interfaces, items or characters. Owner: Saba. Quality bar: no "AI slop", no dead buttons, no fake features, no placeholder boxes sold as finished art, nothing reported as working that you did not run and look at.

## Your worktree
You own one git worktree, given in your task, on its own branch. Work ONLY there. Never push, never touch /home/claude/afterhours or another worktree. Commit often; the lead merges. Keep edits to shared files (client/main.gd, client/profile.gd, client/ui/hud.gd, client/ui/sheet.gd, tests/check.sh) small and local: put real code in new files and add a few lines of wiring, because five other agents edit them too. Do not reformat existing code. Do not bump the version or edit README/docs/status.md; put notes for the lead in your final report.

## Tools
- Godot: `export PATH=/home/claude/godot:$PATH`; always use a fresh `XDG_DATA_HOME=$(mktemp -d)`; tests need `AFTERHOURS_TEST=1`.
- After adding assets: `godot --headless --path client --import`.
- Render to look: `timeout 200 xvfb-run -a -s "-screen 0 1280x720x24" godot --path client --rendering-driver opengl3 --resolution 1280x720 -s /your/script.gd` and save root.get_texture().get_image() after `await RenderingServer.frame_post_draw`. Then VIEW the picture with Read. Examples: /tmp/map.gd (city views), /tmp/ward.gd (whole game, wardrobe screen), /tmp/cl.gd (clothes in every animation), /tmp/sofa.gd (home). Copy them to your own folder /tmp/<your name>/, never edit them.
- Machine has 2 cores shared by six agents: keep renders short, never run more than one Godot at a time, use timeouts of up to 600 s per command.
- Full suite: `bash tests/check.sh` (about 2 to 4 minutes). It must exit 0 before you finish. Add your own test script in tests/ and list it there.
- Blender is `python3` with `import bpy` (before bmesh). numpy, scipy, trimesh, Pillow installed.

## Shared core
- client/game/life.gd = solo Credits, XP, level, owned items, daily streak, counters (`profile.life`). `reward()`, `buy(id)`, `owns(id)`, `count(id)`. Prices live in `const ITEMS` of actor/garments.gd, actor/accessories.gd, world/furniture.gd (home agent creates it). IDs are globally unique.
- Solo Credits never go to or come from a server. Online the server ledger decides. No real money anywhere.
- main.gd holds screens (`screen`, `_pause`, `_play`, `command(id)`), ui/sheet.gd builds panels, ui/hud.gd is the HUD.
- Look: ink 242239, ivory fff9eb, lime d5ff61 accents; see hud.gd/sheet.gd. Touch targets at least 56 px high at 1280x720, text at least 16 px.

## Phone budget
A view stays under about 200 draw calls and 350k triangles. Props at most 6,500 triangles, one mesh, one material, 1024 textures; tools/optimise_assets.py decides how large they are imported. Repeated props go through MultiMesh (city.gd `_prop`), heavy ones by neighbourhood.

## Tripo pipeline (only if your task gives you a quota)
Load tools with ToolSearch ("select:mcp__Tripo3d_MCP__tripo_text_to_model,mcp__Tripo3d_MCP__tripo_get_model_task,mcp__Tripo3d_MCP__tripo_smart_low_poly_model,mcp__Tripo3d_MCP__tripo_export_model,mcp__Tripo3d_MCP__tripo_list_model_exports").
1. text_to_model: family hd, model_version v3.5-20261108, geometry_quality standard, texture true, pbr true, texture_quality standard, delight true, negative_prompt. Say "single object", "even neutral lighting", "no logo, no text".
2. poll about every 60 s; 3. smart_low_poly: quad false, do_bake true, face_limit 2000 to 6000; 4. export glb texture_size 1024 with a name; 5. list_model_exports with source_model_id and _save_result_to_file true, then curl download_url straight away; 6. decode: `/tmp/gt/node_modules/.bin/gltf-transform copy raw.glb dec_<name>.glb`.
Props: add to PROPS in tools/prepare_props.py and run it on a folder of dec_*.glb (models arrive facing +X, leave facing +Z; pivot bottom centre; metres). Idempotency keys start with your agent name. Limits: at most 2 generations at the same time; on concurrency_limit wait and retry the same key. **The moment Tripo says credits or downloads are used up, stop generating, note the exact message and time, and continue with Blender/code or existing assets.** Never spend above your quota.
Inspect every model: flipped normals, holes, doubled faces, wrong metal values, scale; keep its shape.

## Final report (your last message)
Short: what works (and how you checked), files changed, exact wiring the lead must know, Tripo/ElevenLabs items used, any out-of-credit message, what is not done. Give paths of 1 to 3 pictures you looked at.

## Round two (current: version 0.5.1, all earlier branches merged)
- Four agents: android (/home/claude/wt/android), quality (/home/claude/wt/style), people (/home/claude/wt/people), social (/home/claude/wt/online). Everything else in this guide still holds.
- New or changed assets must go through tools/optimise_assets.py (tests/check.sh starts with its --check). After changing any ITEMS or emotes run `godot --headless --path client -s ../tools/export_catalogue.gd` and commit server/catalogue.json.
- Commit each finished point separately so the lead can take it early. Files you must not restructure because another agent is in them: garments.gd / fit_garment.py / wardrobe.gd (quality, people), local_avatar.gd / imported_model.gd (people), online/* and server/* (social). Coordinate by small additive edits.
- The owner does not test on devices herself. Find problems yourself.

## Round three: content (current: version 0.6.1). This section overrides older quotas.
- Agents: clothes (/home/claude/wt/style), looks (/home/claude/wt/people), homes (/home/claude/wt/home2), places (/home/claude/wt/world2), shop (/home/claude/wt/shop).
- The owner topped up Tripo and wants a lot of good content. Quota per agent is in your task. Use it for what improves the game, not to empty it. Count your models and calls in /tmp/<name>/tripo.csv (time, name, task ids, step). Reckon 65 credits for one generation plus low-poly. Text prompts must describe original designs: no brands, logos, characters or real people.
- All five share one Tripo account: at most 2 running tasks per agent; on concurrency_limit wait 60 s and retry with the same key. If credits or downloads run out, stop, quote the exact message, continue without Tripo.
- Work in sets of about 8 items: generate, download at once, keep raw and decoded files in /home/claude/src3d/<name>/ (not only /tmp), inspect, fit, look, test, commit. Then the next set. A finished set is worth more than three half ones. If the session is interrupted your commits are what survives.
- Never run a shallow git fetch (--depth): it damages the shared history.
- Memory is 7 GB for everybody: one heavy process (Blender, Godot, fitting) per agent at a time.
- Reject bad results (melted details, wrong shape, unreadable texture). One new attempt with a better prompt, then drop the idea.
- Size budget added to the APK, zipped: garment 0.6 MB for both bodies together, shoe/accessory 0.25 MB, furniture or prop 0.35 MB. Everything through tools/optimise_assets.py. Write the size per item in your report.
- Every item needs: title, one plain sentence of description if the screen shows one, price and level following game/balance.gd, a set name in a new optional field "set" (for example "party", "winter", "beach", "sport", "work", "home_nordic"), and at least two colourways where it makes sense.
- Variety over sameness: different silhouettes, eras, moods and price ranges, for women and men alike.
- Full suite at exit 0 at the end of each set (or at least the tests that touch your items, and the full suite before the final report). Regenerate server/catalogue.json.
