# Homes

`client/world/home.gd` builds the room, its view, the placement rules, decorating and seats. `client/world/furniture.gd` holds the catalogue (`ITEMS`) and builds a piece on its own (`Furniture.build(id) -> Node3D`, `Furniture.icon(id) -> Texture2D`). `client/ui/decorate.gd` is the decorating screen, `client/ui/homes.gd` the list of homes.

## Owning
Furniture has `"stack"`: one purchase is one piece. `life.buy(id)` can be called again for another copy and counts them in `life.stats["have_<id>"]`. `Furniture.stock(life, id)` is the total owned, `room.spare(id)` what is still in the tray here. Starter pieces include one free copy; `life.owns()` is false for them until another one is bought, so use `stock` for furniture. Finishes and homes are bought once. A piece stands in one home at a time.

## Layout
A row is `[id, x, z, turn]`: half-metre cells and quarter turns, front towards +Z at turn 0. Wall pieces hang on wall 1 (left), 2 (entrance) or 3 (right) and slide along it. `profile.homes` is `{"now": home, <home>: {"items": rows, "wall": id, "floor": id}}`. Saves up to 0.4 have six `[x, z, turn]` rows in `profile.layout`; they are converted once, with the old rug and prints added where they fit. `load_layout` accepts or refuses a whole layout; `restore_layout` (used on opening a save) returns pieces that no longer fit to the tray.

Rules: inside the walls, no overlap, entrance and kitchen free, legroom in front of sofas and armchairs, rugs under furniture but not under each other, small things only on tables (they travel with the table), no pictures on glass, over the kitchen, across the door or behind tall furniture, and a decoration step may not close off the way to the door.

## Style, fine places and layouts
A row may have a fifth value: `{a: extra degrees, s: size in %, h: height on the wall in cm, l: shelf, f/w/m/p: colour of fabric/wood/metal/paint, k: cloth, photo: file}`; everything at its usual value is left out. `profile.homes[home].style` holds wall, panel, ceiling, curtain, view, season, light and frame choices (`client/world/style.gd`, `Style.sanitize`), `plans` up to five saved layouts, `book` the guest book, `beds` the garden. Pieces are tested as turned boxes; a piece that is let go in a bad place settles in the nearest free one. The server checks rows and style in `server/rules.py` (`clean_more`, `clean_style`); photos are never sent.

## Garden
Orchard House (`yard`, `door`, `fixed`, `with` in `Home.HOMES`) has a walled garden and two raised beds. `client/world/garden.gd` holds what grows: three places in each bed, real days, water once a day as a help, nothing wilts. `client/ui/garden.gd` is the page of a bed.

## Seats
`seats` lists `[x, cushion height, z]`, measured on the model; tests/home.gd compares them with the mesh. A tap on a piece picks the nearest cushion with legroom and emits `seat_tapped`. `seat_transform(piece, seat)` and `seat_camera(piece, seat)` place the avatar and camera.

## Assets
- `tools/build_home_surfaces.py`: floors, wall finishes, rugs, pictures and the shared atlas for Blender pieces, from `art/surfaces/home_*.jpg`.
- `tools/model_home.py`: Blender pieces, kitchen, door and curtains in `client/assets/home`, one mesh and the atlas material each.
- `tools/prepare_props.py`: cleaned Tripo pieces in `client/assets/props`.
- `tools/render_icons.gd`: tray and shop pictures. Run it again after changing a piece.

- `tools/build_paint.py`: which parts of a piece can be coloured; run it after adding a model.

Tests: `tests/home.gd`, `tests/party.gd`, `tests/garden.gd`, `tests/pets.gd`.
