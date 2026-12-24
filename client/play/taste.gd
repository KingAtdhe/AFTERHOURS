extends RefCounted
## What somebody is wearing, in words that are true: every piece with its colour and what
## it is made for. The fashion show judges with it. Clothes are read from the wardrobe
## lists; whole people (actor/whole.gd) are described once, by hand, below.
const Garments := preload("res://actor/garments.gd")
const Accessories := preload("res://actor/accessories.gd")
const Looks := preload("res://actor/looks.gd")

const THEMES := {
	"work":{"title":"First day at work","for":["work"],"words":"at a desk"},
	"party":{"title":"A night at After Dark","for":["party"],"words":"on a dance floor"},
	"sport":{"title":"Sunday in motion","for":["sport"],"words":"on a run"},
	"winter":{"title":"First snow","for":["winter"],"words":"in the snow"},
	"summer":{"title":"A day by the sea","for":["summer"],"words":"on the beach"},
	"cosy":{"title":"Comfort first","for":["everyday","home"],"words":"on a slow morning"},
	"mono":{"title":"Black and white","for":[],"words":""},
	"colour":{"title":"One strong colour","for":[],"words":""}}

## What older pieces without a "set" are made for.
const KINDS := {"oxford_shirt":["work"],"hoodie":["sport","everyday"],"knit_sweater":["winter","everyday"],"denim_jacket":["everyday"],"biker_jacket":["party"],"varsity_jacket":["sport"],
	"long_coat":["winter","work"],"trench_coat":["work"],"blazer":["work","party"],"puffer_jacket":["winter"],"turtleneck":["winter","work"],"leather_trousers":["party"],"ankle_boots":["winter","party"],
	"wide_trousers":["work"],"joggers":["sport","home"],"cargo_trousers":["everyday"],"white_sneakers":["everyday","sport"],"court_sneakers":["sport","everyday"],"loafers":["work"],"runners":["sport"],"oxfords":["work","party"],
	"hiking_boots":["winter"],"ballet_flats":["work","summer"],"knee_boots":["winter","party"],"ribbed_top":["summer","sport"],"denim_shorts":["summer"],"chino_shorts":["summer"],"pleated_skirt":["work","party"],"summer_dress":["summer"],"pyjama_trousers":["home"],"pyjama_shirt":["home"],"dressing_gown":["home"],
	"sun_hat":["summer"],"beanie":["winter"],"cap":["sport"],"headphones":["everyday"],"sport_watch":["sport"],"watch":["work","party"],"sunglasses":["summer"],"backpack":["everyday","sport"],"wedding_gown":["party"],"long_tunic":["party"]}

## The complete looks: [piece, colour, what for].
const WHOLE := {
	"w_bella":[["off-shoulder top","151517",["party"]],["blue jeans","4a78b0",["everyday"]],["heeled boots","1c1a1a",["party","winter"]]],
	"w_dante":[["sleeveless hoodie","3a3a3e",["sport"]],["white T-shirt","ecebe8",["everyday"]],["ripped jeans","5f7ea6",["everyday"]],["leather boots","2a221e",["winter"]]],
	"w_amara":[["satin wrap dress","d9b48c",["party","summer"]],["strappy heels","c99a72",["party"]]],
	"w_malik":[["white puffer jacket","f0f0f0",["winter"]],["black cargo trousers","202022",["everyday"]],["white trainers","f2f2f2",["sport","everyday"]]],
	"w_yuna":[["cropped cardigan","efe6d8",["everyday"]],["black corset top","18181a",["party"]],["wide black trousers","1f1f21",["everyday"]],["white trainers","f2f2f2",["sport","everyday"]]],
	"w_kai":[["utility jacket","232326",["everyday"]],["black cargo trousers","232326",["everyday"]],["combat boots","1a1a1c",["winter"]]],
	"w_nadia":[["long black coat","1c1c1e",["winter","work"]],["wool scarf","8d8d92",["winter"]],["dark jeans","2f4766",["everyday"]],["black boots","1a1a1c",["winter"]]],
	"w_rio":[["white tank top","f0f0ee",["summer","sport"]],["olive shorts","6d7358",["summer","sport"]],["white trainers","f2f2f2",["sport","everyday"]]],
	"w_scarlet":[["leather jacket","1e1c1d",["party"]],["white T-shirt","ecebe8",["everyday"]],["red leather trousers","7c2426",["party"]],["heeled boots","1a1718",["party"]]],
	"w_leon":[["navy suit","232c4c",["work","party"]],["white shirt","f2f2f2",["work"]],["dress shoes","191a20",["work","party"]]],
	"w_selene":[["velvet coat dress","1f4a4c",["party"]],["knee-high boots","1a1a1c",["party","winter"]]],
	"w_finn":[["axolotl suit","9fd8b8",["home"]],["padded feet","f08a78",["home"]]]}


