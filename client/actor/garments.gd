extends RefCounted
## Clothes that replace what a Studio character came with. Every garment is
## skinned to the same skeleton (tools/fit_garment.py) and brings a mask of the
## body triangles it covers, which are left out of the body so nothing pokes through.

## tuck: a waistband worn under this top is cut at that height (model units, one
## per character), so trousers never show through the front. 9 leaves it whole.
## closed: nothing on the neck shows with it. cloth: the colour the garment was made in. colors: other colourways, applied by
## cloth.gdshader to the same mesh and texture. keep: hue distance from the cloth
## at which stitching, buttons and other materials keep their own colour.
## prints: names in colors that are painted patterns, with their file; the colour is then
## only their dot in the wardrobe.
const BOTH := ["female","male"]
const ITEMS := {
	"oxford_shirt": {"slot":"top", "title":"Oxford shirt", "price":110, "for":BOTH, "tuck":{"female":0.57,"male":0.5}, "closed":true, "cloth":"f3f2ef",
		"colors":{"Sky":"a9c3e0","Blush":"e6b9b6","Sage":"a7b79b","Ink":"2c3448"}},
	"hoodie": {"slot":"top", "title":"Hoodie", "price":140, "for":BOTH, "tuck":{"female":0.55,"male":0.505}, "closed":true, "cloth":"758973",
		"colors":{"Oat":"d2c5ae","Graphite":"3d4046","Rust":"a7522f","Lilac":"a497c4","Navy":"2b3a5c"}},
	"knit_sweater": {"slot":"top", "title":"Knit sweater", "price":160, "for":BOTH, "tuck":{"female":0.57,"male":0.515}, "closed":true, "cloth":"cab799",
		"colors":{"Forest":"3f5a47","Cherry":"96303a","Charcoal":"4b4c50","Powder blue":"9db6cc","Nordic":"4c5870"},
		"prints":{"Nordic":"nordic"}},
	"denim_jacket": {"slot":"top", "title":"Denim jacket", "price":260, "level":2, "for":BOTH, "tuck":{"female":0.595,"male":0.525}, "cloth":"255084", "keep":Vector2(.55,.95),
		"colors":{"Washed black":"34353a","Light wash":"7f9fc0","Ecru":"cdc2ab"}},
	"biker_jacket": {"slot":"top", "title":"Biker jacket", "price":320, "level":3, "for":BOTH, "tuck":{"female":.607,"male":9.0}, "cloth":"2b2b2a",
		"colors":{"Oxblood":"521e24","Cognac":"7c4526","Bottle green":"1f3a30"}},
	"varsity_jacket": {"slot":"top", "title":"Varsity jacket", "price":340, "level":3, "for":BOTH, "tuck":{"female":0.6,"male":0.525}, "closed":true, "cloth":"5c0b27", "keep":Vector2(.55,1.0),
		"colors":{"Navy":"1c2a4e","Racing green":"17442f","Black":"232327","Violet":"4b2c78"}},
	"long_coat": {"slot":"top", "title":"Long coat", "price":380, "level":4, "for":BOTH, "tuck":{"female":0.42,"male":0.36}, "cloth":"434448",
		"colors":{"Camel":"b08a5c","Midnight":"232c44","Bordeaux":"5a2430"}},
	"trench_coat": {"slot":"top", "title":"Trench coat", "price":460, "level":5, "for":BOTH, "tuck":{"female":.42,"male":.36}, "cloth":"a89474",
		"colors":{"Black":"28282b","Navy":"28334e","Olive":"5d6044"}},
	"blazer": {"slot":"top", "title":"Tailored blazer", "price":420, "level":4, "for":BOTH, "tuck":{"female":0.585,"male":0.515}, "cloth":"9f8f77", "keep":Vector2(.07,.13),
		"colors":{"Black":"2a2a2d","Slate blue":"4c5f7d","Terracotta":"a35b42","Dove grey":"94959a"}},
	"puffer_jacket": {"slot":"top", "title":"Puffer jacket", "price":300, "level":3, "for":BOTH, "tuck":{"female":.595,"male":.525}, "closed":true, "cloth":"2e4e9e",
		"colors":{"Black":"26272b","Olive":"5c6040","Silver":"b9bdc4","Tangerine":"d9692a"}},
	"turtleneck": {"slot":"top", "title":"Fine turtleneck", "price":130, "for":BOTH, "tuck":{"female":.58,"male":.515}, "closed":true, "cloth":"bbaf9c",
		"colors":{"Black":"26262a","Burgundy":"5f2331","Moss":"5d6446","Ice blue":"a9bfd0"}},
	"leather_trousers": {"slot":"bottom", "title":"Leather trousers", "price":280, "level":2, "for":BOTH, "cloth":"2b2d2b",
		"colors":{"Chocolate":"44291d","Burgundy":"4c1a24","Forest":"1f3529"}},
	"suede_sneakers": {"slot":"shoes", "title":"Suede sneakers", "price":160, "for":BOTH, "cloth":"79251c", "keep":Vector2(.65,1.0),
		"colors":{"Navy":"2a3a5e","Forest":"33523f","Charcoal":"3a3b40","Mustard":"b5832f"}},
	"ankle_boots": {"slot":"shoes", "title":"Chelsea boots", "price":220, "level":2, "for":BOTH, "cloth":"31312d",
		"colors":{"Chestnut":"6b3a22","Sand":"b39a76","Oxblood":"4f1c22"}},
	"wide_trousers": {"slot":"bottom", "title":"Wide trousers", "price":120, "for":BOTH, "cloth":"a07b68",
		"colors":{"Black":"2b2b2e","Cream":"d8cdb8","Olive":"626443","Slate":"596674"}},
	"joggers": {"slot":"bottom", "title":"Fleece joggers", "price":0, "for":BOTH, "cloth":"8f8f92",
		"colors":{"Black":"2d2d31","Navy":"2c3a58","Sand":"b9a88b"}},
	"straight_jeans": {"slot":"bottom", "title":"Straight jeans", "price":140, "for":BOTH, "cloth":"4d7296", "keep":Vector2(.45,.85),
		"colors":{"Indigo":"26365a","Washed black":"37383d","Ecru":"cfc5b0"}},
	"cargo_trousers": {"slot":"bottom", "title":"Cargo trousers", "price":150, "for":BOTH, "cloth":"5d6240",
		"colors":{"Black":"2c2d2e","Khaki":"9b8a68","Steel":"5b656e"}},
	# What the Studio characters came with, for people of one's own (person.gd).
	"white_tee": {"slot":"top", "title":"White T-shirt", "price":0, "person":true, "for":["female"], "tuck":{"female":.565}, "cloth":"e6e3e0",
		"colors":{"Black":"2a2a2d","Rose":"d79aa0","Sky":"9fbcd8","Olive":"6d7250"}},
	"teal_tee": {"slot":"top", "title":"Teal T-shirt", "price":0, "person":true, "for":["male"], "tuck":{"male":.478}, "cloth":"4b6b78",
		"colors":{"White":"e6e3e0","Black":"2a2a2d","Rust":"9c4f31","Olive":"5f6446"}},
	"black_jeans": {"slot":"bottom", "title":"Washed black jeans", "price":0, "person":true, "for":["female"], "cloth":"3a3b3e",
		"colors":{"Indigo":"2c3d62","Light wash":"86a3bf","Ecru":"cfc5b0"}},
	"indigo_jeans": {"slot":"bottom", "title":"Dark indigo jeans", "price":0, "person":true, "for":["male"], "cloth":"262a38",
		"colors":{"Washed black":"37383d","Mid blue":"4d7296","Ecru":"cfc5b0"}},
	"white_sneakers": {"slot":"shoes", "title":"White trainers", "price":0, "person":true, "for":["female"], "cloth":"dcdad8",
		"colors":{"Black":"2b2b2e","Blush":"d9a6a4","Navy":"2a3a5e"}},
	"court_sneakers": {"slot":"shoes", "title":"Court trainers", "price":0, "person":true, "for":["male"], "cloth":"d4d2d0",
		"colors":{"Black":"2b2b2e","Forest":"33523f","Navy":"2a3a5e"}},
	# The first clothes for bare arms and legs. bare: the legs show, so boots keep their shaft.
	# lined: a dark lining instead of the light base layer.
	# skin: a lower neckline of its own, so the top half of the base layer is not drawn. whole: worn without anything in the bottom slot; legs: it has trouser legs of its own.
	"loafers": {"slot":"shoes", "title":"Leather loafers", "price":140, "person":true, "for":BOTH, "cloth":"663825", "keep":Vector2(.6,.95),
		"colors":{"Black":"26242a","Oxblood":"5a1c22","Navy":"26304a"}},
	"runners": {"slot":"shoes", "title":"Running shoes", "price":130, "person":true, "for":BOTH, "cloth":"7c798b", "keep":Vector2(.3,.5),
		"colors":{"Black":"2a2b30","Sage":"8fa58a","Sand":"c9b79a"}},
	"oxfords": {"slot":"shoes", "title":"Laced dress shoes", "price":180, "level":2, "person":true, "for":BOTH, "cloth":"202329",
		"colors":{"Cognac":"8a4a26","Oxblood":"561a22","Ivory":"d8cdb8"}},
	"high_tops": {"slot":"shoes", "title":"Canvas high-tops", "price":0, "person":true, "for":BOTH, "cloth":"c68a47", "keep":Vector2(.25,.45),
		"colors":{"Black":"2a2a2e","Brick":"9c3f33","Navy":"28365e","Mint":"8fbfae"}},
	"hiking_boots": {"slot":"shoes", "title":"Hiking boots", "price":170, "person":true, "for":BOTH, "cloth":"99794f", "keep":Vector2(.35,.6),
		"colors":{"Black":"2c2b2e","Grey":"7c7f84","Moss":"5d6444"}},
	"ballet_flats": {"slot":"shoes", "title":"Strap flats", "price":80, "person":true, "for":["female"], "cloth":"a76f69",
		"colors":{"Black":"2b282c","Red":"a02c34","Cream":"e2d5bf","Emerald":"1d6a50"}},
	"knee_boots": {"slot":"shoes", "title":"Riding boots", "tall":{"female":.236,"male":.196}, "price":290, "level":2, "person":true, "for":BOTH, "cloth":"824727",
		"colors":{"Black":"262327","Chestnut":"5a2f20","Burgundy":"5a2028"}},
	"ribbed_top": {"slot":"top", "title":"Ribbed sleeveless top", "price":0, "person":true, "for":BOTH, "tuck":{"female":.561,"male":.484}, "cloth":"cfbfae",
		"colors":{"White":"e9e6e1","Black":"29292c","Terracotta":"b0593d","Sage":"94a487"}},
	"denim_shorts": {"slot":"bottom", "title":"Denim shorts", "price":80, "bare":true, "person":true, "for":BOTH, "cloth":"5f82a8", "keep":Vector2(.5,.9),
		"colors":{"Indigo":"2a3a5c","Washed black":"3a3b40","Ecru":"d3cab6"}},
	"chino_shorts": {"slot":"bottom", "title":"Chino shorts", "price":0, "bare":true, "person":true, "for":BOTH, "cloth":"c4b28e",
		"colors":{"Navy":"2a3652","Olive":"62674a","Brick":"9a4f3c"}},
	"pleated_skirt": {"slot":"bottom", "title":"Pleated skirt", "price":130, "bare":true, "lined":true, "person":true, "for":["female"], "cloth":"3a4a5c",
		"colors":{"Black":"27272a","Camel":"b08a5c","Bordeaux":"64242f","Red tartan":"7a2c2c","Grey tartan":"85868c"},
		"prints":{"Red tartan":"tartan_red","Grey tartan":"tartan_grey"}},
	"summer_dress": {"slot":"top", "title":"Summer dress", "price":240, "lined":true, "level":2, "person":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"c45448", "keep":Vector2(.45,.8),
		"colors":{"Cornflower":"5673b4","Marigold":"d39a35","Forest":"33593f","Black":"2a2a2e"}},
	# Fitted by tools/fit_person.py for people of one's own. set: the collection it belongs to.
	"velvet_jacket": {"slot":"top", "title":"Velvet dinner jacket", "price":540, "set":"party", "person":true, "for":BOTH, "tuck":{"female":.56,"male":.50}, "cloth":"560830", "keep":Vector2(.55,.9),
		"colors":{"Midnight":"1b2450","Emerald":"0f4a36","Black":"202024"}},
	"sequin_dress": {"slot":"top", "title":"Sequin cocktail dress", "price":620, "set":"party", "lined":true, "skin":true, "person":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"08796f",
		"colors":{"Ruby":"7c1026","Midnight":"1c2560","Gold":"b08a3a","Silver":"9aa0aa"}},
	"satin_shirt": {"slot":"top", "title":"Satin evening shirt", "price":280, "set":"party", "skin":true, "person":true, "for":BOTH, "tuck":{"female":.56,"male":.49}, "cloth":"c4a189",
		"colors":{"Black":"232326","Emerald":"14594a","Burgundy":"6a1c30","Ice blue":"a8c0d6"}},
	"brocade_top": {"slot":"top", "title":"Brocade evening top", "price":300, "set":"party", "skin":true, "person":true, "for":["female"], "tuck":{"female":.565}, "cloth":"142c98", "keep":Vector2(.5,.8),
		"colors":{"Wine":"5a1530","Forest":"12402e","Black":"202026"}},
	"satin_skirt": {"slot":"bottom", "title":"Satin midi skirt", "price":260, "set":"party", "bare":true, "lined":true, "person":true, "for":["female"], "cloth":"a24027",
		"colors":{"Champagne":"cdb08c","Emerald":"15604c","Black":"242428","Plum":"5a2348"}},
	"evening_gown": {"slot":"top", "title":"Draped evening gown", "price":860, "set":"party", "lined":true, "skin":true, "person":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"630a21",
		"colors":{"Midnight":"1d2752","Emerald":"135543","Black":"26262a","Silver blue":"8ea3bb"}},
	"tuxedo_trousers": {"slot":"bottom", "title":"Pressed evening trousers", "price":240, "set":"party", "person":true, "for":BOTH, "cloth":"2b2c2c",
		"colors":{"Midnight":"232c48","Burgundy":"4e1a28","Ivory":"d9d0bd","Slate":"5b6470"}},
	"waistcoat_shirt": {"slot":"top", "title":"Waistcoat and shirt", "price":380, "set":"party", "closed":true, "person":true, "for":BOTH, "tuck":{"female":.56,"male":.49}, "cloth":"043140", "keep":Vector2(.42,.7),
		"colors":{"Charcoal":"35363b","Burgundy":"551a2a","Camel":"a07a4e"}},
	"flannel_shirt": {"slot":"top", "title":"Checked flannel shirt", "price":0, "set":"everyday", "closed":true, "person":true, "for":BOTH, "tuck":{"female":.555,"male":.485}, "cloth":"a82e2a", "keep":Vector2(.75,1.25),
		"colors":{"Forest":"2f5a3c","Navy":"2f4576","Ochre":"b07a2c"}},
	"chunky_cardigan": {"slot":"top", "title":"Chunky cardigan", "price":170, "set":"everyday", "person":true, "for":BOTH, "tuck":{"female":.555,"male":.485}, "cloth":"b86b22", "keep":Vector2(.5,.9),
		"colors":{"Oat":"cdbda0","Forest":"40604a","Berry":"7d2b46","Grey":"7d8087"}},
	"flared_jeans": {"slot":"bottom", "title":"Flared jeans", "price":160, "set":"everyday", "person":true, "for":BOTH, "cloth":"28445d", "keep":Vector2(.5,.9),
		"colors":{"Indigo":"26365a","Washed black":"37383d","Ecru":"cfc5b0"}},
	"corduroy_skirt": {"slot":"bottom", "title":"Button corduroy skirt", "price":150, "set":"everyday", "bare":true, "lined":true, "person":true, "for":["female"], "cloth":"7c3d14",
		"colors":{"Bottle green":"2c4a38","Plum":"5a2b48","Navy":"2c3858"}},
	"shirt_dress": {"slot":"top", "title":"Striped shirt dress", "price":270, "set":"everyday", "closed":true, "lined":true, "person":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"6b94e6",
		"colors":{"Coral":"d9705c","Sage":"7c9a78","Charcoal":"4c4e55"}},
	"denim_skirt": {"slot":"bottom", "title":"Denim button skirt", "price":0, "set":"everyday", "bare":true, "lined":true, "person":true, "for":["female"], "cloth":"3e5d80", "keep":Vector2(.45,.85),
		"colors":{"Washed black":"37383d","Ecru":"cfc5b0","Forest":"3a5546"}},
	"dungarees": {"slot":"top", "title":"Dungarees and shirt", "price":250, "set":"everyday", "legs":true, "closed":true, "person":true, "whole":true, "for":BOTH, "tuck":{"female":9.0,"male":9.0}, "cloth":"23405f", "keep":Vector2(.4,.75),
		"colors":{"Washed black":"303136","Olive":"545a38","Rust":"8a4527","Ecru":"b9ad92"}},
	"polo_shirt": {"slot":"top", "title":"Knitted polo", "price":120, "set":"everyday", "closed":true, "skin":true, "person":true, "for":BOTH, "tuck":{"female":.545,"male":.475}, "cloth":"d2c4a6",
		"colors":{"Navy stripe":"5a6580","Retro stripe":"a8805a","Bottle green":"24473a","Black":"29292c","Terracotta":"b0603f"},
		"prints":{"Navy stripe":"stripe_navy","Retro stripe":"retro"}},
	"parka": {"slot":"top", "title":"Winter parka", "price":420, "level":4, "set":"winter", "closed":true, "person":true, "for":BOTH, "tuck":{"female":.50,"male":.43}, "cloth":"4e5a28", "keep":Vector2(.35,.6),
		"colors":{"Black":"26272a","Navy":"26314e","Sand":"b79f74","Burgundy":"5a1f2c"}},
	"aviator_jacket": {"slot":"top", "title":"Shearling aviator jacket", "price":480, "set":"winter", "person":true, "for":BOTH, "tuck":{"female":.553,"male":.485}, "cloth":"4a3630", "keep":Vector2(.35,.6),
		"colors":{"Black":"27272a","Cognac":"8a4f2a","Forest":"33463a"}},
	"ski_suit": {"slot":"top", "title":"Retro ski suit", "price":540, "set":"winter", "legs":true, "closed":true, "person":true, "whole":true, "for":BOTH, "tuck":{"female":9.0,"male":9.0}, "cloth":"be3e34", "keep":Vector2(.5,.9),
		"colors":{"Turquoise":"2a8f92","Sun yellow":"d8a02c","Violet":"6a4a9a","Forest":"2f6248"}},
	"fur_coat": {"slot":"top", "title":"Fake fur coat", "price":740, "set":"winter", "person":true, "for":BOTH, "tuck":{"female":.545,"male":.475}, "cloth":"9e7048",
		"colors":{"Snow":"e4ddd2","Black":"2a282a","Silver":"9a9ba2","Rose":"c08088"}},
	"knit_dress": {"slot":"top", "title":"Roll neck knit dress", "price":290, "set":"winter", "closed":true, "lined":true, "person":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"c9ab86",
		"colors":{"Charcoal":"46474c","Forest":"3f5a47","Berry":"7d2b46","Ivory":"e4dccb"}},
	"quilted_vest": {"slot":"top", "title":"Quilted vest and sweater", "price":280, "set":"winter", "closed":true, "person":true, "for":BOTH, "tuck":{"female":.55,"male":.48}, "cloth":"b8822c", "keep":Vector2(.6,.95),
		"colors":{"Moss":"5a6240","Navy":"2a3654","Brick":"8c4030","Black":"2a2b2e"}},
	"corduroy_trousers": {"slot":"bottom", "title":"Corduroy trousers", "price":150, "set":"winter", "person":true, "for":BOTH, "cloth":"7a4426",
		"colors":{"Bottle green":"2f4a3a","Sand":"b39a72","Navy":"2c3858","Plum":"57304a"}},
	"camp_shirt": {"slot":"top", "title":"Holiday shirt", "price":110, "set":"summer", "skin":true, "person":true, "for":BOTH, "tuck":{"female":.55,"male":.48}, "cloth":"d9cfbd",
		"colors":{"Hibiscus":"2f6a72","Daisies":"d9785a","Resort stripe":"a8b8a8","Sage":"94a487","Black":"2a2a2d"},
		"prints":{"Hibiscus":"hibiscus","Daisies":"daisies","Resort stripe":"resort"}},
	"sun_dress": {"slot":"top", "title":"Tiered summer dress", "price":260, "set":"summer", "lined":true, "skin":true, "person":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"e5d9c5",
		"colors":{"Poppies":"e0b9a6","Meadow":"4a6288","Terracotta":"b86a4a","Black":"2a2a2e"},
		"prints":{"Poppies":"poppies","Meadow":"meadow"}},
	"swim_shorts": {"slot":"bottom", "title":"Swim shorts", "price":70, "set":"summer", "bare":true, "person":true, "for":BOTH, "cloth":"018ab9", "keep":Vector2(.4,.7),
		"colors":{"Palm leaves":"2f6a68","Surf stripe":"e0b080","Coral":"d9705c","Black":"2a2a2d"},
		"prints":{"Palm leaves":"palms","Surf stripe":"surf"}},
	"swimsuit": {"slot":"top", "title":"Sport swimsuit", "price":100, "set":"summer", "lined":true, "skin":true, "person":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"112871",
		"colors":{"Black":"26262a","Cherry":"a3233a","Emerald":"16705a","Tangerine":"d9692a"}},
	"linen_trousers": {"slot":"bottom", "title":"Linen trousers", "price":130, "set":"summer", "person":true, "for":BOTH, "cloth":"ae9a80",
		"colors":{"White":"e6e0d4","Sage":"94a487","Terracotta":"b0694a","Indigo":"34466a"}},
	"linen_vest": {"slot":"top", "title":"Linen waistcoat", "price":150, "set":"summer", "skin":true, "person":true, "for":BOTH, "tuck":{"female":.565,"male":.495}, "cloth":"a58860", "keep":Vector2(.4,.7),
		"colors":{"White":"e6e0d4","Sage":"94a487","Terracotta":"b0694a","Indigo":"34466a"}},
	"wrap_skirt": {"slot":"bottom", "title":"Wrap skirt", "price":100, "set":"summer", "bare":true, "lined":true, "person":true, "for":["female"], "cloth":"e2504e",
		"colors":{"Lagoon flowers":"b8c0b4","Navy dots":"4a5674","White":"e6e0d4","Black":"2a2a2d"},
		"prints":{"Lagoon flowers":"lagoon","Navy dots":"dots"}},
	"big_tee": {"slot":"top", "title":"Oversized T-shirt", "price":0, "set":"sport", "person":true, "closed":true, "for":BOTH, "tuck":{"female":.54,"male":.47}, "cloth":"dcd2c0",
		"colors":{"Sunset":"4a3a58","Orbit":"d4d0c8","Tie-dye":"c08aa0","Breton":"a0a4ac","Black":"29292c","Moss":"5c6343"},
		"prints":{"Sunset":"sunset","Orbit":"orbit","Tie-dye":"tiedye","Breton":"breton"}},
	"sculpt_top": {"slot":"top", "title":"Sculpted rib top", "price":120, "set":"party", "skin":true, "person":true, "for":["female"], "tuck":{"female":.608}, "cloth":"232325",
		"colors":{"Cream":"e6ddcf","Wine":"5c2433","Sage":"7f8f78","Cocoa":"5b4033"}},
	"skinny_jeans": {"slot":"bottom", "tight":true, "title":"Sculpted skinny jeans", "price":140, "set":"party", "person":true, "for":["female"], "cloth":"5a80b0", "keep":Vector2(.45,.85),
		"colors":{"Washed black":"3a3b40","Ecru":"d8cfbd","Indigo":"2a3a5c"}},
	"sleeveless_hoodie": {"slot":"top", "title":"Sleeveless hoodie", "price":160, "set":"sport", "skin":true, "person":true, "for":["male"], "tuck":{"male":.50}, "cloth":"3a3a3e",
		"colors":{"Black":"202024","Sand":"b9a68a","Wine":"5a2833","Olive":"5c6248"}},
	"ripped_jeans": {"slot":"bottom", "title":"Ripped slim jeans", "price":150, "set":"sport", "person":true, "for":["male"], "cloth":"5f7ea6", "keep":Vector2(.45,.85),
		"colors":{"Washed black":"3a3b40","Indigo":"2a3a5c","Stone":"a9b4bf"}},
	"leggings": {"slot":"bottom", "tight":true, "title":"Sports leggings", "price":80, "set":"sport", "person":true, "for":BOTH, "cloth":"2c2e36", "keep":Vector2(9,10),
		"colors":{"Plum":"57304a","Forest":"2c4a3c","Cobalt":"2a4a9a","Clay":"9c5a44"}},
	"sports_top": {"slot":"top", "title":"Training top", "price":60, "set":"sport", "skin":true, "person":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"2c2e36", "keep":Vector2(9,10),
		"colors":{"Plum":"57304a","Forest":"2c4a3c","Cobalt":"2a4a9a","Clay":"9c5a44"}},
	"track_trousers": {"slot":"bottom", "title":"Retro track trousers", "price":110, "set":"sport", "person":true, "for":BOTH, "cloth":"a44214", "keep":Vector2(.4,.75),
		"colors":{"Bottle green":"1f5240","Cobalt":"2a4a9a","Burgundy":"6a2034","Black":"29292c"}},
	"track_jacket": {"slot":"top", "title":"Retro track jacket", "price":170, "set":"sport", "closed":true, "person":true, "for":BOTH, "tuck":{"female":.56,"male":.49}, "cloth":"ae4e14", "keep":Vector2(.4,.75),
		"colors":{"Bottle green":"1f5240","Cobalt":"2a4a9a","Burgundy":"6a2034","Black":"29292c"}},
	"windbreaker": {"slot":"top", "title":"Colour-block windbreaker", "price":170, "set":"sport", "closed":true, "person":true, "for":BOTH, "tuck":{"female":.55,"male":.48}, "cloth":"227a78", "keep":Vector2(.4,.75),
		"colors":{"Navy":"26345c","Cream":"d8cfbc","Black":"29292c","Coral":"c8584a"}},
	"baggy_jeans": {"slot":"bottom", "title":"Baggy cargo jeans", "price":140, "set":"sport", "person":true, "for":BOTH, "cloth":"5f6d82",
		"colors":{"Washed black":"35363b","Sand":"b49c78","Olive":"5a6044","Pale blue":"93a9c4"}},
	"suit_jacket": {"slot":"top", "title":"Formal suit jacket", "price":380, "level":4, "set":"work", "person":true, "for":BOTH, "tuck":{"female":.555,"male":.485}, "cloth":"848381", "keep":Vector2(.12,.18),
		"colors":{"Navy":"26304a","Charcoal":"3a3b40","Camel":"a98456","Forest":"2c4538"}},
	"pencil_skirt": {"slot":"bottom", "title":"Pencil skirt", "price":130, "set":"work", "bare":true, "lined":true, "person":true, "for":["female"], "cloth":"73777d",
		"colors":{"Navy":"26304a","Charcoal":"3a3b40","Camel":"a98456","Burgundy":"5e2230"}},
	"jumpsuit": {"slot":"top", "title":"Crossover jumpsuit", "price":280, "set":"work", "legs":true, "skin":true, "person":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"3a5296",
		"colors":{"Black":"26262a","Emerald":"14563f","Berry":"7c2348","Ivory":"ded5c4"}},
	"chef_jacket": {"slot":"top", "title":"Chef jacket", "price":150, "set":"work", "closed":true, "person":true, "for":BOTH, "tuck":{"female":.54,"male":.47}, "cloth":"cdccc7",
		"colors":{"Black":"2a2a2d","Slate":"56636f","Brick":"8e4234"}},
	"pyjama_trousers": {"slot":"bottom", "title":"Pyjama trousers", "price":60, "set":"special", "person":true, "for":BOTH, "cloth":"4a648e", "keep":Vector2(.5,.85),
		"colors":{"Burgundy":"6e2a3a","Bottle green":"23503f","Lilac":"9a86b8","Charcoal":"3b3c42"}},
	"pyjama_shirt": {"slot":"top", "title":"Pyjama shirt", "price":70, "set":"special", "skin":true, "person":true, "for":BOTH, "tuck":{"female":.54,"male":.47}, "cloth":"4a648e", "keep":Vector2(.5,.85),
		"colors":{"Burgundy":"6e2a3a","Bottle green":"23503f","Lilac":"9a86b8","Charcoal":"3b3c42"}},
	"long_tunic": {"slot":"top", "title":"Festive long tunic", "price":560, "set":"special", "closed":true, "person":true, "for":BOTH, "tuck":{"female":.31,"male":.27}, "cloth":"1a5232", "keep":Vector2(.55,.9),
		"colors":{"Midnight":"1b2450","Wine":"5c1c30","Ivory":"d8cdb6","Black":"222226"}},
	"wedding_gown": {"slot":"top", "title":"Lace wedding gown", "price":920, "set":"special", "lined":true, "skin":true, "person":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"d9d0bf",
		"colors":{"Blush":"d9a8a0","Champagne":"c9ad80","Ice blue":"a9bccb","Black":"26262a"}},
	"dressing_gown": {"slot":"top", "title":"Terry bathrobe", "price":120, "set":"special", "skin":true, "person":true, "for":BOTH, "tuck":{"female":.31,"male":.27}, "cloth":"965b67",
		"colors":{"White":"d8d4cc","Navy":"2a3558","Sage":"7f9478","Charcoal":"3d3e44"}}}
