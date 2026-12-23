## Writes the shared head for tools/face_regions.py:
## godot --headless --path client -s ../tools/dump_head.gd -- /absolute/head.json
extends SceneTree
func _initialize():
	var P=load("res://actor/person.gd"); var all=P.data(); var own=all.faces["f1"];
	var at=all.at; var uv=all.uv; var uv_of={}
	for i in at.size(): uv_of[at[i]]=uv[i]
	var index=all.f_welded; var edges={}
	for t in range(0,index.size(),3):
		for k in 3:
			var a=index[t+k]; var b=index[t+(k+1)%3]
			if edges.has(Vector2i(b,a)): edges.erase(Vector2i(b,a))
			else: edges[Vector2i(a,b)]=1
	var out={"uv":[],"v":[],"f":[],"edges":[],"ball":Array(own.ball)}
	var n=own.v.size()
	for p in n: out.v.append([own.v[p].x,own.v[p].y,own.v[p].z]); out.uv.append([uv_of[p].x,uv_of[p].y] if uv_of.has(p) else [0,0])
	for x in index: out.f.append(x)
	for e in edges: out.edges.append([e.x,e.y])
	out["corner_uv"]=[]; out["at"]=Array(at); out["tri"]=Array(all.f); 
	for u in uv: out.corner_uv.append([u.x,u.y])
	out["blink"]=[]
	for p in n: out.blink.append(own.shapes[p].y)
	FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE).store_string(JSON.stringify(out)); quit()
