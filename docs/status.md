# 0.12.2 real people

| Area | Checked by | Not proven |
|---|---|---|
| All 41 emotes, 22 manners, 15 duets and a part of the game moves (12 of 23) looked at on a man and a woman | strips of 8 to 10 pictures | Every body and outfit |
| New from recordings: walk_proud, walk_model, walk_bouncy, walk_tired, laugh, curtsy, stance, sulk, dance, dance_hiphop, dance_latin, talk_c, talk_d, sit_talk_c, idle_e of the men | strips, a film in the square, tests/emotes.gd | A real phone |

# 0.12.1 men and women move differently

| Area | Checked by | Not proven |
|---|---|---|
| Walk, run, five walk styles, idle_e, talk_c, dance_latin: own clips per sex (docs/round4_motion.md) | strips from the front and the side on five people, a film in the square, tests/emotes.gd (sliding shoes, toes in the floor) | Hands in pockets on every outfit: five were looked at |

Still one clip for both sexes: wave, laugh, laugh_hard, cheer, think, point, dance_hiphop, idle_f and the older emotes. Nothing of this has run on a real phone.

# 0.12.0 natural movements, Milo, Samir, Tane

| Area | Checked by | Not proven |
|---|---|---|
| Walk, run, talk_c, talk_d, idle_e, idle_f, wave, laugh, laugh_hard, cheer, think, point, dance_hiphop, dance_latin (docs/round4_motion.md) | strips of every clip on a man and a woman, a film in the square, speed of the standing shoe measured (walk .80 of .79 m/s, run 2.17 of 2.21) | Feet on slopes; how it looks at 30 frames on a phone |
| Milo, Samir, Tane (docs/round4_people.md) | all their outfits on all men and all men's outfits on them, other trousers, earrings, other colours | Small dark patches at the collar of Andre's and Elio's outfits on other heads are older and still there |

Kept from before because the generated ones were worse: clapping, sparring, falling. Nothing of this has run on a real phone.

# 0.11.0 bodies and motion

| Area | Checked by | Not proven |
|---|---|---|
| Weights, posture (tools/whole_weights.py, client/actor/build.gd) | all 48 people measured in every clip, before and after (tools/check_bodies); 13 people looked at standing, walking, sitting | Of the mixed outfits ten were looked at after the last change, not all |
| Motions (docs/round4_motion.md) | strips of 15 clips on three bodies; shoes of 156 clips measured | Steps of walking and running, dances and sparring blows are the old ones |
| Nine people, trousers of other outfits (docs/round4_people.md) | about 560 pairs of head and outfit and all trousers looked at from the front | Milo, Samir and Tane are missing: Tripo ran out of credits again on 25 December |

Nothing of this has run on a real phone.

# 0.10.0 change, places, games, love, home

| Area | Checked by | Not proven |
|---|---|---|
| People to change (docs/round4_people.md) | tests/person.gd, wardrobe.gd, migration.gd, server tests; all 295 pairs of player faces and outfits looked at from the front | Backs of about 235 pairs; stutter when trying on (0.1 s on this computer) |
| Four places, winter (docs/round4_worlds.md) | tests/world.gd per place, places.gd; pictures by day and night | Frame rate: up to 402k triangles at the funfair; online there with people |
| Twelve games (docs/round4_games.md) | tests/games.gd: won, lost, left | Nobody has played them by hand: feel, difficulty, touch |
| Love, rivals, gifts, favours, dates (game/bonds.gd) | tests/bonds.gd: refusals, a whole evening, leaving, couple, parting, party, damaged saves; three dates looked at | Whether love grows too fast or too slowly |
| Home, pets, parties, garden (docs/round4_home.md) | tests/home.gd, pets.gd, party.gd, garden.gd; every piece looked at | Sounds by ear |

Nothing of this has run on a real phone. Tripo said on 24 December: "There are not enough credits for this operation" (insufficient_balance). Twelve pictures of further people wait in src3d/people/pictures.

# 0.9.0 conversation, faces, size

| Area | Checked by | Not proven |
|---|---|---|
| Conversation (client/world/lore.gd, phrases.gd, talk.gd, mind.gd) | tests/minds.gd: life of all 19, follow-ups, several sentences, typing errors, plans, secrets, forgetting, careful answers, 2,280 random exchanges without a broken or repeated line; conversations read by eye | Real players; languages other than English |
| City life: talks of two and three, coming over to the player | tests/world.gd, 100 s of city life written down | Coming over was followed in the log of one run (7.9 m walked, then spoke), not watched on screen |
| Faces, hands, standing, feet (client/actor, animation agent) | tests/person.gd, emotes.gd, duets.gd; all 31 faces, 18 emotes and 11 duets looked at | The long dance; a real phone. Glasses of Nadia and Dario, Malik's sleeves with arms up, small overlaps in hugs |
| Size and memory (technical agent) | texture memory 93/83/77 to 70/64/59 MB in city/coast/roof; counts of triangles and draw calls | Frame rate on a phone |