## Tints for the Studio characters' own hair (key "hair" in the dyes).
const HAIR := {"Jet":"17161a","Chestnut":"6b3d22","Copper":"a5512a","Honey":"b98a4e","Platinum":"ddd2bd","Silver":"a7abb3","Rose":"cf6f8d","Teal":"1f8688","Violet":"6d47a8"}
const HAIR_CLOTH := {"female":"322218","male":"2a241e"}
## Boots go inside separate trousers: above this height they are left out.
const SHAFT := {"female":.078, "male":.070}
## tight: legs so close that boots go over them; tall: up to here they then end inside.
const EMPTY := {"top":"", "bottom":"", "shoes":""}
## Under a top everything lies this much deeper, so a thigh or a bent waist does
## not come through it. Coats, which fall over moving legs, need more.
const SLIM := {"short":.006, "long":.012}
const ArmRoom := preload("res://actor/arm_room.gd")
static var _bodies := {}
static var _dyed := {}

## Colour choices, one per garment id and one for "hair". The original is not stored.
static func sanitize_dyes(value: Variant) -> Dictionary:
	var result := {}
	if value is Dictionary:
		for id: Variant in value:
			if id is String and value[id] is String and value[id] in palette(id):
				result[id] = value[id]
	return result

static func palette(id: String) -> Dictionary:
	return HAIR if id == "hair" else ITEMS.get(id,{}).get("colors",{})

