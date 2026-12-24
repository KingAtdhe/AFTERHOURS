# Round four: home

Wiring for other parts of the game.

## Parties (`game.party`, client/world/party.gd)
- `begin(["mara","theo"], {"tune":"club","light":"party"}) -> String`: resident ids of any district, at most five, both wishes optional. Returns "" or the reason why not (not at home, visiting, online, no room). Guests come one after another through the door.
- `finish() -> Array`, `page()` (the page during a party), `read_book()`, `score(ids)`, `taste(id, room)`, `remark(id)`.
- Signals: `began(guests)`, `came(id)`, `changed(score)`, `over(score, entries)` with entries `{who, words, day, score}`.
- The score counts what is in the room: music, food (`food` in the catalogue), free seats, light, room to dance, and the loves and hates of the guests in mind.gd `NATURE` (translated by `MEANS`; tests/party.gd checks that every word points at something real).
- `residents.open(where, in_room, who, guests)` takes the ids; `room.hangouts()`, `room.seats`, `seat_pose`, `seat_exit`, `ground()` and `threshold()` are the same words as in city.gd.

## Pets (`game.pets`, client/world/pets.gd)
- `enter(district, room)` is called by `_travel`; outdoors the pet follows on the trail of the player.
- `has_pet()`, `mine()`, `adopt(kind, name)`, `choose(i)`; signals `petted(kind, trust)`, `arrived(kind)`, `changed`. Kinds: cat, dog, rabbit, ferret, tortoise. Saved in `profile.pet`. Trust never falls.

## Garden (`room.garden`)
`sow`, `water`, `harvest`, `ripe()`; counts `sown`, `harvests` and `crop_<id>` in `life`, for tasks.

## Assets
Raw models are outside the repository (src3d/home4). `tools/prepare_props.py` holds the size, turn and repairs of each. Pets: `tools/rig_pets.py` gives each its own skeleton; `client/world/pet_body.gd` moves it with planted feet.