# 0.8.0 new people, residents with a mind

| Area | Checked by | Not proven |
|---|---|---|
| Whole people (client/actor/whole.gd): 12 looks, 19 residents | tests/person.gd `_wholes` (weight, ground, alone in the picture, back to parts), every one photographed walking, standing, sitting or dancing | Every emote and duet with every body; hands may sink into wide coats |
| Looks page: try on, buy, wear, go back | tests/wardrobe.gd | |
| Minds and conversation (client/world/mind.gd, talk.gd) | tests/minds.gd (all 19 answer everything, memory, careful answers, needs, damaged files), tests/world.gd, two and a half minutes of city life written down | Long play; languages other than English |
| Frame rate and memory with the new bodies | not measured on a phone | A real phone |

Known: the faces of whole people do not blink or move the mouth; hats, bags and single clothes cannot be worn on them. Up to 20,000 triangles each, with coarser levels further away.

# 0.7.2 new bodies

Woman and man on newly generated bodies; garments, hair, hats, bags, seats, dances and duets follow (client/actor/shape.gd, build.gd). Checked shirt sewn anew, long hair laid on the shoulders, free view in creator and wardrobe. Checked: tests/check.sh complete, pictures of both in about a dozen tops, body types, duets, sitting, running. Not tested: a real phone, frame rate on a phone.

# 0.7.1 the look of the people

| Area | Checked by | Not proven |
|---|---|---|
| New build of all people of one's own | tests/person.gd (sizes, poses, hands of two people measured after the build), photographed standing, walking, running, on a chair, on the floor, dancing, with hat, glasses, bag and watch | Every garment on every figure; every emote for two |
| Lips, cheeks, eyelids, lashes, brows, skin light | All 19 faces and all hairstyles photographed in neutral light, several in the street at dusk and at night | A real phone |
| Hand-picked first people | tests/person.gd; twelve of them photographed in the street | |

Known: the front edge of "Long waves" is a little hard close up. People made in older versions get the new build by themselves; their face, hair and colours stay as chosen.

# 0.7.0 homes

| Area | Checked by | Not proven |
|---|---|---|
| About 50 new pieces of furniture | tests/home.gd: size, triangles, floor contact, every seat height, legroom in four turns; each piece photographed from three sides, seats with a person | A real phone; how a very full home of 60 new pieces runs on a weak phone |
| Lamps, channels, fires, bath, records, piano, pets by tapping | tests/home.gd (states, saving, damaged saves, the tap itself); channels photographed | Nobody has listened to the piano, the purring or the change of records |
| Pine Lodge and Foundry Loft | tests/home.gd, server/test_room.py; photographed empty and furnished by day, at sunset and at night | A visit by a second player in the new homes over a real network |

Known: visitors see lamps, screens and fires in their normal state, because only layout and finishes are shared online. The arcade machine, football table and drum kit are decoration. The snowfall outside Pine Lodge is switched off in the low quality setting.

# 0.6.6 shoes, accessories, tattoos and the residents

| Area | Checked by | Not proven |
|---|---|---|
| 7 shoes, 15 accessories, 6 tattoos, skin marks, nail polish, 4 kinds of make-up | tests/garments.gd, props.gd, person.gd and the full tests/check.sh; rendered on a woman and a man from several sides; the new creator pages in the game | A real phone; hats with every hairstyle; shoes with every pair of trousers |
| Room between fuller figures in close duets | Two plus-size people photographed hugging, slow dancing, back to back and side by side; tests/duets.gd | Every mix of figures and heights |
| New outfits of the 19 residents | All of them photographed standing; tests/person.gd | Each of them in every pose |

The new glasses, hats and earrings were also photographed on Street 01 and the Custom character; Street 01 has no earrings tab because hoops are part of her model.

Known: a ponytail can touch the straw hat; some dyes also colour the sole; round glasses and earrings can disappear in full hair; tattoos are not drawn on the older Studio characters.

# 0.6.5 faces and hair

| Area | Checked by | Not proven |
|---|---|---|
| 17 new heads (9 women, 10 men to choose from), 13 generated hairstyles | tests/person.gd (every face and hairstyle, hats, hoods, backpack, triangles) and the full tests/check.sh; rendered portraits of every face from three sides; hair with beanie, cap, bucket hat, headphones, hood and long over clothes in motion; the creator screen in the game | A real phone; every pairing of face, hair and skin tone |

