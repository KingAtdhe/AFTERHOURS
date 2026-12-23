export PATH=/home/claude/godot:$PATH; cd ${2:-/home/claude/wt/style}; rm -f /tmp/style/$1.zip
timeout -s KILL 280 godot --headless --path client --export-pack Android /tmp/style/$1.zip > /tmp/style/pack.log 2>&1; grep ERROR /tmp/style/pack.log | head -5
python3 - $1 <<'P'
import zipfile,sys,re,glob,collections,os
z=zipfile.ZipFile(f'/tmp/style/{sys.argv[1]}.zip'); src={}
for imp in glob.glob('client/**/*.import',recursive=True):
    if '.godot' in imp: continue
    for d in re.findall(r'path[.\w]*="res://(.*?)"',open(imp).read()): src[d]=imp
g=collections.Counter(); c=collections.Counter(); k=collections.Counter(); odd=collections.Counter()
for i in z.infolist():
    s=src.get(i.filename,i.filename); s=s.replace('client/',''); p=s.split('/'); n='/'.join(p[:2]) if p[0]=='assets' else p[0]
    g[n]+=i.file_size; c[n]+=i.compress_size; e=i.filename.split('.'); k['.'.join(e[-2:]) if e[-1]=='ctex' and e[-2] in('etc2','s3tc') else e[-1]]+=i.file_size
    if i.filename not in src: odd[i.filename]=i.file_size
print('TOTAL %.1f MB, zipped %.1f'%(sum(g.values())/1e6,sum(c.values())/1e6))
for n,v in g.most_common(14): print('  %-20s %6.1f  zipped %6.1f'%(n,v/1e6,c[n]/1e6))
print(k.most_common(10)); print(odd.most_common(5))
P
