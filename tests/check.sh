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
for script in control/test_player.gd world/test_city.gd ../tests/coast.gd ../tests/avatar.gd ../tests/avatar_import.gd ../tests/props.gd ../tests/garments.gd ../tests/person.gd ../tests/wardrobe.gd ../tests/emotes.gd ../tests/duets.gd ../tests/sound.gd character_test.gd ../tests/home.gd ../tests/pets.gd ../tests/party.gd ../tests/garden.gd ../tests/migration.gd ../tests/minds.gd ../tests/world.gd ../tests/play.gd ../tests/together.gd ../tests/phone.gd ../tests/session.gd; do
  timeout 45 godot --headless --path client --fixed-fps 60 -s "$script" 2>&1 | tee "$XDG_DATA_HOME/output.log"
  if grep -q 'ERROR:' "$XDG_DATA_HOME/output.log"; then exit 1; fi
done
grep -q 'SESSION PASS' "$XDG_DATA_HOME/output.log"
timeout 45 godot --headless --path client -s ../tools/export_catalogue.gd -- --check
python server/test_room.py -v
python server/load.py --seconds 8
python -m unittest -v server.test_economy
