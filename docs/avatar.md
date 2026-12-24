# Avatar

Everybody is a whole person: see [round4_people.md](round4_people.md) for what can be
changed, how it is shown, how to add somebody and what happens to old saves.
`client/actor/local_avatar.gd` is the actor for the player, other players and residents:
it faces local -Z with its origin on the floor, the movement controller owns position and
facing. Tests: `tests/person.gd`, `tests/avatar_import.gd`, `tests/emotes.gd`, `tests/duets.gd`.
