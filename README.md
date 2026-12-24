# AFTERHOURS · 0.9.0

A playable Godot 4.8 Android-first development build. Downtown with a 20-minute day cycle, a daytime beach district, a private studio apartment, optional multiplayer through a separately operated test server. No purchase service or public deployment.

## Play

Open client/project.godot in Godot 4.8 and press F5, or run `godot --path client`. The separately supplied APK is a debug build for Android ARM devices. Solo play works without a server.

- Enter world. Move with the left stick and drag the view to turn. Pinch to zoom. Desktop controls are WASD, Shift, drag and wheel.
- Walk within 2.1 m of West Pier, Café Sol and Luma to stamp the city passport and earn the local title. North faces the initial sunset. Stores are exterior scenery.
- Tap the location strip for the passport, graphics settings, photo album and Night Shift. Tap the four lanes in time or use D F J K. Each round has 32 beats and a maximum score of 3,200. Exit records the best completed round locally.
- Wardrobe has seven categories. Face & hair opens a portrait view for skin, face shape, eye color and hair. Save look keeps the newest three presets. Turn rotates the preview. Done applies and saves changes. Wave is temporary. Dance toggles or ends with movement.
- Photo captures the scene without controls. Open the location strip to view saved pictures. PNGs stay in app storage and consume disk space until removed. They can include other players’ avatars and display names.
- Home disconnects the shared room. Tap the apartment name to sit on the sofa or arrange furniture. Cycle pieces using their name. Move by half a metre with compass buttons, rotate by quarter turns and press Done to save.
- Social connects to a trusted playtest server. See [server setup](server/README.md). Never use a real name or an untrusted endpoint. The game has no built-in public hosting.

## New in 0.3.0

Two locally selectable Studio characters use original H3.5 detailed master meshes, retopologized and baked to 2K textures with six skeletal motions per character. Their outfits are baked; choose Custom in Wardrobe for the existing modular face and clothing controls. Online play uses the customizable avatar until the network protocol supports Studio characters. The apartment sofa uses an optimized H3.5 mesh with the existing placement, collision and seating interactions. See [asset pipeline](docs/asset_pipeline.md).

## New in 0.9.0

Residents one can really talk with. Each of the 19 has a life story, opinions, a different piece of news every day, and secrets for good friends. They understand several sentences at once, small typing errors and follow-ups such as "why?" or "and you?", ask questions of their own and remember the answers. Tell them about an exam tomorrow and they ask how it went. They know riddles and small games, pass on gossip, talk in twos and threes, and walk up to people they know. Three suggested replies can be tapped instead of typing. "Forget everything about me" makes one resident forget. It is still a set of rules on the device, in English, not an online service, and can misunderstand.

People are alive in the face: they blink, look around, move their mouths while speaking, nod, laugh and shrug. They breathe, stand in different ways, and their feet stay on the ground.

A smaller download: pictures are stored at the size a phone can show, and the scenery needs about a third fewer triangles.

## New in 0.8.0

New people. Twelve complete looks, each a person with face, hair and outfit made in one piece from our own designs: Bella, Dante, Amara, Malik, Yuna, Kai, Nadia, Rio, Scarlet, Leon, Selene and Finn. Four are free, the others cost Credits, some from a certain level. Choose them under Looks, the first page of the wardrobe; the very first start opens there. Making a person of one's own from parts still works.

All 19 residents have new bodies of the same kind, and minds of their own. They get tired, lonely or bored and act on it, visit each other, talk with each other, say what is on their mind and speak to you by themselves. Say anything to them in your own words: they answer from their mood, their opinions and what they remember of you, come along when you ask them to, dance or sit down with you. It is a set of rules on the device, not an online service; it can misunderstand. What they remember stays on the device (`residents.json`). A new gesture: Pose.

## Also new (0.7.2, not published by itself)

New bodies. The woman and the man one makes in the creator, and all residents, stand on newly generated bodies with the proportions of real people. Every garment, hat, bag, seat, dance and gesture for two follows them. The checked shirt is sewn and woven anew without its torn spots, long hair lies on the shoulders, loose tops sit closer, the body types differ more clearly, and nobody walks in front of the camera in the creator or the wardrobe.

