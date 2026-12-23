#!/bin/bash
# get.sh name url : download, decode, keep the originals, draw
cd /tmp/style; K=/home/claude/src3d/clothes; mkdir -p $K; [ -n "$2" ] && curl -sSf -o raw_$1.glb "$2"
/tmp/gt/node_modules/.bin/gltf-transform copy raw_$1.glb dec_$1.glb >/dev/null 2>&1; /tmp/gt/node_modules/.bin/gltf-transform dequantize dec_$1.glb view_$1.glb >/dev/null 2>&1
cp raw_$1.glb $K/; cp dec_$1.glb $K/; ls -la dec_$1.glb | awk '{print $5}'
