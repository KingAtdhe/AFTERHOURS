export PATH=/home/claude/godot:$PATH AFTERHOURS_TEST=1 AFTERHOURS_REQUIRE_STUDIO=1; cd /home/claude/wt/style
for t in $@; do export XDG_DATA_HOME=$(mktemp -d); time timeout -s KILL 90 godot --headless --path client --fixed-fps 60 -s ../tests/$t.gd 2>&1 | grep -vE "^Godot|^$" | head -12; done
