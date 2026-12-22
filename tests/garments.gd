extends SceneTree
## Clothes must share the character's skeleton, hide what they cover, come off
## again without a trace, and survive a save.
const Garments = preload("res://actor/garments.gd")
const Profile = preload("res://profile.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var actor := preload("res://actor/local_avatar.gd").new()
	root.add_child(actor)
	actor.dress({})
	if not actor.set_model("female"):
		return _fail("The Studio woman is missing")
	var body := _body(actor)
	var whole := body.mesh
	var full: int = whole.get_faces().size()/3
	for id: String in Garments.ITEMS:
		actor.dress_studio({Garments.ITEMS[id].slot:id})
		var on: Array = _garments(actor)
		if on.size() != 1 or on[0].skeleton != body.skeleton or on[0].skin.get_bind_count() == 0:
			return _fail(id+" is not on the character's skeleton")
		var hidden: int = full-body.mesh.get_faces().size()/3
		if hidden < 2000 or hidden > full*.85:
			return _fail("%s hides %d of %d body triangles"%[id,hidden,full])
		if _arms(body.mesh,.40) != _arms(whole,.40):
			return _fail(id+" cuts into the hands")
		var triangles: int = on[0].mesh.get_faces().size()/3
		if triangles > 8000:
			return _fail("%s has %d triangles"%[id,triangles])
	actor.dress_studio({"bottom":"wide_trousers"})
	if _arms(body.mesh) != _arms(whole):
		return _fail("Trousers cut into the arms")
	actor.dress_studio({"top":"biker_jacket","bottom":"wide_trousers"})
	if _garments(actor).size() != 2:
		return _fail("Full outfit is incomplete")
	for top: String in Garments.choices("top","female"):
		for bottom: String in Garments.choices("bottom","female"):
			actor.dress_studio({"top":top,"bottom":bottom})
			if _garments(actor).size() != int(top != "")+int(bottom != ""):
				return _fail("%s with %s is incomplete"%[top,bottom])
	actor.dress_studio({"top":"biker_jacket","bottom":"wide_trousers"})
	actor.set_model("male")
	if not _garments(actor).is_empty():
		return _fail("The man was given the woman's clothes")
	actor.set_model("female")
	if _garments(actor).size() != 2:
		return _fail("The outfit was lost after switching character")
	actor.dress_studio({})
	if not _garments(actor).is_empty() or _body(actor).mesh.get_faces().size()/3 != full:
		return _fail("The original outfit did not come back")
	if Garments.sanitize({"top":"wide_trousers","bottom":4}) != Garments.EMPTY:
		return _fail("Invalid clothes were accepted")
	var saved := Profile.new()
	saved.clothes.top = "biker_jacket"
	if not saved.save():
		return _fail("Could not save")
	var again := Profile.new()
	again.restore()
	for path in [Profile.FILE,Profile.FILE+".old"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if again.clothes != saved.clothes:
		return _fail("Clothes were not saved")
	print("Garments passed")
	quit()

func _arms(mesh: Mesh, from := .18) -> int:
	var points := mesh.get_faces()
	var count := 0
	for i in range(0,points.size(),3):
		if absf(((points[i]+points[i+1]+points[i+2])/3.0).z) > from:
			count += 1
	return count

func _body(actor: Node3D) -> MeshInstance3D:
	for item: MeshInstance3D in actor._imported.find_children("*","MeshInstance3D",true,false):
		if item.skin and not item.has_meta("garment"):
			return item
	return null

func _garments(actor: Node3D) -> Array:
	return actor._imported.find_children("*","MeshInstance3D",true,false).filter(func(item): return item.has_meta("garment"))

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
