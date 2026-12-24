extends SceneTree
## godot --headless --path client -s ../tests/home.gd
var failed := false
const SofaVisual = preload("res://world/sofa_visual.gd")

func _initialize() -> void:
	call_deferred("_exercise")

func _check(ok:bool, reason:String) -> void:
	if not ok:
		failed = true
		push_error(reason)

const Home = preload("res://world/home.gd")
const Furniture = preload("res://world/furniture.gd")
const Profile = preload("res://profile.gd")
const OLD = [[-2,-5,0],[-2,-1,0],[8,-4,0],[-9,-6,0],[-6,-4,0],[11,5,3]]

func _open(profile: RefCounted) -> Node3D:
	var home = Home.new()
	home.open(profile)
	home.cycling = false
	root.add_child(home)
	return home

func _exercise() -> void:
	_check_fitted_asset()
	_check_catalog()
	await _check_starter()
	await _check_old_saves()
	await _check_inventory()
	await _check_rules()
	await _check_seats()
	await _check_homes()
	await _check_use()
	await _check_fine_rows()
	await _check_dragging()
	await _check_paint()
	await _check_style()
	await _check_plans()
	_check_speed()
	print("Home checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)

func _check_catalog() -> void:
	var kinds := {}
	for id: String in Furniture.ITEMS:
		var entry: Dictionary = Furniture.ITEMS[id]
		kinds[entry.kind] = int(kinds.get(entry.kind,0))+1
		_check(entry.kind in Furniture.KINDS and int(entry.price) >= 0 and entry.title.length() < 28, "Catalogue entry "+id)
		_check(Furniture.icon(id) != null, "Missing icon "+id)
		var piece := Furniture.build(id)
		_check(piece.get_child_count() > 0, "Nothing to show for "+id)
		if entry.has("stack") and piece.get_child_count():
			var box := AABB()
			var triangles := 0
			for node: MeshInstance3D in piece.find_children("*","MeshInstance3D",true,false):
				var t := node.transform
				var up := node.get_parent()
				while up != piece and up is Node3D:
					t = up.transform*t
					up = up.get_parent()
				box = t*node.get_aabb() if box.size == Vector3.ZERO else box.merge(t*node.get_aabb())
				triangles += node.mesh.get_faces().size()/3
			_check(triangles <= 6500, "%s has %d triangles"%[id,triangles])
			if entry.kind != "wallart":
				_check(absf(box.position.y) < .02, "%s floats at %.2f"%[id,box.position.y])
			var slack := .3 if entry.kind == "plant" else .14
			_check(entry.has("wide") or box.size.x < entry.footprint.x+slack and box.size.z < entry.footprint.y+slack, "%s is larger than its footprint: %s"%[id,box.size])
		piece.free()
	_check(Furniture.ITEMS.size() >= 40 and kinds.wall >= 6 and kinds.floor >= 5 and kinds.home >= 4, "Catalogue is too small")

func _check_starter() -> void:
	var home := _open(Profile.new())
	await process_frame
	var sofa: Node3D = home.get_node("Cloud sofa")
	_check(sofa.find_children("ImportedSofa","",true,false).size() == 1,"The optimized sofa should load and fit the home")
	_check_mobile_material(sofa.find_child("ImportedSofa",true,false))
	var collider: CollisionShape3D = sofa.find_children("*","CollisionShape3D",false,false)[0]
	_check((collider.shape as BoxShape3D).size == SofaVisual.FIT_SIZE,"Sofa collider must not change with visual")
	var initial = home.save_layout()
	_check(initial == Home.starter_layout(), "Starter layout is valid as shipped")
	home.begin_edit()
	home.select(0)
	_check(home.load_layout(JSON.parse_string(JSON.stringify(initial))), "Layout JSON round trip")
	home.select(0)
	_check(home.move_item(1,0) and home.rotate_item(), "Move and rotate")
	var working = home.save_layout()
	for i in 4:
		var seat: Transform3D = home.seat_transform()
		var camera: Transform3D = home.seat_camera()
		_check((camera.origin-seat.origin).dot(-seat.basis.z) > 0, "Seat camera must face sitter")
		_check(home.rotate_item(), "Full sofa turn")
	_check(not home.move_item(0,1), "Table collision")
	_check(home.save_layout() == working, "Invalid placement must not mutate layout")
	for bad in [["sofa_cloud",0,8,2], ["sofa_cloud",-10,2,1], ["sofa_cloud",11,3,0], ["sofa_cloud",1,1,1.25], ["sofa_cloud",0,0,"0"], ["nope",0,0,0], ["wall_sand",0,0,0], [0,0,0], ["x"], null]:
		var data = initial.duplicate(true)
		data[0] = bad
		_check(not home.load_layout(data), "Unsafe layout accepted " + str(bad))
	_check(home.load_layout(initial), "Restoring initial layout")
	var names := {}
	for i in initial.size():
		names[home.next_item()] = true
	_check(names.size() == initial.size(), "All pieces must be selectable")
	home.end_edit()
	home.free()

func _check_old_saves() -> void:
	var profile = Profile.new()
	for old: Array in [OLD, [[-2,-5,0],[-2,0,0],[7,-3,1],[-9,-7,0],[4,-8,0],[11,8,3]], [[4,13,2],[4,9,0],[8,-4,0],[-9,-6,0],[-6,-4,0],[11,5,3]]]:
		profile.homes = {}
		profile.layout = JSON.parse_string(JSON.stringify(old))
		var home := _open(profile)
		await process_frame
		var rows = home.save_layout()
		for i in 6:
			_check(rows[i] == [Furniture.LEGACY[i]]+old[i], "Old layout moved piece %d: %s"%[i,rows[i]])
		_check(rows.size() >= 8, "The old rug and pictures should still be there")
		home.store(profile)
		home.free()
	var again := _open(profile)
	_check(again.save_layout() == profile.homes.atelier["items"], "Converted layout reloads")
	again.free()
	profile.homes = {}
	profile.layout = [[1,2],"x"]
	var fallback := _open(profile)
	_check(fallback.save_layout() == Home.starter_layout(), "Damaged layout falls back to the starter flat")
	fallback.free()

func _check_inventory() -> void:
	var profile = Profile.new()
	profile.life.credits = 5000
	profile.life.xp = 90000
	var home := _open(profile)
	home.begin_edit()
	_check(home.spare("sofa_cloud") == 0 and home.spare("chair_dining") == 0, "Only owned pieces are in the tray")
	_check(not home.add_item("chair_dining"), "A piece that is not owned cannot be placed")
	_check(profile.life.buy("chair_dining") == "" and profile.life.buy("chair_dining") == "", "Two chairs can be bought")
	_check(profile.life.credits == 5000-240, "Each copy is paid for")
	_check(home.spare("chair_dining") == 2, "Two chairs in the tray")
	var before = home.save_layout()
	_check(home.add_item("chair_dining") and home.add_item("chair_dining") and not home.add_item("chair_dining"), "Exactly two copies fit the inventory")
	_check(home.spare("chair_dining") == 0, "Tray is empty")
	_check(home.store_item() and home.spare("chair_dining") == 1, "Put one away")
	_check(home.undo() and home.spare("chair_dining") == 0, "Undo brings it back")
	_check(home.undo() and home.undo() and home.save_layout() == before and not home.undo(), "Undo to the start")
	var cheat = home.save_layout()
	cheat.append(["dj_console",0,4,0])
	_check(not home.load_layout(cheat), "A save cannot place pieces that are not owned")
	home.restore_layout(cheat+[["sofa_cloud",-2,12,0]])
	_check(home.save_layout() == before, "Unowned copies are dropped, the rest stays")
	_check(profile.life.buy("wall_brick") == "" and profile.life.buy("wall_brick") != "", "A finish is bought once")
	home.set_finish("wall_brick",true)
	_check(home.wall_finish == "wall_brick" and home.undo() and home.wall_finish == "wall_sand", "Finishes can be undone")
	home.set_finish("floor_marble")
	home.set_finish("wall_brick")
	home.store(profile)
	_check(profile.homes.atelier.wall == "wall_brick" and profile.homes.atelier.floor == "floor_oak", "A finish that was only tried is not saved")
	home.end_edit()
	home.free()

func _stocked() -> RefCounted:
	var profile = Profile.new()
	profile.life.xp = 90000
	for id: String in Furniture.ITEMS:
		if Furniture.ITEMS[id].has("stack"):
			profile.life.stats["have_"+id] = 12
	return profile

func _check_rules() -> void:
	var home := _open(_stocked())
	home.begin_edit()
	var table := ["table_dining",4,4,0]
	for good: Array in [[table,["vase_olive",4,4,0],["lamp_table",5,4,0]], [table,["chair_dining",4,6,2],["chair_dining",4,2,0]],
			[["rug_loom",0,0,0],["sofa_cloud",0,-3,0]], [["art_bay",12,0,3],["console_record",11,0,3]], [["shelf_wall",-5,17,2]], [["neon_moon",-12,-6,1]]]:
		_check(home.load_layout(good), "Should be allowed: %s, %s"%[good,home._problem(good)])
	# Nobody is told "too close": a vase may stand on the floor, a rug on a rug, and a
	# table right in front of an armchair, which then has no room for legs.
	for free: Array in [[["vase_olive",4,4,0]], [table,["vase_olive",8,4,0]], [["rug_loom",0,0,0],["rug_berber",2,0,0]], [["armchair_rust",0,-5,0],["table_side",0,-3,0]]]:
		_check(home.load_layout(free), "Should be allowed: %s, %s"%[free,home._problem(free)])
	_check(not home.seat_open(0,0), "No legroom behind the table")
	for bad: Array in [[table,["vase_olive",4,4,0],["books_stack",4,4,0]], [table,["vase_olive",6,5,0]],
			[["art_bay",0,-10,0]], [["art_bay",0,17,2]], [["art_bay",-12,2,1]], [["art_bay",12,0,3],["art_cafe",12,1,3]], [["art_bay",12,0,3],["wardrobe_oak",11,0,3]],
			[["bookshelf",0,8,0]], [["table_side",-11,2,0]]]:
		_check(not home.load_layout(bad), "Should be refused: %s"%[bad])
	# Things on a table travel with it and go to the tray with it.
	home.load_layout([table,["vase_olive",5,4,0]])
	home.select(0)
	_check(home.move_item(1,0) and home.save_layout()[1] == ["vase_olive",6,4,0], "Vase follows the table")
	_check(home.rotate_item() and home.save_layout()[1] == ["vase_olive",5,3,1], "Vase turns with the table: %s"%[home.save_layout()[1]])
	_check(absf(home._pieces[1].position.y-.74) < .001, "Vase stands on the table top")
	_check(home.store_item() and home.save_layout().is_empty(), "Both go back to the tray")
	# A wall of cupboards may not close off the door.
	var fence := []
	for x in [-10,-7,-4,-1,2,5,8]:
		fence.append(["wardrobe_oak",x,12,2])
	home.load_layout(fence)
	home.select(0)
	_check(not home._door_open(fence+[["wardrobe_oak",11,11,3]]), "The fence should block the way")
	_check(home._door_open(fence), "The gap should be wide enough")
	home._layout = fence
	_check(home._edit_problem(fence+[["wardrobe_oak",11,11,3]]) != "", "Closing off the door is refused")
	# Every piece can come out of the tray into an empty room, and turn.
	for id: String in Furniture.ITEMS:
		if Furniture.ITEMS[id].has("stack"):
			home.load_layout([table] if Furniture.ITEMS[id].kind == "small" else [])
			_check(home.add_item(id) and home.item_id() == id, "Could not place "+id)
	home.end_edit()
	home.free()

func _surface(piece: Node3D, x: float, z: float) -> float:
	var best := -1.0
	for node: MeshInstance3D in piece.find_child("Item*",false,false).find_children("*","MeshInstance3D",true,false):
		var t := piece.global_transform.affine_inverse()*node.global_transform
		var faces := node.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x,3,z),Vector3.DOWN,t*faces[i],t*faces[i+1],t*faces[i+2])
			if hit is Vector3:
				best = maxf(best,hit.y)
	return best

