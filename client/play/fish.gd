extends RefCounted
## Everything that can be pulled out of the water: 34 fish that live only in this game and
## 8 finds. size: centimetres from small to large; rare: 0 common to 3 legendary; when:
## parts of the day ("" always); where: "river" Downtown, "sea" at the coast, "ice" under
## snow, "" anywhere; look: numbers for the body (play/props.gd fish()).
const RARE := ["Common","Uncommon","Rare","Legendary"]
const WORTH := [10,20,45,100]
const CHANCE := [100.0,42.0,12.0,2.6]
const TINT := [Color("c9cfdd"),Color("8fe08a"),Color("7fb0ff"),Color("ffcf66")]

const ITEMS := {
	"quay_dace":{"title":"Quay Dace","size":[9,17],"rare":0,"when":"","where":"river","line":"Lives under the pier and knows every ferry by its sound.","look":{"back":"6d8b96","belly":"e9eee6","tall":.26,"wide":.13}},
	"copper_bream":{"title":"Copper Bream","size":[18,36],"rare":0,"when":"day","where":"river","line":"Shines like a new coin and is about as hard to keep.","look":{"back":"b8733c","belly":"f2d3a4","tall":.44,"wide":.13,"fin":"8c4a24"}},
	"lamp_perch":{"title":"Lamp Perch","size":[14,28],"rare":0,"when":"evening","where":"river","line":"Gathers wherever a street lamp reaches the water.","look":{"back":"6a7a2e","belly":"f0e6a0","mark":"34421c","pattern":"stripes","tall":.33,"wide":.15,"fin":"e07a3a","sail":.34}},
	"bridge_roach":{"title":"Bridge Roach","size":[11,24],"rare":0,"when":"","where":"river","line":"Never far from a bridge. Nobody has asked why.","look":{"back":"54697f","belly":"eef2f4","tall":.34,"wide":.13,"fin":"d8574a"}},
	"night_barbel":{"title":"Night Barbel","size":[28,58],"rare":1,"when":"night","where":"river","line":"Slow, heavy, and out much later than it should be.","look":{"back":"3d3a4c","belly":"c9b48e","tall":.24,"wide":.20,"fin":"5c4a5a"}},
	"neon_minnow":{"title":"Neon Minnow","size":[4,8],"rare":1,"when":"night","where":"river","line":"Took its colours from the sign of After Dark.","look":{"back":"2b3f8f","belly":"ff8ad0","mark":"65efef","pattern":"line","tall":.25,"wide":.13,"fin":"ff5aa8"}},
	"ferry_pike":{"title":"Ferry Pike","size":[45,98],"rare":2,"when":"morning","where":"river","line":"Follows the first ferry and eats whatever that wakes.","look":{"back":"4c6137","belly":"e3e2b8","mark":"dfe4a0","pattern":"spots","tall":.20,"wide":.14,"fin":"8a5a34"}},
	"old_mayor":{"title":"The Old Mayor","size":[88,140],"rare":3,"when":"evening","where":"river","line":"A catfish older than the city hall. Let it go with respect.","look":{"back":"30343c","belly":"a59a84","tall":.23,"wide":.24,"fin":"464a52","tail":.42,"fork":.2}},
	"pavement_goby":{"title":"Pavement Goby","size":[5,11],"rare":0,"when":"","where":"river","line":"Grey on grey. It is proud of that.","look":{"back":"8c8a86","belly":"d9d4ca","mark":"5e5b58","pattern":"spots","tall":.24,"wide":.20}},
	"rose_tench":{"title":"Rose Tench","size":[20,42],"rare":1,"when":"morning","where":"river","line":"Calm company for people who get up early.","look":{"back":"a8506a","belly":"f6c6c0","tall":.36,"wide":.18,"fin":"7f3450","fork":.3}},
	"clock_carp":{"title":"Clock Carp","size":[35,74],"rare":2,"when":"day","where":"river","line":"Bites at noon, they say. Mostly it does not.","look":{"back":"c78a2e","belly":"fff0c4","mark":"f6ead6","pattern":"spots","tall":.38,"wide":.20,"fin":"e8a53c","tail":.62}},
	"sand_dab":{"title":"Sun Dab","size":[12,26],"rare":0,"when":"day","where":"sea","line":"Flat, warm and content.","look":{"back":"d2ab74","belly":"fff4dd","mark":"9c7440","pattern":"spots","tall":.50,"wide":.08,"fork":.2}},
	"pier_mackerel":{"title":"Pier Mackerel","size":[20,38],"rare":0,"when":"","where":"sea","line":"Always in a hurry, always in a crowd.","look":{"back":"2f6f86","belly":"f1f6f4","mark":"173c4c","pattern":"stripes","tall":.22,"wide":.15,"fork":1.6}},
	"foam_herring":{"title":"Foam Herring","size":[14,27],"rare":0,"when":"morning","where":"sea","line":"Silver as the first wave of the day.","look":{"back":"5b86a8","belly":"fbfdff","tall":.25,"wide":.11,"fork":1.5}},
	"coral_wrasse":{"title":"Coral Wrasse","size":[13,29],"rare":0,"when":"day","where":"sea","line":"Cleans the harbour wall and sends no bill.","look":{"back":"ef6a52","belly":"ffd9a8","mark":"3aa7a0","pattern":"line","tall":.34,"wide":.16,"fin":"3aa7a0","sail":.3}},
	"lagoon_mullet":{"title":"Lagoon Mullet","size":[24,48],"rare":0,"when":"","where":"sea","line":"Jumps for no reason anybody has found.","look":{"back":"63808c","belly":"eef1e6","tall":.24,"wide":.17}},
	"dusk_snapper":{"title":"Dusk Snapper","size":[26,56],"rare":1,"when":"evening","where":"sea","line":"Turns red together with the sky.","look":{"back":"c23f4d","belly":"ffc2a3","tall":.38,"wide":.17,"fin":"8f2438","sail":.32}},
	"glass_garfish":{"title":"Glass Garfish","size":[38,72],"rare":1,"when":"","where":"sea","line":"Mostly nose. You can nearly see through the rest.","look":{"back":"8fd0c4","belly":"f0fffb","tall":.11,"wide":.09,"fin":"6fb8ac"}},
	"moon_bream":{"title":"Moon Bream","size":[22,44],"rare":1,"when":"night","where":"sea","line":"Round and pale. Comes closer when the moon is out.","look":{"back":"a9b3cf","belly":"ffffff","tall":.54,"wide":.13,"fin":"7d88ad"}},
	"kite_ray":{"title":"Kite Ray","size":[40,95],"rare":2,"when":"morning","where":"sea","line":"Elio insists it is a kite that got wet.","look":{"back":"58708c","belly":"f4f0e6","mark":"cfe0ea","pattern":"spots","tall":.13,"wide":.62,"sail":.02,"tail":.5}},
	"parade_puffer":{"title":"Parade Puffer","size":[10,24],"rare":2,"when":"day","where":"sea","line":"Blows itself up for every visitor. Please clap.","look":{"back":"f0b23c","belly":"fffbe8","mark":"6a4a20","pattern":"spots","tall":.62,"wide":.52,"tail":.24,"sail":.1}},
	"captains_tuna":{"title":"Captain's Tuna","size":[80,165],"rare":3,"when":"morning","where":"sea","line":"Tomás has a story about this one. It grows each year.","look":{"back":"1f3a5c","belly":"e6edf2","mark":"f2c84c","pattern":"line","tall":.32,"wide":.24,"fin":"f2c84c","fork":1.8,"tail":.62}},
	"velvet_bass":{"title":"Velvet Bass","size":[30,66],"rare":1,"when":"evening","where":"sea","line":"Deep purple and in no hurry at all.","look":{"back":"4b3566","belly":"d6c2e2","tall":.32,"wide":.18,"fin":"6d4d92"}},
	"tide_blenny":{"title":"Tide Blenny","size":[6,13],"rare":0,"when":"","where":"sea","line":"Bea keeps a list of where each of them lives.","look":{"back":"7a5a44","belly":"e4cfae","mark":"4a3426","pattern":"stripes","tall":.24,"wide":.18,"sail":.36}},
	"lantern_squidfish":{"title":"Lantern Fish","size":[7,15],"rare":2,"when":"night","where":"sea","line":"Its own light, its own rules.","look":{"back":"22264a","belly":"5c6bd0","mark":"b8ff7a","pattern":"line","tall":.32,"wide":.18,"fin":"b8ff7a"}},
	"snow_char":{"title":"Snow Char","size":[18,40],"rare":0,"when":"","where":"ice","line":"Thinks that anything above two degrees is summer.","look":{"back":"6f8fae","belly":"ffb59c","mark":"f0f6ff","pattern":"spots","tall":.26,"wide":.15,"fin":"e8794e"}},
	"ice_smelt":{"title":"Ice Smelt","size":[8,16],"rare":0,"when":"","where":"ice","line":"Smells of cucumber. That is really how smelt are.","look":{"back":"a8c8d8","belly":"ffffff","tall":.19,"wide":.11}},
	"frost_grayling":{"title":"Frost Grayling","size":[22,46],"rare":1,"when":"day","where":"ice","line":"Carries a sail and never uses it.","look":{"back":"7c86a8","belly":"eef2ff","mark":"c06a8e","pattern":"spots","tall":.27,"wide":.14,"fin":"b05c86","sail":.60}},
	"pine_trout":{"title":"Pine Trout","size":[20,48],"rare":1,"when":"morning","where":"ice","line":"Green as the woods it hides beside.","look":{"back":"3f6a4c","belly":"f1e2b6","mark":"d8574a","pattern":"spots","tall":.27,"wide":.16,"fin":"8a5a34"}},
	"aurora_salmon":{"title":"Aurora Salmon","size":[55,110],"rare":3,"when":"night","where":"ice","line":"Once in a winter, green and violet under the ice.","look":{"back":"2f8f7a","belly":"d9b8ff","mark":"8affc8","pattern":"line","tall":.27,"wide":.17,"fin":"9a6ae0","fork":1.2}},
	"dream_koi":{"title":"Dream Koi","size":[34,68],"rare":3,"when":"night","where":"","line":"Nobody remembers setting it free. It is everywhere.","look":{"back":"fff4ec","belly":"ffffff","mark":"f0533c","pattern":"spots","tall":.32,"wide":.20,"fin":"ffd2c2","tail":.70,"sail":.3}},
	"grumpy_ruffe":{"title":"Grumpy Ruffe","size":[8,18],"rare":0,"when":"","where":"","line":"Was having a perfectly good day until now.","look":{"back":"7f7446","belly":"e9e0bc","mark":"4d452a","pattern":"spots","tall":.32,"wide":.18,"sail":.38}},
	"ribbon_eel":{"title":"Ribbon Eel","size":[40,90],"rare":1,"when":"evening","where":"","line":"Mostly ribbon.","look":{"back":"3c4a7a","belly":"f2d36a","tall":.10,"wide":.09,"sail":.5,"fin":"f2d36a","tail":.8,"fork":.1}},
	"tiny_king":{"title":"Tiny King","size":[3,6],"rare":2,"when":"","where":"","line":"Three centimetres of pure authority.","look":{"back":"e0a030","belly":"ffe9a8","mark":"b03a3a","pattern":"stripes","tall":.42,"wide":.22,"sail":.5,"fin":"b03a3a"}},
	"boot":{"title":"Left Boot","size":[29,31],"rare":0,"when":"","where":"","find":"boot","line":"Size 44. The right one is still walking about."},
	"bottle":{"title":"Bottle with a Note","size":[24,28],"rare":1,"when":"","where":"","find":"bottle","line":"“If you can read this, you are holding it the right way up.”"},
	"brass_key":{"title":"Brass Key","size":[7,9],"rare":1,"when":"","where":"","find":"key","line":"Opens something. Somewhere. Probably."},
	"umbrella":{"title":"Broken Umbrella","size":[60,80],"rare":0,"when":"","where":"river","find":"umbrella","line":"Rafael will not be sorry."},
	"sea_glass":{"title":"Sea Glass","size":[3,5],"rare":0,"when":"","where":"sea","find":"gem","line":"A bottle, forty years and some patience."},
	"snow_globe":{"title":"Snow Globe","size":[8,10],"rare":2,"when":"","where":"ice","find":"globe","line":"With a tiny village in it. Is that you?"},
	"pearl":{"title":"Grey Pearl","size":[1,2],"rare":3,"when":"","where":"sea","find":"pearl","line":"The oyster asked for nothing but some peace."},
	"music_box":{"title":"Music Box","size":[9,12],"rare":2,"when":"","where":"river","find":"box","line":"It still plays the first four notes of something."}}


