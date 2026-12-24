extends RefCounted
## A person of one's own: face, skin, eyes, hair, make-up, beard, body shape.
## One flat dictionary (see KEYS and docs/asset_pipeline.md, batch 08); {} is the Studio character
## as it always was. Everybody shares one body and one head topology, so skin,
## make-up, beards, expressions and sliders work on every face, and all clips,
## clothes and accessories of the Studio skeletons keep working.

const DEFAULT := {
	"female":{"face":"f1","skin":3,"eyes":"hazel","hair":"waves","tint":"Chestnut","makeup":"soft","beard":"","shape":"average","height":0,"tune":[0,0,0,0,0,0],"marks":"","ink":"","nails":""},
	"male":{"face":"m8","skin":3,"eyes":"brown","hair":"taper","tint":"Espresso","makeup":"","beard":"","shape":"average","height":0,"tune":[0,0,0,0,0,0],"marks":"","ink":"","nails":""}}
## map: which painted skin; age and freckles belong to the face; brows: weight.
const FACES := {
	"female":{"f1":{"title":"Lucia","map":"lucia"}, "f2":{"title":"Ama","map":"afr"}, "f3":{"title":"Mei","map":"asi"},
		"f4":{"title":"Farah","map":"farah"}, "f5":{"title":"Signe","map":"signe","freckles":.5},
		"f6":{"title":"Priya","map":"priya"}, "f7":{"title":"Nilda","map":"nilda"}, "f8":{"title":"Ingrid","map":"ingrid","age":.3}, "f9":{"title":"Zola","map":"zola"}, "f10":{"title":"Vega","map":"vega","glam":true},
		"w_bella":{"title":"Bella","whole":"bella"}, "w_amara":{"title":"Amara","whole":"amara"}, "w_yuna":{"title":"Yuna","whole":"yuna"}, "w_nadia":{"title":"Nadia","whole":"nadia"}, "w_scarlet":{"title":"Scarlet","whole":"scarlet"}, "w_selene":{"title":"Selene","whole":"selene"}, "w_ada":{"title":"Ada","whole":"ada"}, "w_freya":{"title":"Freya","whole":"freya"}, "w_mei":{"title":"Mei","whole":"mei"}, "w_lucia":{"title":"Lucia","whole":"lucia"}, "w_zuri":{"title":"Zuri","whole":"zuri"}, "w_hana":{"title":"Hana","whole":"hana"}, "w_ingrid":{"title":"Ingrid","whole":"ingrid"}, "w_carmen":{"title":"Carmen","whole":"carmen"}, "w_aisha":{"title":"Aisha","whole":"aisha"}, "w_tess":{"title":"Tess","whole":"tess"},
		"r_mara":{"title":"Mara","whole":"mara"}, "r_ines":{"title":"Ines","whole":"ines"}, "r_lena":{"title":"Lena","whole":"lena"}, "r_noor":{"title":"Noor","whole":"noor"}, "r_yuki":{"title":"Yuki","whole":"yuki"}, "r_bea":{"title":"Bea","whole":"bea"}, "r_salome":{"title":"Salome","whole":"salome"}, "r_juno":{"title":"Juno","whole":"juno"}, "r_priya":{"title":"Priya","whole":"priya"}, "r_celeste":{"title":"Celeste","whole":"celeste"}},
	"male":{"m1":{"title":"Marco","map":"marco"}, "m2":{"title":"Anton","map":"anton"}, "m3":{"title":"Kwame","map":"kwame"},
		"m4":{"title":"Jun","map":"jun"}, "m5":{"title":"Rashid","map":"rashid","age":.35}, "m6":{"title":"Samuel","map":"samuel","age":.3}, "m7":{"title":"Arjun","map":"arjun"}, "m8":{"title":"Mateo","map":"mateo"},
		"m9":{"title":"Elias","map":"elias","freckles":.6}, "m10":{"title":"Manu","map":"tomas"}, "m11":{"title":"Dario","map":"dario","glam":true},
		"w_dante":{"title":"Dante","whole":"dante"}, "w_malik":{"title":"Malik","whole":"malik"}, "w_kai":{"title":"Kai","whole":"kai"}, "w_leon":{"title":"Leon","whole":"leon"}, "w_rio":{"title":"Rio","whole":"rio"}, "w_finn":{"title":"Finn","whole":"finn"}, "w_ravi":{"title":"Ravi","whole":"ravi"}, "w_lars":{"title":"Lars","whole":"lars"}, "w_jamal":{"title":"Jamal","whole":"jamal"}, "w_hiro":{"title":"Hiro","whole":"hiro"}, "w_diego":{"title":"Diego","whole":"diego"}, "w_george":{"title":"George","whole":"george"}, "w_noah":{"title":"Noah","whole":"noah"}, "w_samir":{"title":"Samir","whole":"samir"}, "w_tane":{"title":"Tane","whole":"tane"}, "w_milo":{"title":"Milo","whole":"milo"},
		"r_theo":{"title":"Theo","whole":"theo"}, "r_kofi":{"title":"Kofi","whole":"kofi"}, "r_rafael":{"title":"Rafael","whole":"rafael"}, "r_tomas":{"title":"Tomas","whole":"tomas"}, "r_andre":{"title":"Andre","whole":"andre"}, "r_elio":{"title":"Elio","whole":"elio"}, "r_marcus":{"title":"Marcus","whole":"marcus"}, "r_dario":{"title":"Dario","whole":"dario"}, "r_owen":{"title":"Owen","whole":"owen"}}}
## tone, lips, cheeks, palms (display colours).
const SKIN := [
	["e6bea3","c27f6b","da957b","ebc6b0"], ["dcad8e","b87462","cf8670","e5b99f"], ["d2a07c","ad6a56","c4806a","dcab8b"], ["cf9a74","a66350","bd785d","dba785"], ["bc825b","945543","a96649","cf9874"],
	["a56c48","824738","945539","c28b69"], ["8c5739","703b30","7c442d","b27c5e"], ["74442c","5f3229","673723","a06c52"], ["5a3423","4b2a24","50291c","8d5d47"], ["432719","39211c","3b1f17","7c503d"]]