func _check_seats() -> void:
	var home := _open(_stocked())
	await process_frame
	var seen := []
	home.seat_tapped.connect(func(piece: int, seat: int) -> void: seen.append([piece,seat]))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	for id: String in Furniture.ITEMS:
		var entry: Dictionary = Furniture.ITEMS[id]
		if entry.kind in ["seat","bed"]:
			_check(entry.has("seats"), "No seat on "+id)
		if not entry.has("seats"):
			continue
		for turn in 4:
			_check(home.load_layout([[id,0,-1,turn]]), "Could not stand "+id)
			for i in entry.seats.size():
				var spot: Array = entry.seats[i]
				if turn == 0 and not entry.has("roof"):
					var height := _surface(home._pieces[0],spot[0],spot[2])
					_check(absf(height-spot[1]) < .035, "%s seat %d is at %.3f, not %.3f"%[id,i,height,spot[1]])
				var seat: Transform3D = home.seat_transform(0,i)
				_check((-seat.basis.z).dot((home._pieces[0].basis*Basis(Vector3.UP,deg_to_rad(spot[3] if spot.size() > 3 else 0.0))).z) > .99, id+" sitter must face forward")
				_check(absf(seat.origin.y+.409-spot[1]) < .001, id+" sitter height")
				_check(home.seat_open(0,i), id+" seat should be free")
				camera.look_at_from_position(seat.origin-seat.basis.z*3+Vector3.UP*1.5,seat.origin+Vector3.UP*.4)
				seen.clear()
				var point := camera.unproject_position(seat.origin+Vector3.UP*.45)
				for down in [true,false]:
					var touch := InputEventScreenTouch.new()
					touch.position = root.get_screen_transform()*point
					touch.pressed = down
					Input.parse_input_event(touch)
					Input.flush_buffered_events()
					await process_frame
				_check(seen == [[0,i]], "%s seat %d tapped: %s"%[id,i,seen])
	# Legs need room; a chair may be pushed up to a dining table.
	home.load_layout([["table_dining",0,2,0],["chair_dining",0,0,0]])
	_check(home.seat_open(1,0), "Chair at the table")
	_check(home.load_layout([["bed_platform",0,-3,0],["nightstand",0,0,2]]), "Nightstand at the foot of the bed")
	_check(not home.seat_open(0,0), "No legroom at the foot of the bed")
	camera.free()
	home.free()

