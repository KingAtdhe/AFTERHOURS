# Whole people: notes of round four

Everybody in the game is one piece made from a picture (Tripo): head, hair, clothes and
shoes. The older kinds of characters are gone: the simple avatar, the Studio models in
`avatars/`, the faces and hair of the creator, and 61 single garments.

## What a person is
One dictionary in `profile.person` (`actor/person.gd`, cleaned by `Person.sanitize`):

| key | values |
|---|---|
| face | `w_...` somebody one can be (`looks.gd` ITEMS), `r_...` a resident (never a player) |
| outfit | "" for their own clothes, or `o_...` (`outfits.gd`), only of the same sex |
| legs | "" or `o_...`: only the trousers (skirt) and shoes of another outfit, under clothes that hang over the waist |
| build, height | `Looks.BUILDS`, -3 to 3 steps of .85 % |
| skin, hair, eyes, lips, lids, cheeks | names of `palette.gd`, "" as they were made; for a headscarf (`Palette.SCARF`) "hair" is one of the cloths |
| top, under, bottom, shoes | names of `Palette.CLOTH` for the clothes that are worn |

`avatar.dress(person, worn)` puts all of it on; `set_person()`, `wear()`, `set_model()`
do parts of it. speak(), listen(), react(), look_at_point(), feel() are as before.
Owning a person (`w_x`) includes their outfit (`o_x`), see `profile.owns_outfit()`.

## How it is shown
- `<name>_m.png` says for every place of the picture what it is: skin, hair, top, second
  top, bottom, shoes, or something that keeps its colour. `whole.gdshader` turns each of
  them into the chosen colour with one small matrix; nothing is loaded for people who are
  unchanged. Lips, eyes, lids, cheeks and brows are painted in the front picture of the face.
- The region maps are imported in high quality (ASTC, BPTC): the smaller formats blur the
  borders between regions over whole blocks of four pixels, which showed as fringes.
  Graphics chips read them at no extra cost, but the software renderer here (llvmpipe) does
  not: a mixed person takes about ten times as long to draw. For many pictures set
  high_quality=false in the *_m.png.import files, import, and put it back afterwards.
- The Compatibility renderer works in screen colours, so all colour sums do as well.
- `whole_mix.gd` makes a pair of a head and the clothes of somebody else when it is first
  needed (about 0.1 s on this machine) and keeps the last eight. Two meshes: hair and skin
  above a line round the neck, clothes and skin below it. The neck of the head is laid on
  that of the clothes, long hair is laid over the new shoulders, both sides become one even
  colour, and the skin of the body takes the tone of the face. For other players it is made
  in a worker thread (`Whole.soon`).
- Glasses, earrings, hats and the backpack are placed from the marks of the face, the ears
  and the shape of the chest (`whole_wear.gd`). NOT lists what does not go with a head: hats
  on big buns and horns, glasses on people who have some in their picture.

## Not offered, on purpose
- Other trousers under clothes that end at the waist: blouses, aprons, a cropped jacket, dresses.
- The clothes of Bella, Scarlet, Juno, Priya and Salome: too much of them was hidden under
  their long hair when they were made. With Amara, Yuna, Selene and Noor the gaps are small;
  `whole_mix.gd` fills them with a smooth piece in the colours round about (`lend` in
  `whole_zones.py`, table "under"). Close up from behind one can see that this piece is plain.
- Hats on Aisha: her headscarf stays on, with every outfit.
- Finn never wears anything else (`Outfits.STAYS`), his hood is all there is of his hair.
- The faces of residents for players.

## Trousers under other clothes
`whole_legs.gd` makes a third mesh: trousers, bare legs and shoes of one person, brought to
the hips of the other, standing on their own soles (`joints()` mixes the two bodies). What is
above the hem is pressed inside the upper clothes. If the trousers end a little lower than the
hem, a short band in their colour goes on up. `tools/whole_parts.py` measures hem, rim and the
room inside; `tools/whole_legs.py` lists the pairs that fit in `whole_legs_data.gd` (HANGS: the
upper clothes that hang over the waist, NOT: pairs that did not look right).
Buying trousers means buying their outfit, except `slot: "legs"` in `outfits.gd`: trousers of
people whose upper clothes are not lent. Online they are `wear.outfits.legs`.

## Adding somebody
1. A picture: one adult, front view, arms a little away from the body, plain background.
2. Tripo: image_to_model (HD 3.5, detailed texture), smart_low_poly (20000 triangles, bake),
   rig (biped, mixamo), export glb with 4096 textures to `/home/claude/src3d/people/whole/raw_<name>.glb`;
   undo its compression with gltf-transform (copy, dequantize) to `dec_<name>.glb`.
3. `tools/whole_people.py <name>:<female|male>` brings pose, joints and pictures into one form,
   `tools/whole_weights.py <name>` puts the weights right. After packing look with `tools/check_bodies`.