const SKIN_NAMES := ["Porcelain","Rose","Sand","Honey","Olive","Amber","Chestnut","Umber","Espresso","Ebony"]
const EYES := {"brown":["4a2c18","7a4c26"], "dark":["241611","3d2519"], "hazel":["5c4a22","97682c"], "amber":["7a4a14","c08330"], "green":["3d5a36","8a8c46"], "blue":["3f5f78","93abb9"], "grey":["565f66","99a3a8"], "teal":["1f5a58","6fa79c"]}
const EYE_NAMES := {"brown":"Brown","dark":"Dark","hazel":"Hazel","amber":"Amber","green":"Green","blue":"Blue","grey":"Grey","teal":"Teal"}
const TINTS := {"Jet":"17161a","Espresso":"2c1c15","Chestnut":"4b3427","Copper":"84492e","Honey":"9c7a52","Blonde":"cdb083","Platinum":"ddd2bd","Silver":"a0a4aa","Rose":"cf6f8d","Teal":"1f8688","Violet":"6d47a8","Cobalt":"2b50a8"}
## lipstick, eye shadow: [colour, strength]
const MAKEUP := {"":{"title":"None"}, "soft":{"title":"Soft rose","lip":["b9565a",.36],"eye":["8a5a4e",.35],"flush":.32}, "nude":{"title":"Nude","lip":["a3685a",.6],"eye":["6e4c3c",.45],"flush":.24},
	"red":{"title":"Classic red","lip":["a3121f",.88],"eye":["5a3a30",.35],"flush":.26,"gloss":.4}, "berry":{"title":"Berry","lip":["6d1636",.85],"eye":["5b2f4a",.55],"flush":.28}, "smoky":{"title":"Smoky","lip":["9a5a55",.5],"eye":["1f1c20",.72],"flush":.2},
	"plum":{"title":"Plum smoke","lip":["7c3350",.7],"eye":["4a2348",.75],"flush":.26}, "gold":{"title":"Gold","lip":["a4583e",.65],"eye":["b98a3c",.72],"flush":.26,"gloss":.6},
	"peach":{"title":"Peach","lip":["e08a72",.65],"eye":["e0a080",.45],"flush":.4,"gloss":.35}, "bronze":{"title":"Bronze","lip":["8a4a35",.7],"eye":["7a4524",.65],"flush":.3},
	"coral":{"title":"Coral","lip":["db5a45",.75],"eye":["d08a4e",.5],"flush":.36,"gloss":.7}, "neon":{"title":"Night neon","lip":["c2388a",.8],"eye":["2c7fb8",.7],"flush":.3,"gloss":1.0}}
const BEARDS := {"":{"title":"Shaved"}, "stubble":{"title":"Stubble","density":.40}, "circle":{"title":"Circle beard","density":.84,"reach":0.0}, "short":{"title":"Short beard","density":.80}, "full":{"title":"Full beard","density":.94}}
const SHAPES := {"average":"Average", "slim":"Slim", "athletic":"Athletic", "curvy":"Curvy", "plus":"Plus size"}
## What the same figure is called on a man.
const SHAPES_HIS := {"curvy":"Sturdy"}
## Figures: per bone how much deeper and wider, and how far it moves (depth, width).
## Worked into the bind poses of the skin that body, clothes and straps share, so
## everything follows in every clip and nothing costs more to draw.
## arms: degrees the hanging arms are held away from a wider trunk.
const FIGURE := {
	"slim":{"Hips":[.91,.90], "Spine":[.88,.86], "Spine1":[.89,.88], "Spine2":[.92,.91], "UpLeg":[.86,.86,.0,-.003], "Leg":[.88,.88], "Arm":[.83,.83], "ForeArm":[.86,.86], "Neck":[.93,.93]},
	"athletic":{"Hips":[.97,.95], "Spine":[.94,.92], "Spine1":[1.03,1.03], "Spine2":[1.12,1.13], "Shoulder":[1.05,1.05], "UpLeg":[1.08,1.08], "Leg":[1.12,1.12], "Arm":[1.24,1.24], "ForeArm":[1.15,1.15], "Neck":[1.09,1.09], "arms":4.0},
	"curvy":{"Hips":[1.13,1.15], "Spine":[1.03,1.01], "Spine1":[1.02,1.0], "Spine2":[1.11,1.05], "UpLeg":[1.13,1.13,.0,.005], "Leg":[1.06,1.06], "Arm":[1.06,1.06], "arms":3.0},
	"plus":{"Hips":[1.18,1.17,.002,.0], "Spine":[1.30,1.23,.008,.0], "Spine1":[1.24,1.20,.005,.0], "Spine2":[1.18,1.11], "Shoulder":[1.08,1.02], "UpLeg":[1.21,1.21,.0,.009], "Leg":[1.15,1.15], "Arm":[1.23,1.23], "ForeArm":[1.13,1.13], "Neck":[1.07,1.07], "arms":8.0},
	# On whole people the clothes grow along, so it is much less.
	"lean":{"Hips":[.95,.95], "Spine":[.94,.93], "Spine1":[.94,.94], "Spine2":[.955,.955], "UpLeg":[.93,.93,.0,-.002], "Leg":[.945,.945], "Arm":[.92,.92], "ForeArm":[.94,.94], "Neck":[.97,.97]},
	"strong":{"Hips":[.99,.98], "Spine":[.98,.97], "Spine1":[1.02,1.025], "Spine2":[1.05,1.055], "Shoulder":[1.03,1.03], "UpLeg":[1.04,1.04], "Leg":[1.05,1.05], "Arm":[1.10,1.10], "ForeArm":[1.06,1.06], "Neck":[1.04,1.04], "arms":2.0},
	"soft":{"Hips":[1.055,1.06], "Spine":[1.09,1.075], "Spine1":[1.07,1.055], "Spine2":[1.04,1.03], "UpLeg":[1.06,1.06,.0,.003], "Leg":[1.045,1.045], "Arm":[1.06,1.06], "ForeArm":[1.04,1.04], "Neck":[1.02,1.02], "arms":3.0}}
