# Round four: games and motions (notes for whoever goes on)

## Where things are
- `client/play/games.gd` (`game.games`): list of games (`KINDS`), start, place, opponent, pay, results, page. `round.gd` is what every game shares (people, camera, bar, hint, end), `figure.gd` one person in a game (clips on their own clock, holding things), `pads.gd` buttons for several fingers, `props.gd` things in hands and on the ground.
- One file for each game: `spar.gd` with the rules in `bout.gd`, `dance.gd`, `arm.gd`, `rps.gd`, `race.gd`, `fishing.gd` with `fish.gd` and `book.gd`, `hunt.gd`, `fashion.gd` with `taste.gd`, `snow.gd`, `snapshot.gd`, `trivia.gd`, `four.gd`.
- A new game: extend `round.gd`, fill `begin()`, `step()`, `pressed()`, `demo()`, call `end({won, score, lines, stars, worth})`, add it to `KINDS`, `SCRIPTS`, `Balance.GAMES` and the lists in `tests/games.gd`.
- Seated games own the screen (`game.screen == "playing"`). Roaming ones (race, hunt, photo) set `roaming`; `travels` lets them survive a journey, `alone` hides the buttons of the city.

## Interface
- `start(kind, with := "") -> bool`, `available(kind, with) -> bool`, `why_not(kind, with) -> String` (the reason in words), `busy()`, `holds()`, `stop()`, `signal began(kind, with)`, `signal over(kind, with, result)`. `with` is the id of the resident who really played.
- `result`: `won` (true, false, null), `score`, `done`, `pay` (Vector2i Credits, XP), `lines`, `stars`, `title`, `record`.
- Commands: `games`, `game:<kind>`, `game:<kind>:<resident>`, `lean`.
- Counters in `life.stats`: `g_<kind>`, `g_<kind>_won`, `g_<kind>_best`, `g_with_<resident>`, `game`, `game_won` (with `d_` for today), `fish_<id>`, `fishmm_<id>`, `hunt_seed`, `hunt_step`, `hunt_from`, `fashion_last`, `way_walk`, `way_sit`.
- Places: `const ANCHORS` of a district may name `spar`, `mat`, `open`, `play` (room for games), `race_start`, `fish` or `water`, `rail`, `snow`; a constant `SNOW` also makes a place snowy. A `Vector3` has no heading: give fish and rail spots as `{"at":..., "yaw":...}`, with -Z looking at the water.

## Pay
`Balance.GAMES` for a clear win, a third for a loss; `GAME_FADE` lowers every further game of a kind on one day down to nothing; `GAME_DAY` caps all games together.

## Motions
- `tools/play_moves.py`: sparring, fishing, snowballs and so on, packed into the duets library because games drive them by a clock (`imported_model.together`). `tools/emote_moves.py`: 17 new emotes, `lean_rail`, five walks, three ways to sit. `tools/duet_moves.py`: `walk_arm`, `offer_flower`, `toast`, `dance_turn`, `arm_wrestle` (a scale from lost to won, not a time).
- Build: `make_emotes.py <glb> <who> <folder>/<who>.bin [play] [names]`, `make_duets.py`, then `build_emotes.gd -- <folder> [duets] add` (adds to what is there).
- Look: `tools/render_play.gd`, `tools/render_duets.gd` (also with people like `w_bella`).
- `avatar.style("walk", "walk_easy")` and `style("sit", ...)`: names in `Emotes.STYLES`. The player chooses in the emote picker, residents have `Emotes.HABITS`.
