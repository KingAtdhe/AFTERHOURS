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
	if n%every == 0:
		await process_frame
		await RenderingServer.frame_post_draw
		var g=root.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.save_jpg("/tmp/film/%04d.jpg"%n,.93)
	n += 1
func turned(a, to: Vector3): var d=to-a.position; a.rotation.y=atan2(-d.x,-d.z)
func go():
	every=int(OS.get_environment("EVERY")) if OS.has_environment("EVERY") else 1
	var city=load("res://world/city.gd").new(); root.add_child(city); city.cycling=false; city.set_hour(16.4)
	root.add_child(eye); eye.make_current(); eye.fov=42
	var Emotes=load("res://actor/emotes.gd")
	var A=[who("w_milo"),who("w_samir"),who("w_tane")]
	# 1 the three new men walk over the square
	var start=[Vector3(-3.9,0,4.2),Vector3(-4.2,0,3.3),Vector3(-3.8,0,2.4)]
	for i in 3:
		A[i].rotation.y=-PI/2
		for k in 20+i*7: step(A[i],1.42)
	for f in 105:
		for i in 3: A[i].position=start[i]+Vector3(1.42*f/30.0,0,0); step(A[i],1.42)
		eye.position=A[1].position+Vector3(3.9-.3*f/105.0,1.35,2.5); eye.look_at(A[1].position+Vector3(.1,.95,0)); await shot()
	clear()
	# 2 running
	var t=who("w_tess"); var o=who("w_noah"); t.rotation.y=-PI/2; o.rotation.y=-PI/2
	for k in 20: step(t,4.3); step(o,4.3)
	for f in 75:
		t.position=Vector3(-5.4+4.3*f/30.0,0,3.9); o.position=Vector3(-6.3+4.3*f/30.0,0,2.9); step(t,4.3); step(o,4.3)
		eye.position=Vector3(t.position.x+2.6,1.2,7.3); eye.look_at(Vector3(t.position.x-.35,.95,3.3)); await shot()
	clear()
	# 3 talking
	var h=who("w_hana"); var s=who("w_samir"); h.position=Vector3(-1.75,0,3.5); s.position=Vector3(-.65,0,3.4); turned(h,s.position); turned(s,h.position)
	for k in 30: step(h,0); step(s,0)
	h.speak(3.2,1.3); s.listen(3.2) if s.has_method("listen") else null
	for f in 180:
		if f==92: h.hush(); s.speak(3.4,1.3); h.listen(3.2)
		step(h,0); step(s,0)
		eye.position=Vector3(-1.2+.5*sin(f*.006),1.4,6.9); eye.look_at(Vector3(-1.2,1.0,3.4)); await shot()
	clear()
	# 4 dancing
	var m=who("w_milo"); var c=who("w_carmen"); m.position=Vector3(-1.95,0,3.4); c.position=Vector3(-.45,0,3.5); m.rotation.y=PI; c.rotation.y=PI-.15
	Emotes.tempo=120.0
	for f in 165:
		Emotes.beat=f/15.0; step(m,0,"dance_hiphop"); step(c,0,"dance_latin")
		eye.position=Vector3(-1.2-.4*sin(f*.01),1.2,7.2); eye.look_at(Vector3(-1.2,.92,3.4)); await shot()
	Emotes.beat=-1.0; clear()
	# 5 wave, and a good laugh
	var d=who("w_tane"); m=who("w_milo"); m.position=Vector3(-1.9,0,3.4); d.position=Vector3(-.6,0,3.4); m.rotation.y=PI; d.rotation.y=PI+.5
	for k in 20: step(m,0); step(d,0)
	for f in 165:
		step(m,0,"wave" if f>5 and f<98 else ("laugh" if f>=104 else "")); step(d,0,"laugh_hard" if f>8 else "")
		eye.position=Vector3(-1.2,1.25,7.0); eye.look_at(Vector3(-1.25,.93,3.4)); await shot()
	print("# done ",n); quit()
