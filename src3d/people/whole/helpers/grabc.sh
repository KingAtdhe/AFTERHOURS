# grabc.sh : garments of /tmp/glam/ids.txt from the newest export list
L=$(ls -t /root/.claude/projects/-home-claude-afterhours/*/tool-results/*.txt | head -1)
while read id name; do [ -f /home/claude/src3d/clothes/dec_$name.glb ] && continue
 U=$(jq -r --arg i $id '[.exports[]|select(.source_model_id==$i)][0].download_url // empty' $L); [ -z "$U" ] && { echo "$name not listed"; continue; }
 cd /tmp/style; bash get.sh $name "$U"; cd /home/claude/wt/style; python3 -W ignore tools/fit_person.py $name profile 2>&1 | tail -16
done < /tmp/glam/ids.txt
