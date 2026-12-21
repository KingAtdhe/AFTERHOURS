extends RefCounted
## Fit a trusted, optimized GLB to the starter sofa's existing gameplay footprint.
## The scene is visual-only: its enclosing home StaticBody3D owns all collisions.

const MAX_TRIANGLES := 25000
const CUSHION_Z := .172
const FIT_SIZE := Vector3(3.0,.81,1.0)
const ORIGINAL_CUSHION_HEIGHT := .435

static func load_visual(path:String) -> Dictionary:
	if not ResourceLoader.exists(path,"PackedScene"):
		return {}
	var scene := load(path) as PackedScene
	return fit(scene) if scene else {}

# The exported mesh has no guaranteed unit scale or horizontal orientation.
# Gather faces in scene-local space, then infer a long X axis and a +Z front.
static func _collect(node:Node, t:Transform3D, faces:PackedVector3Array) -> bool:
	var local := t
	if node is Node3D:
		local = t * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh
		if mesh:
			# Refuse accidentally shipping a raw high-poly master into the mobile room.
			if mesh is ArrayMesh:
				var verts := 0
				for i in mesh.get_surface_count():
					var indices: int = mesh.surface_get_array_index_len(i)
					verts += indices if indices > 0 else mesh.surface_get_array_len(i)
				if verts > MAX_TRIANGLES*3:
					return false
			var mesh_faces := mesh.get_faces()
			if faces.size()+mesh_faces.size() > MAX_TRIANGLES*3:
				return false
			for point in mesh_faces:
				var local_point := local * point
				if not local_point.is_finite():
					return false
				faces.append(local_point)
	for child in node.get_children():
		if not _collect(child,local,faces):
			return false
	return true

static func _bounds(faces:PackedVector3Array, basis:Basis) -> AABB:
	var lo := basis*faces[0]
	var hi := lo
	for point in faces:
		var rotated := basis*point
		lo = lo.min(rotated)
		hi = hi.max(rotated)
	return AABB(lo,hi-lo)

static func _front_basis(faces:PackedVector3Array, raw:AABB) -> Basis:
	var basis := Basis(Vector3.UP,PI/2) if raw.size.z > raw.size.x else Basis.IDENTITY
	var bounds := _bounds(faces,basis)
	var center := bounds.get_center()
	var sum_z := 0.0
	var coverage := 0.0
	# Upper central bench faces reveal the back. Ignore the side/pillow areas.
	# Sample area-weighted centroids, not vertices (a wide face can have only
	# corner vertices, and densely tessellated detailing should not bias yaw).
	for i in range(0,faces.size(),3):
		var a := basis*faces[i]
		var b := basis*faces[i+1]
		var c := basis*faces[i+2]
		var rotated := (a+b+c)/3.0
		if absf(rotated.x-center.x) < bounds.size.x*.25 and rotated.y > bounds.position.y+bounds.size.y*.70:
			var area := (b-a).cross(c-a).length()
			sum_z += (rotated.z-center.z)*area
			coverage += area
	if coverage > 0 and sum_z/coverage > 0:
		basis = Basis(Vector3.UP,PI)*basis
	return basis

static func _surface_height(faces:PackedVector3Array,t:Transform3D,x:float,z:float) -> float:
	var top := -INF
	var origin := Vector3(x,FIT_SIZE.y+1,z)
	for i in range(0,faces.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin,Vector3.DOWN,t*faces[i],t*faces[i+1],t*faces[i+2])
		if hit is Vector3:
			top = maxf(top,hit.y)
	return top

static func fit(scene:PackedScene) -> Dictionary:
	var visual := scene.instantiate()
	if not visual is Node3D:
		visual.free()
		return {}
	var faces := PackedVector3Array()
	if not _collect(visual,Transform3D.IDENTITY,faces) or faces.size() < 3 or faces.size()%3:
		visual.free()
		return {}
	var raw := _bounds(faces,Basis.IDENTITY)
	if minf(raw.size.x,minf(raw.size.y,raw.size.z)) < .00001:
		visual.free()
		return {}
	var rotation := _front_basis(faces,raw)
	var oriented := _bounds(faces,rotation)
	var center := oriented.get_center()
	var factor := minf(FIT_SIZE.x/oriented.size.x,minf(FIT_SIZE.y/oriented.size.y,FIT_SIZE.z/oriented.size.z))
	var mapping := Transform3D(rotation.scaled_local(Vector3.ONE*factor),Vector3(-center.x,-oriented.position.y,-center.z)*factor)
	var heights := PackedFloat32Array()
	for x in [-.06,0.0,.06]:
		var y := _surface_height(faces,mapping,x,CUSHION_Z)
		if is_finite(y) and y >= .24 and y <= .6:
			heights.append(y)
	# If we cannot find a plausible central seat, leave the original sofa in use.
	if heights.is_empty():
		visual.free()
		return {}
	heights.sort()
	var fitted := Node3D.new()
	fitted.name = "ImportedSofa"
	fitted.transform = mapping
	fitted.add_child(visual)
	return {"visual":fitted,"seat_height":heights[heights.size()>>1],"size":oriented.size*factor,"triangle_count":int(faces.size()/3.0)}
