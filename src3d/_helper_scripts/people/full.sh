cd /home/claude/wt/people
python3 tools/people_uv.py /tmp/people/build 2>&1 | grep -i "Trace\|Error"; bash /tmp/people/all.sh paint; python3 tools/people_clothes.py 2>&1 | grep -i "error\|Trace\|lap\|trian"; bash /tmp/people/imp.sh; bash /tmp/people/cov.sh | tail -1