func _check_homes() -> void:
	var profile = Profile.new()
	profile.homes = {"now":"beach"}
	var home := _open(profile)
	_check(home.home_id == "atelier", "A home that is not owned stays closed")
	home.free()
	profile.life.credits = 6000
	_check(profile.life.buy("home_beach") != "", "Tide House needs a level")
	profile.life.xp = 1000
	_check(profile.life.buy("home_beach") == "" and profile.life.credits == 1500, "Tide House is paid for")
	profile.life.buy("chair_bistro")
	home = _open(profile)
	_check(home.home_id == "beach" and home.save_layout().is_empty(), "Tide House starts empty")
	home.begin_edit()
	_check(home.add_item("sofa_cloud") and home.add_item("chair_bistro"), "Furnish Tide House")
	_check(not home.load_layout([["art_cafe",14,0,3]]), "No pictures on glass")
	var there = home.save_layout()
	home.end_edit()
	home.store(profile)
	home.free()
	profile.homes.now = "atelier"
	home = _open(profile)
	_check(home.spare("chair_bistro") == 0 and home.spare("sofa_cloud") == 0, "A piece is in one home at a time")
	_check(not home.save_layout().any(func(row: Array) -> bool: return row[0] == "sofa_cloud"), "The only sofa stayed in Tide House")
	home.load_layout([["table_coffee",0,0,0]])
	home.set_finish("wall_chalk")
	home.store(profile)
	home.free()
	_check(profile.save(), "Save")
	var loaded = Profile.new()
	loaded.restore()
	_check(loaded.life.credits == profile.life.credits and Furniture.stock(loaded.life,"chair_bistro") == 1, "Inventory reloads from disk")
	home = _open(loaded)
	_check(home.home_id == "atelier" and home.save_layout() == [["table_coffee",0,0,0]] and home.wall_finish == "wall_chalk", "Atelier reloads from disk")
	home.free()
	loaded.homes.now = "beach"
	home = _open(loaded)
	_check(home.save_layout() == there, "Tide House reloads from disk")
	home.free()
	for path in ["user://life.json","user://life.json.old"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

## Lamps, screens, fires, baths and record players react to a tap and keep their state.
func _check_use() -> void:
	var profile = Profile.new()
	profile.life.credits = 60000
	profile.life.xp = 100000
	for id: String in ["home_lodge","home_foundry","media_tv","fireplace","bathtub","piano","club_speaker","lounger_teak"]:
		_check(profile.life.buy(id) == "", "Buy "+id)
	profile.homes = {"now":"lodge"}
	var home := _open(profile)
	await process_frame
	_check(home.home_id == "lodge" and home.wall_finish == "wall_log" and home.floor_finish == "floor_walnut", "Pine Lodge opens with its own finishes")
	_check(home.load_layout([["lamp_reading",0,0,0],["media_tv",0,-8,0],["fireplace",12,3,3],["bathtub",6,-6,0],["piano",12,9,3],["console_record",-6,-8,0],["lounger_teak",-4,3,0]]), "Furnish Pine Lodge: "+home._problem([["lamp_reading",0,0,0],["media_tv",0,-8,0],["fireplace",12,3,3],["bathtub",6,-6,0],["piano",12,9,3],["console_record",-6,-8,0],["lounger_teak",-4,3,0]]))
	var piece := func(i: int) -> Node3D: return home._pieces[i]
	var bulb := piece.call(0).find_child("Bulb",true,false) as OmniLight3D
	_check(bulb.visible and home.use_piece(0) == "Light off" and not bulb.visible, "The lamp goes off")
	home.set_hour(21.0)
	_check(not bulb.visible, "It stays off when the hour changes")
	var show := piece.call(1).find_child("Screen",true,false) as MeshInstance3D
	_check(home.use_piece(1) == Furniture.CHANNELS[1] and (show.material_override as ShaderMaterial).get_shader_parameter("channel") == 1, "The next channel")
	_check(home.use_piece(2) != "" and not piece.call(2).find_child("Fire",true,false).visible, "The fire goes out")
	_check(not piece.call(3).find_child("Water",true,false).visible and home.use_piece(3) != "" and piece.call(3).find_child("Water",true,false).visible, "The bath fills")
	_check(home.use_at(4) == "piano" and home.use_piece(4) != "", "The piano plays")
	_check(home.tune == "home" and home.use_piece(5) == "Now playing: Coastline" and home.tune == "coast", "The next record")
	_check(home.seat_open(6,0) and home.seat_open(6,1), "Both sides of the lounger")
	_check(absf(home.seat_transform(6,0).basis.z.x) > .99, "On a lounger people sit sideways")
	var tapped := []
	home.piece_tapped.connect(func(i: int) -> void: tapped.append(i))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(0,2.0,3.4),Vector3(0,1.0,0))
	camera.make_current()
	await physics_frame
	home.tap(camera.unproject_position(home._placed(home._layout[0]).origin+Vector3.UP*.8))
	_check(tapped == [0], "A tap finds the lamp: %s"%[tapped])
	camera.free()
	home.store(profile)
	home.free()
	home = _open(profile)
	await process_frame
	_check(home.tune == "coast" and not home._pieces[0].find_child("Bulb",true,false).visible and home._pieces[3].find_child("Water",true,false).visible, "Everything is as it was left")
	home.move_item(0,0)
	home.free()
	profile.homes["lodge"].switched = {"media_tv 0 -8":99,"nonsense":[1]}
	profile.homes["lodge"].tune = "no such record"
	home = _open(profile)
	await process_frame
	_check(home.tune == "home" and home._states().get("media_tv 0 -8",0) == Furniture.CHANNELS.size()-1, "A damaged save does no harm")
	home.free()
	profile.homes.now = "foundry"
	home = _open(profile)
	await process_frame
	_check(home.home_id == "foundry" and home.wall_finish == "wall_brick" and not home.add_item("piano"), "The only piano is not in two places")
	home.free()