const TUNES := ["Nose width","Nose length","Lips","Jaw","Eyes","Brows"]
const KEYS := ["face","skin","eyes","hair","tint","makeup","beard","shape","height","tune","marks","ink","nails"]
## What lies on the skin, see tools/people_skin.py. patches: how far vitiligo reaches.
const MARKS := {"":{"title":"Plain"}, "freckles":{"title":"Freckles","freckles":.75,"spots":.6}, "sunny":{"title":"Many freckles","freckles":1.0,"spots":1.0}, "mole":{"title":"Beauty spots","moles":1.0},
	"vitiligo":{"title":"Vitiligo","patches":.645}, "vitiligo_wide":{"title":"Vitiligo, wide","patches":.56}}
## file and channel of the tattoo; view: where the creator looks from.
const INK := {"":{"title":"None"}, "vines":{"title":"Vines","map":"a","channel":[1,0,0]}, "bands":{"title":"Bands","map":"a","channel":[0,1,0]}, "moons":{"title":"Moons","map":"a","channel":[0,0,1]},
	"waves":{"title":"Hills","map":"b","channel":[1,0,0]}, "fern":{"title":"Fern","map":"b","channel":[0,1,0]}, "sun":{"title":"Sun","map":"b","channel":[0,0,1]}}
const NAILS := {"":"", "Rose":"d98a94", "Red":"b01226", "Berry":"6d1636", "Nude":"c99a86", "Coral":"ee6a50", "Gold":"c79a48", "Mint":"8fd0b6", "Sky":"6fa3d8", "Violet":"7a55b8", "White":"f1eee8", "Black":"1b1a1f"}
## Hair is a mesh of its own on the head bone; scalp: how much of it is painted
## on the head below. low: parts hang on neck and chest. for: whose list it is in.
const HAIR := {
	"":{"title":"Shaved","scalp":.32,"for":["female","male"]}, "buzz":{"title":"Buzz cut","scalp":.94,"for":["female","male"]},
	"crop":{"title":"Textured crop","wig":true,"edge":0.16,"scalp":.92,"for":["female","male"]}, "fade":{"title":"High fade","scalp":.80,"for":["female","male"]}, "swept":{"title":"Soft curtains","wig":true,"scalp":.92,"for":["female","male"]},
	"bob":{"title":"Bob","wig":true,"scalp":.95,"for":["female","male"]}, "taper":{"title":"Tapered cut","wig":true,"edge":0.06,"scalp":.94,"for":["female","male"]}, "pixie":{"title":"Short layers","wig":true,"scalp":.95,"for":["female","male"]}, "ponytail":{"title":"High ponytail","wig":true,"edge":0.05,"scalp":.95,"for":["female","male"]}, "waves":{"title":"Long waves","wig":true,"edge":.12,"scalp":.95,"low":true,"for":["female","male"]}, "long":{"title":"Long with fringe","wig":true,"scalp":.95,"low":true,"for":["female","male"]},
	"coils":{"title":"Short coils","wig":true,"scalp":.97,"for":["female","male"]}, "curls":{"title":"Round afro","wig":true,"scalp":.97,"for":["female","male"]}, "bun":{"title":"Bun","wig":true,"edge":0.14,"scalp":.95,"for":["female","male"]}, "braids":{"title":"Box braids","wig":true,"edge":0.22,"scalp":.95,"low":true,"for":["female","male"]}, "glam":{"title":"Volume waves","wig":true,"edge":.05,"scalp":.95,"low":true,"for":["female"]}, "locs":{"title":"Short locs","wig":true,"edge":0.16,"scalp":.95,"for":["female","male"]}}
const TINT_OF := {"f1":"Espresso","f2":"Jet","f3":"Jet","f4":"Espresso","f5":"Copper","f6":"Jet","f7":"Jet","f8":"Silver","f9":"Jet"}
## Height of the Studio characters in model units: people are scaled like them.
const TALL := {"female":.97869873, "male":.92938232}
## Hair below this height goes inside a closed collar or a hood.
const COLLAR := {"female":.808, "male":.758}
## Under these the hair stays inside; over every other closed top it falls outside.
const THICK := ["hoodie","varsity_jacket","puffer_jacket","parka","ski_suit","quilted_vest","windbreaker"]
const STEP := .0085 # of the height, for one step of "height"

const Shape := preload("res://actor/shape.gd")
const Whole := preload("res://actor/whole.gd")
static var _data := {}
static var _covers := {}
static var _hair := {}
static var _skins := {}
static var _meshes := {}
static var _materials := {}

## Face, hair and clothes in one piece: nothing else is worn or changed on them.
static func is_whole(person: Dictionary, model: String) -> bool:
	return FACES.get(model,{}).get(person.get("face",""),{}).has("whole")

static func is_custom(person: Variant) -> bool:
	return person is Dictionary and not person.is_empty()

## Any value from a save or another player; the result is always safe to use.
static func sanitize(value: Variant, model: String) -> Dictionary:
	if not value is Dictionary or value.is_empty() or not DEFAULT.has(model) or not value.get("face") is String or not FACES[model].has(value.face):
		return {}
	if FACES[model][value.face].has("whole"):
		return preload("res://actor/looks.gd").clean(value,model)
	var result: Dictionary = DEFAULT[model].duplicate(true)
	result.face = value.face
	for pair: Array in [["eyes",EYES],["tint",TINTS],["makeup",MAKEUP],["beard",BEARDS],["shape",SHAPES],["hair",HAIR],["marks",MARKS],["ink",INK],["nails",NAILS]]:
		if value.get(pair[0]) is String and pair[1].has(value[pair[0]]):
			result[pair[0]] = value[pair[0]]
	if model == "female":
		result.beard = ""
	result.skin = _whole(value.get("skin"),0,SKIN.size()-1,result.skin)
	result.height = _whole(value.get("height"),-3,3,0)
	if value.get("tune") is Array and value.tune.size() == TUNES.size():
		for i in TUNES.size():
			result.tune[i] = _whole(value.tune[i],-5,5,0)
	return result