Known: a few long strands lie inside thick collars; the high fade is still the older drawn kind; very light skin tones look bleached in strong light.

# 0.6.4 summer, sport, work and special clothes

| Area | Checked by | Not proven |
|---|---|---|
| 23 garments, 13 prints | tests/garments.gd, person.gd, wardrobe.gd and the full tests/check.sh; rendered standing, walking, running, dancing and sitting with several figures; tools/check_clipping on fourteen outfits | A real phone; frame rate with many different outfits in one place |
| Seats of the evening trousers, flared jeans, corduroys, dungarees and ski suit (open since 0.6.2 and 0.6.3 when somebody sat down) | Rendered seated, both bodies, before and after | Every combination with every top |

Known: a small patch of a shirt or waistcoat can show through the swim shorts on a chair; knees reach through the hem of narrow skirts when running; the hem of the wedding gown lets the feet through in some dances; short sleeves of the oversized T-shirt have a slightly uneven edge.

# 0.6.3 winter clothes and patterns

| Area | Checked by | Not proven |
|---|---|---|
| Ten garments (3 everyday, 7 winter), five patterns | tests/garments.gd, person.gd, wardrobe.gd; rendered standing, walking, running, dancing and sitting with several figures; tools/check_clipping on nine outfits with six of the ten; the wardrobe screen in the game | A real phone; frame rate with many different outfits in one place |

Known: the nordic pattern is a little distorted on the man's chest; a small patch of the denim skirt can show through a top while sitting on the ground.

# 0.6.2 party and everyday clothes

| Area | Checked by | Not proven |
|---|---|---|
| Thirteen garments (8 party, 5 everyday) | tests/garments.gd, person.gd, wardrobe.gd; rendered in walk, run, sit, dance and on the ground with several figures; every colourway; tools/check_clipping on six outfits | A real phone; frame rate with many different outfits in one place |

Known: the shoes show through the hem of the long gown while walking and sitting; the Studio characters cannot wear these.

# 0.6.0 own people and being together

| Area | Checked by | Not proven |
|---|---|---|
| Character creator | tests/person.gd, rendered faces, figures and residents | Phone frame rate with several own people |
| Moves for two, parties, gifts | tests/duets.gd, together.gd, server/test_room.py, two real clients | Real network delay; no public server |
| Clothes in motion | tools/check_clipping | A few small overlaps, see docs/asset_pipeline.md |
| Android | emulator course, docs/android.md | A real phone |

# 0.5.0 full solo game

| Area | Checked by | Not proven |
|---|---|---|
| Solo loop | tests/play.gd, scripted rendered session | Mini-games by touch, balance with real players |
| Homes | tests/home.gd | Finger dragging on a phone |
| World and residents | tests/world.gd (three simulated minutes per place) | Frame rate on phones |
| Wardrobe | tests/garments.gd, wardrobe.gd, props.gd, rendered sheets | |
| Sound and emotes | tests/sound.gd, emotes.gd; loudness and loops measured | Nobody has listened to the mix |
| Online | server/test_room.py, two real clients, 60 simulated players | No public server; container and TLS files were never run |

# 0.4.0 merge, city art and accessories

| Area | Verified | Remaining |
|---|---|---|
| Branches | 0.3.0 Studio work and main (interiors, Street 01, camera) are one line again | Nothing on other branches is newer |
| City art | Six tiling surfaces with relief, three artworks, ten modelled props; rendered at sunset, noon and night | Boats, parasols, club seating, kitchen and bed are still simple shapes |
| Clothing | Four tops and two bottoms on the woman, checked by tests/garments.gd | More pieces, fits for the man, online sync |
| Accessories | Four items on four characters, checked by tests/props.gd | Online sync, more items, shop |
| Cost | Downtown about 140 to 185 draw calls on desktop GL | Frame time and memory on real phones |

The APK workflow runs tests/check.sh and stops on any failure.

# 0.3.0 Studio asset playtest

| Area | Verified | Remaining |
|---|---|---|
| Asset pipeline | All three H3.5 detailed masters retained at 4K. Runtime derivatives decoded; 18,010 and 18,451 avatar triangles, 4,567 sofa triangles; three 2K ETC2 maps per asset. Godot + Blender import checks passed. | Broad device memory and sustained frame-time measurements; commercial distribution rights review. |
| Characters | Two selectable Studio presentations, persistent local selection, 66/65 bones and six timed skeletal clips per rig; standing wave adapted from authored upper-body motion, sit alignment calibrated. Legacy customizable looks preserved. | Studio wardrobe segmentation, face/body morphs, garment fitting, foot/cushion contact polish, synchronized Studio model IDs. |
| Home | Imported sofa, calibrated seat and existing layout/collision tests. | Server-backed ownership, more furniture, other properties. |
| Regression | Complete headless test suite: real asset import and compression, 16 modular looks, both Studio characters, local saves, navigation, seating, placement, five socket-room tests and seven economy tests. | Physical Android acceptance, production server and store release. |

