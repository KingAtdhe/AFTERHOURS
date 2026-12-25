extends SceneTree
# in the real square: 30 pictures a second; EVERY=n takes only every nth
const Person := preload("res://actor/person.gd")
const Avatar := preload("res://actor/local_avatar.gd")
const DT := 1.0/24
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
func step(a, speed: float, act := ""): a.animate(speed,act,DT); a._imported._player.advance(DT)
func shot():
	clock += DT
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
	var M=["w_milo","w_bella","w_samir","w_carmen"]; var A=[]
	for f in M: A.append(who(f))
	for st in ["walk","walk_easy","walk_proud","walk_model","walk_bouncy","walk_tired"]:
		print("#T ",n," ",{"walk":"Walk","walk_easy":"Hands in pockets","walk_proud":"Upright","walk_model":"Runway","walk_bouncy":"Bouncy","walk_tired":"Tired"}[st])
		var pace=1.0 if st=="walk_tired" else 1.35
		for i in 4:
			A[i].show(); A[i].rotation.y=PI; A[i].styles={} if st=="walk" else {"walk":st}; A[i]._imported.styles=A[i].styles; step(A[i],0); step(A[i],0)
			for k in 50: step(A[i],pace)
		for f in 58:
			for i in 4: A[i].position=Vector3(-2.75+.95*i,0,.6+pace*f*DT); step(A[i],pace)
			eye.position=Vector3(-1.32,1.25,A[0].position.z+4.3); eye.look_at(Vector3(-1.32,.93,A[0].position.z)); await shot()
		clear()
	var x=[-2.05,-.55]
	for act in [["dance",84,"w_dante","w_bella","Dance: the twist"],["dance_hiphop",84,"w_noah","w_tess","Hip-hop: cabbage patch"],["dance_latin",96,"w_tane","w_carmen","Latin: salsa"],["laugh",130,"w_dante","w_hana","Laugh"],["curtsy",60,"w_samir","w_bella","Curtsy, and a bow for men"],["stance",70,"w_milo","w_carmen","Pose"],["sulk",60,"w_dante","w_hana","Sulk"]]:
		print("#T ",n," ",act[4]); var p=[who(act[2]),who(act[3])]; Emotes.tempo=120.0
		for i in 2:
			p[i].styles={}; p[i]._imported.styles={}; p[i].position=Vector3(x[i],0,3.4); p[i].rotation.y=PI+[-.2,.2][i]
			for k in 12: step(p[i],0)
		for f in act[1]:
			Emotes.beat=f*DT*2.0 if act[0] in ["dance_hiphop","dance_latin"] else -1.0
			for i in 2: step(p[i],0,act[0])
			eye.position=Vector3(-1.3-.3*sin(f*.012),1.2,7.0); eye.look_at(Vector3(-1.3,.93,3.4)); await shot()
		Emotes.beat=-1.0; clear()
	print("#T ",n," Talking"); var h=who("w_bella"); var s=who("w_samir"); h.position=Vector3(-1.9,0,3.5); s.position=Vector3(-.75,0,3.4); turned(h,s.position); turned(s,h.position)
	for k in 30: step(h,0); step(s,0)
	h.speak(4.0,1.3); s.listen(4.0)
	for f in 190:
		if f==95: h.hush(); s.speak(4.2,1.3); h.listen(4.2)
		step(h,0); step(s,0); eye.position=Vector3(-1.32+.4*sin(f*.008),1.35,6.8); eye.look_at(Vector3(-1.32,1.0,3.45)); await shot()
	print("# done ",n); quit()