static func _whole(value: Variant, low: int, high: int, otherwise: int) -> int:
	return clampi(int(value),low,high) if typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(value) else otherwise

## Letters, digits, spaces and simple marks, at most 16; "" when nothing is left.
static func clean_name(value: Variant) -> String:
	if not value is String:
		return ""
	var result := ""
	for letter in String(value).strip_edges().left(64):
		if letter.to_lower() != letter.to_upper() or letter.is_valid_int() or letter in " '-.":
			result += letter
	while result.contains("  "):
		result = result.replace("  "," ")
	return result.strip_edges().left(16).strip_edges()

## Hand-picked people: face, skin, hair and clothes that belong together. A new
## player and the Random button get one of these, with small differences of their own.
const STARTS := {
	"female":[
		{"face":"f1","skin":3,"eyes":"hazel","hair":"waves","tint":"Chestnut","makeup":"soft","wears":["ribbed_top","black_jeans","high_tops"]},
		{"face":"f9","skin":8,"eyes":"dark","hair":"coils","tint":"Jet","makeup":"nude","wears":["flannel_shirt","black_jeans","white_sneakers"]},
		{"face":"f3","skin":2,"eyes":"dark","hair":"bob","tint":"Jet","makeup":"soft","wears":["ribbed_top","denim_skirt","high_tops"]},
		{"face":"f5","skin":1,"eyes":"green","hair":"ponytail","tint":"Honey","makeup":"soft","wears":["big_tee","black_jeans","white_sneakers"]},
		{"face":"f7","skin":5,"eyes":"brown","hair":"braids","tint":"Jet","makeup":"gold","wears":["ribbed_top","joggers","white_sneakers"]},
		{"face":"f4","skin":4,"eyes":"brown","hair":"long","tint":"Espresso","makeup":"nude","wears":["flannel_shirt","denim_skirt","high_tops"]},
		{"face":"f6","skin":6,"eyes":"dark","hair":"ponytail","tint":"Jet","makeup":"soft","wears":["ribbed_top","black_jeans","white_sneakers"]},
		{"face":"f2","skin":7,"eyes":"brown","hair":"curls","tint":"Jet","makeup":"gold","wears":["big_tee","denim_skirt","high_tops"]}],
	"male":[
		{"face":"m8","skin":3,"eyes":"brown","hair":"taper","tint":"Espresso","beard":"stubble","wears":["flannel_shirt","indigo_jeans","high_tops"]},
		{"face":"m3","skin":7,"eyes":"dark","hair":"locs","tint":"Jet","beard":"circle","wears":["big_tee","indigo_jeans","court_sneakers"]},
		{"face":"m4","skin":2,"eyes":"dark","hair":"taper","tint":"Jet","beard":"","wears":["big_tee","chino_shorts","court_sneakers"]},
		{"face":"m9","skin":1,"eyes":"green","hair":"crop","tint":"Copper","beard":"","wears":["flannel_shirt","indigo_jeans","court_sneakers"]},
		{"face":"m7","skin":5,"eyes":"brown","hair":"taper","tint":"Jet","beard":"short","wears":["ribbed_top","indigo_jeans","high_tops"]},
		{"face":"m10","skin":5,"eyes":"brown","hair":"buzz","tint":"Jet","beard":"stubble","wears":["big_tee","joggers","court_sneakers"]},
		{"face":"m1","skin":4,"eyes":"hazel","hair":"crop","tint":"Espresso","beard":"short","wears":["flannel_shirt","chino_shorts","high_tops"]},
		{"face":"m3","skin":8,"eyes":"dark","hair":"coils","tint":"Jet","beard":"stubble","wears":["ribbed_top","joggers","high_tops"]}]}

static func random(model: String, not_face := "") -> Dictionary:
	var result: Dictionary = DEFAULT[model].duplicate(true)
	var start: Dictionary = STARTS[model].filter(func(row): return row.face != not_face).pick_random()
	for key: String in start:
		if key != "wears":
			result[key] = start[key]
	result.shape = SHAPES.keys().pick_random()
	result.height = randi_range(-1,1)
	if randf() < .15:
		result.marks = ["freckles","mole"].pick_random()
	for i in TUNES.size():
		result.tune[i] = randi_range(-1,1)
	return result

## The first clothes of somebody with this face.
static func first_clothes(model: String, person: Dictionary) -> Dictionary:
	var rows: Array = STARTS[model].filter(func(row): return row.face == person.get("face","") and row.hair == person.get("hair",""))
	if rows.is_empty():
		rows = STARTS[model].filter(func(row): return row.face == person.get("face",""))
	var wears: Array = (rows if rows else STARTS[model])[0].wears
	return {"top":wears[0],"bottom":wears[1],"shoes":wears[2]}

static func data() -> Dictionary:
	if _data.is_empty():
		_data = (load("res://assets/people/people.res") as Resource).get_meta("people")
	return _data

## Which body triangles each garment hides (tools/people_covers.py).
static func covers(model: String, garment: String) -> PackedByteArray:
	if _covers.is_empty() and ResourceLoader.exists("res://assets/people/covers.res"):
		_covers = (load("res://assets/people/covers.res") as Resource).get_meta("covers")
	return _covers.get(model+"_"+garment,PackedByteArray())

