# Downtown playtest

Run from the repository root with Python 3.12 and Godot 4.8 available on PATH.

```sh
python -m venv .venv
. .venv/bin/activate
python -m pip install -r server/requirements.txt
python server/test_room.py -v
python server/main.py --db afterhours.sqlite3
```

Open Social in Downtown, enter a nickname and join `ws://127.0.0.1:8765`. For two desktop clients on Linux, launch one with `XDG_DATA_HOME="$(mktemp -d)" godot --path client` to isolate its guest profile. Another device needs a reachable address. Bind with `--host` and the server's private LAN IP only on an isolated test network, then enter that IP in the URL. Loopback on a phone points to the phone. For all other networks put a TLS reverse proxy in front of loopback and use `wss://`. No public endpoint, TLS certificate or hosting is bundled. Never send real credentials or personal information.

## Protocol and authority

- One process hosts one 32-person room. The first JSON text frame contains a join request. An empty token creates a guest. Reconnection uses a server-issued opaque bearer token, scoped by endpoint in a local user data file. The database stores a digest, guest ID, non-unique nickname and last disconnected appearance. Only one session per guest is allowed. Losing the local key loses the identity. Back up the database separately from the source.
- Godot sends pose targets at up to 10 Hz. The server bounds travel by elapsed time and 8 m/s, clamps the horizontal rectangle, validates seven appearance slots and the wave/dance actions, then publishes changed views at up to 10 Hz. Idle views refresh every 15 seconds. The client retries lost connections five times with increasing delay. Server positions restart at spawn. Collision with scenery is client-side. No local prediction reconciliation or cross-room handoff is implemented.
- Chat and avatar visibility use a 25 m radius. Chat is public, limited to 160 characters and four messages per eight seconds. Simple filters reject common contact patterns. The server does not store transcripts. Clients retain up to 40 messages until leaving.
- Protocol version 2 sends eyes and face in addition to the five legacy slots. Values are integers from 0 to 3. Older profiles and five-slot poses default both new fields to zero. A version 1 connection receives only the five legacy fields.
- In Friends, select DM for an online mutual friend. The server verifies both directions and checks blocks before forwarding to that friend and echoing to the sender. Private messages share chat filtering and rate limits. The client keeps up to 40 messages per thread in memory and clears them on removal, block or explicit disconnect. Offline delivery is unavailable. The server can read messages, so use only a trusted playtest host.
- Friend requests require a nearby player or existing invitation. Mutual requests establish friendship and share online status. Contacts including invitations are capped at 64. Blocking removes both directions and suppresses future visibility and communication between those guest IDs. Reports record the pair and time in SQLite for manual review. There is no automated enforcement. The profiles.banned flag denies future logins.
- The guest service has no purchase, inventory or upload endpoint. Do not attach real economic value to guest identities. Before public operation add durable authenticated accounts, secure mobile token storage, stronger moderation and age protections, evidence handling, retention controls, abuse resistance across guest resets, monitoring and load testing.

The test suite opens real loopback sockets on ephemeral ports with disposable databases. Its Godot test drives two network clients, the social panel, appearance, public and direct chat, invitations, connection recovery and blocking. Python tests cover invalid authentication, rate limiting, movement, proximity, reports and persistence.