static func _rgb(hex: String) -> Vector3:
	var color := Color(hex)
	return Vector3(color.r,color.g,color.b)

## The garment's material in another colour, or null for the original.
static func dyed(id: String, original: Material, color: String) -> Material:
	if not color in palette(id) or not original is BaseMaterial3D:
		return null
	# By file, not by object: garments are unloaded and come back as new objects, and
	# every visit to a district then added a material that was never freed.
	var key: String = id+":"+color+":"+original.albedo_texture.resource_path
	if not _dyed.has(key):
		var made := ShaderMaterial.new()
		made.shader = preload("res://actor/cloth.gdshader")
		made.set_shader_parameter("albedo",original.albedo_texture)
		made.set_shader_parameter("surface",original.roughness_texture)
		made.set_shader_parameter("relief",original.normal_texture)
		made.set_shader_parameter("cloth",_rgb(ITEMS[id].cloth))
		made.set_shader_parameter("dye",_rgb(ITEMS[id].colors[color]))
		made.set_shader_parameter("keep",ITEMS[id].get("keep",Vector2(9,10)))
		if color in ITEMS[id].get("prints",{}): # a painted pattern (tools/print_cloth.py) is shown as it is
			made.set_shader_parameter("albedo",load("res://assets/garments/%s_print_%s.jpg"%[id,ITEMS[id].prints[color]]))
			made.set_shader_parameter("keep",Vector2(-2,-1))
		_dyed[key] = made
	return _dyed[key]