## Fine places, angles, sizes and shelves; the same words that old rows had still hold.
func _check_fine_rows() -> void:
	var home := _open(_stocked())
	await process_frame
	home.begin_edit()
	_check(home.load_layout(JSON.parse_string(JSON.stringify([["armchair_rust",1.3,-2.7,1,{"a":30,"s":105,"f":"navy","k":"velvet"}],["art_bay",12,0,3,{"h":-20,"s":80}]]))), "A fine layout")
	_check(home.save_layout() == [["armchair_rust",1.3,-2.7,1,{"a":30,"s":105,"f":"navy","k":"velvet"}],["art_bay",12,0,3,{"h":-20,"s":80}]], "comes back as it was: %s"%[home.save_layout()])
	home.restore_layout([["armchair_rust",1.26,-2,1,{"a":900,"s":4,"f":"no such colour","w":["oak"],"photo":"../x.png","junk":1}],["art_bay",12,0,3,{"photo":"Afterhours-12.png","f":"navy"}],["vase_olive",0,9,0,5]])
	_check(home.save_layout() == [["armchair_rust",1.3,-2,1,{"a":89,"s":92}],["art_bay",12,0,3,{"photo":"Afterhours-12.png"}],["vase_olive",0,9,0]], "Unknown words are left out: %s"%[home.save_layout()])
	# Turned pieces: corners may pass each other where their boxes would not.
	_check(home.load_layout([["bench_oak",0,0,0,{"a":45}],["bench_oak",1.6,1.6,0,{"a":45}]]), "Two slanted benches side by side: "+home._problem([["bench_oak",0,0,0,{"a":45}],["bench_oak",1.6,1.6,0,{"a":45}]]))
	_check(not home.load_layout([["bench_oak",0,0,0,{"a":45}],["bench_oak",.8,-.8,0,{"a":45}]]), "not end in end")
	# A small thing on every board of a shelf, and it moves, turns and grows with it.
	_check(home.load_layout([["media_tv",0,0,0],["books_stack",1.6,0,0],["candles",-1.6,0,0,{"l":1}]]), "Both ends of the TV board")
	home.select(0)
	_check(home.turn_item(35) and absf(home._pieces[1].position.y-.465) < .01 and absf(home._pieces[2].position.y-.465) < .01, "They turn with the board: %s"%[home.save_layout()])
	_check(home.item_degrees() == 35 and home.store_item() and home.save_layout().is_empty(), "and go away with it")
	_check(home.load_layout([["shelf_wall",-5,17,2],["candles",-5.6,16.8,2]]) and home._pieces[1].position.y > 1.5, "Candles on a wall shelf: %s"%[home._pieces[1].position])
	# Sizes stay within their limits and people still sit on the cushion.
	_check(home.load_layout([["armchair_rust",0,0,0]]), "One armchair")
	home.select(0)
	home.size_item(400)
	_check(home.save_layout()[0][4].s == 108 and absf(home.seat_transform(0,0).origin.y+.409-.485*1.08) < .001, "A larger seat is higher")
	# A copy takes everything along.
	home.paint_item("f","rose")
	_check(home.double_item() and home.save_layout()[1][4] == home.save_layout()[0][4], "The copy looks the same")
	home.paint_item("f","coal",true)
	_check(home.save_layout().all(func(row: Array) -> bool: return row[4].f == "coal") and home.undo() and home.save_layout()[0][4].f == "rose", "All of a kind at once, and undone at once")
	home.free()

