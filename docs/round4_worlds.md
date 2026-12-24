# New places and winter (round four, agent worlds)

One list, `client/world/places.gd`, holds everything a district beyond the first three needs: title, scene, passport stops, walkable box, map pin, music, ambience, ground for footsteps. main.gd, the map, the cover, audio, progress, the online protocol, the save and the residents read it. **A new place is one entry, one scene and one picture.**

| id | name | stops | things to do | anchors |
|---|---|---|---|---|
| village | Tannfell | Countdown Square, Mirror Lake, Warm Springs, Star Lookout | skates (glide on the lake), countdown with fireworks, tower bell, sled run, telescope, log on the fire, sled dog | stage, countdown, ice, race_start, spar, photo, fish, date_1..3 |
| fair | Merrylight Quay | Big Wheel, Carousel, Catwalk, Paper Moon | wheel, carousel, teacups, fashion show, hammer, claw machine, lucky wheel (one prize a day, 5 to 40 Credits), photo in the moon | stage, runway, wheel, carousel, fish, spar, race_start, photo, date_1..3 |
| park | Alderwater Park | Rose Pavilion, Rowing Pier, Training Yard, Picnic Meadow | row on the lake, swing, feed ducks, throw the ball, picnic (2), paper lanterns, gong, training post | spar, fish, race_start, stage, photo, date_1..3 |
| glasshouse | Moonfern House | Moon Pool, Bell Flowers, Fern Grove, Lily Lounge | bell flowers, fireflies, candle wishes, moonbeam photo, owl | stage, photo, date_1..3, race_start, fish, spar |

`const ANCHORS` in each scene is a dictionary name -> Vector3 on walkable ground; tests/world.gd proves that every one can be reached.

## How a place works
- `world/place.gd` extends city.gd: painted ground (`_paper`, `_trail`, `_blot`, `_lay_ground`), mountains (`_range`), walls (`_bound`, `_pillar`), turned shapes (`_lathe`), moving parts (`_moving`, `_herd`). Weather, bulbs with a glow and fireworks are in city.gd.
- Things to do: `_thing(id, title, at, reach)` and a function `_do_<id>()`. play.gd shows `room.offers(position)` as buttons; main.gd sends "do:<id>" to `room.do(id)`.
- `ride(title, seconds, pose, eye, action, mate, over, leave)` takes the player on a trip (`screen == "ride"`). With a `mate` seat a resident who is following the player comes along.
- `pose_for(...)` is a photo spot with poses. `beds` adds loops to the ambience of the moment.
- Counters for quests: `trips`, `countdown`, `show`, `luck`, `hammer`, `claw`, `husky`, `log`, `ducks`, `ball`, `picnic`, `lanterns`, `bells`, `fireflies`, `wish`, `owl` (also with `d_` for today).

## Winter in the city
`world/season.gd`: snow from 1 December to 28 February, New Year's lights, clock and rockets from 27 December to 6 January, by the date of the device; the settings switch between by the calendar, always, never (`winter` in the save). `Season.forced_date` is for tests and pictures. The snow is a term in surface.gdshader and facade.gdshader, so it costs no draw call.

## Making things again
- Models: raw files in /home/claude/src3d/worlds; sizes and repairs in tools/prepare_props.py (lights that shine: SHINE, GLOW). They are Tripo smart mesh models: one step, already low-poly.
- tools/far_props.py: coarse copies for hedges and woods. tools/build_ground.py: snow, grass, gravel. tools/build_places.gd: pictures for map and cover. tools/build_audio.py now makes only what is in the raw folder.

## For the lead
- `GUESTS` and `of(place)` in resident_cast.gd are a first choice of who visits where; change freely.
- Talk lines about the new places are missing (talk.gd only knows their names for "where is X").
- Fishing, races and sparring have anchors but no button of ours: the games node should offer them.
- Rides and things to do also work online, but others only see the player stand there.
