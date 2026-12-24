cd /tmp/glam; L=$(ls -t /root/.claude/projects/-home-claude-afterhours/*/tool-results/*.txt | head -1); mkdir -p /home/claude/src3d/people/whole
for p in 01a2a4f5-eabf-72dc-a122-e16c7c156292:w 01a2a4f5-8a3c-7821-bd91-09dff7658347:m; do id=${p%:*}; n=${p#*:}; [ -f whole_$n.glb ] && continue; U=$(jq -r --arg i $id '[.exports[]|select(.source_model_id==$i)][0].download_url // empty' $L); [ -z "$U" ] && { echo "$n not listed"; continue; }
curl -sSf -o raw_$n.glb "$U"; /tmp/gt/node_modules/.bin/gltf-transform copy raw_$n.glb d_$n.glb >/dev/null 2>&1; /tmp/gt/node_modules/.bin/gltf-transform dequantize d_$n.glb whole_$n.glb >/dev/null 2>&1; cp raw_$n.glb whole_$n.glb /home/claude/src3d/people/whole/; done
python3 - <<'E'
import json,struct,os
for w in 'wm':
  p=f'/tmp/glam/whole_{w}.glb'
  if not os.path.exists(p): continue
  r=open(p,'rb').read(); n=struct.unpack_from('<I',r,12)[0]; j=json.loads(r[20:20+n]); a=j['accessors'][j['meshes'][0]['primitives'][0]['attributes']['POSITION']]
  print(w,len(r),len(j['meshes']),'tris',j['accessors'][j['meshes'][0]['primitives'][0]['indices']]['count']//3,a['min'],a['max'],len(j['skins'][0]['joints']) if 'skins' in j else 'no skin',[x.get('name') for x in j['nodes']][:14],len(j.get('animations',[])),[i.get('mimeType') for i in j['images']])
E