## Wherever a piece is dropped, it finds the nearest place instead of complaining.
func _check_dragging() -> void:
	var home := _open(_stocked())
	await process_frame
	home.begin_edit()
	var said := []
	home.refused.connect(func(reason: String) -> void: said.append(reason))
	home.load_layout([["table_dining",0,0,0],["armchair_rust",7,6,0],["vase_olive",5,3,0]])
	var drop := func(index: int, at: Vector3) -> void:
		var from: Vector2 = home._camera.unproject_position(home._pieces[index].position+Vector3.UP*.1)
		_check(home.begin_drag(from) and home.selected() == index, "Pick up %d"%index)
		home.drag_to(home._camera.unproject_position(at))
		home.end_drag()
	drop.call(1,Vector3(.2,.1,.1))   # right into the table
	var chair: Array = home.save_layout()[1]
	_check(said.is_empty() and Vector2(chair[1],chair[2]).length() < 4.5 and home._problem(home.save_layout()) == "", "The armchair stands beside the table: %s %s"%[chair,said])
	drop.call(1,Vector3(30,0,30))    # far outside
	_check(said.is_empty() and home._problem(home.save_layout()) == "", "Outside the walls it stops at the wall: %s"%[home.save_layout()[1]])
	drop.call(2,Vector3(.3,.74,.1))  # onto the table top
	_check(absf(home._pieces[2].position.y-.74) < .01, "The vase stands on the table where the finger was: %s"%[home.save_layout()[2]])
	home.grid = false
	drop.call(0,Vector3(1.13,.1,1.07))
	var table: Array = home.save_layout()[0]
	_check(table[1] is float or table[2] is float, "Free placing: %s"%[table])
	_check(absf(home._pieces[2].position.y-.74) < .01, "The vase came along")
	home.free()

