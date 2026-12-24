extends RefCounted
## Things worn on a whole person besides the clothes. whole_wear.gd places them.
const ITEMS := {
	"round_glasses": {"slot":"eyes", "title":"Round glasses", "price":45, "bone":"head"},
	"sunglasses": {"slot":"eyes", "title":"Tortoise sunglasses", "price":60, "bone":"head"},
	"square_glasses": {"slot":"eyes", "title":"Square glasses", "price":55, "bone":"head"},
	"cat_eye": {"slot":"eyes", "title":"Cat-eye glasses", "price":75, "bone":"head"},
	"aviators": {"slot":"eyes", "title":"Pilot sunglasses", "price":95, "bone":"head"},
	"pearl_studs": {"slot":"ears", "title":"Pearl studs", "price":60, "bone":"head"},
	"hoops": {"slot":"ears", "title":"Gold hoops", "price":45, "bone":"head"},
	"drop_earrings": {"slot":"ears", "title":"Turquoise drops", "price":85, "bone":"head"},
	"bucket_hat": {"slot":"head", "title":"Bucket hat", "price":55, "bone":"head"},
	"beanie": {"slot":"head", "title":"Ribbed beanie", "price":40, "bone":"head"},
	"cap": {"slot":"head", "title":"Washed cap", "price":50, "bone":"head"},
	"sun_hat": {"slot":"head", "title":"Straw sun hat", "price":65, "bone":"head"},
	"beret": {"slot":"head", "title":"Wool beret", "price":45, "bone":"head"},
	"fedora": {"slot":"head", "title":"Felt fedora", "price":120, "bone":"head"},
	"backpack": {"slot":"back", "title":"Canvas backpack", "price":130, "bone":"chest"},
	"crossbody_bag": {"slot":"back", "title":"Crossbody bag", "price":210, "level":2, "bone":"waist"}}
const SLOTS := {"eyes":["","round_glasses","square_glasses","cat_eye","aviators","sunglasses"], "ears":["","hoops","pearl_studs","drop_earrings"],
	"head":["","beanie","beret","cap","bucket_hat","fedora","sun_hat"], "back":["","backpack","crossbody_bag"]}
const EMPTY := {"eyes":"", "ears":"", "head":"", "back":""}
const BONES := {"head":["mixamorigHead"], "chest":["mixamorigSpine2"], "waist":["mixamorigSpine"]}

## Accept only known items in their own slot; anything else becomes empty.
static func sanitize(value: Variant) -> Dictionary:
	var result := EMPTY.duplicate()
	if value is Dictionary:
		for slot: String in SLOTS:
			if value.get(slot,"") is String and value.get(slot,"") in SLOTS[slot]:
				result[slot] = value.get(slot,"")
	return result

static func find(rig: Skeleton3D, wanted: Array) -> int:
	for i in rig.get_bone_count():
		if String(rig.get_bone_name(i)).replace(":","").replace("_","") in wanted:
			return i
	return -1
