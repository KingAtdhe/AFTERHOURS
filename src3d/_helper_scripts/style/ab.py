import json,sys
o=sys.argv[1]
J=[dict(who=w,out=f"/tmp/style/{o}_{w or 'c'}.png",zoom=4.6 if not t else 2.2,y=1.62 if not t else 1.25,clips=["idle"],angles=[0,.7,3.2],clothes=dict(top=t) if t else {}) for w,t in (("female",""),("male",""),("female","denim_jacket"),("male","knit_sweater"))]
for j in J:
    if j["clothes"]: j["out"]=j["out"].replace(".png","_t.png")
json.dump(J,open(f'/tmp/style/ab_{o}.json','w'))