static func body_mesh(model: String, worn: Array) -> ArrayMesh:
	var key := model+"+"+"+".join(worn)
	if _meshes.has(key):
		return _meshes[key]
	var body: Dictionary = data().bodies[model]
	var index: PackedInt32Array = body.f
	var masks: Array[PackedByteArray] = []
	for id: String in worn:
		var mask := covers(model,id)
		if not mask.is_empty():
			masks.append(mask)
	if not masks.is_empty():
		var kept := PackedInt32Array()
		for t in index.size()/3:
			var hidden := false
			for mask in masks:
				if mask[t>>3] & (1<<(t&7)):
					hidden = true
					break
			if not hidden:
				kept.append_array([index[t*3],index[t*3+1],index[t*3+2]])
		index = kept if not kept.is_empty() else PackedInt32Array([0,0,0])
	var arrays := _arrays(body.v,body.n,body.t,body.uv,body.j,body.w,index)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_meshes[key] = mesh
	return mesh

static func _arrays(v: PackedVector3Array, n: PackedVector3Array, t: PackedFloat32Array, uv: PackedVector2Array, j: PackedInt32Array, w: PackedFloat32Array, index: PackedInt32Array) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	if not t.is_empty():
		arrays[Mesh.ARRAY_TANGENT] = t
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_BONES] = j
	arrays[Mesh.ARRAY_WEIGHTS] = w
	arrays[Mesh.ARRAY_INDEX] = index
	return arrays

## Face and eyes as one mesh; blend shape 0 closes the eyes, 1 smiles. The six
## sliders are worked into the points, so they cost nothing afterwards.
static func head_mesh(model: String, face: String, tune: Array) -> ArrayMesh:
	var key := "%s:%s:%s"%[model,face,tune]
	if _meshes.has(key):
		return _meshes[key]
	var all := data()
	var own: Dictionary = all.faces[face]
	var body: Dictionary = all.bodies[model]
	var points: PackedVector3Array = own.v.duplicate()
	var count := points.size()
	var shapes: PackedVector3Array = own.shapes
	for i in TUNES.size():
		var amount: float = tune[i]/5.0
		if amount != 0.0:
			for p in count:
				points[p] += shapes[(i+2)*count+p]*amount
	if model == "male": # the painted men have ears that stand far out
		var widest := 0.0
		for p in count:
			if points[p].y > float(own.ball[1])-.03:
				widest = maxf(widest,absf(points[p].z))
		for p in count:
			var over := absf(points[p].z)-widest*.80
			if over > 0.0 and points[p].y > float(own.ball[1])-.06:
				points[p].z -= signf(points[p].z)*over*.42
	var eye_v: PackedVector3Array = own.eye_v.duplicate()
	for p in eye_v.size():
		eye_v[p] += own.eye_grow[p]*(tune[4]/5.0)
	var normals := PackedVector3Array()
	normals.resize(count)
	var index: PackedInt32Array = all.f_welded
	for t in range(0,index.size(),3):
		var a := points[index[t]]
		var n := (points[index[t+1]]-a).cross(points[index[t+2]]-a)
		normals[index[t]] += n
		normals[index[t+1]] += n
		normals[index[t+2]] += n
	for p in count:
		normals[p] = normals[p].normalized()
	for i in all.neck.size():
		normals[all.neck[i]] = body.neck_n[i] # as on the body, so the seam does not show
	var at: PackedInt32Array = all.at
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var blink := PackedVector3Array()
	var smile := PackedVector3Array()
	for a: PackedVector3Array in [v,n,blink,smile]:
		a.resize(at.size())
	for i in at.size():
		var p := at[i]
		v[i] = points[p]
		n[i] = normals[p]
		blink[i] = shapes[p]
		smile[i] = shapes[count+p]
	var tangents := _tangents(v,n,all.uv,all.f)
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("blink")
	mesh.add_blend_shape("smile")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_arrays(v,n,tangents,all.uv,body.head_j,body.head_w,all.f),[_shape(blink,true),_shape(smile,true)])
	# Eyes: on the head bone alone.
	var en := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var half := eye_v.size()/2
	var head_bone: int = body.head_j[0]
	for i in body.head_w.size(): # the bone the crown hangs on
		if body.head_w[i] > .999:
			head_bone = body.head_j[i]
			break
	for i in eye_v.size():
		var o := 0 if i < half else 4
		en.append((eye_v[i]-Vector3(own.ball[o],own.ball[o+1],own.ball[o+2])).normalized())
		uv2.append(Vector2(all.eye_dark[i],.0050/float(own.ball[o+3])))
		bones.append_array([head_bone,0,0,0])
		weights.append_array([1.0,0.0,0.0,0.0])
	var none := PackedVector3Array()
	none.resize(eye_v.size())
	var arrays := _arrays(eye_v,en,PackedFloat32Array(),own.eye_uv,bones,weights,all.eye_f)
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[_shape(none,false),_shape(none,false)])
	_add_lashes(mesh,own,points,shapes,index,head_bone,1.0 if model == "female" else .55)
	if _meshes.size() > 60:
		_meshes.clear()
	_meshes[key] = mesh
	return mesh

