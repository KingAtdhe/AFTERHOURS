extends SceneTree
## Draws characters in every clip and emote with one flat colour per layer, so
## tools/check_clipping.py can measure where a lower layer shows through cloth.
##   JOBS=jobs.json xvfb-run godot --path client --rendering-driver opengl3 --resolution 640x360 -s ../tools/check_clipping.gd
## A job: {name, who[, person], clothes, worn, dyes, out[, clips][, look, at, size]}. `look` draws the
## real materials of one pose instead: [clip, share of the clip, angle].
## Colours: red 1 = this triangle lies under a higher layer when standing in the
## modelled pose, 0.5 = a hand; green = layer/5 (body 0, shoes 1, trousers 2, top 3,
## worn 4, background 5); blue = nearness, 2 m from 0 to 1. With `hands` a second
## picture (_h) leaves the clothes out, which shows hands that sank into them.
const Avatar := preload("res://actor/local_avatar.gd")
const Emotes := preload("res://actor/emotes.gd")
const CELL := Vector2i(384,480)
const TALL := 2.3
const SHARES := [.14,.38,.62,.86]
const ANGLES := [.35,1.75,3.4]
const LAYER := {"shoes":1, "bottom":2, "top":3}
var _flat := ShaderMaterial.new()
var _flags := {}
var _view := SubViewport.new()
var _camera := Camera3D.new()

func _initialize() -> void:
	_run.call_deferred()

static func clips(who: String) -> Array:
	return ["idle","walk","run","sit"]+Emotes.available(who)

func _run() -> void:
	_flat.shader = Shader.new()
	_flat.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;\nvoid fragment(){ vec3 c = vec3(COLOR.rg, clamp((9.0 + VERTEX.z) * .5, 0.0, 1.0)); ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2)); }"
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(_view)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
	_camera.make_current()
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0,1,0)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color.WHITE
	air.environment.ambient_light_energy = .8
	_view.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35,-30,0)
	_view.add_child(sun)
	var actors := []
	for i in 12:
		var actor := Avatar.new()
		_view.add_child(actor)
		actor.dress({})
		actors.append(actor)
	var dressed := {}
	for job: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("JOBS"))):
		var look: Array = job.get("look",[])
		var used := actors if look.is_empty() else actors.slice(0,1)
		for actor: Node3D in used:
			var key := JSON.stringify([job.who,job.get("person",{}),job.get("clothes",{}),job.get("worn",{}),job.get("dyes",{}),look.is_empty()])
			if dressed.get(actor,"") == key:
				continue
			dressed[actor] = key
			actor.set_model(job.who)
			actor.set_person(job.get("person",{}))
			actor.wear(job.get("worn",{}))
			actor.dress_studio(job.get("clothes",{}),job.get("dyes",{}))
			if look.is_empty():
				_paint(actor)
		if not look.is_empty():
			await _portrait(actors,job,look)
			continue
		air.environment.background_color = Color(0,1,0)
		_view.size = Vector2i(CELL.x*3,CELL.y*4)
		_camera.size = TALL*4
		_camera.position = Vector3(0,0,8)
		for clip: String in job.get("clips",clips(job.who)):
			for i in 12:
				var actor: Node3D = actors[i]
				actor.show()
				actor.position = Vector3((i%3-1)*TALL*CELL.x/CELL.y,(1.5-i/3)*TALL-TALL/2+.08,0)
				actor.rotation.y = PI-ANGLES[i%3]*(1 if i/3%2 == 0 else -1)
				_pose(actor,clip,SHARES[i/3])
			(await _shot()).save_png("%s_%s.png"%[job.out,clip])
			if job.get("hands",false):
				_show_clothes(actors,false)
				(await _shot()).save_png("%s_%s_h.png"%[job.out,clip])
				_show_clothes(actors,true)
		print("drawn ",job.name)
	quit()

