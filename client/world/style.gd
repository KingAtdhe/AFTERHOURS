extends RefCounted
## How a home itself looks: every wall, panels, floor, ceiling, curtains, door, window
## frames, view, season and light. world/home.gd keeps one style per home and calls
## the builders here. A style only holds what differs from the home as it was bought:
##   walls {side: finish}   wall_paint {side: colour}   panel {side: id}   panel_paint {side: colour}
##   floor_paint  ceiling  ceiling_paint  curtain  curtain_paint  door  frame  kitchen   colours and ids
##   view  season  light  tone  level (percent)
## Finishes, panels, ceilings, curtains and views are bought once (Furniture.ITEMS) and
## then usable in every home; all colours, seasons and lights are free.
const Paint := preload("res://world/paint.gd")
## Kinds in Furniture.ITEMS that belong to the room, not to the tray.
const KINDS := ["wall","panel","floor","ceiling","curtain","view"]
const SIDES := {"1":"Left wall","2":"Door wall","3":"Right wall"}

## Quiet colours for whole walls: [title, colour].
const WALLS := {"white":["Soft white","f3efe6"],"cream":["Cream","f1e4c8"],"linen":["Linen","ddd0ba"],"mushroom":["Mushroom","bfae9d"],"clay":["Clay","d09c7f"],"terracotta":["Terracotta","b8694a"],
	"butter":["Butter","ecd38f"],"ochre":["Ochre","c6934a"],"blush":["Blush","e6c2b6"],"rose":["Old rose","bf8a87"],"berry":["Berry","7d3f50"],"lilac":["Lilac","bdb2d2"],
	"mist":["Mist blue","b9cad4"],"harbour":["Harbour blue","6f8ea6"],"night":["Night blue","37456a"],"petrol":["Petrol","2f5c66"],"mint":["Mint","bcd6c3"],"sage":["Sage","a5b397"],
	"olive":["Olive","77805a"],"forest":["Forest","37543f"],"pebble":["Pebble","b3b0aa"],"slate":["Slate","666c78"],"coal":["Coal","34363e"],"cocoa":["Cocoa","5d443a"]}
## Mean lightness of the pictures, so that paint comes out in its own colour.
const USUAL := {"plaster":.90,"brick":.54,"panel":.47,"paper":.34,"wood":.52,"herringbone":.49,"terrazzo":.78,"marble":.83,"stripe":.88,"fans":.87,"meadow":.92,"subway":.91,"hexes":.84,"checker":.63,"terracotta":.61,"carpet":.73,"grasscloth":.83,"slate":.53,"mural":.76,"lawn":.62}
const SEASONS := {"":["As it is",""],"spring":["Spring","petals"],"summer":["Summer",""],"autumn":["Autumn","leaves"],"winter":["Winter","snow"]}
## sun, sky: shares of the daylight; lamps: share of the ceiling lamps; own: their colour;
## air: colour of the room itself; spots: coloured lamps (party).
const LIGHTS := {"":{"title":"As it is"},
	"morning":{"title":"Fresh morning","sun":1.15,"sky":1.12,"lamps":.5,"own":"fff4e2","air":"f7f9ff"},
	"cosy":{"title":"Cosy","sun":.62,"sky":.74,"lamps":1.35,"own":"ffb066","air":"ffd3a2","least":.42},
	"candle":{"title":"Candlelight","sun":.30,"sky":.50,"lamps":.75,"own":"ff9446","air":"ffb983","least":.34},
	"party":{"title":"Party","sun":.22,"sky":.46,"lamps":.55,"own":"ff7ad0","air":"b3a2f4","spots":["ff4f9a","4fc4ff","d5ff61"],"least":.5},
	"cinema":{"title":"Cinema","sun":.10,"sky":.36,"lamps":.16,"own":"7d8cff","air":"9aa3dc","least":.2},
	"studio":{"title":"Bright studio","sun":.95,"sky":1.2,"lamps":1.5,"own":"ffffff","air":"ffffff","least":.8}}
const TONES := {"":["Lamp as it is","ffe0c0"],"amber":["Amber","ff9d4d"],"warm":["Warm white","ffc78c"],"neutral":["Neutral","fff1de"],"cool":["Cool white","dbe8ff"],
	"rose":["Rose","ff8fb0"],"violet":["Violet","a889ff"],"blue":["Blue","6fa8ff"],"mint":["Mint","8effc4"]}
const LEVEL := [30,170]
const VIEWS := {"view_city":"_skyline","view_sea":"_shore","view_peaks":"_mountains","view_canal":"_canal","view_garden":"_orchard"}
## What a panel adds to the thickness of its wall, for pictures hung on it.
const DEPTHS := {"panel_low":.0,"panel_oak":.0,"panel_slat":.034,"panel_frames":.012}

