# Round four: what a social world needs (24 December 2026)

## What the big ones do (store pages, guides and one comparison article, read 24 December)
Rules of play are free to use; names, designs, texts, layouts and characters of other games are not.

| What keeps people there | Seen in | Here before | This round |
|---|---|---|---|
| Deep change of one's own person | Avakin Life, IMVU, ZEPETO, Highrise | whole people, not changeable | people |
| Home: decorate, several homes, parties with guests | Avakin Life, IMVU, Brookhaven | furniture, four homes | home |
| Pets and companions | Avakin Life, Play Together | sleeping cat and dog | home |
| Many short games, also against each other | Play Together, Rec Room | café, delivery, rhythm | games |
| Fishing and a collection book | Play Together | none | games |
| Fashion contests with votes | Avakin Life, IMVU, Highrise | none | games |
| Relationships with a direction: friend, love, rival | The Sims Mobile | friendship only | lead |
| Stories and quests | Avakin Life, The Sims Mobile | tasks | lead |
| New places and seasons, events | all | three districts | worlds |
Complaints to avoid: overlapping clothes, lists without favourites, low job pay, tight limits on furniture, strangers asking for personal data, pay walls, hard to find things.

## Rules for everybody in this round
- Read docs/agent_guide.md (your worktree, tools, phone budget, quality) and only the parts of docs/handover.md that you need. Exception to the guide: you DO push your own branch, never main, no pull requests, no releases, never a shallow fetch.
- Every heavy command (godot, blender/bpy, tests/check.sh, xvfb-run) goes through `slot`, for example `slot timeout 300 godot --headless ...`. There are two slots for four agents. Never kill processes you did not start; no killall or pkill.
- Paid tools only as your task allows. Count every call in /tmp/<name>/credits.csv. If Tripo or ElevenLabs says that credits ran out, stop using it and quote the exact message.
- Original designs, tasteful, everybody is an adult. No brands, known characters or real people. No dead buttons, no fake features. LOOK at pictures of everything you make. Say what you did not check.
- Commit each finished point, push often. Touch files of others only by a few added lines of wiring. Do not change the version, README, docs/status.md or docs/handover.md; put your notes in docs/round4_<name>.md.
- Commit messages end with the two attribution lines from your task.

## Who owns what
- **people** (wt/people4): client/actor/** except emotes.gd and duets.gd, client/ui/{creator,wardrobe,thumbs,shop}.gd, the look in profile.gd and online/protocol.gd.
- **worlds** (wt/worlds4): new files client/world/<place>.gd, ui/map.gd, ui/cover.gd, main.gd `_travel`, game/audio.gd, district lists in protocol.gd and server/rules.py, progress stamps.
- **games** (wt/games4): new folder client/play/, client/actor/emotes.gd and duets.gd, tools/emote_moves.py and duet_moves.py.
- **home** (wt/home4): client/world/{home,furniture,sofa_visual}.gd, ui/{decorate,homes}.gd, new client/world/pets.gd.
- **lead**: client/world/{mind,talk,lore,phrases,resident,residents,resident_cast}.gd, client/game/locals.gd, ui/company.gd, new client/game/bonds.gd (relationships, dates, gifts, quests), version and release.

## Contracts
- Games: `client/play/games.gd` (node `game.games`), `const KINDS := {kind: {"title","line","with": bool, "minutes"}}`, `func start(kind: String, with := "") -> bool` (with = resident id or "" alone), `func available(kind, with) -> bool`, `signal over(kind: String, with: String, result: Dictionary)`; result has `won` (bool or null for a draw), `score`, `done` (false when left early). The lead offers them from talks ("challenge me") and pays friendship; the games node pays Credits and XP through profile.life.
- Places: a new district has the same functions as city.gd/coast.gd/roof.gd (`hangouts()`, `seats`, `hour`, surfaces, passport stops). `client/world/resident_cast.gd` gets no new people; the lead lets residents of other districts visit through `const GUESTS` there.
- Home: home.gd gets `hangouts()` in the format of city.gd, so that invited residents can live an evening in it. Pets: `profile.life` counters and a `pet` entry; `signal petted`.
- People: `profile` keeps one dictionary for the changed person; `avatar.dress(...)` applies it; speak(), listen(), react(), look_at_point(), feel() keep working.

## Credits (the owner, 24 December: "Use all the credits")
The old cap for Tripo no longer holds. Left by estimate: Tripo about 13,000 (the balance cannot be read), ElevenLabs 20,428 (account_get_usage reads it).

| Agent | Tripo | ElevenLabs |
|---|---|---|
| people | 4,500 | 12,000 (pictures of new people, 595 each) |
| worlds | 5,000 | 4,500 (music, ambience) |
| home | 2,500 | 1,000 (sounds of pets and things) |
| games | 700 | 2,500 (sounds) |

- Spend them on things players see and use, not on repeats. One take each; a second attempt only for a clearly failed result. Reckon 65 for a prop (HD plus low poly), 110 to 120 for a person with a rig.
- At most two Tripo tasks run at once for ALL agents together: `tripo-take <name>` before submitting (waits for a place), `tripo-give <name>` after the task has ended. One place per agent.
- Download every result at once and keep it in /home/claude/src3d/<name>/.
- When credits run out: note the exact message in /tmp/<name>/credits.csv and in the report, and finish with what is there.
