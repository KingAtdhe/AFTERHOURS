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
| build, height | `Looks.BUILDS`, -3 to 3 steps of .85 % |
| skin, hair, eyes, lips, lids, cheeks | names of `palette.gd`, "" as they were made |
| top, under, bottom, shoes | names of `Palette.CLOTH` for the clothes that are worn |

`avatar.dress(person, worn)` puts all of it on; `set_person()`, `wear()`, `set_model()`
do parts of it. speak(), listen(), react(), look_at_point(), feel() are as before.
Owning a person (`w_x`) includes their outfit (`o_x`), see `profile.owns_outfit()`.

## How it is shown
- `<name>_m.png` says for every place of the picture what it is: skin, hair, top, second
  top, bottom, shoes, or something that keeps its colour. `whole.gdshader` turns each of
  them into the chosen colour with one small matrix; nothing is loaded for people who are
  unchanged. Lips, eyes, lids, cheeks and brows are painted in the front picture of the face.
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
- Top and trousers of two people. Coats, long shirts and dresses hide the waist of their
  own body only; with others there were steps and holes. Whole outfits always fit.
- The clothes of Bella, Scarlet, Juno, Priya and Salome: too much of them was hidden under
  their long hair when they were made. With Amara, Yuna, Selene and Noor the gaps are small;
  `whole_mix.gd` fills them with a smooth piece in the colours round about (`lend` in
  `whole_zones.py`, table "under"). Close up from behind one can see that this piece is plain.
- Finn never wears anything else (`Outfits.STAYS`), his hood is all there is of his hair.
- The faces of residents for players.

## Adding somebody
1. A picture: one adult, front view, arms a little away from the body, plain background.
2. Tripo: image_to_model (HD 3.5, detailed texture), smart_low_poly (20000 triangles, bake),
   rig (biped, mixamo), export glb with 4096 textures to `/home/claude/src3d/people/whole/raw_<name>.glb`;
   undo its compression with gltf-transform (copy, dequantize) to `dec_<name>.glb`.
3. `tools/whole_people.py <name>:<female|male>` brings pose, joints and pictures into one form.
4. `tools/whole_faces.py draw|find|lay <name>`: eyes, lids and mouth (needs mediapipe for find).
5. A line in `tools/whole_zones.py`: where top, trousers, shoes and sleeves end. Then
   `tools/whole_regions.py mark <name>` and `sums`, `tools/whole_parts.py measure <name>`,
   and `godot --headless --path client -s ../tools/pack_whole.gd -- <name>`.
   `whole_regions.py look out.jpg <name>` shows the regions. Look at them.
6. Entries in `looks.gd`, `outfits.gd`, `person.gd` FACES; skirts also in `whole.gd` SKIRTS,
   prints in PRINTS. Then `tools/export_catalogue.gd` for the server.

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
- `tests/person.gd` looks at every fifth pair; AFTERHOURS_ALL_PAIRS=1 at all of them.

## New people and credits
Eight of the twenty planned people were finished: Ada, Freya, Mei, Lucia, Ravi, Lars, Jamal,
Hiro. Then Tripo answered "There are not enough credits for this operation"
(insufficient_balance). The other twelve pictures are ready to be made into models:
`/home/claude/src3d/people/pictures/look_<name>.png` for zuri, diego, hana, george, ingrid,
noah, carmen, samir, aisha, tane, tess, milo.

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

Pictures: 20 x 595 = 11,900 ElevenLabs credits. Tripo, estimated from the price rules (the
account shows no sums): about 95 for each person.