func _check_paint() -> void:
	var Paint = load("res://world/paint.gd")
	var dyed := 0
	for id: String in Furniture.ITEMS:
		var parts: String = Furniture.parts(id)
		for part in parts:
			var list: Dictionary = Paint.colours(part)
			var piece := Furniture.build(id)
			Paint.dress(piece,id,{part:list.keys()[1]})
			var mesh: MeshInstance3D = null
			for one: MeshInstance3D in piece.find_children("*","MeshInstance3D",true,false):
				if one.has_meta("plain"):
					mesh = one
			_check(mesh and mesh.material_override and mesh.material_override != mesh.get_meta("plain"), "%s takes no %s"%[id,part])
			if mesh and mesh.material_override is ShaderMaterial:
				var mask := (mesh.material_override as ShaderMaterial).get_shader_parameter("mask") as Texture2D
				_check(mask != null, "No mask for "+id)
			Paint.dress(piece,id,{})
			_check(mesh and mesh.material_override == mesh.get_meta("plain"), id+" goes back to how it came")
			dyed += 1
			piece.free()
	_check(dyed > 100, "Only %d parts can be painted"%dyed)

func _check_style() -> void:
	var profile = Profile.new()
	profile.life.credits = 9000
	profile.life.xp = 90000
	var home := _open(profile)
	await process_frame
	home.set_style("walls","wall_brick","1")
	home.set_style("wall_paint","sage")
	home.set_style("panel","panel_slat","3")
	home.set_style("curtain","curtain_velvet")
	home.set_style("season","winter")
	home.set_style("light","cosy")
	home.set_style("door","p:green")
	_check(home.wall_of(1) == "wall_brick" and home.wall_of(3) == "wall_sand" and home._parts.has("panel3") and home._placed(["art_cafe",12,-4,3]).origin.x < 5.97, "Each wall for itself, and pictures hang in front of the slats")
	home.store(profile)
	_check(profile.homes.atelier.style == {"wall_paint":{"1":"sage","2":"sage","3":"sage"},"season":"winter","light":"cosy","door":"p:green"}, "What was only tried is not kept: %s"%[profile.homes.atelier.get("style")])
	for id: String in ["wall_brick","panel_slat","curtain_velvet"]:
		_check(profile.life.buy(id) == "", "Buy "+id)
	home.store(profile)
	_check(profile.homes.atelier.style.has("walls") and profile.homes.atelier.style.panel == {"3":"panel_slat"}, "Bought ones are")
	for i in 7:
		_check(home.undo(), "Undo step %d"%i)
	_check(home.style.is_empty() and not home.undo(), "Back to the beginning: %s"%[home.style])
	home.free()
	home = _open(profile)
	await process_frame
	_check(home.style.light == "cosy" and home.style.panel == {"3":"panel_slat"}, "The style comes back with the home")
	for view: String in ["view_city","view_canal","view_sea","view_peaks"]:
		for season: String in ["","winter","autumn"]:
			home.set_style("view",view,"",false)
			home.set_style("season",season,"",false)
			_check(home._outside.get_child_count() > 0, "Nothing outside in %s, %s"%[view,season])
	home.free()
	for bad: Variant in [null,5,[],{"walls":5,"light":"x","level":"9","door":"res://x"},{"walls":{"1":"floor_oak","7":"wall_brick"},"level":9000,"view":["view_sea"]}]:
		profile.homes.atelier.style = bad
		home = _open(profile)
		await process_frame
		_check(home.style.is_empty() or home.style == {"level":170}, "A damaged style does no harm: %s"%[home.style])
		home.free()