static func depth(style: Dictionary, side: int) -> float:
	return DEPTHS.get(style.get("panel",{}).get(str(side),""),0.0)

## Doors and frames take paints, woods and metals: "p:green", "w:oak", "m:brass".
static func colour(key: String) -> Variant:
	var list: Dictionary = Paint.colours(key.get_slice(":",0)) if ":" in key else WALLS
	var name := key.get_slice(":",1) if ":" in key else key
	return Color(list[name][1]) if list.has(name) and list[name][1] is String else null

## Only what exists and `may` allows (func(id) -> bool, for bought things).
static func sanitize(value: Variant, may: Callable, items: Dictionary) -> Dictionary:
	var result := {}
	if not value is Dictionary:
		return result
	var bought := func(id: Variant, kind: String) -> bool:
		return id is String and items.get(id,{}).get("kind","") == kind and may.call(id)
	for field: Array in [["walls","wall"],["panel","panel"]]:
		if value.get(field[0]) is Dictionary:
			var kept := {}
			for side: String in SIDES:
				if bought.call(value[field[0]].get(side),field[1]):
					kept[side] = value[field[0]][side]
			if kept:
				result[field[0]] = kept
	for field: String in ["wall_paint","panel_paint"]:
		if value.get(field) is Dictionary:
			var kept := {}
			for side: String in SIDES:
				if value[field].get(side) is String and WALLS.has(value[field][side]):
					kept[side] = value[field][side]
			if kept:
				result[field] = kept
	for kind: String in ["ceiling","curtain","view"]:
		if bought.call(value.get(kind),kind):
			result[kind] = value[kind]
	for field: String in ["floor_paint","ceiling_paint"]:
		if value.get(field) is String and WALLS.has(value[field]):
			result[field] = value[field]
	if value.get("curtain_paint") is String and Paint.FABRICS.has(value.curtain_paint):
		result.curtain_paint = value.curtain_paint
	for field: String in ["door","frame","kitchen"]:
		if value.get(field) is String and ":" in value[field] and value[field].length() < 24 and colour(value[field]) is Color:
			result[field] = value[field]
	for field: Array in [["season",SEASONS],["light",LIGHTS],["tone",TONES]]:
		if value.get(field[0]) is String and value[field[0]] and field[1].has(value[field[0]]):
			result[field[0]] = value[field[0]]
	if typeof(value.get("level")) in [TYPE_INT,TYPE_FLOAT] and is_finite(value.level) and clampi(int(value.level),LEVEL[0],LEVEL[1]) != 100:
		result.level = clampi(int(value.level),LEVEL[0],LEVEL[1])
	return result

## For the online server: what each entry may be, see server/rules.py clean_style().
static func rules() -> Dictionary:
	var trims := []
	for part: String in ["p","w","m"]:
		for name: String in Paint.colours(part):
			trims.append(part+":"+name)
	return {"walls":{"kind":"wall","sides":true},"panel":{"kind":"panel","sides":true},"wall_paint":{"ids":WALLS.keys(),"sides":true},"panel_paint":{"ids":WALLS.keys(),"sides":true},
		"ceiling":{"kind":"ceiling"},"curtain":{"kind":"curtain"},"view":{"kind":"view"},"floor_paint":{"ids":WALLS.keys()},"ceiling_paint":{"ids":WALLS.keys()},"curtain_paint":{"ids":Paint.FABRICS.keys()},
		"door":{"ids":trims},"frame":{"ids":trims},"kitchen":{"ids":trims},"season":{"ids":SEASONS.keys()},"light":{"ids":LIGHTS.keys()},"tone":{"ids":TONES.keys()},"level":{"range":LEVEL}}

