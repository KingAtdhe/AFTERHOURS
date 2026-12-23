import json,sys,subprocess,os,glob
# newest tool-result file unless given; downloads every export not fetched yet (since this session)
f=sys.argv[1] if len(sys.argv)>1 else max(glob.glob('/root/.claude/projects/-home-claude-afterhours/*/tool-results/toolu_*.txt'),key=os.path.getmtime)
MINE={'flannel_shirt','chunky_cardigan','flared_jeans','corduroy_skirt','shirt_dress'}
for e in json.load(open(f))['exports']:
    n=e['file_name'].rsplit('.',1)[0]
    if n not in MINE or e['create_time']<'2026-12-23T06:55' or os.path.exists(f'/home/claude/src3d/clothes/dec_{n}.glb'): continue
    print(n); print(subprocess.run(['/tmp/clothes/get.sh',n,e['download_url']],capture_output=True,text=True).stdout)
