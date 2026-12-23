#!/bin/bash
# hget.sh name url : download and decode a generated head into the people sources
R=/home/claude/src3d/people/raw; cd /tmp/heads; curl -sSf -o raw_$1.glb "$2"
/tmp/gt/node_modules/.bin/gltf-transform copy raw_$1.glb d_$1.glb >/dev/null 2>&1; /tmp/gt/node_modules/.bin/gltf-transform dequantize d_$1.glb dec_head_$1.glb >/dev/null 2>&1
cp dec_head_$1.glb $R/; ls -la raw_$1.glb dec_head_$1.glb | awk '{print $5,$9}'
