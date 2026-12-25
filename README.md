# AFTERHOURS · 0.12.2

A playable Godot 4.8 Android-first development build. Downtown with a 20-minute day cycle, a daytime beach district, a private studio apartment, optional multiplayer through a separately operated test server. No purchase service or public deployment.

## Play

Open client/project.godot in Godot 4.8 and press F5, or run `godot --path client`. The APK is a debug build for Android ARM devices. Solo play works without a server and without internet.

- Move with the left stick, drag to look around, pinch to zoom. On a computer: WASD, Shift, mouse.
- Walk up to people and talk to them, by typing or by tapping a suggested reply. "Do something" offers dates, challenges, presents, favours and parties.
- The strip at the top left opens the journal: today's tasks, jobs, goals, the people you know and the passport.
- Map: Downtown, your home, Coastline, Halcyon Roof, Tannfell, Merrylight Quay, Alderwater Park and Moonfern House.
- Social connects to a server that somebody you trust is running, see [server setup](server/README.md). Never use a real name. The game has no public server of its own.

## New in 0.12.2

Every movement was looked at again; those that made no sense are gone. Four of the walk styles, laughing, posing, sulking, the curtsy (a bow for men), lively talking and the dances Dance, Hip-hop and Latin now come from recordings of real people.

The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

## New in 0.12.1

Men and women walk and run in ways of their own. The five other ways to walk are new for both, with hands that really are in the pockets. Men have their own Latin dance, lively talking and one standing pose.

## New in 0.12.0

Movements that look natural. Walking, running, waving, laughing, cheering, thinking and pointing are new, talking and standing got more variety. Three new emotes: Hip-hop, Latin and Crack up.

Three more people to be: Milo, Samir and Tane, with their outfits. The pictures of the emotes show the real people. 333 pairs of clothes and trousers.

## New in 0.11.0

Bodies that move like bodies. The waist and the back are no longer pulled along by arms and legs, the arms hang beside the body, the knees are straight when somebody stands, shoes stay on the ground when people sit down and get up. Talking and standing come from natural motions; listening, sitting, clapping and waving are new.

Nine more people to be: Aisha, Carmen, Hana, Ingrid, Tess, Zuri, Noah, Diego and George, with their outfits. Clothes that hang over the waist can be worn with the trousers of other outfits, 272 pairs.

## New in 0.10.0

People one can change. Twenty people to be, ten women and ten men, each with skin, hair, eyes, lips, make-up, height, build and the colours of every piece of clothing to choose; 33 outfits that fit all people of the same sex; glasses, earrings, hats and a backpack; six saved looks. The older characters, the character creator and the single garments are gone. Saves carry over: everybody becomes the most similar new person, and Credits spent on garments come back.

Four new places. Tannfell, a village in the snow with a frozen lake and a New Year countdown; Merrylight Quay, a funfair with a big wheel and a carousel one can ride; Alderwater Park with boats and a training yard; Moonfern House, a glasshouse that glows at night. Downtown wears snow and lights in winter.

Games. Sparring, dance battles, arm wrestling, rock-paper-scissors, races, snowball fights, a city quiz, four in a row, fishing with a book of 42 catches, treasure hunts, fashion shows and a photo of the day. Seventeen new emotes, new ways to walk and sit.

Love and rivals. Ask somebody on a date, choose the place, listen, dance; become a couple, or stay friends. Residents say no for reasons of their own. Rivalry from matches, presents they do or do not care for, favours that pay.

Home. Walls, floors, ceilings, curtains, light and view to choose, furniture in other colours and sizes, five saved layouts, 34 new pieces, a fifth home with a garden to plant. Five kinds of pets that come along. Parties with guests, a score and a guest book.

## New in 0.9.0

Residents one can really talk with. Each of the 19 has a life story, opinions, a different piece of news every day, and secrets for good friends. They understand several sentences at once, small typing errors and follow-ups such as "why?" or "and you?", ask questions of their own and remember the answers. Tell them about an exam tomorrow and they ask how it went. They know riddles and small games, pass on gossip, talk in twos and threes, and walk up to people they know. Three suggested replies can be tapped instead of typing. "Forget everything about me" makes one resident forget. It is still a set of rules on the device, in English, not an online service, and can misunderstand.

People are alive in the face: they blink, look around, move their mouths while speaking, nod, laugh and shrug. They breathe, stand in different ways, and their feet stay on the ground.

A smaller download: pictures are stored at the size a phone can show, and the scenery needs about a third fewer triangles.

Older versions are described in docs/status.md and in the history of this repository.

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
