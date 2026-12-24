# sends look_<name>.png to the newest upload place made for exactly that size; prints name and key
import json,sys,os,re,subprocess
T='/root/.claude/projects/-home-claude-afterhours/c2ae5217-dc3d-58fc-9a7d-ab252dbbedad.jsonl'
def walk(x):
    if isinstance(x,str):
        if '"upload_grant"' in x:
            try: yield json.loads(x)['upload_grant']
            except Exception: pass
    elif isinstance(x,dict):
        if 'upload_grant' in x and isinstance(x['upload_grant'],dict): yield x['upload_grant']
        else:
            for v in x.values(): yield from walk(v)
    elif isinstance(x,list):
        for v in x: yield from walk(v)
G={}
for l in open(T):
    if 'upload_grant' in l:
        for g in walk(json.loads(l)): G[g['required_headers']['Content-Length']]=g
for n in sys.argv[1:]:
    p=f'/tmp/glam/look_{n}.png'; g=G.get(str(os.path.getsize(p)))
    if not g: print(n,'no place'); continue
    h=[a for k,v in g['required_headers'].items() if k!='Content-Length' for a in ('-H',f'{k}: {v}')]
    r=subprocess.run(['curl','-sS','-o','/dev/null','-w','%{http_code}','-T',p,*h,g['upload_url']],capture_output=True,text=True); print(n,r.stdout,g['object_key'])