## Lashes along the edge of both upper lids: the open edge of the head round each
## eye, as far as it moves down in a blink. They fan out and get longer outwards.
static func _add_lashes(mesh: ArrayMesh, own: Dictionary, points: PackedVector3Array, shapes: PackedVector3Array, index: PackedInt32Array, bone: int, size: float) -> void:
	var edges := {}
	for t in range(0,index.size(),3):
		for k in 3:
			var a := index[t+k]
			var b := index[t+(k+1)%3]
			var turned := Vector2i(b,a)
			if edges.has(turned):
				edges.erase(turned)
			else:
				edges[Vector2i(a,b)] = true
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var blink := PackedVector3Array()
	var smile := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var faces := PackedInt32Array()
	var count := points.size()
	for o in [0,4]:
		var ball := Vector3(own.ball[o],own.ball[o+1],own.ball[o+2])
		var radius: float = own.ball[o+3]
		var out := signf(ball.z)
		for edge: Vector2i in edges:
			if points[edge.x].distance_to(ball) > radius*1.6 or points[edge.y].distance_to(ball) > radius*1.6 or shapes[edge.x].y+shapes[edge.y].y > -.0012:
				continue
			var first := v.size()
			for p: int in [edge.x,edge.y]:
				var from := (points[p]-ball)/radius
				var along := clampf(from.z*out*.62+.5,0.0,1.0) # 0 beside the nose, 1 at the temple
				var long := .0050*size*(.35+.65*smoothstep(.0,.75,along))
				var open := Vector3(.80,.58,(along-.35)*.75*out).normalized()
				var shut := Vector3(.86,-.42,(along-.35)*.75*out).normalized()
				var root := points[p]+Vector3(.0004,0,0)
				for tip in 2:
					v.append(root+open*long*tip)
					n.append(Vector3(1,.3,0).normalized())
					uv.append(Vector2(along,tip))
					blink.append(shapes[p]+(shut-open)*long*tip)
					smile.append(shapes[count+p])
					bones.append_array([bone,0,0,0])
					weights.append_array([1.0,0.0,0.0,0.0])
			faces.append_array([first,first+2,first+3,first,first+3,first+1])
	if faces.is_empty():
		return
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_arrays(v,n,PackedFloat32Array(),uv,bones,weights,faces),[_shape(blink,false),_shape(smile,false)])

static func _shape(offsets: PackedVector3Array, with_tangents: bool) -> Array:
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = offsets
	var flat := PackedVector3Array()
	flat.resize(offsets.size())
	shape[Mesh.ARRAY_NORMAL] = flat
	if with_tangents:
		var zero := PackedFloat32Array()
		zero.resize(offsets.size()*4)
		shape[Mesh.ARRAY_TANGENT] = zero
	return shape

## The same tangents the relief was painted against (tools/people_paint.py).
static func _tangents(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, index: PackedInt32Array) -> PackedFloat32Array:
	var t := PackedVector3Array()
	t.resize(v.size())
	var b := PackedVector3Array()
	b.resize(v.size())
	for i in range(0,index.size(),3):
		var x := index[i]
		var y := index[i+1]
		var z := index[i+2]
		var e1 := v[y]-v[x]
		var e2 := v[z]-v[x]
		var d1 := uv[y]-uv[x]
		var d2 := uv[z]-uv[x]
		var det := d1.x*d2.y-d2.x*d1.y
		if absf(det) < 1e-12:
			continue
		var along := ((e1*d2.y-e2*d1.y)/det).normalized()
		var up := -((e2*d1.x-e1*d2.x)/det).normalized() # texture up, not down
		for k in [x,y,z]:
			t[k] += along
			b[k] += up
	var result := PackedFloat32Array()
	result.resize(v.size()*4)
	for i in v.size():
		var flat := (t[i]-n[i]*n[i].dot(t[i])).normalized()
		result[i*4] = flat.x
		result[i*4+1] = flat.y
		result[i*4+2] = flat.z
		result[i*4+3] = -1.0 if n[i].cross(flat).dot(b[i]) < 0.0 else 1.0
	return result

static func rgb(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r,c.g,c.b)

static func _made(key: String, shader: Shader) -> Array:
	if _materials.has(key):
		return [_materials[key],false]
	if _materials.size() > 80:
		_materials.clear()
	var material := ShaderMaterial.new()
	material.shader = shader
	_materials[key] = material
	return [material,true]

static func body_material(model: String, person: Dictionary, lined := false, shorts := false) -> ShaderMaterial:
	var skin: int = person.skin
	var made := _made("body:%s:%d:%s:%s:%s:%s:%s"%[model,skin,lined,shorts,person.get("marks",""),person.get("ink",""),person.get("nails","")],preload("res://actor/person_body.gdshader"))
	var material: ShaderMaterial = made[0]
	if made[1]:
		material.set_shader_parameter("detail",load("res://assets/people/body_%s.png"%model))
		material.set_shader_parameter("relief",load("res://assets/people/body_%s_n.png"%model))
		material.set_shader_parameter("regions",load("res://assets/people/body_regions.png"))
		material.set_shader_parameter("tone",rgb(SKIN[skin][0]))
		material.set_shader_parameter("palm",rgb(SKIN[skin][3]))
		var marks: Dictionary = MARKS[person.get("marks","")]
		if marks.size() > 1 or person.get("nails","") != "":
			material.set_shader_parameter("marks",load("res://assets/people/body_marks.png"))
			material.set_shader_parameter("patches",marks.get("patches",0.0))
			material.set_shader_parameter("spots",marks.get("spots",0.0))
		if person.get("nails","") != "":
			material.set_shader_parameter("nails",_paint([NAILS[person.get("nails","")],1.0]))
		if person.get("ink","") != "":
			material.set_shader_parameter("ink",load("res://assets/people/ink_%s.png"%INK[person.get("ink","")].map))
			var channel: Array = INK[person.get("ink","")].channel
			material.set_shader_parameter("ink_part",Vector3(channel[0],channel[1],channel[2]))
		if lined:
			material.set_shader_parameter("layer",rgb("2c2d33"))
		if shorts:
			material.set_shader_parameter("shorts_only",1.0)
	return material

