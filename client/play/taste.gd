extends RefCounted
## What somebody is wearing, in words that are true: every piece with its colour and what
## it is made for. The fashion show judges with it. The outfits are described once, by hand,
## below; their colours come from the measured regions or from what the player chose.
const Data := preload("res://actor/whole_data.gd")
const Palette := preload("res://actor/palette.gd")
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

## What an accessory is made for.
const KINDS := {"sun_hat":["summer"],"beanie":["winter"],"cap":["sport"],"headphones":["everyday"],"sport_watch":["sport"],"watch":["work","party"],"sunglasses":["summer"],"backpack":["everyday","sport"],"beret":["winter","work"],"fedora":["party"],"straw_hat":["summer"]}

## The outfits by the name of who they were made on: [piece, region that has its colour, what for].
const OUTFITS := {
	"bella":[["off-shoulder top","top",["party"]],["jeans","bottom",["everyday"]],["heeled boots","shoes",["party","winter"]]],
	"dante":[["sleeveless hoodie","top",["sport"]],["ripped jeans","bottom",["everyday"]],["leather boots","shoes",["winter"]]],
	"amara":[["satin wrap dress","top",["party","summer"]],["strappy heels","shoes",["party"]]],
	"malik":[["puffer jacket","top",["winter"]],["cargo trousers","bottom",["everyday"]],["trainers","shoes",["sport","everyday"]]],
	"yuna":[["bomber jacket","top",["everyday"]],["wide trousers","bottom",["everyday"]],["trainers","shoes",["sport","everyday"]]],
	"kai":[["utility jacket","top",["everyday"]],["cargo trousers","bottom",["everyday"]],["combat boots","shoes",["winter"]]],
	"nadia":[["long coat","top",["winter","work"]],["jeans","bottom",["everyday"]],["boots","shoes",["winter"]]],
	"rio":[["tank top","top",["summer","sport"]],["shorts","bottom",["summer","sport"]],["trainers","shoes",["sport","everyday"]]],
	"scarlet":[["leather jacket","top",["party"]],["leather trousers","bottom",["party"]],["heeled boots","shoes",["party"]]],
	"leon":[["velvet blazer","top",["work","party"]],["trousers","bottom",["work","party"]],["dress shoes","shoes",["work","party"]]],
	"selene":[["velvet coat dress","top",["party"]],["knee-high boots","shoes",["party","winter"]]],
	"finn":[["axolotl suit","top",["home"]]],
	"mei":[["silk jacket","top",["party"]],["wide trousers","bottom",["party","work"]]],
	"lucia":[["satin jumpsuit","top",["party","summer"]]],
	"ada":[["sequin dress","top",["party"]],["heels","shoes",["party"]]],
	"freya":[["ski jacket","top",["winter","sport"]],["winter trousers","bottom",["winter"]],["snow boots","shoes",["winter"]]],
	"ravi":[["velvet festive coat","top",["party"]],["trousers","bottom",["party","work"]]],
	"lars":[["star knit and vest","top",["winter"]],["trousers","bottom",["everyday","winter"]],["boots","shoes",["winter"]]],
	"jamal":[["basketball shirt","top",["sport","summer"]],["shorts","bottom",["sport","summer"]],["high-tops","shoes",["sport"]]],
	"hiro":[["dinner jacket","top",["party"]],["trousers","bottom",["party","work"]],["dress shoes","shoes",["party","work"]]],
	"noor":[["satin blouse","top",["work","party"]],["trousers","bottom",["work"]]],
	"aisha":[["embroidered tunic","top",["party","everyday"]],["linen trousers","bottom",["everyday","summer"]]],
	"carmen":[["swimsuit","top",["summer"]],["flower wrap skirt","bottom",["summer","party"]]],
	"hana":[["zip hoodie","top",["everyday","home","sport"]],["cargo trousers","bottom",["everyday"]],["chunky trainers","shoes",["sport","everyday"]]],
	"ingrid":[["white shirt","top",["work"]],["pleated trousers","bottom",["work"]],["leather shoes","shoes",["work"]]],
	"tess":[["tennis top","top",["sport","summer"]],["tennis skirt","bottom",["sport","summer"]],["tennis shoes","shoes",["sport"]]],
	"zuri":[["patchwork bomber jacket","top",["party","everyday"]],["jeans","bottom",["everyday"]],["trainers","shoes",["sport","everyday"]]],
	"noah":[["varsity jacket","top",["everyday","sport"]],["jeans","bottom",["everyday"]],["trainers","shoes",["sport","everyday"]]],
	"diego":[["palm shirt","top",["summer","party"]],["swim shorts","bottom",["summer"]],["sandals","shoes",["summer"]]],
	"george":[["denim shirt and braces","top",["work"]],["work trousers","bottom",["work","everyday"]],["work boots","shoes",["work","winter"]]],
	"milo":[["satin bomber","top",["party"]],["black jeans","bottom",["everyday","party"]],["platform boots","shoes",["party","winter"]]],
	"samir":[["three-piece suit","top",["work","party"]],["suit trousers","bottom",["work","party"]],["brogues","shoes",["work","party"]]],
	"tane":[["golden leaf shirt","top",["party","summer"]],["trousers","bottom",["party","work"]],["Chelsea boots","shoes",["party","everyday"]]],
	"salome":[["running top","top",["sport"]],["leggings","bottom",["sport"]],["trainers","shoes",["sport"]]],
	"mara":[["apron","top",["work"]],["wide trousers","bottom",["work","everyday"]]],
	"lena":[["hoodie","top",["everyday","home","sport"]],["jeans","bottom",["everyday"]],["trainers","shoes",["sport","everyday"]]],
	"ines":[["camel blazer","top",["work"]],["trousers","bottom",["work"]],["ankle boots","shoes",["work","winter"]]],
	"yuki":[["surf top","top",["summer","sport"]],["denim shorts","bottom",["summer"]]],
	"bea":[["linen shirt","top",["summer","everyday"]],["linen trousers","bottom",["summer","work"]]],
	"celeste":[["velvet dress","top",["party"]],["heels","shoes",["party"]]],
	"theo":[["big tee","top",["everyday","party"]],["trousers","bottom",["everyday"]],["trainers","shoes",["everyday","sport"]]],
	"kofi":[["windbreaker","top",["sport"]],["trousers","bottom",["sport"]],["trainers","shoes",["sport"]]],
	"rafael":[["knitted cardigan","top",["winter","home","everyday"]],["trousers","bottom",["everyday"]]],
	"tomas":[["cable knit sweater","top",["winter","home"]],["trousers","bottom",["everyday"]]],
	"andre":[["wave shirt","top",["summer","party"]],["summer trousers","bottom",["summer"]]],
	"elio":[["open linen shirt","top",["summer"]],["trousers","bottom",["summer","everyday"]]],
	"marcus":[["waistcoat and shirt","top",["work","party"]],["trousers","bottom",["work"]],["dress shoes","shoes",["work","party"]]],
	"dario":[["suit jacket","top",["work","party"]],["trousers","bottom",["work","party"]],["dress shoes","shoes",["work"]]],
	"owen":[["chef's jacket","top",["work"]],["jeans","bottom",["everyday"]]]}


