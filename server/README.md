# AFTERHOURS online server

One Python process and one SQLite file. **No server is hosted today.** The app has no public address built in: players type one, or play solo. `DEFAULT_SERVER` in `client/online/protocol.gd` is empty; once a real server runs, put its `wss://` address there and the address field disappears behind "Other server".

## Try it on one computer

From the repository root, with Python 3.12 or newer:

```sh
python -m venv .venv && . .venv/bin/activate
python -m pip install -r server/requirements.txt
python server/main.py --db afterhours.sqlite3
```

In the game open Social, enter a nickname and `ws://127.0.0.1:8765`. For a second player on the same Linux computer: `XDG_DATA_HOME="$(mktemp -d)" godot --path client`. On a phone, 127.0.0.1 is the phone itself; use the computer's address in your own network and start the server with `--host 0.0.0.0`. That connection is not encrypted, so keep it to a network you control.

## Put it on a small VPS

One core and 1 GB of memory are plenty (see the load test). You need a host name that points to the machine.

1. Install Docker with the compose plugin: <https://docs.docker.com/engine/install/>. Open TCP ports 80 and 443 in the firewall, and nothing else except SSH.
2. Copy the `server` folder to the machine, for example `scp -r server you@example.org:afterhours`, and `cd afterhours` there.
3. `echo "DOMAIN=play.example.org" > .env` with your own host name.
4. `docker compose up -d --build`. Caddy fetches and renews the TLS certificate by itself.
5. Check it: `curl https://play.example.org/healthz` answers with `"ok": true`, the number of players and the tick time.
6. In the game, join `wss://play.example.org`.

Update with a new copy of the folder and step 4 again. Players see "Connection lost" and return on their own within seconds. The server and the app must come from the same version: the server refuses other protocol versions with a message to update.

**Another reverse proxy.** Pass WebSocket upgrades, set `X-Forwarded-For` to the real client address yourself, replacing what the client sent, and start the server with `AFTERHOURS_TRUST_PROXY=true`. Without it every player counts as one address and the limits below lock people out. Only turn it on behind a proxy: otherwise players could invent addresses. Never expose port 8765 itself to the internet.

## Settings

Environment variables, or the same names as options (`--room-size 24`).

| Variable | Default | Meaning |
|---|---|---|
| `AFTERHOURS_DB` | `afterhours.sqlite3` | Database file |
| `AFTERHOURS_HOST`, `AFTERHOURS_PORT` | `127.0.0.1`, `8765` | Where it listens |
| `AFTERHOURS_MAX_PLAYERS` | 200 | Players in total |
| `AFTERHOURS_ROOM_SIZE`, `AFTERHOURS_HOME_SIZE` | 24, 12 | Players per district copy and per home. A full district opens another copy |
| `AFTERHOURS_CONNECTIONS_PER_ADDRESS` | 16 | At the same time |
| `AFTERHOURS_JOINS_PER_MINUTE` | 30 | Per address |
| `AFTERHOURS_ACCOUNTS_PER_HOUR` | 20 | New guests per address |
| `AFTERHOURS_RECOVERIES_PER_HOUR` | 10 | Recovery attempts per address |
| `AFTERHOURS_TRUST_PROXY` | false | Read the address from the proxy |

## Backups

Everything worth keeping is the database. Copying the file while the server runs can give a broken copy; use the tool:

```sh
docker compose exec game python admin.py backup /data/backup-$(date +%F).sqlite3
docker compose cp game:/data/backup-$(date +%F).sqlite3 .
```

Run it daily from cron, keep copies on another machine, and delete old ones. To restore: `docker compose stop game`, put the copy in the volume as `/data/afterhours.sqlite3` (owned by user 10001), remove `afterhours.sqlite3-wal` and `-shm`, and start again. Players lose what happened after the backup.

## Moderation

`docker compose exec game python admin.py reports` lists reported players, `ban <player id>` and `unban <player id>` act within five seconds. `blocked_words.txt` is the word filter; add words in the languages of your players and restart. The filter and the limits do not replace a person: read reports daily while the server is open to strangers. A banned person can return as a new guest.

## What the server decides

