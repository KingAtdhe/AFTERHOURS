#!/bin/bash
cd /tmp/style; curl -sSf -o raw_$1.glb "$2" && /tmp/gt/node_modules/.bin/gltf-transform copy raw_$1.glb dec_$1.glb 2>&1 | tail -1; /tmp/gt/node_modules/.bin/gltf-transform dequantize dec_$1.glb view_$1.glb | tail -1