## The kinds of water: "river", "sea" or "ice".
static func water(district: String, snowy: bool) -> String:
	return "ice" if snowy else ("sea" if district in ["coast"] or district.contains("island") or district.contains("beach") else "river")


## What could bite here now.
static func about(where: String, part: String) -> Array:
	return ITEMS.keys().filter(func(id: String) -> bool:
		return ITEMS[id].where in ["",where] and ITEMS[id].when in ["",part])


## One of them; luck above 0 makes rare ones likelier.
static func pick(where: String, part: String, dice: RandomNumberGenerator, luck := 0.0) -> String:
	var ids := about(where,part)
	var total := 0.0
	var weights := []
	for id: String in ids:
		var item: Dictionary = ITEMS[id]
		var weight: float = CHANCE[item.rare]*(1.0+luck*item.rare)*(.45 if item.has("find") else 1.0)
		weights.append(weight)
		total += weight
	var at := dice.randf()*total
	for i in ids.size():
		at -= weights[i]
		if at <= 0.0: return ids[i]
	return ids.back()


## Small ones are common, large ones are not: centimetres.
static func measure(id: String, dice: RandomNumberGenerator) -> float:
	var span: Array = ITEMS[id].size
	return snappedf(lerpf(span[0],span[1],pow(dice.randf(),1.7)),.1)