- **Appearance.** Clients name a character, clothes and colours by id or name. The server checks every id against `catalogue.json` and the player's online purchases, and takes off the rest. No files, addresses or scripts are ever accepted from a client.
- **Credits.** `economy.py` keeps a ledger: 500 online Credits to start, 100 once per UTC day, prices from the catalogue. Each purchase has a request id, so a repeated request never pays twice. Solo Credits, items and levels on the phone never enter, and online ones never leave.
- **Emotes.** Only those in the catalogue, and only for characters that have the motion.
- **Emotes for two.** The other player must say yes within 15 seconds. Everyone chooses who may ask: everyone, friends or nobody; after a no the same person cannot ask again for 30 seconds. The server picks the place and the starting moment, and either player can stop at any time.
- **Seats.** One player per seat; whoever comes second is told to stand up.
- **Parties.** Title, music and light come from fixed lists. The owner of the home decides who enters: friends, a code, or a guest list. Only the owner can change or end the party and remove guests.
- **Gifts.** Bought from the catalogue for a mutual friend, paid with Credits from daily bonuses only, three given and three received a day. See `docs/economy.md`.
- **Profiles.** Nickname, appearance, a status from a fixed list and badges from a fixed list. There is no free text. Badges are the stamps the player's own phone reports from solo play; the server cannot verify them, and they are worth nothing.
- **Movement.** Positions stay inside the place and within 8 m/s. Walls are checked by the client only.
- **Homes.** Closed until the owner opens them to friends, to a guest list or by an 8 character code, which changes each time and is limited to five attempts per minute. Visitors see the home as its owner decorated it in solo play: which home, wall, floor and up to 60 pieces. The server checks that all of it exists and stands inside that home, but it cannot check solo purchases, so a home is decoration only and has no value online. Furniture is therefore not sold online. Removed players stay out until the home closes. A home closes 30 seconds after its owner's connection is lost.
- **Talk.** Public chat reaches 25 m. Four messages in eight seconds; links, contact details and listed words are refused or masked. Private messages go between mutual friends only. Messages are never stored, but whoever runs the server could read them. Blocked players never see or hear each other, in any place.

## What is stored

A random player id, the nickname, the online appearance, purchases and gifts, status and badges, friends, blocks and reports (who, whom, reason, time). Guest keys and recovery codes are stored as hashes. No e-mail, birth date, location or message is stored; the age check is a confirmation, not proof. Network addresses are kept in memory for the limits and are not written to the database. Players do this themselves under Social, Profile, Account: "Copy my data" writes everything stored about them to a file on their device, and "Delete account" removes it all at once, after typing the nickname. Gifts they gave stay with their friends, without a name. Reports about a deleted account stay for 90 days under a random case id, with only reason and time, and are then deleted automatically. The old key and recovery code never work again, banned or not. A banned player cannot join to delete the account; do it on request with `admin.py erase <player id>`. Copies in your backups stay until you delete those.

## Catalogue

`catalogue.json` is generated. After changing items, prices, places or emotes in the client:

```sh
godot --headless --path client -s ../tools/export_catalogue.gd
```

`tests/check.sh` fails when it is out of date.

## Protocol 4

JSON text frames; the first one is `join` with `version`, `name`, `of_age`, `place` and a `token` or `recover` code. The server answers `joined`, `wallet`, `wearing`, `room` and `contacts`, then ten times a second a `tick` with only what changed: `seen` (name and appearance of someone who came into view), `gone`, and `p` with positions in centimetres, heading in 1/100 radian, action and age of the sample in milliseconds. Clients send `pose`, `say`, `dm`, `befriend`, `unfriend`, `block`, `unblock`, `report`, `enter`, `visit`, `code`, `home`, `remove`, `wear`, `buy`, `bonus` and `recovery`, and for being together `ask`, `answer`, `stop`, `cheese` (photo timer), `party`, `guests`, `gift`, `unwrap`, `card`, `export` and `erase`; `main.py` and `social.py` have one `on_` method for each. A `duet` from the server names both players, the place and the start on the server's clock, the same clock as the ticks, so both sides show the same moment whatever their delay. Anything malformed ends the connection.

## Tests

`python server/test_room.py -v` uses real sockets and includes two complete Godot games that meet, buy, dress, run, visit a home and block each other, and two that dance, walk hand in hand, take a photo, send a gift, hold a party and delete an account. `python server/load.py` runs 60 simulated players against a real server process and reports tick time, processor, memory and traffic.
