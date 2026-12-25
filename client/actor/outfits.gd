extends RefCounted
## Whole outfits: the clothes of one whole person, worn by any other of the same body
## model (whole_mix.gd). "o_" and the name of who it was made on; who has a complete look
## (looks.gd) has its clothes as well. set: where the shop and the wardrobe show it.
## With slot "legs": the trousers and shoes of people whose upper clothes are not lent. The
## trousers of every outfit can also go under other clothes (whole_legs.gd); lower is what
## they are called there.
const SETS := {"everyday":"Everyday","street":"Street","work":"At work","elegant":"Elegant","party":"Party","winter":"Winter","beach":"Beach","sport":"Sport","trousers":"Trousers","festive":"Festive"}
const ITEMS := {
	"o_bella":{"title":"Skinny jeans and heeled boots","slot":"legs","for":["female"],"set":"trousers","price":0},
	"o_salome":{"title":"Running leggings","slot":"legs","for":["female"],"set":"trousers","price":60},
	"o_scarlet":{"title":"Red leather trousers","slot":"legs","for":["female"],"set":"trousers","price":130},
	"o_amara":{"title":"Champagne wrap dress","slot":"outfit","for":["female"],"set":"elegant","price":0},
	"o_yuna":{"title":"Cream bomber and wide trousers","lower":"Wide trousers and trainers","slot":"outfit","for":["female"],"set":"street","price":100},
	"o_selene":{"title":"Embroidered velvet coat","slot":"outfit","for":["female"],"set":"party","price":340},
	"o_noor":{"title":"Satin blouse and dark trousers","lower":"Dark trousers and boots","slot":"outfit","for":["female"],"set":"work","price":160},
	"o_mara":{"title":"Café apron","lower":"Brown wide trousers","slot":"outfit","for":["female"],"set":"work","price":90},
	"o_lena":{"title":"Blue hoodie and jeans","lower":"Blue jeans and sneakers","slot":"outfit","for":["female"],"set":"everyday","price":80},
	"o_ines":{"title":"Camel blazer","lower":"Black trousers and ankle boots","slot":"outfit","for":["female"],"set":"work","price":210},
	"o_nadia":{"title":"Long coat and scarf","lower":"Dark skinny jeans and boots","slot":"outfit","for":["female"],"set":"winter","price":260},
	"o_yuki":{"title":"Surf top and denim shorts","lower":"Denim shorts, barefoot","slot":"outfit","for":["female"],"set":"beach","price":110},
	"o_bea":{"title":"Linen shirt and trousers","lower":"Linen trousers","slot":"outfit","for":["female"],"set":"everyday","price":140},
	"o_celeste":{"title":"Velvet dress","slot":"outfit","for":["female"],"set":"elegant","price":340},
	"o_ada":{"title":"Emerald sequin dress","slot":"outfit","for":["female"],"set":"party","price":340},
	"o_freya":{"title":"Ice-blue ski jacket","lower":"White ski trousers and boots","slot":"outfit","for":["female"],"set":"winter","price":170},
	"o_mei":{"title":"Jade silk jacket","lower":"Black wide trousers","slot":"outfit","for":["female"],"set":"festive","price":260},
	"o_lucia":{"title":"Ivory satin jumpsuit","lower":"Satin wide trousers","slot":"outfit","for":["female"],"set":"elegant","price":400},
	"o_zuri":{"title":"Printed bomber and jeans","lower":"Light jeans and trainers","slot":"outfit","for":["female"],"set":"street","price":200},
	"o_hana":{"title":"Lilac hoodie and cargos","lower":"Grey cargo trousers","slot":"outfit","for":["female"],"set":"street","price":140},
	"o_ingrid":{"title":"White shirt and wool trousers","lower":"Pleated wool trousers","slot":"outfit","for":["female"],"set":"work","price":190},
	"o_carmen":{"title":"Swimsuit and wrap skirt","lower":"Flower wrap skirt","slot":"outfit","for":["female"],"set":"beach","price":180},
	"o_aisha":{"title":"Embroidered tunic","lower":"Loose linen trousers","slot":"outfit","for":["female"],"set":"festive","price":240},
	"o_tess":{"title":"Tennis whites","lower":"Tennis skirt and trainers","slot":"outfit","for":["female"],"set":"sport","price":150},
	"o_dante":{"title":"Sleeveless hoodie and ripped jeans","lower":"Ripped jeans and boots","slot":"outfit","for":["male"],"set":"street","price":0},
	"o_malik":{"title":"White puffer with fur collar","lower":"Black cargos and white trainers","slot":"outfit","for":["male"],"set":"winter","price":180},
	"o_kai":{"title":"Night rider","lower":"Cargo trousers and combat boots","slot":"outfit","for":["male"],"set":"street","price":220},
	"o_rio":{"title":"Tank top and shorts","lower":"Linen shorts and trainers","slot":"outfit","for":["male"],"set":"beach","price":80},
	"o_leon":{"title":"Velvet blazer","lower":"Navy trousers and dress shoes","slot":"outfit","for":["male"],"set":"elegant","price":320},
	"o_theo":{"title":"Big tee and headphones","lower":"Dark jeans and purple trainers","slot":"outfit","for":["male"],"set":"street","price":120},
	"o_kofi":{"title":"Two-tone windbreaker","lower":"Joggers and running shoes","slot":"outfit","for":["male"],"set":"sport","price":130},
	"o_rafael":{"title":"Knitted cardigan","lower":"Brown corduroys","slot":"outfit","for":["male"],"set":"winter","price":150},
	"o_tomas":{"title":"Cable knit sweater","lower":"Chinos and leather shoes","slot":"outfit","for":["male"],"set":"winter","price":140},
	"o_andre":{"title":"Wave shirt and white trousers","lower":"White trousers and loafers","slot":"outfit","for":["male"],"set":"beach","price":160},
	"o_elio":{"title":"Open linen shirt","lower":"Rolled-up chinos, barefoot","slot":"outfit","for":["male"],"set":"beach","price":120},
	"o_marcus":{"title":"Waistcoat and tie","lower":"Black trousers and dress shoes","slot":"outfit","for":["male"],"set":"work","price":240},
	"o_dario":{"title":"Grey suit with turtleneck","lower":"Charcoal trousers and shoes","slot":"outfit","for":["male"],"set":"elegant","price":360},
	"o_owen":{"title":"Chef's jacket","lower":"Jeans and black clogs","slot":"outfit","for":["male"],"set":"work","price":130},
	"o_ravi":{"title":"Velvet festive coat","lower":"Cream trousers and leather shoes","slot":"outfit","for":["male"],"set":"festive","price":340},
	"o_lars":{"title":"Star knit and padded vest","lower":"Hiking trousers and boots","slot":"outfit","for":["male"],"set":"winter","price":190},
	"o_jamal":{"title":"Basketball kit","lower":"Basketball shorts and high-tops","slot":"outfit","for":["male"],"set":"sport","price":130},
	"o_hiro":{"title":"Ivory dinner jacket","lower":"Dress trousers and patent shoes","slot":"outfit","for":["male"],"set":"elegant","price":420},
	"o_diego":{"title":"Palm shirt and swim shorts","lower":"Coral shorts and sandals","slot":"outfit","for":["male"],"set":"beach","price":120},
	"o_george":{"title":"Workshop denim and braces","lower":"Work trousers and boots","slot":"outfit","for":["male"],"set":"work","price":150},
	"o_noah":{"title":"Varsity jacket","lower":"Washed jeans and white trainers","slot":"outfit","for":["male"],"set":"street","price":170},
	"o_milo":{"title":"Silver satin bomber","lower":"Black jeans and platform boots","slot":"outfit","for":["male"],"set":"party","price":300},
	"o_samir":{"title":"Forest green three-piece suit","lower":"Green suit trousers and brogues","slot":"outfit","for":["male"],"set":"elegant","price":360},
	"o_tane":{"title":"Golden leaf shirt","lower":"Black trousers and Chelsea boots","slot":"outfit","for":["male"],"set":"party","price":220}}

## Bare arms, legs or back: Random does not put these on somebody with a headscarf; the
## player may.
const BARE := ["o_amara","o_lucia","o_carmen","o_tess","o_yuki","o_ada"]
## Whose head cannot be without their own clothes: Finn's hood is all there is of his hair.
const STAYS := ["w_finn"]
static func fits(id: Variant, model: String, face := "") -> bool:
	return id is String and ITEMS.has(id) and ITEMS[id].slot == "outfit" and model in ITEMS[id]["for"] and not face in STAYS