## New in 0.7.1

People look like people. Everybody one makes in the creator, and all residents, have longer and slimmer legs, a shorter trunk, a smaller head and relaxed arms. Eyelashes, finer brows, a soft hairline, calmer hair colours, warm skin in evening light, and soft shadows on the face. Lipstick, blush and eye shadow now colour the whole lips, cheeks and lids (a fault in one picture had left only an outline). A new player and the Random button get one of sixteen hand-picked people with matching hair and clothes instead of a random mixture, and seven pieces of clothing are free from the start.

## New in 0.7.0

Homes. About fifty new pieces of furniture in sets: industrial, boho, glam, Japandi, seventies, studio (music and gaming), kitchen, bathroom, terrace, festive and pets. Among them a leather sofa, a hammock, a hanging egg chair, a piano, a drum kit, a gaming desk, a fireplace, a bathtub, a festive tree, and a sleeping dog and cat that breathe and react when you stroke them. Tap things to use them: every lamp goes on and off, the television and the gaming desk have four channels, fires can be put out, the bath fills, the piano plays, and record player, club speaker and DJ booth change the music at home. Everything stays the way you left it. Two more homes to buy: Pine Lodge above a snowy valley (level 8) and Foundry Loft by the canal, the biggest home (level 10).

## New in 0.6.6

Finishing touches. Seven kinds of shoes for people of one's own: loafers, running shoes, canvas high-tops, hiking boots, strap flats, riding boots and laced dress shoes, in several colours each. Fifteen accessories: square, cat-eye and pilot glasses, earrings (hoops, pearl studs, turquoise drops), a bead necklace and a bold chain, a braided band, bangles and a sport watch, straw sun hat, felt fedora, wool beret and a half-moon bag. In the character creator: six tattoos, freckles, beauty spots, vitiligo, eleven nail colours and four more kinds of make-up. The nineteen residents of the city wear new outfits, and most have a face of their own. Two fuller people no longer sink into each other when they hug, slow dance or pose together.

## New in 0.6.5

New people. Seventeen heads of their own: nine women and ten men to choose from, from their twenties to their sixties and from many parts of the world; all are invented. Every man now has his own face. Thirteen new full hairstyles replace the drawn ribbons: textured crop, tapered cut, soft curtains, short layers, bob, high ponytail, long waves, long with fringe, bun, box braids, short locs, short coils and a round afro. They take all twelve hair colours, fall over shirts and jackets, go inside hoods and fit under every hat. Beards end cleanly at the lips.

## New in 0.6.4

Twenty-three more clothes for people of one's own, which completes the clothes block. Summer: holiday shirt, tiered dress, swim shorts, swimsuit, linen trousers and waistcoat, wrap skirt. Sport and street: track suit, colour-block windbreaker, oversized T-shirt, baggy cargo jeans, leggings and training top. Work: double-breasted suit jacket, pencil skirt, crossover jumpsuit, chef jacket. Special: lace wedding gown, festive long tunic, pyjamas, bathrobe. New prints: flowers, palms, waves, dots, tie-dye, stripes and two chest pictures. Trousers no longer gape at the seat or behind the waistband when somebody sits down.

## New in 0.6.3

Ten more clothes for people of one's own. Everyday: knitted polo, denim button skirt, dungarees with a shirt. Winter: parka with a fur-edged hood, shearling aviator jacket, retro ski suit, fake fur coat, roll neck knit dress, quilted vest with a sweater, corduroy trousers. The first woven patterns: a nordic knit for the sweater, two tartans for the pleated skirt, two stripes for the polo. Bare legs no longer show beside the shaft of the Chelsea boots.

## New in 0.6.2

Thirteen new clothes for people of one's own, in several colours each. Party: velvet dinner jacket, waistcoat and shirt, pressed evening trousers, satin shirt, brocade top, satin midi skirt, sequin dress and a floor-length gown. Everyday: checked flannel shirt, chunky cardigan, flared jeans, corduroy skirt and a striped shirt dress. Skirts lie over the legs on a chair and on the ground.

## New in 0.6.1