## Every piece worn now: {title, tone (Color), colour (word), kinds, slot, id}.
static func pieces(profile: RefCounted, model: String) -> Array:
	var result := []
	var face: String = profile.person.get("face","")
	if profile.Person.is_whole(profile.person,model):
		for row: Array in WHOLE.get(face,[]):
			result.append(_piece(row[0],Color(row[1]),row[2],"whole",row[0]))
	else:
		for slot: String in ["top","bottom","shoes"]:
			var id: String = profile.clothes.get(slot,"")
			if id == "" or not Garments.ITEMS.has(id): continue
			if slot == "bottom" and Garments.ITEMS.get(profile.clothes.top,{}).has("whole"): continue
			var item: Dictionary = Garments.ITEMS[id]
			var tone := Color(item.get("cloth","888888"))
			var dye: Variant = profile.dyes.get(id,"")
			if dye is String and item.get("colors",{}).has(dye): tone = Color(item.colors[dye])
			result.append(_piece(String(item.title).to_lower(),tone,KINDS.get(id,[item.get("set","everyday")]),slot,id))
		for slot: String in profile.worn:
			var id: String = profile.worn[slot]
			if id and Accessories.ITEMS.has(id):
				result.append(_piece(String(Accessories.ITEMS[id].title).to_lower(),Color.TRANSPARENT,KINDS.get(id,[]),"extra",id))
	return result


static func _piece(title: String, tone: Color, kinds: Array, slot: String, id: String) -> Dictionary:
	return {"title":title,"tone":tone,"colour":colour(tone) if tone.a > 0.0 else "","kinds":kinds,"slot":slot,"id":id}


## The everyday word for a colour.
static func colour(tone: Color) -> String:
	if tone.v < .24 or tone.v < .32 and tone.s < .35: return "black"
	if tone.s < .10: return "white" if tone.v > .80 else "grey"
	var hue := tone.h*360.0
	if tone.s < .34 and hue > 20 and hue < 70: return "cream" if tone.v > .82 else "beige" if tone.v > .55 else "brown"
	if tone.s < .16: return "grey"
	if hue < 14 or hue > 345: return "red" if tone.s > .5 else "pink"
	if hue < 42: return "brown" if tone.v < .62 else "orange"
	if hue < 66: return "olive" if tone.v < .55 else "yellow"
	if hue < 165: return "green"
	if hue < 198: return "teal"
	if hue < 255: return "navy" if tone.v < .40 else "blue"
	if hue < 300: return "purple"
	return "pink"


static func quiet(word: String) -> bool:
	return word in ["black","white","grey","beige","cream","brown","navy"]


## "is" or "are", with an ending for other verbs: boots are, a dress is.
static func many(title: String) -> bool:
	return title.ends_with("s") and not title.ends_with("ss")