static func face_material(model: String, person: Dictionary) -> ShaderMaterial:
	var made := _made("face:%s"%str([person.face,person.skin,person.hair == "",HAIR[person.hair].scalp,HAIR[person.hair].get("edge",0.0),person.tint,person.makeup,person.beard,person.get("marks","")]),preload("res://actor/person_face.gdshader"))
	var material: ShaderMaterial = made[0]
	if not made[1]:
		return material
	var face: Dictionary = FACES[model][person.face]
	var skin: Array = SKIN[person.skin]
	material.set_shader_parameter("detail",load("res://assets/people/face_%s.png"%face.map))
	material.set_shader_parameter("relief",load("res://assets/people/face_%s_n.png"%face.map))
	material.set_shader_parameter("regions",load("res://assets/people/head_regions.png"))
	material.set_shader_parameter("lines",load("res://assets/people/head_lines.png"))
	material.set_shader_parameter("tone",rgb(skin[0]))
	material.set_shader_parameter("lip",rgb(skin[1]).lerp(rgb(skin[0]),(.12 if BEARDS[person.beard].get("density",0.0) > .5 else .42) if model == "male" else .0)*(.86 if BEARDS[person.beard].get("density",0.0) > .5 else 1.0))
	material.set_shader_parameter("blush",rgb(skin[2]))
	var marks: Dictionary = MARKS[person.get("marks","")]
	material.set_shader_parameter("freckles",maxf(face.get("freckles",0.0),marks.get("freckles",0.0)))
	if marks.has("patches") or marks.has("moles"):
		material.set_shader_parameter("marks",load("res://assets/people/head_marks.png"))
		material.set_shader_parameter("patches",marks.get("patches",0.0))
		material.set_shader_parameter("moles",marks.get("moles",0.0))
	material.set_shader_parameter("age",face.get("age",0.0))
	material.set_shader_parameter("brow_weight",face.get("brows",.74 if model == "female" else .9))
	var hair := rgb(TINTS[person.tint])
	# Brows are darker than the hair and never quite as bold in colour.
	var grey := Vector3.ONE*hair.dot(Vector3(.3,.59,.11))
	var brow := (hair*.6+grey*.4)*(.72 if grey.x > .3 else .85)
	material.set_shader_parameter("brow",brow)
	var paint: Dictionary = MAKEUP[person.makeup]
	if paint.has("lip"):
		material.set_shader_parameter("lipstick",_paint(paint.lip))
		material.set_shader_parameter("shadow",_paint(paint.eye))
		material.set_shader_parameter("gloss",paint.get("gloss",0.0))
	material.set_shader_parameter("flush",paint.get("flush",.16))
	var beard: Dictionary = BEARDS[person.beard]
	if beard.has("density"):
		var own := hair*.8+Vector3(.03,.02,.015)
		material.set_shader_parameter("beard",Vector4(own.x,own.y,own.z,beard.density))
		material.set_shader_parameter("beard_reach",beard.get("reach",1.0))
	var below := hair*.75
	material.set_shader_parameter("edge",HAIR[person.hair].get("edge",0.0))
	material.set_shader_parameter("stubble",Vector4(below.x,below.y,below.z,HAIR[person.hair].scalp))
	return material

static func _paint(pair: Array) -> Vector4:
	var c := rgb(pair[0])
	return Vector4(c.x,c.y,c.z,pair[1])

static func _lash_material() -> ShaderMaterial:
	if not _materials.has("lash"):
		var made := ShaderMaterial.new()
		made.shader = preload("res://actor/person_lash.gdshader")
		_materials["lash"] = made
	return _materials["lash"]

static func eye_material(eyes: String) -> ShaderMaterial:
	var made := _made("eye:"+eyes,preload("res://actor/person_eye.gdshader"))
	if made[1]:
		made[0].set_shader_parameter("iris",rgb(EYES[eyes][0]))
		made[0].set_shader_parameter("inner",rgb(EYES[eyes][1]))
	return made[0]

## Builds or changes the parts of a person on an instance of people/<model>.glb.
static func hair_material(tint: String, loose: float, style := "") -> ShaderMaterial:
	var wig: bool = style != "" and HAIR[style].has("wig")
	var made := _made("hair:%s:%s:%s"%[tint,loose,style if wig else ""],preload("res://actor/person_wig.gdshader") if wig else preload("res://actor/person_hair.gdshader"))
	if made[1]:
		made[0].set_shader_parameter("strands",load("res://assets/people/wig_%s.png"%style if wig else "res://assets/people/hair_strands.png"))
		made[0].set_shader_parameter("tint",rgb(TINTS[tint]))
		made[0].set_shader_parameter("loose",loose)
	return made[0]

## Hair on head, neck and chest bone. inside: worn inside a collar, so what
## hangs below it is left out. Not drawn at all for shaved heads and buzz cuts.
static func hair_mesh(model: String, style: String, skin: Skin, inside: bool) -> ArrayMesh:
	if _hair.is_empty():
		_hair = (load("res://assets/people/hair.res") as Resource).get_meta("hair")
	if not _hair.has(style):
		return null
	var key := "hair:%s:%s:%s"%[model,style,inside]
	if _meshes.has(key):
		return _meshes[key]
	var own: Dictionary = _hair[style]
	var fit: Dictionary = own[model]
	var at := [0,0,0]
	for i in skin.get_bind_count():
		for k in 3:
			if String(skin.get_bind_name(i)).ends_with(["_Head","_Neck","_Spine2"][k]) or String(skin.get_bind_name(i)).ends_with([":Head",":Neck",":Spine2"][k]):
				at[k] = i
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in fit.v.size():
		bones.append_array([at[0],at[1],at[2],0])
		weights.append_array([fit.w[i*3],fit.w[i*3+1],fit.w[i*3+2],0.0])
	var index: PackedInt32Array = own.f
	if inside:
		var kept := PackedInt32Array()
		var collar: float = COLLAR[model]
		for t in range(0,index.size(),3):
			if minf(fit.v[index[t]].y,minf(fit.v[index[t+1]].y,fit.v[index[t+2]].y)) > collar:
				kept.append_array([index[t],index[t+1],index[t+2]])
		index = kept
	var arrays := _arrays(fit.v,fit.n,_down(fit.v,fit.n) if HAIR[style].has("wig") else _along(fit.v,fit.n,own.uv,index),own.uv,bones,weights,index)
	arrays[Mesh.ARRAY_TEX_UV2] = own.uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_meshes[key] = mesh
	return mesh