4. `tools/whole_faces.py draw|find|lay <name>`: eyes, lids and mouth (needs mediapipe for find).
5. A line in `tools/whole_zones.py`: where top, trousers, shoes and sleeves end. Then
   `tools/whole_regions.py mark <name>` and `sums`, `tools/whole_parts.py measure <name>`,
   and `godot --headless --path client -s ../tools/pack_whole.gd -- <name>`, then `tools/whole_legs.py`.
   `whole_regions.py look out.jpg <name>` shows the regions. Look at them.
6. Entries in `looks.gd`, `outfits.gd`, `person.gd` FACES; skirts also in `whole.gd` SKIRTS,
   prints in PRINTS, words for the fashion show in `play/taste.gd` OUTFITS. Then `tools/export_catalogue.gd` for the server.

## Saves
`actor/old_people.gd` turns every older kind of person into the nearest whole look of the
same sex and keeps skin, hair, eyes, lips, height, build and the colours of the clothes.
Garments and extras that no longer exist are paid back once (`profile.refunded`, told by
`main.gd _refund()`); the server does the same for online purses at login (table `refunds`).
Homes, level, friends, photos and names are not touched.

## Online
`protocol.gd` person_rules(), rules in the exported catalogue. The version stays 4: older
apps may still come in, their garments are taken off with the retired kind "garments". An
outfit travels in `wear.outfits.outfit` and has to be owned on the server, or its person.

## For the lead
- `actor/duets.gd` lost one line (`avatar._rig.hide()`), because the simple avatar is gone.
- Tools of the emotes that read `client/assets/avatars/*-avatar-mobile.glb` need the copies
  in `/home/claude/src3d/avatars`. The clips themselves (`avatars/*.res`) stay in the game.
- `tests/person.gd` looks at every eighth pair of heads and outfits and every fifth of trousers; AFTERHOURS_ALL_PAIRS=1 at all of them.

## New people and credits
Seventeen of the twenty planned people are finished. In the second round Tripo answered
again "There are not enough credits for this operation" (insufficient_balance) when Milo
was to be made. Milo, Samir and Tane were made on 25 December in the afternoon, after a new top-up (models
below); their pictures are `src3d/people/pictures4/look_<name>.jpg` on source/3d-originals. Prices
planned (person and outfit): Milo 260 and 300, Samir 260 and 360, Tane 190 and 220.

| person | rigged model in Tripo |
|---|---|
| Ada | `01a2a823-b957-70ba-a2b3-10190f07601d` |
| Ravi | `01a2a836-84a8-7bac-89dc-fedce4104b65` |
| Freya | `01a2a860-4686-71e0-ae69-12462a8b4352` |
| Lars | `01a2a86a-d85e-7774-9d8a-62b53019a219` |
| Mei | `01a2a881-6b62-76a8-b9a4-8897d3398724` |
| Jamal | `01a2a88a-acb9-78a1-93c1-f21d2272b4e8` |
| Lucia | `01a2a890-ffe9-7956-aca7-7cbc92017889` |
| Hiro | `01a2a896-4b16-732d-a5d2-227a951c8d2d` |
| Aisha | `01a2a9f4-1fcd-716b-a0ce-5a3497383963` |
| Noah | `01a2a9fa-9af2-7d75-af9a-4d003c7eb8fd` |
| Carmen | `01a2aa00-9439-7adc-b277-74a9afd4fa07` |
| Diego | `01a2aa05-15ff-798b-9611-5fd08c8668e7` |
| Hana | `01a2aa0c-9906-7a9b-bf89-0966c34d1145` |
| Ingrid | `01a2aa12-8fcb-795a-8b39-d6c40671586f` |
| Tess | `01a2aa1a-13ef-75f8-b75b-d4af63982677` |
| Zuri | `01a2aa2c-04bc-76a2-8b1c-69f255a9af7e` |
| George | `01a2aa36-a734-7a7a-95ff-82d1f9e8d07b` |
| Milo | `01a2ad70-4edb-70a1-971d-3d86554dea35` |
| Samir | `01a2ad70-67d7-7d2c-95b9-a17cc198433f` |
| Tane | `01a2ad76-2022-7321-bf45-e338c07556a3` |

Pictures: 20 x 595 = 11,900 ElevenLabs credits. Tripo, estimated from the price rules (the
account shows no sums): about 95 for each person.

On 25 December the download server of Tripo (tripo-data.rg1.data.tripo3d.com) answered the
workspace with 403, "Sorry, you have been blocked" (Cloudflare), also over HTTP/2 as their
guide advises. Uploads and all tools worked. Do not work around it: ask for the files, which
the owner can download on her phone and attach; that is how milo, samir, tane and moves came. `late=[...]` boxes
in tools/whole_zones.py are applied after everything else: for beards and collars that the
automatic borders put on the wrong side. To rebuild `build/` in a fresh workspace: decode every raw file
(`w` is bella, `m` is dante), then whole_people, whole_regions mark, whole_parts measure.