static func worth(id: String, long: float) -> int:
	var span: Array = ITEMS[id].size
	return roundi(WORTH[ITEMS[id].rare]*(.8+.6*inverse_lerp(span[0],span[1],long)))


static func caught(life: RefCounted) -> int:
	return ITEMS.keys().filter(func(id: String) -> bool: return int(life.stats.get("fish_"+id,0)) > 0).size()


## Writes the catch into the book. True when this kind is new.
static func note(life: RefCounted, id: String, long: float) -> bool:
	var fresh := int(life.stats.get("fish_"+id,0)) == 0
	life.count("fish_"+id)
	life.stats["fishmm_"+id] = maxi(int(life.stats.get("fishmm_"+id,0)),roundi(long*10))
	return fresh


## Once for every ten kinds: [kinds, Credits, XP].
const STEPS := [[10,40,15],[20,80,30],[30,140,45],[42,300,90]]

static func reward(life: RefCounted) -> Array:
	for step: Array in STEPS:
		var id := "fishbook_%d"%step[0]
		if caught(life) >= step[0] and not life.done.has(id):
			life.done[id] = true
			life.reward(step[1],step[2])
			return step
	return []


## The thing itself, in metres.
static func body(id: String, long: float) -> Node3D:
	var Props := preload("res://play/props.gd")
	var item: Dictionary = ITEMS[id]
	if item.has("find"):
		return Props.make("find_"+item.find)
	var look: Dictionary = item.look.duplicate()
	var shown := clampf(long/100.0,.10,1.05)
	look["long"] = shown
	look.tall = item.look.tall*shown
	look.wide = item.look.wide*shown
	return Props.fish(look)