## Everything a judge could say, best and worst first in their eyes: [points, words].
## All of it can be checked against pieces().
static func thoughts(theme: String, worn: Array, nature: Dictionary, temper: String, pose: String, seen: bool) -> Array:
	var result := []
	var item: Dictionary = THEMES[theme]
	var clothes := worn.filter(func(one): return one.slot != "extra")
	var extras := worn.filter(func(one): return one.slot == "extra")
	var tones := {}
	for one: Dictionary in clothes: tones[one.colour] = one
	var loud := clothes.filter(func(one): return not quiet(one.colour))
	if clothes.is_empty(): # the plain clothes a Studio character comes in are in no list
		return [[0.0,"I cannot place this look at all."]]
	if item["for"]:
		var fits := clothes.filter(func(one): return one.kinds.any(func(kind): return kind in item["for"]))
		var share := fits.size()/float(clothes.size())
		for one: Dictionary in fits:
			result.append([1.6 if share > .6 else 1.0,"The %s %s made for this theme."%[one.title,"are" if many(one.title) else "is"]])
		for one: Dictionary in clothes:
			if one not in fits and share < .6:
				var no: String = ["I do not see the %s %s.","The %s "+("are" if many(one.title) else "is")+" lovely, only not %s.","Who takes "+("" if many(one.title) else "a ")+"%s and means to be %s?"][clothes.find(one)%3]
				result.append([-1.3,no%[one.title,item.words]])
		if share == 1.0 and clothes.size() > 1:
			result.append([1.4,"Every single piece belongs %s."%item.words])
		for one: Dictionary in extras:
			if one.kinds.any(func(kind): return kind in item["for"]): result.append([.8,"The %s %s it."%[one.title,"finish" if many(one.title) else "finishes"]])
	elif theme == "mono":
		for one: Dictionary in clothes:
			if one.colour in ["black","white","grey"]: result.append([1.3,"%s %s: exactly the theme."%[String(one.colour).capitalize(),one.title]])
			else: result.append([-1.5,"%s is not black or white. The %s %s off."%[String(one.colour).capitalize(),one.title,"stand" if many(one.title) else "stands"]])
		if tones.has("black") and tones.has("white"): result.append([1.6,"Black against white. That is a real contrast."])
	elif theme == "colour":
		if loud.size() == 1: result.append([2.6,"One %s piece, and everything else steps back. Perfect."%loud[0].colour])
		elif loud.is_empty(): result.append([-2.0,"Where is the strong colour? I see only %s."%" and ".join(tones.keys().slice(0,2))])
		elif tones.keys().filter(func(word): return not quiet(word)).size() == 1: result.append([2.2,"%s from top to toe. Brave."%String(loud[0].colour).capitalize()])
		else: result.append([-.9,"%s and %s fight for attention."%[String(loud[0].colour).capitalize(),loud[1].colour]])
	# Their own taste.
	if temper == "calm":
		if loud.size() >= 2: result.append([-.8,"%s and %s is a lot at once for me."%[String(loud[0].colour).capitalize(),loud[1].colour] if loud[0].colour != loud[1].colour else "So much %s is a lot for me."%loud[0].colour])
		elif loud.is_empty(): result.append([1.1,"Quiet colours. I could look at this for hours."])
		else: result.append([.7,"A little %s, and the rest stays calm. I like that."%loud[0].colour])
	else:
		if loud.is_empty(): result.append([-.7,"Only %s? Give me something to shout about."%" and ".join(tones.keys().slice(0,2))])
		else: result.append([1.0,"%s %s wake%s me up."%["Those" if many(loud[0].title) else "That",(loud[0].title if String(loud[0].title).contains(loud[0].colour) else loud[0].colour+" "+loud[0].title),"" if many(loud[0].title) else "s"]])
	for one: Dictionary in clothes:
		if "colour" in nature.loves and not quiet(one.colour): result.append([.9,"%s! I adore colour."%String(one.colour).capitalize()])
		if one.colour in nature.hates: result.append([-1.1,"%s. You know how I feel about %s."%[String(one.colour).capitalize(),one.colour]])
		if "good tailoring" in nature.loves and "work" in one.kinds: result.append([.9,"The cut of the %s is lovely."%one.title])
	if extras.size() in [1,2,3]: result.append([.7,"The %s %s a good last touch."%[extras[0].title,"are" if many(extras[0].title) else "is"]])
	elif extras.size() > 3: result.append([-.4,"%d extras. Take one off before you leave the house."%extras.size()])
	if seen: result.append([-1.2,"You wore exactly this last time."])
	if pose:
		var bold := pose in ["flex","celebrate","blow_kiss"]
		if bold == (temper != "calm"): result.append([.8,"And that pose! Yes." if bold else "Such a calm pose. It suits you."])
		else: result.append([-.3,"The pose was a bit much." if bold else "I wanted a bigger pose."])
	return result


## 1 to 10, and the reasons that weighed most. `used`: lines somebody else said already.
static func judge(theme: String, worn: Array, nature: Dictionary, temper: String, pose: String, seen: bool, used: Array) -> Dictionary:
	var all := thoughts(theme,worn,nature,temper,pose,seen)
	var total := 5.7
	for row: Array in all: total += row[0]*(.72 if row[0] > 0 else .62)
	var score := clampi(roundi(total),2,10)
	all.sort_custom(func(a,b): return absf(a[0]) > absf(b[0]))
	var good := score >= 6
	var pick := all.filter(func(row): return (row[0] > 0) == good and row[1] not in used)
	if pick.is_empty(): pick = all.filter(func(row): return row[1] not in used)
	if pick.is_empty(): pick = all
	return {"score":score,"why":pick[0][1]}
