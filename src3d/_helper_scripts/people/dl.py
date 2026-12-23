import json,sys,subprocess,os
d=json.load(open(sys.argv[1])); want=sys.argv[2:]
for e in d['exports']:
    n=e['file_name'][:-4]
    if n in want and not os.path.exists(f'/tmp/people/raw/dec_{n}.glb'):
        subprocess.run(['curl','-sS','-o',f'/tmp/people/raw/{n}.glb',e['download_url']],check=True); subprocess.run(['/tmp/gt/node_modules/.bin/gltf-transform','copy',f'/tmp/people/raw/{n}.glb',f'/tmp/people/raw/dec_{n}.glb'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL); print('got',n,os.path.getsize(f'/tmp/people/raw/dec_{n}.glb'))