func _check_plans() -> void:
	var profile = Profile.new()
	var home := _open(profile)
	home.begin_edit()
	var first = home.save_layout()
	_check(home.save_plan("Everyday"), "Keep a layout")
	home.load_layout([["sofa_cloud",0,0,0]])
	home.set_style("light","party")
	_check(home.save_plan("Party") and home.use_plan(0) == 0 and home.save_layout() == first and home.style.is_empty(), "The first one again")
	_check(home.undo() and home.style.light == "party" and home.save_layout().size() == 1, "and undone in one step")
	home.store(profile)
	home.free()
	profile.homes = JSON.parse_string(JSON.stringify(profile.homes))
	home = _open(profile)
	_check(home.plans.size() == 2 and home.use_plan(0) == 0 and home.save_layout() == first, "Layouts survive the save")
	for i in 6:
		home.save_plan("More")
	_check(home.plans.size() == home.MAX_PLANS, "There is an end to it")
	home.free()

## A full home must still answer the finger at once.
func _check_speed() -> void:
	var profile = _stocked()
	profile.life.stats["have_candles"] = 90
	var home := _open(profile)
	home.begin_edit()
	home.load_layout([])
	var i := 0
	while home.save_layout().size() < home.MAX_PIECES and i < 400:
		var id: String = ["candles","stool_bar","plant_pot","art_bay","chair_dining"][i%5]
		if home.spare(id) > 0:
			home.add_item(id)
		i += 1
	_check(home.save_layout().size() >= 60, "Only %d pieces found room"%home.save_layout().size())
	home.select(0)
	var from := Time.get_ticks_usec()
	for k in 10:
		home.move_item(.1 if k%2 else -.1,0)
	print("A step in a home with %d pieces: %.1f ms"%[home.save_layout().size(),(Time.get_ticks_usec()-from)/10000.0])
	home.free()