## person: true for a person of one's own, who can wear everything made for the
## body; the Studio characters keep to clothes that cover what is modelled in.
static func choices(slot: String, model: String, person := false) -> Array:
	var result := [""]
	for id: String in ITEMS:
		if ITEMS[id].slot == slot and wearable(id,model,person):
			result.append(id)
	return result

static func wearable(id: String, model: String, person: bool) -> bool:
	return model in ITEMS[id]["for"] and (person or not ITEMS[id].has("person"))

static func sanitize(value: Variant) -> Dictionary:
	var result := EMPTY.duplicate()
	if value is Dictionary:
		for slot: String in EMPTY:
			var id: Variant = value.get(slot,"")
			if id is String and ITEMS.has(id) and ITEMS[id].slot == slot:
				result[slot] = id
	return result

static func worn_ids(model: String, wanted: Dictionary, person := false) -> Array[String]:
	var worn: Array[String] = []
	for slot: String in EMPTY:
		if wanted.get(slot,"") in choices(slot,model,person) and wanted.get(slot,"") != "":
			if slot == "bottom" and not worn.is_empty() and ITEMS[worn[0]].has("whole"):
				continue
			worn.append(wanted[slot])
	return worn

## Dresses the character and returns the garments that have a seated shape
## (blend shape 0), which local_avatar.gd blends in while sitting.
static func apply(root: Node3D, model: String, wanted: Dictionary, dyes := {}) -> Array:
	var body: MeshInstance3D
	for item: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if item.has_meta("garment"):
			item.get_parent().remove_child(item)
			item.free()
		elif item.skin and not item.has_meta("strap") and item.get_meta("part","body") == "body":
			body = item
	if not body:
		return []
	# A person of one's own (person.gd) comes already undressed there; a Studio
	# character still has to take off what is modelled in.
	var person := body.has_meta("part")
	var worn := worn_ids(model,wanted,person)
	if not person:
		if not body.has_meta("whole"):
			body.set_meta("whole",body.mesh)
		body.material_override = _hair(model,body.get_meta("whole").surface_get_material(0),dyes.get("hair",""))
		body.mesh = _uncovered(body.get_meta("whole"),model,worn)
	var over := _hem(model,worn[0]) if not worn.is_empty() and ITEMS[worn[0]].slot == "top" else 9.0
	if over < 9.0:
		body.mesh = _slimmer("%s%s+%s"%["own:" if person else "",model,"+".join(worn)],body.mesh,over,model)
	var drapes := []
	var meshes := [body.mesh] if person else [] # bare hips and thighs count as well
	for id in worn:
		var scene := (load("res://assets/garments/%s_%s.glb"%[model,id]) as PackedScene).instantiate()
		var source := scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var cloth := MeshInstance3D.new()
		cloth.name = "Garment_"+id
		cloth.set_meta("garment",id)
		cloth.mesh = _tucked(source.mesh,id,ITEMS[worn[0]].tuck[model],model) if ITEMS[id].slot == "bottom" and ITEMS[worn[0]].slot == "top" else source.mesh
		if cloth.mesh.get_surface_count() == 0: # shorts that end above the hem of a long coat
			cloth.free()
			scene.free()
			continue
		if ITEMS[id].slot == "shoes" and (wanted.get("bottom","") in worn and not (ITEMS[wanted.bottom].has("bare") or ITEMS[wanted.bottom].has("tight")) or ITEMS[worn[0]].has("legs")):
			cloth.mesh = _tucked(source.mesh,id,SHAFT[model],model,false)
		if person and ITEMS[id].has("lined"):
			cloth.mesh = _wider(cloth.mesh,"%s:%s"%[model,id],FLARE.get(body.get_node(body.skeleton).get_meta("shape",""),0.0))
		if over < 9.0 and ITEMS[id].slot == "bottom":
			cloth.mesh = _slimmer("%s:%s<%s"%[model,id,worn[0]],cloth.mesh,over,model)
		if ITEMS[id].has("tight") and ITEMS.get(wanted.get("shoes",""),{}).has("tall"):
			cloth.mesh = _booted(cloth.mesh,id,ITEMS[wanted.shoes].tall[model],model)
		if ITEMS[id].slot != "shoes":
			meshes.append(cloth.mesh)
		cloth.skin = body.skin if person else source.skin # the body's own carries the figure
		cloth.material_override = dyed(id,source.mesh.surface_get_material(0),dyes.get(id,""))
		body.get_parent().add_child(cloth)
		cloth.transform = body.transform
		cloth.skeleton = body.skeleton
		if cloth.mesh.get_blend_shape_count() > 0:
			drapes.append(cloth)
		scene.free()
	ArmRoom.fit(body.get_node(body.skeleton) as Skeleton3D,body,meshes)
	return drapes

