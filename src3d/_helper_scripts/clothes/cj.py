import json,os
os.makedirs('/tmp/clothes/clip',exist_ok=True); J=[]
B=['wide_trousers','cargo_trousers','straight_jeans']
def j(n,who,c,**k): J.append(dict(name=n+'_'+who,who=who,clothes=c,worn=k.get('worn',{}),out=f'/tmp/clothes/clip/{n}_{who}',clips=['idle','walk','run','sit','dance','wave','sit_ground']))
j('party','female',dict(top='satin_shirt',bottom='satin_skirt',shoes='white_sneakers')); j('gown','female',dict(top='evening_gown',shoes='white_sneakers')); j('sequin','female',dict(top='sequin_dress',shoes='white_sneakers')); j('dress','female',dict(top='shirt_dress',shoes='white_sneakers'))
json.dump(J,open('/tmp/clothes/clip.json','w'))