func _mesh_fixture(parent:Node3D, size:Vector3, center:Vector3) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.position = center
	parent.add_child(node)
	node.owner = parent

func _check_mobile_material(visual:Node3D) -> void:
	var meshes := visual.find_children("*","MeshInstance3D",true,false)
	_check(not meshes.is_empty(),"Imported sofa must have actual geometry")
	if meshes.is_empty():
		return
	var mat := (meshes[0] as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
	_check(mat != null,"Imported sofa material must expose its maps")
	if not mat:
		return
	for tex in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture,mat.metallic_texture]:
		_check(tex is CompressedTexture2D,"Sofa map must be an imported texture")
		if not tex is CompressedTexture2D:
			continue
		var config := ConfigFile.new()
		if config.load(tex.resource_path+".import") != OK:
			_check(false,"Missing texture import configuration")
			continue
		var mobile_path: String = config.get_value("remap","path.etc2","")
		_check(config.get_value("params","compress/mode",0) == 2 and FileAccess.file_exists(mobile_path),"Sofa must have an ETC2 mobile import")
		if FileAccess.file_exists(mobile_path):
			var mobile := ResourceLoader.load(mobile_path) as CompressedTexture2D
			_check(mobile != null and mobile.get_width() <= 2048 and mobile.get_height() <= 2048,"Sofa mobile map must load within 2K size budget")

func _check_fitted_asset() -> void:
	# Synthetic test scene, not a distributed game asset. Give it off-origin,
	# wrong yaw and arbitrary units, as an exported GLB might have.
	var source := Node3D.new()
	_mesh_fixture(source,Vector3(3,.44,1),Vector3(0,.22,0))
	_mesh_fixture(source,Vector3(3,.37,.22),Vector3(0,.625,-.39))
	var source_transform := Transform3D(Basis(Vector3.UP,PI/2).scaled_local(Vector3.ONE*.2),Vector3(6,-1.7,-9))
	source.transform = source_transform
	var scene := PackedScene.new()
	_check(scene.pack(source) == OK,"Fixture must pack")
	source.free()
	var fitted := SofaVisual.fit(scene)
	_check(not fitted.is_empty(),"Rotated/off-origin sofa must fit")
	if fitted.is_empty():
		return
	var visual: Node3D = fitted.visual
	var mapping: Transform3D = visual.transform*source_transform
	var back_center := mapping*Vector3(0,.625,-.39)
	var base_center := mapping*Vector3.ZERO
	_check(base_center.length() < .001,"Fitted sofa base must be centered at the origin")
	_check(back_center.z < -.35,"Fitted sofa back must face -Z")
	_check((fitted.size as Vector3).distance_to(SofaVisual.FIT_SIZE) < .001,"Fitted visual respects footprint")
	_check(absf(fitted.seat_height-.44) < .001,"Seat height measured against the actual cushion")
	visual.free()
	var empty := Node3D.new()
	var empty_scene := PackedScene.new()
	empty_scene.pack(empty)
	empty.free()
	_check(SofaVisual.fit(empty_scene).is_empty(),"Invalid empty scene must trigger procedural fallback")
