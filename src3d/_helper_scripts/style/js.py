import json,sys
o=sys.argv[1]
json.dump([dict(who="street",out=f"/tmp/style/s{o}1.png",clips=["idle","walk","run","dance","wave","sit"],angles=[.35,1.75,3.4]),dict(who="street",out=f"/tmp/style/s{o}2.png",clips=["idle","wave"],angles=[0,.9,3.3],zoom=3.6,y=1.5),dict(who="street",out=f"/tmp/style/s{o}3.png",clips=["idle","sit"],angles=[0,.9,2.2],zoom=2.4,y=.95)],open(f'/tmp/style/js{o}.json','w'))
