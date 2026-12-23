#!/bin/bash
# grab.sh : fetches every listed export (newest list) that ids.txt names and that is not here yet
L=$(ls -t /root/.claude/projects/-home-claude-afterhours/*/tool-results/*.txt | head -1)
while read id kind name; do D=/tmp/heads/got_$kind\_$name; [ -f $D ] && continue
 U=$(jq -r --arg i $id '[.exports[]|select(.source_model_id==$i)][0].download_url // empty' $L); [ -z "$U" ] && { echo "$name not listed"; continue; }
 if [ $kind = head ]; then bash /tmp/heads/hget.sh $name "$U" | tail -1 && bash /tmp/heads/mark.sh $name ; touch $D
 elif [ $kind = shoe ]; then cd /tmp/style; bash get.sh $name "$U"; bash raw.sh $name 2>/dev/null | grep "^$name "; touch $D
 elif [ $kind = prop ]; then mkdir -p /home/claude/src3d/props; cd /tmp/style; bash get.sh $name "$U"; mv /home/claude/src3d/clothes/dec_$name.glb /home/claude/src3d/props/; rm -f /home/claude/src3d/clothes/raw_$name.glb; bash raw.sh $name 2>/dev/null | grep "^$name "; touch $D
 else cd /tmp/style; bash get.sh hair_$name "$U"; rm -f /home/claude/src3d/clothes/*hair_$name*; cp dec_hair_$name.glb /home/claude/src3d/hair/; bash raw.sh hair_$name | grep -E "hair|y0.(0|2|5|7|8|9)"; touch $D; fi
done < /tmp/heads/ids.txt
