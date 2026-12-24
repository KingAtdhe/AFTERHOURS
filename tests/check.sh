#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
XDG_DATA_HOME="$(mktemp -d)"
export AFTERHOURS_TEST=1 AFTERHOURS_REQUIRE_STUDIO=1 XDG_DATA_HOME
trap 'rm -rf -- "$XDG_DATA_HOME"' EXIT
python3 tools/optimise_assets.py --check
timeout 120 godot --headless --path client --import 2>&1 | tee "$XDG_DATA_HOME/import.log"
if grep -q 'ERROR:' "$XDG_DATA_HOME/import.log"; then exit 1; fi
for gender in female male; do
  timeout 45 godot --headless --path client -s ../tests/tripo_asset.gd -- "$PWD/client/assets/avatars/$gender-avatar-mobile.glb" --rig --animation --mobile-textures 2>&1 | tee "$XDG_DATA_HOME/asset.log"
  if grep -q 'ERROR:' "$XDG_DATA_HOME/asset.log"; then exit 1; fi
done
timeout 45 godot --headless --path client -s ../tests/tripo_asset.gd -- "$PWD/client/assets/furniture/cloud-sofa-mobile.glb" --mobile-textures 2>&1 | tee "$XDG_DATA_HOME/asset.log"
if grep -q 'ERROR:' "$XDG_DATA_HOME/asset.log"; then exit 1; fi
for script in control/test_player.gd world/test_city.gd ../tests/coast.gd ../tests/avatar.gd ../tests/avatar_import.gd ../tests/props.gd ../tests/garments.gd ../tests/person.gd ../tests/wardrobe.gd ../tests/emotes.gd ../tests/duets.gd ../tests/sound.gd character_test.gd ../tests/home.gd ../tests/pets.gd ../tests/migration.gd ../tests/minds.gd ../tests/world.gd ../tests/play.gd ../tests/together.gd ../tests/phone.gd ../tests/party.gd ../tests/garden.gd ../tests/session.gd ../tests/games.gd; do
  timeout 45 godot --headless --path client --fixed-fps 60 -s "$script" 2>&1 | tee "$XDG_DATA_HOME/output.log"
  if grep -q 'ERROR:' "$XDG_DATA_HOME/output.log"; then exit 1; fi
done
grep -q 'SESSION PASS' "$XDG_DATA_HOME/output.log"
# Places beyond the first three, one run each: grounds, seats, anchors, three minutes of residents.
for place in $(sed -n 's/^\t"\([a-z]*\)": {"title".*/\1/p' client/world/places.gd); do
  WORLD_PLACE=$place timeout 60 godot --headless --path client --fixed-fps 60 -s ../tests/world.gd 2>&1 | tee "$XDG_DATA_HOME/output.log"
  if grep -q 'ERROR:' "$XDG_DATA_HOME/output.log"; then exit 1; fi
  grep -q "WORLD PASS $place" "$XDG_DATA_HOME/output.log"
done
# Downtown with and without its winter dress, whatever the date of the test.
for season in on off; do
  WORLD_PLACE=downtown WORLD_SEASON=$season timeout 60 godot --headless --path client --fixed-fps 60 -s ../tests/world.gd 2>&1 | tee "$XDG_DATA_HOME/output.log"
  if grep -q 'ERROR:' "$XDG_DATA_HOME/output.log"; then exit 1; fi
  grep -q "WORLD PASS downtown" "$XDG_DATA_HOME/output.log"
done
timeout 180 godot --headless --path client --fixed-fps 60 -s ../tests/places.gd 2>&1 | tee "$XDG_DATA_HOME/output.log"
if grep -q 'ERROR:' "$XDG_DATA_HOME/output.log"; then exit 1; fi
timeout 45 godot --headless --path client -s ../tools/export_catalogue.gd -- --check
python server/test_room.py -v
python server/load.py --seconds 8
python -m unittest -v server.test_economy