func _show_clothes(actors: Array, on: bool) -> void:
	for actor: Node3D in actors:
		for item in actor.find_children("*","MeshInstance3D",true,false):
			if item.has_meta("garment"):
				item.visible = on

func _shot() -> Image:
	await process_frame
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	return _view.get_texture().get_image()

func _portrait(actors: Array, job: Dictionary, look: Array) -> void:
	for actor: Node3D in actors:
		actor.visible = actor == actors[0]
	actors[0].position = Vector3.ZERO
	actors[0].rotation.y = PI-float(look[2])
	_pose(actors[0],look[0],look[1])
	(_view.get_child(1) as WorldEnvironment).environment.background_color = Color(.62,.65,.7)
	_view.size = Vector2i(480,480)
	_camera.size = job.get("size",TALL)
	var at: Array = job.get("at",[0,TALL/2-.08])
	_camera.position = Vector3(at[0],at[1],8)
	(await _shot()).save_png(job.out)

## The same moment every time: no blending in from the clip before.
func _pose(actor: Node3D, clip: String, share: float) -> void:
	if not actor._imported:
		var speed: float = {"walk":1.75, "run":4.65}.get(clip,0.0)
		var action := "" if clip in ["idle","walk","run"] else clip
		for i in 40+int(share*20):
			actor.animate(speed,action,.05)
		return
	actor.animate({"walk":1.2, "run":4.25}.get(clip,0.0),"" if clip in ["idle","walk","run"] else clip,1.0)
	var model: Node3D = actor._imported
	var player: AnimationPlayer = model._player
	var from := share
	if clip == "sit_ground" and share > .5: # first the way down, then the pose itself
		player.play(model._clips["sit_ground_loop"],0.0)
		from = share*2.0-1.0
	else:
		player.play(model._clips[clip],0.0)
	player.seek(from*player.current_animation_length,true)
	player.pause()

## Flat colours on everything this character shows.
func _paint(actor: Node3D) -> void:
	var rig: Skeleton3D = actor._rig
	if actor.get_model() == "street":
		rig = actor.skeleton
	elif actor._imported:
		rig = actor._imported.find_children("*","Skeleton3D",true,false)[0]
	var parts := [] # node, layer, mesh to skeleton in the modelled pose
	for item: MeshInstance3D in rig.get_parent().find_children("*","MeshInstance3D",true,false):
		if not item.mesh:
			continue
		var layer := 0
		var rest := Transform3D.IDENTITY
		if item.skin:
			var bone := item.skin.get_bind_bone(0)
			if bone < 0:
				bone = rig.find_bone(item.skin.get_bind_name(0))
			rest = rig.get_bone_global_rest(bone)*item.skin.get_bind_pose(0)
			if item.has_meta("garment"):
				layer = LAYER[Avatar.Garments.ITEMS[item.get_meta("garment")].slot]
			elif item.has_meta("strap"):
				layer = 4
		else:
			var node: Node = item
			while node != rig and not node is BoneAttachment3D:
				rest = (node as Node3D).transform*rest
				node = node.get_parent()
			if node is BoneAttachment3D and String(node.name).begins_with("Worn_"):
				rest = rig.get_bone_global_rest(node.bone_idx)*rest
				layer = 4
		parts.append([item,layer,rest])
	var key := ""
	for part: Array in parts:
		key += "%d,"%part[0].mesh.get_instance_id()
	for part: Array in parts:
		var item: MeshInstance3D = part[0]
		var mine := key+str(part[0].mesh.get_instance_id())
		if not _flags.has(mine):
			_flags[mine] = _flagged(part,parts)
		item.mesh = _flags[mine]
		for surface in item.mesh.get_surface_count():
			item.set_surface_override_material(surface,null)
		item.material_override = _flat

