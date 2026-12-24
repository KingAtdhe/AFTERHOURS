extends RefCounted
## Every colour a whole person can be given, and how a colour of the picture becomes the
## chosen one (whole.gdshader, turn). All sums are made on colours as the screen
## has them (the Compatibility renderer knows no other), where folds, strands and pores keep the same weight on a dark and on a light cloth.
const SKIN := {"Porcelain":"efcdb8","Rose":"e4b79c","Sand":"d6a583","Honey":"c98f6a","Olive":"b98259","Amber":"a46e49","Chestnut":"8a593b","Umber":"74462d","Espresso":"5c3625","Ebony":"472a1c"}
const EYES := {"Brown":"7a4a28","Dark":"3d2519","Hazel":"8f6a33","Amber":"b87a30","Green":"6d8a4a","Blue":"6f9cc0","Grey":"94a1aa","Teal":"4fa098","Violet":"8a78b8"}
const HAIR := {"Jet":"1c1a1e","Espresso":"35221a","Chestnut":"5a3b29","Auburn":"7a3a22","Copper":"a8562f","Honey":"b08a58","Blonde":"d9bd8b","Platinum":"e9e1d2","Silver":"b4b7bc","Slate":"6b7078","Wine":"6e1f33","Rose":"d98aa4","Lilac":"b49ad6","Violet":"6d47a8","Cobalt":"2f55b0","Teal":"1f8688"}
const NATURAL := ["Jet","Espresso","Chestnut","Auburn","Copper","Honey","Blonde","Platinum","Silver","Slate"]
const LIPS := {"Nude":"b0725f","Rose":"c1606a","Peach":"dd8069","Coral":"d9543f","Red":"ad1a26","Ruby":"85122b","Berry":"6d1636","Plum":"6e3056","Bronze":"8f4c36","Pink":"d85f94"}
const LIDS := {"Taupe":"7a5c50","Rose":"b0707a","Bronze":"8a5830","Gold":"c0953f","Smoke":"2c2a30","Plum":"56305a","Blue":"3a62a0","Emerald":"2a7560","Silver":"b4b8c2"}
const CHEEKS := {"Rose":"d06a70","Peach":"e08a68","Terracotta":"b05a40","Berry":"a03a58"}
const CLOTH := {"Black":"1a1a1d","Graphite":"45474e","Silver":"a5a8ae","White":"f2f0ec","Cream":"e8dcc4","Sand":"c9b08a","Camel":"a87b4b","Chocolate":"553826","Burgundy":"661c2c","Red":"b3202c","Coral":"e2694f","Orange":"d9822b","Mustard":"cf9f2e","Olive":"6a6b3a","Emerald":"1c6b4c","Mint":"9fd0b8","Teal":"1e7278","Sky":"8fb8dc","Blue":"2f5fb3","Navy":"1f2a4d","Violet":"5b3d8c","Lilac":"b9a3d8","Pink":"e29bb4"}
## Prints keep their pattern: here the colours only turn, so greys make no sense.
const PRINT := ["Red","Coral","Orange","Mustard","Olive","Emerald","Teal","Sky","Blue","Violet","Pink"]
const LUMA := Vector3(.30,.59,.11)

static func root(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r,c.g,c.b)

static func shown(v: Vector3) -> Color:
	return Color(v.x,v.y,v.z)

static func vec(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

static func same() -> Array:
	return [Vector4(1,0,0,0),Vector4(0,1,0,0),Vector4(0,0,1,0)]

## One cloth or head of hair in a new colour: light and shadow stay, and as much of the
## differences in colour as keep says (buttons, seams, strands).
static func tint(mean: Vector3, to: Vector3, keep := .35, floor_ := .30) -> Array:
	var usual := maxf(mean.dot(LUMA),.03)
	var gain := 1.0/maxf(usual,floor_)
	var rows := []
	for i in 3:
		var row := Vector4.ZERO
		for k in 3:
			row[k] = to[i]*gain*LUMA[k]+keep*((1.0 if i == k else 0.0)-mean[i]*LUMA[k]/usual)
		row.w = to[i]*(1.0-gain*usual)
		rows.append(row)
	return rows

## Who wears a headscarf: "hair" is the colour of the scarf, one of the cloths. The scarf
## stays on with every outfit.
const SCARF := ["aisha"]
static func hair_of(id: String) -> Dictionary:
	return CLOTH if id in SCARF else HAIR

## Skin: pores, shadows and make-up stay as they are in proportion.
static func skin(mean: Vector3, to: Vector3) -> Array:
	var lighter := to.dot(LUMA)/maxf(mean.dot(LUMA),.05)
	var gain := lerpf(1.0,.42,clampf((lighter-1.0)/.8,0.0,1.0))
	var rows := []
	for i in 3:
		var row := Vector4.ZERO
		row[i] = to[i]*gain/maxf(mean[i],.05)
		row.w = to[i]*(1.0-gain)
		rows.append(row)
	return rows

## A print: every hue turns by the same angle, as far as the main colour needs.
static func turned(mean: Vector3, to: Vector3) -> Array:
	var grey := Vector3.ONE.normalized()
	var a := mean-grey*mean.dot(grey)
	var b := to-grey*to.dot(grey)
	var angle := a.signed_angle_to(b,grey) if a.length() > .01 and b.length() > .01 else 0.0
	var turn := Basis(grey,angle)
	var strong := clampf(b.length()/maxf(a.length(),.04),.75,1.35)
	var light := clampf(to.dot(LUMA)/maxf(mean.dot(LUMA),.05),.8,1.2)
	var rows := []
	for i in 3:
		var row := Vector4.ZERO
		for k in 3:
			var held := 1.0/3.0
			row[k] = (turn[k][i]*strong+held*(1.0-strong))*light
		rows.append(row)
	return rows