## The same for generated hair, whose picture lies in patches: down and away from the crown.
static func _down(v: PackedVector3Array, n: PackedVector3Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i in v.size():
		var way := Vector3(v[i].x*.6,-.05,v[i].z*.6)
		var flat := (way-n[i]*n[i].dot(way)).normalized()
		result.append_array([flat.x,flat.y,flat.z,1.0])
	return result

## Tangents run from root to tip: the shine and the relief of hair follow them.
static func _along(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, index: PackedInt32Array) -> PackedFloat32Array:
	var t := PackedVector3Array()
	t.resize(v.size())
	for i in range(0,index.size(),3):
		var d1 := uv[index[i+1]]-uv[index[i]]
		var d2 := uv[index[i+2]]-uv[index[i]]
		var det := d1.x*d2.y-d2.x*d1.y
		if absf(det) < 1e-12:
			continue
		var way := (((v[index[i+2]]-v[index[i]])*d1.x-(v[index[i+1]]-v[index[i]])*d2.x)/det).normalized()
		for k in 3:
			t[index[i+k]] += way
	var result := PackedFloat32Array()
	for i in v.size():
		var flat := (t[i]-n[i]*n[i].dot(t[i])).normalized()
		result.append_array([flat.x,flat.y,flat.z,1.0])
	return result

## What a figure does to the points of one bone, in the space of the meshes.
static func figure(shape: String, rig: Skeleton3D, bone: int) -> Transform3D:
	var part := part_of(rig,bone)
	var side := 1.0 if part[1] == "Right" else -1.0
	if not FIGURE.has(shape) or not FIGURE[shape].has(part[0]):
		return Transform3D.IDENTITY
	var row: Array = FIGURE[shape][part[0]]
	var from := Shape.rest(rig,bone).origin
	var centre := Vector3(-.012,from.y,0.0) # the trunk grows round its own middle
	var grow := Vector3(row[0],1.0,row[1])
	if part[0] in ["UpLeg","Leg","Arm","ForeArm"]:
		for child in rig.get_bone_children(bone):
			centre = (from+Shape.rest(rig,child).origin)/2.0
			break
		if part[0] in ["Arm","ForeArm"]:
			grow = Vector3(row[0],row[1],1.0)
	var move := Vector3(row[2],0.0,row[3]*side) if row.size() > 2 else Vector3.ZERO
	return Transform3D(Basis.from_scale(grow),centre-centre*grow+move)

## ["UpLeg","Left"] for mixamorig_LeftUpLeg.
static func part_of(rig: Skeleton3D, bone: int) -> Array:
	var name := String(rig.get_bone_name(bone)).replace(":","_").get_slice("_",1)
	return [name.trim_prefix("Right").trim_prefix("Left"),"Right" if name.begins_with("Right") else ("Left" if name.begins_with("Left") else "")]

static func figure_skin(model: String, shape: String, original: Skin, rig: Skeleton3D) -> Skin:
	var key := "skin:%s:%s"%[model,shape]
	if not _skins.has(key):
		var made := original.duplicate(true) as Skin
		for i in made.get_bind_count():
			var bone := made.get_bind_bone(i)
			if bone < 0:
				bone = rig.find_bone(made.get_bind_name(i))
			if bone >= 0:
				made.set_bind_pose(i,original.get_bind_pose(i)*figure(shape,rig,bone))
		_skins[key] = made
	return _skins[key]

static func apply(root: Node3D, model: String, person: Dictionary, worn: Array) -> void:
	var body: MeshInstance3D
	var head: MeshInstance3D
	for item: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if item.get_meta("part","") == "head":
			head = item
		elif item.get_meta("part","") == "body" or (item.skin and not item.has_meta("garment") and not item.has_meta("strap") and not item.has_meta("part")):
			body = item
	if not body.has_meta("part"):
		body.set_meta("part","body")
		head = MeshInstance3D.new()
		head.name = "Head"
		head.set_meta("part","head")
		body.get_parent().add_child(head)
		head.transform = body.transform
		head.skin = body.skin
		head.skeleton = body.skeleton
	var rig := body.get_node(body.skeleton) as Skeleton3D
	if not body.has_meta("plain"):
		body.set_meta("plain",body.skin)
	root.scale = Vector3.ONE*(1.0+person.height*STEP)
	Whole.take_off(root)
	if is_whole(person,model):
		Whole.wear(root,rig,body,FACES[model][person.face].whole,person)
		return
	preload("res://actor/build.gd").fit(rig,model)
	body.skin = figure_skin(model,person.shape,body.get_meta("plain"),rig)
	head.skin = body.skin
	rig.set_meta("shape",person.shape)
	root.scale = Vector3.ONE*(1.0+person.height*STEP)
	body.mesh = body_mesh(model,worn)
	body.material_override = body_material(model,person,worn.any(func(id): return preload("res://actor/garments.gd").ITEMS[id].has("lined")),
		worn.any(func(id): return preload("res://actor/garments.gd").ITEMS[id].has("skin")))
	head.mesh = head_mesh(model,person.face,person.tune)
	head.set_surface_override_material(0,face_material(model,person))
	head.set_surface_override_material(1,eye_material(person.eyes))
	if head.mesh.get_surface_count() > 2:
		head.set_surface_override_material(2,_lash_material())
	var old: MeshInstance3D
	for item: MeshInstance3D in root.find_children("Hair","MeshInstance3D",true,false):
		old = item
	var inside := worn.any(func(id): return preload("res://actor/garments.gd").ITEMS[id].has("closed") and (id in THICK or not HAIR[person.hair].has("wig")))
	var mesh := hair_mesh(model,person.hair,body.skin,inside and HAIR[person.hair].has("low"))
	if not mesh:
		if old:
			old.get_parent().remove_child(old)
			old.free()
		return
	if not old:
		old = MeshInstance3D.new()
		old.name = "Hair"
		old.set_meta("part","hair")
		body.get_parent().add_child(old)
		old.transform = body.transform
		old.skeleton = body.skeleton
	old.set_meta("style",person.hair)
	old.skin = body.skin
	old.mesh = mesh
	if HAIR[person.hair].has("wig"):
		old.set_meta("wig",true)
	else:
		old.remove_meta("wig")
	old.material_override = hair_material(person.tint,1.0 if HAIR[person.hair].has("low") else .35,person.hair)