Fixes from full runs on Android 11, 15 and 16 emulators: the freeze when returning to the game is much rarer (1 in 48 returns, before 10 in 64), home visits free their memory, the keyboard and Back button behave.

## New in 0.6.0

Create your own person: ten faces with sliders, ten skin tones, hairstyles, make-up and beards, five figures and height. First dress, skirt, shorts and sleeveless top. Eleven moves for two (hug, dances, handshake, poses) with consent, house parties, gifts, group photos and player profiles. Residents have their own faces and can dance, pose and visit. Clothes checked in every move. Automatic quality levels, loading screens and fixes from runs on an Android emulator. Online protocol 4: app and server must be updated together.

## New in 0.5.1

Puffer jacket, turtleneck, trench coat, leather trousers, two pairs of shoes, bucket hat and shield sunglasses for both Studio characters; a lighter Street 01; bags, coats, watch and necklace sit better.

## New in 0.5.0

A complete solo loop: earn Credits and levels with three jobs (barista, courier, dancer), daily tasks, goals and a daily bonus; spend them in the shop on clothes, accessories and furniture. Decorating mode with 45 pieces, wall and floor finishes, and a second home. Downtown, Coastline and the new Halcyon Roof have 19 residents to talk to. Picture wardrobe with colours, hair tints and saved outfits for both Studio characters. 18 emotes, music, ambience and effects. Online protocol 3: real characters, clothes, emotes, districts and home visits; needs your own server, see [server](server/README.md). Solo and online Credits are separate.

## New in 0.4.3

A plaza fountain with moving water, a food cart, scooters, a café bar with espresso machine and arcade machines in the club. Running, waving and sitting are rebuilt for both Studio characters, and walking and running speed now match the feet.

## New in 0.4.2

Four more pieces for the Studio woman: hoodie, knit sweater, long coat and cargo trousers. Every top can be worn with every bottom, including her original T-shirt and jeans.

## New in 0.4.1

First separate clothes for the Studio woman: a biker jacket and wide trousers, worn together or with her original T-shirt and jeans, chosen in the wardrobe and saved. Stray hair spikes while running and sitting are repaired.

## New in 0.4.0

The Studio woman and man are the main characters; Street 01 and the editable Custom avatar are in the same wardrobe row. Sunglasses, cap, headphones and backpack can be worn by all four and are saved. Downtown, Coastline and the apartment use real brick, stone, plaster, oak and sand textures, a natural sky, artwork and modelled palms, planting, café furniture, mannequins and a DJ console. Online play still shows the Custom avatar without accessories. See [asset pipeline](docs/asset_pipeline.md).

## Code and assets

The entry scene loads main.gd, which coordinates camera modes, room replacement, emotes, the passport and UI. The controller handles motion and the orbit camera. World scripts assemble original architecture using instanced geometry. Avatar meshes are generated at runtime. UI scripts provide the HUD, sheets, social controls and synthesized rhythm track. The network client sends throttled poses and interpolates nearby actors through the session. See [controls](docs/controls.md), [avatar](docs/avatar.md), [apartment](docs/home.md), [Android builds](docs/android.md) and [economy](docs/economy.md).

Local profile.gd stores a versioned JSON file with a previous-save fallback. It holds creative preferences, discoveries, apartment arrangement and local scores. It cannot grant items or currency. Endpoint-specific guest keys are separate. The game loads the Downtown spawn on each launch.

Run `godot --headless --path client -s ../tools/avatar_export.gd` to regenerate the four GLB samples in build/. Import in Blender as glTF 2.0. These are weighted skeletal references without animation clips. Changes in Blender do not automatically update the runtime generator.

## Verification

With Godot 4.8, Python 3.12, GNU timeout and the dependencies in server/requirements.txt installed, run `bash tests/check.sh` from the repository root. Tests use disposable state. For the visual test on a Linux desktop, run the following in a fresh shell.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
AFTERHOURS_TEST=1 godot --path client -s ../tests/session.gd
ls "$XDG_DATA_HOME/godot/app_userdata/AFTERHOURS"
```

See [milestones and test evidence](docs/status.md). The source distribution includes Git history in history.bundle. To restore a working checkout, run `git clone history.bundle afterhours-work` from the extracted directory. The source files are also directly usable without Git.
