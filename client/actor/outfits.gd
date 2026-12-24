extends RefCounted
## Whole outfits: the clothes of one whole person, worn by any other of the same body
## model (whole_mix.gd). "o_" and the name of who it was made on; who has a complete look
## (looks.gd) has its clothes as well. set: where the shop and the wardrobe show it.
const SETS := {"everyday":"Everyday","street":"Street","work":"At work","elegant":"Elegant","party":"Party","winter":"Winter","beach":"Beach","sport":"Sport","festive":"Festive"}
const ITEMS := {
	"o_amara":{"title":"Champagne wrap dress","slot":"outfit","for":["female"],"set":"elegant","price":0},
	"o_yuna":{"title":"Cream bomber and wide trousers","slot":"outfit","for":["female"],"set":"street","price":100},
	"o_selene":{"title":"Embroidered velvet coat","slot":"outfit","for":["female"],"set":"party","price":340},
	"o_noor":{"title":"Satin blouse and dark trousers","slot":"outfit","for":["female"],"set":"work","price":160},
	"o_mara":{"title":"Café apron","slot":"outfit","for":["female"],"set":"work","price":90},
	"o_lena":{"title":"Blue hoodie and jeans","slot":"outfit","for":["female"],"set":"everyday","price":80},
	"o_ines":{"title":"Camel blazer","slot":"outfit","for":["female"],"set":"work","price":210},
	"o_nadia":{"title":"Long coat and scarf","slot":"outfit","for":["female"],"set":"winter","price":260},
	"o_yuki":{"title":"Surf top and denim shorts","slot":"outfit","for":["female"],"set":"beach","price":110},
	"o_bea":{"title":"Linen shirt and trousers","slot":"outfit","for":["female"],"set":"everyday","price":140},
	"o_celeste":{"title":"Velvet dress","slot":"outfit","for":["female"],"set":"elegant","price":340},
	"o_ada":{"title":"Emerald sequin dress","slot":"outfit","for":["female"],"set":"party","price":340},
	"o_freya":{"title":"Ice-blue ski jacket","slot":"outfit","for":["female"],"set":"winter","price":170},
	"o_mei":{"title":"Jade silk jacket","slot":"outfit","for":["female"],"set":"festive","price":260},
	"o_lucia":{"title":"Ivory satin jumpsuit","slot":"outfit","for":["female"],"set":"elegant","price":400},
	"o_zuri":{"title":"Printed bomber and jeans","slot":"outfit","for":["female"],"set":"street","price":200},
	"o_hana":{"title":"Lilac hoodie and cargos","slot":"outfit","for":["female"],"set":"street","price":140},
	"o_ingrid":{"title":"White shirt and wool trousers","slot":"outfit","for":["female"],"set":"work","price":190},
	"o_carmen":{"title":"Swimsuit and wrap skirt","slot":"outfit","for":["female"],"set":"beach","price":180},
	"o_aisha":{"title":"Embroidered tunic","slot":"outfit","for":["female"],"set":"festive","price":240},
	"o_tess":{"title":"Tennis whites","slot":"outfit","for":["female"],"set":"sport","price":150},
	"o_dante":{"title":"Sleeveless hoodie and ripped jeans","slot":"outfit","for":["male"],"set":"street","price":0},
	"o_malik":{"title":"White puffer with fur collar","slot":"outfit","for":["male"],"set":"winter","price":180},
	"o_kai":{"title":"Night rider","slot":"outfit","for":["male"],"set":"street","price":220},
	"o_rio":{"title":"Tank top and shorts","slot":"outfit","for":["male"],"set":"beach","price":80},
	"o_leon":{"title":"Velvet blazer","slot":"outfit","for":["male"],"set":"elegant","price":320},
	"o_theo":{"title":"Big tee and headphones","slot":"outfit","for":["male"],"set":"street","price":120},
	"o_kofi":{"title":"Two-tone windbreaker","slot":"outfit","for":["male"],"set":"sport","price":130},
	"o_rafael":{"title":"Knitted cardigan","slot":"outfit","for":["male"],"set":"winter","price":150},
	"o_tomas":{"title":"Cable knit sweater","slot":"outfit","for":["male"],"set":"winter","price":140},
	"o_andre":{"title":"Wave shirt and white trousers","slot":"outfit","for":["male"],"set":"beach","price":160},
	"o_elio":{"title":"Open linen shirt","slot":"outfit","for":["male"],"set":"beach","price":120},
	"o_marcus":{"title":"Waistcoat and tie","slot":"outfit","for":["male"],"set":"work","price":240},
	"o_dario":{"title":"Grey suit with turtleneck","slot":"outfit","for":["male"],"set":"elegant","price":360},
	"o_owen":{"title":"Chef's jacket","slot":"outfit","for":["male"],"set":"work","price":130},
	"o_ravi":{"title":"Velvet festive coat","slot":"outfit","for":["male"],"set":"festive","price":340},
	"o_lars":{"title":"Star knit and padded vest","slot":"outfit","for":["male"],"set":"winter","price":190},
	"o_jamal":{"title":"Basketball kit","slot":"outfit","for":["male"],"set":"sport","price":130},
	"o_hiro":{"title":"Ivory dinner jacket","slot":"outfit","for":["male"],"set":"elegant","price":420},
	"o_diego":{"title":"Palm shirt and swim shorts","slot":"outfit","for":["male"],"set":"beach","price":120},
	"o_noah":{"title":"Varsity jacket","slot":"outfit","for":["male"],"set":"street","price":170}}

## Whose head cannot be without their own clothes: Finn's hood is all there is of his hair.
const STAYS := ["w_finn"]
static func fits(id: Variant, model: String, face := "") -> bool:
	return id is String and ITEMS.has(id) and model in ITEMS[id]["for"] and not face in STAYS
