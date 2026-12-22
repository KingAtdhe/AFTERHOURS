import json,os,struct,io,numpy as np
from PIL import Image
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
class Glb:
    def __init__(s,p):
        s.p=str(p)
        d=open(p,'rb').read(); n=struct.unpack_from('<I',d,12)[0]; s.j=json.loads(d[20:20+n]); s.b=d[28+n:]
    def acc(s,i):
        a=s.j['accessors'][i]; v=s.j['bufferViews'][a['bufferView']]; t=CT[a['componentType']]; c=NC[a['type']]
        o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride') or c*np.dtype(t).itemsize
        r=np.lib.stride_tricks.as_strided(np.frombuffer(s.b,t,offset=o,count=((a['count']-1)*st)//np.dtype(t).itemsize+c),(a['count'],c),(st,np.dtype(t).itemsize)).copy()
        if a.get('normalized'): r=r/np.iinfo(t).max
        return r[:,0] if c==1 else r
    def img(s,i):
        if 'uri' in s.j['images'][i]: return Image.open(os.path.join(os.path.dirname(s.p),s.j['images'][i]['uri'])).convert('RGB')
        v=s.j['bufferViews'][s.j['images'][i]['bufferView']]; o=v.get('byteOffset',0); return Image.open(io.BytesIO(s.b[o:o+v['byteLength']])).convert('RGB')