## The same animal as a flat picture for the book.
class Picture extends Control:
	var id := ""
	var known := true
	func _init(what: String, seen: bool, size_ := Vector2(120,64)) -> void:
		id = what
		known = seen
		custom_minimum_size = size_
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var item: Dictionary = ITEMS[id]
		var dark := Color("3a4055")
		var middle := size*.5
		if item.has("find"):
			_thing(item.find,middle,minf(size.x,size.y)*.42,dark)
			return
		var look: Dictionary = item.look
		var long := size.x*.86
		var tall := minf(long*look.tall,size.y*.72)
		if tall < long*look.tall: long = tall/float(look.tall)
		var back := Color(look.back) if known else dark
		var belly := Color(look.belly) if known else dark
		var fin := Color(look.get("fin",look.back)) if known else dark
		var mark := Color(look.get("mark",look.back)) if known else dark
		var top := PackedVector2Array()
		var low := PackedVector2Array()
		for i in 21:
			var u := i/20.0
			var fat := pow(sin(PI*pow(clampf(u*.96+.02,0,1),.62)),.85)*(1.0-.12*u)+.05
			top.append(middle+Vector2(long*(u*.86-.5),-tall*.5*fat))
			low.append(middle+Vector2(long*(u*.86-.5),tall*.46*fat))
		var tail: float = tall*look.get("tail",.55)
		draw_colored_polygon(PackedVector2Array([middle+Vector2(long*.33,0),middle+Vector2(long*.5,-tail),middle+Vector2(long*(.5-.10*look.get("fork",1.0)),0),middle+Vector2(long*.5,tail)]),fin)
		var sail: float = tall*look.get("sail",.22)
		draw_colored_polygon(PackedVector2Array([middle+Vector2(-long*.18,-tall*.40),middle+Vector2(-long*.02,-tall*.46-sail),middle+Vector2(long*.17,-tall*.40-sail*.5),middle+Vector2(long*.20,-tall*.20)]),fin)
		var line := PackedVector2Array(top)
		for i in range(20,-1,-1): line.append(low[i])
		draw_colored_polygon(line,back)
		var under := PackedVector2Array()
		for i in 21: under.append(top[i].lerp(low[i],.56))
		for i in range(20,-1,-1): under.append(low[i])
		draw_colored_polygon(under,belly)
		if known:
			match look.get("pattern",""):
				"stripes":
					for k in 5:
						var i := 5+k*3
						draw_line(top[i].lerp(low[i],.05),top[i].lerp(low[i],.72),mark,maxf(2.0,long*.03),true)
				"spots":
					for k in 13:
						var i := 4+(k*5)%14
						draw_circle(top[i].lerp(low[i],.14+.13*(k%4)),maxf(1.3,tall*.055),mark,true,-1,true)
				"line":
					var stripe := PackedVector2Array()
					for i in range(3,20): stripe.append(top[i].lerp(low[i],.45))
					draw_polyline(stripe,mark,maxf(2.0,tall*.13),true)
			var eye := middle+Vector2(-long*.375,-tall*.09)
			draw_circle(eye,maxf(2.2,tall*.085),Color("fff6e6"),true,-1,true)
			draw_circle(eye,maxf(1.3,tall*.05),Color("11131a"),true,-1,true)

	func _thing(what: String, at: Vector2, r: float, dark: Color) -> void:
		var pick_ := func(tone: String) -> Color: return Color(tone) if known else dark
		match what:
			"boot":
				draw_colored_polygon(PackedVector2Array([at+Vector2(-.5,-.9)*r,at+Vector2(.1,-.9)*r,at+Vector2(.15,.1)*r,at+Vector2(.9,.3)*r,at+Vector2(.95,.7)*r,at+Vector2(-.5,.7)*r]),pick_.call("8a5a3a"))
				draw_rect(Rect2(at+Vector2(-.55,.7)*r,Vector2(1.55,.18)*r),pick_.call("3a2c22"))
			"bottle":
				draw_rect(Rect2(at+Vector2(-.3,-.3)*r,Vector2(.6,1.2)*r),pick_.call("6fb8a0"))
				draw_rect(Rect2(at+Vector2(-.12,-.9)*r,Vector2(.24,.65)*r),pick_.call("6fb8a0"))
				draw_rect(Rect2(at+Vector2(-.15,.0)*r,Vector2(.3,.7)*r),pick_.call("fff4dc"))
			"key":
				draw_arc(at+Vector2(-.5,0)*r,.32*r,0,TAU,24,pick_.call("ffcf66"),r*.16,true)
				draw_line(at+Vector2(-.18,0)*r,at+Vector2(.9,0)*r,pick_.call("ffcf66"),r*.16,true)
				draw_line(at+Vector2(.7,0)*r,at+Vector2(.7,.32)*r,pick_.call("ffcf66"),r*.16)
			"umbrella":
				draw_colored_polygon(PackedVector2Array([at+Vector2(-1,.0)*r,at+Vector2(-.5,-.6)*r,at+Vector2(0,-.8)*r,at+Vector2(.55,-.55)*r,at+Vector2(.8,.1)*r]),pick_.call("5a4fcf"))
				draw_line(at+Vector2(0,-.8)*r,at+Vector2(.1,.9)*r,pick_.call("d9dfe8"),r*.09,true)
			"gem": draw_colored_polygon(PackedVector2Array([at+Vector2(-.6,.1)*r,at+Vector2(-.2,-.5)*r,at+Vector2(.5,-.4)*r,at+Vector2(.7,.2)*r,at+Vector2(.0,.6)*r]),pick_.call("7fd6c0"))
			"globe":
				draw_circle(at+Vector2(0,-.15)*r,.65*r,pick_.call("cfe8ff"),true,-1,true)
				draw_rect(Rect2(at+Vector2(-.5,.45)*r,Vector2(1,.35)*r),pick_.call("a0432e"))
			"pearl":
				draw_circle(at,.45*r,pick_.call("c9ccd8"),true,-1,true)
				draw_circle(at+Vector2(-.14,-.14)*r,.12*r,pick_.call("ffffff"),true,-1,true)
			"box":
				draw_rect(Rect2(at+Vector2(-.7,-.2)*r,Vector2(1.4,.8)*r),pick_.call("a0432e"))
				draw_colored_polygon(PackedVector2Array([at+Vector2(-.7,-.25)*r,at+Vector2(-.45,-.8)*r,at+Vector2(.95,-.8)*r,at+Vector2(.7,-.25)*r]),pick_.call("ffcf66"))