## Room between a skirt and fuller thighs, which move more: outwards at the hem.
const FLARE := {"plus":.024, "curvy":.012, "athletic":.006}
static func _wider(whole: Mesh, id: String, amount: float) -> Mesh:
	var key := "wide:%s:%.3f"%[id,amount]
	if amount == 0.0:
		return whole
	if _bodies.has(key):
		return _bodies[key]
	var arrays := whole.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var off := Vector3(points[i].x+.012,0,points[i].z)
		points[i] += off.normalized()*amount*(1.4 if off.x > 0.0 else 1.0)*smoothstep(.55,.36,points[i].y)
	arrays[Mesh.ARRAY_VERTEX] = points
	return _rebuilt(key,whole,arrays,arrays[Mesh.ARRAY_INDEX])

## The height of a top's lower edge.
static func _hem(model: String, id: String) -> float:
	var key := "hem:%s:%s"%[model,id]
	if not _bodies.has(key):
		var scene := (load("res://assets/garments/%s_%s.glb"%[model,id]) as PackedScene).instantiate()
		_bodies[key] = (scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh.get_aabb().position.y
		scene.free()
	return _bodies[key]

## What lies under the top, a little thinner. Not the hair, which falls over it.
static func _slimmer(key: String, whole: Mesh, hem: float, model: String) -> Mesh:
	key = "slim:"+key
	if _bodies.has(key):
		return _bodies[key]
	var tall := 1.0 if model == "female" else .945
	var most: float = SLIM.long if hem < .45 else SLIM.short
	var arrays := whole.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		var p := points[i]
		if p.y > hem and absf(p.z) < .17 and (p.y < .64*tall or p.x > .0):
			points[i] = p-normals[i]*most*smoothstep(hem+.01,hem+.05,p.y)*(1.0-smoothstep(.70*tall,.74*tall,p.y))
	arrays[Mesh.ARRAY_VERTEX] = points
	return _rebuilt(key,whole,arrays,arrays[Mesh.ARRAY_INDEX])

## The body's own material with only the hair in another colour (tools/hair_mask.py).
static func _hair(model: String, original: Material, color: String) -> Material:
	if not color in HAIR or not model in HAIR_CLOTH or not original is BaseMaterial3D:
		return null
	var key := "hair:"+model+":"+color
	if not _dyed.has(key):
		var made := ShaderMaterial.new()
		made.shader = preload("res://actor/cloth.gdshader")
		made.set_shader_parameter("albedo",original.albedo_texture)
		made.set_shader_parameter("surface",original.roughness_texture)
		made.set_shader_parameter("relief",original.normal_texture)
		made.set_shader_parameter("region",load("res://assets/avatars/%s-hair.png"%model))
		made.set_shader_parameter("cloth",_rgb(HAIR_CLOTH[model]))
		made.set_shader_parameter("dye",_rgb(HAIR[color]))
		made.set_shader_parameter("depth",.55)
		_dyed[key] = made
	return _dyed[key]

## Without the triangles above a height; whole also drops those that cross it.
static func _tucked(whole: Mesh, id: String, height: float, model: String, crossing := true) -> Mesh:
	var key := "%s:%s@%.3f"%[model,id,height]
	if _bodies.has(key):
		return _bodies[key]
	var arrays := whole.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0,old.size(),3):
		var ys := [points[old[i]].y,points[old[i+1]].y,points[old[i+2]].y]
		if (ys.min() if crossing else ys.max()) < height:
			kept.append_array([old[i],old[i+1],old[i+2]])
	if crossing: # a straight edge: what is kept ends exactly at the height
		for i in kept:
			points[i].y = minf(points[i].y,height)
		arrays[Mesh.ARRAY_VERTEX] = points
	return _rebuilt(key,whole,arrays,kept)