func _flagged(part: Array, parts: Array) -> Mesh:
	var item: MeshInstance3D = part[0]
	var above := []
	for other: Array in parts:
		if other[1] > part[1]:
			var solid: TriangleMesh = other[0].mesh.generate_triangle_mesh()
			if solid:
				above.append([solid,(other[2] as Transform3D).affine_inverse()*(part[2] as Transform3D)])
	var hands := []
	if part[1] == 0 and item.skin:
		var rig := item.get_node(item.skeleton) as Skeleton3D
		for i in item.skin.get_bind_count():
			var bone := item.skin.get_bind_bone(i)
			hands.append((rig.get_bone_name(bone) if bone >= 0 else String(item.skin.get_bind_name(i))).to_lower().contains("hand"))
	var made := ArrayMesh.new()
	if item.mesh is ArrayMesh:
		made.blend_shape_mode = item.mesh.blend_shape_mode
	for i in item.mesh.get_blend_shape_count():
		made.add_blend_shape(item.mesh.get_blend_shape_name(i))
	# A twentieth of the character's height, in the units of this mesh.
	var reach := .08/((part[0] as MeshInstance3D).get_parent() as Node3D).global_basis.get_scale().y
	for surface in item.mesh.get_surface_count():
		var old := item.mesh.surface_get_arrays(surface)
		var index: PackedInt32Array = old[Mesh.ARRAY_INDEX] if old[Mesh.ARRAY_INDEX] else PackedInt32Array(range(old[Mesh.ARRAY_VERTEX].size()))
		var points: PackedVector3Array = old[Mesh.ARRAY_VERTEX]
		var colors := PackedColorArray()
		colors.resize(index.size())
		for t in range(0,index.size(),3):
			var a := points[index[t]]
			var b := points[index[t+1]]
			var c := points[index[t+2]]
			var normal := (c-a).cross(b-a).normalized()
			var under := not above.is_empty()
			for at in [(a+b+c)/3.0,a*.9+(b+c)*.05,b*.9+(a+c)*.05,c*.9+(a+b)*.05]:
				var hit := false
				for solid: Array in above:
					var to: Transform3D = solid[1]
					var start: Vector3 = to*at
					var found: Dictionary = solid[0].intersect_ray(start,(to.basis*normal).normalized())
					if found and (to.affine_inverse()*(found.position as Vector3)).distance_to(at) < reach:
						hit = true
						break
				if not hit:
					under = false
					break
			var mark := 1.0 if under else 0.0
			if hands and old[Mesh.ARRAY_BONES]:
				var each: int = old[Mesh.ARRAY_BONES].size()/points.size()
				var weight := 0.0
				for k in each:
					if hands[old[Mesh.ARRAY_BONES][index[t]*each+k]]:
						weight += old[Mesh.ARRAY_WEIGHTS][index[t]*each+k]
				if weight > .6:
					mark = .5
			for k in 3:
				colors[t+k] = Color(mark,part[1]/5.0,0)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _spread(points,index,1)
		arrays[Mesh.ARRAY_COLOR] = colors
		if old[Mesh.ARRAY_BONES]:
			arrays[Mesh.ARRAY_BONES] = _spread(old[Mesh.ARRAY_BONES],index,old[Mesh.ARRAY_BONES].size()/points.size())
			arrays[Mesh.ARRAY_WEIGHTS] = _spread(old[Mesh.ARRAY_WEIGHTS],index,old[Mesh.ARRAY_WEIGHTS].size()/points.size())
		var shapes := []
		for shape: Array in item.mesh.surface_get_blend_shape_arrays(surface):
			var moved := []
			moved.resize(Mesh.ARRAY_MAX)
			moved[Mesh.ARRAY_VERTEX] = _spread(shape[Mesh.ARRAY_VERTEX],index,1)
			shapes.append(moved)
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
	return made

static func _spread(from: Variant, index: PackedInt32Array, each: int) -> Variant:
	var result: Variant = from.duplicate()
	result.resize(index.size()*each)
	for i in index.size():
		for k in each:
			result[i*each+k] = from[index[i]*each+k]
	return result