## A finish in its own colour or painted. tall: height of the wall, for a mural.
static func finish(data: Array, paint := "", tall := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/finish.gdshader")
	mat.set_shader_parameter("surface",load("res://assets/surfaces/%s.jpg"%data[0]))
	mat.set_shader_parameter("relief",load("res://assets/surfaces/%s_n.png"%data[0]))
	mat.set_shader_parameter("metres",Vector2(tall*2.0,tall) if data[0] == "mural" and tall > 0.0 else data[1])
	mat.set_shader_parameter("rough",data[2])
	if data[0] in ["meadow","fans","stripe","carpet"]:
		mat.set_shader_parameter("depth",.3)
	mat.set_shader_parameter("paint",Color(WALLS[paint][1]) if paint else Color(data[3]))
	mat.set_shader_parameter("cover",1.0 if paint else 0.0)
	mat.set_shader_parameter("usual",USUAL.get(data[0],.7))
	return mat

## Panels as real mouldings: boxes for home._box(), [middle along the wall, height, out, length, tall, deep].
static func panel(id: String, along: float, tall: float, door: bool) -> Array:
	var bars := []
	var runs := [[-along*.5,-.66],[.66,along*.5]] if door else [[-along*.5,along*.5]]
	for run: Array in runs:
		var from: float = run[0]
		var to: float = run[1]
		var long := to-from
		var mid := (from+to)*.5
		if long < .2:
			continue
		match id:
			"panel_low","panel_oak":
				var top := 1.02
				bars.append([mid,top*.5,.006,long,top,.012,.13])
				bars.append([mid,top+.012,.021,long,.028,.042])
				bars.append([mid,top-.05,.016,long,.07,.020])
				bars.append([mid,.09,.017,long,.17,.022])
				var count := maxi(roundi(long/.62),1)
				for i in count+1:
					bars.append([clampf(from+long*i/count,from+.035,to-.035),.56,.015,.07,.80,.018])
			"panel_slat":
				bars.append([mid,tall*.5,.005,long,tall,.010,.55])
				var count := int(long/.066)
				for i in count:
					bars.append([from+long*(i+.5)/count,tall*.5,.021,.036,tall,.024])
			"panel_frames":
				var count := maxi(roundi(long/1.75),1)
				for i in count:
					var x0 := from+long*i/count+.16
					var x1 := from+long*(i+1)/count-.16
					for box: Array in [[.22,.86],[1.02,tall-.32]]:
						for y: float in box:
							bars.append([(x0+x1)*.5,y,.010,x1-x0+.032,.032,.020])
							bars.append([(x0+x1)*.5,y+(.024 if y == box[0] else -.024),.006,x1-x0-.03,.012,.012])
						for x: float in [x0,x1]:
							bars.append([x,(box[0]+box[1])*.5,.010,.032,box[1]-box[0],.020])
							bars.append([x+(.024 if x == x0 else -.024),(box[0]+box[1])*.5,.006,.012,box[1]-box[0]-.05,.012])
				bars.append([mid,.94,.013,long,.05,.026])
	return bars
const PANEL_COLOURS := {"panel_low":"f1ece2","panel_oak":"a9794a","panel_slat":"b58450","panel_frames":"f3eee4"}

## Curtain or blind for one end of a glass wall; home.gd places it.
static func cloth(id: String, paint: String) -> Material:
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(Paint.FABRICS[paint][1]) if paint else Color("7b3344") if id == "curtain_velvet" else Color("ebe3d4")
	mat.roughness = .95
	if id == "curtain_velvet":
		mat.rim_enabled = true
		mat.rim = .22
		mat.rim_tint = 1.0
	if id == "curtain_sheer":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = .42
		mat.backlight_enabled = true
		mat.backlight = Color(.5,.5,.5)
	return mat

## What floats past the window in this season, or null.
static func weather(season: String, low: bool) -> CPUParticles3D:
	var what: String = SEASONS[season][1] if SEASONS.has(season) else ""
	if what == "":
		return null
	var air := CPUParticles3D.new()
	air.amount = {"snow":320,"leaves":46,"petals":70}[what]/(3 if low else 1)
	air.lifetime = 9.0 if what == "snow" else 8.0
	air.preprocess = air.lifetime
	air.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	air.emission_box_extents = Vector3(14,.6,6)
	air.direction = Vector3(.35,-1,.05)
	air.spread = 22
	air.gravity = Vector3.ZERO
	air.initial_velocity_min = .7
	air.initial_velocity_max = 1.25
	var flake := QuadMesh.new()
	flake.size = Vector2(.035,.035) if what == "snow" else Vector2(.10,.07) if what == "leaves" else Vector2(.055,.045)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	if what == "snow":
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	else:
		air.angle_min = -180
		air.angle_max = 180
		air.angular_velocity_min = -160
		air.angular_velocity_max = 160
		air.particle_flag_rotate_y = true
		var tones := Gradient.new()
		tones.colors = PackedColorArray([Color("c8642c"),Color("dfa13b"),Color("9c4326")] if what == "leaves" else [Color("f7d4da"),Color("ffffff"),Color("f0b7c4")])
		tones.offsets = PackedFloat32Array([0,.5,1])
		air.color_initial_ramp = tones
	if what == "snow":
		mat.albedo_color = Color("eef2fb")
	flake.material = mat
	air.mesh = flake
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return air