## Close-fitting legs end inside a tall boot.
static func _booted(whole: Mesh, id: String, height: float, model: String) -> Mesh:
	var key := "boot:%s:%s@%.3f:%d"%[model,id,height,whole.get_instance_id()]
	if _bodies.has(key):
		return _bodies[key]
	var arrays := whole.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0,old.size(),3):
		if maxf(points[old[i]].y,maxf(points[old[i+1]].y,points[old[i+2]].y)) > height:
			kept.append_array([old[i],old[i+1],old[i+2]])
	return _rebuilt(key,whole,arrays,kept)

static func _rebuilt(key: String, whole: Mesh, arrays: Array, kept: PackedInt32Array) -> Mesh:
	arrays[Mesh.ARRAY_INDEX] = kept
	var result := ArrayMesh.new()
	if kept.is_empty():
		_bodies[key] = result
		return result
	if whole is ArrayMesh:
		result.blend_shape_mode = whole.blend_shape_mode
	for i in whole.get_blend_shape_count():
		result.add_blend_shape(whole.get_blend_shape_name(i))
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,whole.surface_get_blend_shape_arrays(0))
	result.surface_set_material(0,whole.surface_get_material(0))
	_bodies[key] = result
	return result

static func _uncovered(whole: Mesh, model: String, worn: Array[String]) -> Mesh:
	if worn.is_empty():
		return whole
	var key := model+"+"+"+".join(worn)
	if _bodies.has(key):
		return _bodies[key]
	var masks: Array[Image] = []
	for id in worn:
		masks.append((load("res://assets/garments/%s_%s_mask.png"%[model,id]) as Image))
	var arrays := whole.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0,old.size(),3):
		var c := (uv[old[i]]+uv[old[i+1]]+uv[old[i+2]])/3.0
		var hidden := false
		for mask in masks:
			var size := mask.get_size()
			if mask.get_pixel(clampi(int(fposmod(c.x,1)*size.x),0,size.x-1),clampi(int(fposmod(c.y,1)*size.y),0,size.y-1)).r > .5:
				hidden = true
				break
		if not hidden:
			kept.append_array([old[i],old[i+1],old[i+2]])
	return _rebuilt(key,whole,arrays,kept)

