cd /home/claude/afterhours
python3 - "$@" <<'P'
import json,sys
W={'shirt_dress':['female']}
C=[dict(who=w,clothes=dict(top=n,bottom='black_jeans' if w=='female' else 'indigo_jeans'),angle=a,person=dict(hair='crop')) for n in sys.argv[1:] for w in W.get(n,['female','male'])[:1] for a in (.0,.7,3.14)]
json.dump([dict(out='/tmp/clothes/neck.jpg',cols=len(C),w=300,h=300,zoom=4.2,y=1.25,cells=C)],open('/tmp/clothes/neck.json','w'))
P
/tmp/clothes/look.sh /tmp/clothes/neck.json | grep SCRIPT
