extends SceneTree
# in the real square: 30 pictures a second; EVERY=n takes only every nth
const Person := preload("res://actor/person.gd")
const Avatar := preload("res://actor/local_avatar.gd")
var n := 0
var every := 1
var eye := Camera3D.new()
var cast := {}
var clock := 0.0
func _initialize(): go.call_deferred()
func who(face: String) -> Node3D:
	if not cast.has(face):
		var a = Avatar.new(); root.add_child(a); var body := "male" if Person.FACES.male.has(face) else "female"
		a.dress(Person.DEFAULT[body].merged({"face":face},true)); cast[face] = a
		a._imported._player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	cast[face].show(); return cast[face]
func clear(): 
	for a in cast.values(): a.hide(); a.position = Vector3(0,-50,0)
func step(a, speed: float, act := ""): a.animate(speed,act,1.0/30); a._imported._player.advance(1.0/30)
func shot():
	clock += 1.0/30
	if n%every == 0 and n>=int(OS.get_environment("FROM")) and (not OS.has_environment("TO") or n<int(OS.get_environment("TO"))):
		await process_frame
		await RenderingServer.frame_post_draw
		var g=root.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.save_jpg("/tmp/film/%04d.jpg"%n,.93)
	n += 1
func turned(a, to: Vector3): var d=to-a.position; a.rotation.y=atan2(-d.x,-d.z)
func go():
	every=int(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else 1
	var city=load("res://world/city.gd").new(); root.add_child(city); city.cycling=false; city.set_hour(16.4)
	print("# msaa ",root.msaa_3d," ",root.scaling_3d_scale); if OS.has_environment("MS"): root.msaa_3d=int(OS.get_environment("MS"))
	root.add_child(eye); eye.make_current(); eye.fov=42
	var Emotes=load("res://actor/emotes.gd")
	var P=["w_milo","w_carmen","w_samir","w_bella"]
	# side by side, each with a walk of their own; then the same with pockets and runway
	for act in 2:
		var A=[]
		for f in P: A.append(who(f))
		for i in 4:
			A[i].rotation.y=PI; A[i].styles={} if act==0 else {"walk":["walk_easy","walk_model","walk_bouncy","walk_easy"][i]}; A[i]._imported.styles=A[i].styles; A[i].hide(); step(A[i],0); A[i].show()
			for k in 50: step(A[i],1.42)
		for f in 110:
			for i in 4: A[i].position=Vector3(-3.0+1.05*i,0,-.6+1.42*f/30.0); step(A[i],1.42)
			eye.position=Vector3(-1.4,1.3,A[0].position.z+4.9); eye.look_at(Vector3(-1.4,.93,A[0].position.z)); await shot()
		clear()
	var t=who("w_tess"); var o=who("w_noah"); t.rotation.y=-PI/2; o.rotation.y=-PI/2
	for k in 40: step(t,4.3); step(o,4.3)
	for f in 45:
		t.position=Vector3(-4.6+4.3*f/30.0,0,4.1); o.position=Vector3(-3.1+4.3*f/30.0,0,3.2); step(t,4.3); step(o,4.3)
		eye.position=Vector3(t.position.x+2.4,1.2,8.2); eye.look_at(Vector3(t.position.x+.7,.95,3.6)); await shot()
	clear()
	var m=who("w_tane"); var c=who("w_carmen"); m.position=Vector3(-1.95,0,3.4); c.position=Vector3(-.35,0,3.5); m.rotation.y=PI-.35; c.rotation.y=PI+.2
	Emotes.tempo=120.0
	for f in 135:
		Emotes.beat=f/15.0; step(m,0,"dance_latin"); step(c,0,"dance_latin")
		eye.position=Vector3(-1.2-.4*sin(f*.01),1.2,7.2); eye.look_at(Vector3(-1.2,.92,3.4)); await shot()
	Emotes.beat=-1.0
	print("# done ",n); quit()