## Every piece worn now: {title, tone (Color), colour (word), kinds, slot, id}.
static func pieces(profile: RefCounted, _model: String) -> Array:
	var result := []
	var who: Dictionary = profile.person
	var made: String = String(who.get("outfit","") if who.get("outfit","") else who.get("face","")).get_slice("_",1)
	var usual: Dictionary = Data.COLOURS.get(made,{})
	var lower := String(who.get("legs","")).get_slice("_",1)
	var rows: Array = OUTFITS.get(made,[]).filter(func(row: Array) -> bool: return lower == "" or not row[1] in ["bottom","shoes"])
	if lower: # the trousers and shoes of another outfit
		rows = rows+OUTFITS.get(lower,[]).filter(func(row: Array) -> bool: return row[1] in ["bottom","shoes"])
	for row: Array in rows:
		var from: String = lower if lower and row[1] in ["bottom","shoes"] else made
		usual = Data.COLOURS.get(from,{})
		var chosen: String = who.get(row[1],"")
		var tone := Color.GRAY
		if Palette.CLOTH.has(chosen):
			tone = Color(Palette.CLOTH[chosen])
		elif usual.has(row[1]):
			tone = Color(usual[row[1]][0],usual[row[1]][1],usual[row[1]][2])
		else: # no region of its own: no colour that could be named truly
			continue
		result.append(_piece(row[0],tone,row[2],row[1],"o_"+from))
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