The playtest remains a development build. Studio characters are solo-only, fixed-outfit presentations; online sessions still use the modular avatar. The city environments, social systems and economy remain at the prototype level described below. No production service or purchases are enabled.

## 0.2.0 development checklist

| Area | Verified in this build | Open work |
|---|---|---|
| Characters | Weighted limbs, portrait controls, legacy look migration, four GLB armatures imported into Blender 4.3.2 | Body sliders, seamless topology, authored animation and garment fit |
| World | Map navigation, Coastline floor and clearances, six stamps, Downtown clock and lighting | Residential, Underground, Creative Quarter, accessible commercial interiors and swimming |
| Social | Five network tests including mutual friend messaging, third-party exclusion and blocking | Account recovery, offline delivery, moderation, hosting and multiple rooms |
| Regression | Desktop GL render through travel, seating, apartment edits, album and reload. Seven isolated ledger tests | Android installation, multitouch, frame times and thermal stability |

The remaining property, economy, creator, business, activity and launch tasks from the previous checklist remain open. No public backend is deployed.

## Archived 0.1.0 checklist and build record

Each stage stays open until integration, regression, mobile performance and release checks pass. No physical phone was available for this build.

| Milestone | Implemented and exercised | Remaining |
|---|---|---|
| 1 · Foundation | Landscape menu, controller, camera, plaza, touch input tests, local save round trip | Device lifecycle, safe areas, frame pacing, endurance |
| 2 · Character | Five appearance slots, three outfit presets, idle, walk, run, wave, dance, seated pose | Weighted skeleton, facial and body editor, authored motion, garment fitting |
| 3 · Social | Guest sessions, real socket exchange, chat, peer views, reconnect, contacts, reports and blocking | Durable accounts, private chat, groups, consent, moderation and age protections |
| 4 · World | Downtown waterfront and transition to apartment | Four additional districts, interiors, time cycle, multiple room instances |
| 5 · Homes | Local starter home, furniture collisions and movement, sofa, saved arrangement | Server ownership, inventory, materials, multiple layouts, hosting |
| 6 · Economy | Isolated SQLite Credits module and idempotency tests | Authenticated shop integration, abuse controls, premium receipts |
| 7 · Businesses | Isolated boutique permits and sales totals | Commercial properties, operations, staff and reputation |
| 8 · Creators | Reviewed metadata-only products and commission tests | Storefront UI, validated asset pipeline, rights and moderation tooling |
| 9 · Activities | Discovery passport, local photos, synthesized four-lane rhythm challenge | Event scheduling, competitions, car meets, shared progression |
| 10 · Polish | Instanced world meshes, two quality settings and Android debug export | Profiling, LODs, production art, accessibility, security review, release signing and store readiness |

## Build record

- Godot 4.8 stable Linux on Mesa software OpenGL rendered the menu, plaza, wardrobe, passport, rhythm board, social panel, apartment, seating, placement editor and photo album. Headless checks covered controls, collision-free discovery points, 16 appearance combinations, seating rotations, home constraints and profile restoration. The integrated rhythm test exercises opening and leaving. Full score, replay and first-beat touch were separately exercised during implementation.
- Four room tests passed with loopback WebSockets including two Godot network clients, plus seven independent ledger tests. No internet-hosted server, production load or payment test was performed.
- Blender 4.3.2 imported all four reference GLBs. These assets remain prototypes.
- Android package org.afterhours.world targets API 36 with ARM64 and ARMv7 libraries. apksigner verified v2 and v3. aapt2 warned about a missing optional themed icon resource. No device installation or 30/60 FPS claim. The preview is a desktop capture.
- APK SHA-256 for the supplied debug build is b4f6a4138b0f3f79e3b43a3fd55035c26047b3816b7db75011a8675c41bd8bea. Signing keys are excluded.

## Limits

Local photos have no quota or deletion UI. Changing rooms returns to spawn. Apartment furniture can restrict traversal. Other players can appear inside scenery because server movement checks enforce speed and bounds only. Guest identities can be reset. Real-money purchases and arbitrary user uploads are disabled by design. Limit access to trusted testers.
