extends RefCounted
## Everything that can be bought for a home, and how each piece is built.
##
## Furniture is countable: one purchase is one piece ("stack"). `life.buy(id)`
## adds a copy each time, `stock(life, id)` says how many are owned in total.
## Starter pieces come with one free copy; their price is for another one.
## Finishes ("wall", "floor") and homes ("home") are bought once.
##
## footprint: metres, width by depth, front towards +Z. height: metres, collision.
## seats: [x, cushion height, z, turned by degrees] of each sitter. top: free table top, [height, width, depth].
## use: what a tap does. "tune" changes the record, "screen" the channel, "fire" and
## "water" and every "light" go on and off, "piano" plays a phrase,
## "pet" answers with one of `words`.
## screen: [width, height, centre of the picture, curve] in metres; flame: [width, height, base].
## roof: the shell closes above the seat.
## wide: the top reaches beyond the footprint, high above everybody.
## mount: centre height of a wall piece. tint: colour variant of the same model.
## boards: every shelf where small things can stand, [height, width, depth, middle front to
## back, middle left to right]; without it the "top" is the only one.

const KINDS := {"seat":"Seats","bed":"Beds","table":"Tables","storage":"Storage","light":"Lights","plant":"Plants",
	"kitchen":"Kitchen","bath":"Bathroom","fun":"Fun","rug":"Rugs","wallart":"On the wall","small":"Small things","wall":"Walls and paper","panel":"Panels","floor":"Floors","ceiling":"Ceilings","curtain":"Curtains","view":"Window views","home":"Homes"}

const ITEMS := {
	# Seats
	"sofa_cloud": {"title":"Cloud sofa","price":520,"kind":"seat","stack":true,"starter":true,"footprint":Vector2(3,1),"height":.81,"model":"sofa","seats":[[0,.47,.172],[-.84,.47,.172],[.84,.47,.172]]},
	"sofa_cloud_dusk": {"title":"Cloud sofa, dusk blue","price":620,"level":2,"kind":"seat","stack":true,"footprint":Vector2(3,1),"height":.81,"model":"sofa","tint":"8ea6cf","seats":[[0,.47,.172],[-.84,.47,.172],[.84,.47,.172]]},
	"loveseat_emerald": {"title":"Emerald loveseat","price":560,"level":3,"kind":"seat","stack":true,"footprint":Vector2(1.7,.95),"height":.85,"model":"props/loveseat","seats":[[-.36,.485,.05],[.36,.485,.05]]},
	"armchair_rust": {"title":"Barrel armchair","price":340,"kind":"seat","stack":true,"footprint":Vector2(.88,.94),"height":.84,"model":"props/armchair","seats":[[0,.485,.06]]},
	"armchair_ink": {"title":"Barrel armchair, ink","price":380,"level":4,"kind":"seat","stack":true,"footprint":Vector2(.88,.94),"height":.84,"model":"props/armchair","shift":"ink","seats":[[0,.485,.06]]},
	"chair_dining": {"title":"Dining chair","price":120,"kind":"seat","stack":true,"footprint":Vector2(.5,.55),"height":.84,"model":"props/dining_chair","seats":[[0,.485,-.08]],"tuck":true},
	"chair_bistro": {"title":"Bistro chair","price":90,"kind":"seat","stack":true,"footprint":Vector2(.56,.58),"height":.84,"model":"props/cafe_chair","seats":[[0,.47,-.07]],"tuck":true},
	"pouf_sage": {"title":"Sage pouf","price":80,"kind":"seat","stack":true,"footprint":Vector2(.6,.6),"height":.42,"model":"home/pouf","seats":[[0,.425,-.04]],"tuck":true},
	"daybed_oak": {"title":"Oak daybed","price":460,"level":2,"kind":"seat","stack":true,"footprint":Vector2(2,.9),"height":.8,"model":"home/daybed","seats":[[0,.46,.12],[-.6,.46,.12],[.6,.46,.12]]},
	"sofa_cognac": {"title":"Cognac leather sofa","price":680,"level":4,"kind":"seat","set":"industrial","stack":true,"footprint":Vector2(2.35,.9),"height":.76,"model":"props/chesterfield","seats":[[0,.42,.08],[-.66,.42,.08],[.66,.42,.08]]},
	"chair_peacock": {"title":"Peacock chair","price":390,"level":3,"kind":"seat","set":"boho","stack":true,"footprint":Vector2(1.19,.88),"height":1.42,"model":"props/peacock_chair","seats":[[0,.42,.10]]},
	"chair_gaming": {"title":"Lilac gaming chair","price":310,"level":3,"kind":"seat","set":"studio","stack":true,"footprint":Vector2(.68,.68),"height":1.3,"model":"props/gaming_chair","seats":[[0,.47,.04]],"tuck":true},
	"chair_shell": {"title":"Velvet shell chair","price":420,"level":4,"kind":"seat","set":"glam","stack":true,"footprint":Vector2(.94,.84),"height":.88,"model":"props/shell_chair","seats":[[0,.385,.12]]},
	"stool_bar": {"title":"Leather bar stool","price":130,"kind":"seat","set":"industrial","stack":true,"footprint":Vector2(.42,.42),"height":.72,"model":"home/stool_bar","seats":[[0,.725,-.02]],"tuck":true},
	"bench_oak": {"title":"Oak bench","price":160,"kind":"seat","set":"japandi","stack":true,"footprint":Vector2(1.2,.36),"height":.45,"model":"home/bench_oak","seats":[[-.28,.452,-.04],[.28,.452,-.04]],"tuck":true},
	"sofa_orange": {"title":"Corduroy lounge sofa","price":590,"level":3,"kind":"seat","set":"seventies","stack":true,"footprint":Vector2(2.4,1.17),"height":.95,"model":"props/orange_sofa","seats":[[0,.39,.22],[-.78,.39,.22],[.78,.39,.22]]},
	"sofa_terrace": {"title":"Terrace sofa","price":420,"level":2,"kind":"seat","set":"terrace","stack":true,"footprint":Vector2(1.9,.92),"height":.95,"model":"props/terrace_sofa","seats":[[-.4,.52,.06],[.4,.52,.06]]},
	"lounger_teak": {"title":"Sun lounger","price":240,"kind":"seat","set":"terrace","stack":true,"footprint":Vector2(.85,2),"height":.8,"model":"props/sun_lounger","seats":[[.17,.525,-.30,90],[-.17,.525,-.30,-90]]},
	"chair_ball": {"title":"Cocoon chair","price":520,"level":4,"kind":"seat","set":"seventies","stack":true,"footprint":Vector2(1.0,1.13),"height":1.2,"model":"props/ball_chair","seats":[[0,.39,.2]]},
	"chair_egg": {"title":"Hanging egg chair","price":560,"level":5,"kind":"seat","set":"boho","stack":true,"footprint":Vector2(1.17,1.67),"height":1.95,"model":"props/egg_chair","seats":[[0,.49,.34]],"roof":true},
	"hammock": {"title":"Cotton hammock","price":360,"level":3,"kind":"seat","set":"boho","stack":true,"footprint":Vector2(2.6,1.0),"height":1.5,"model":"props/hammock","seats":[[0,.50,.28]]},
	# Beds
	"bed_platform": {"title":"Platform bed, forest","price":780,"kind":"bed","stack":true,"starter":true,"footprint":Vector2(2.1,2.4),"height":.6,"model":"props/bed_platform","seats":[[0,.54,.74]]},
	"bed_platform_dusk": {"title":"Platform bed, plum","price":880,"level":4,"kind":"bed","stack":true,"footprint":Vector2(2.1,2.4),"height":.6,"model":"props/bed_platform","shift":"plum","seats":[[0,.54,.74]]},
	"bed_velvet": {"title":"Rose velvet bed","price":980,"level":5,"kind":"bed","set":"glam","stack":true,"footprint":Vector2(1.9,2.0),"height":.6,"model":"props/glam_bed","seats":[[0,.585,.66]]},
	"bed_slat": {"title":"Low oak bed","price":720,"level":3,"kind":"bed","set":"japandi","stack":true,"footprint":Vector2(2.06,2.26),"height":.5,"model":"home/bed_slat","seats":[[0,.485,.74]]},
	# Tables
	"table_coffee": {"title":"Travertine table","price":240,"kind":"table","stack":true,"starter":true,"footprint":Vector2(1.6,.9),"height":.4,"model":"home/table_coffee","top":[.40,1.5,.8]},
	"table_side": {"title":"Marble side table","price":130,"kind":"table","stack":true,"footprint":Vector2(.48,.48),"height":.51,"model":"home/table_side","top":[.512,.46,.46]},
	"table_dining": {"title":"Oak dining table","price":420,"kind":"table","stack":true,"footprint":Vector2(1.8,.88),"height":.74,"model":"home/table_dining","top":[.74,1.7,.84],"knees":true},
	"table_bistro": {"title":"Bistro table","price":150,"kind":"table","stack":true,"footprint":Vector2(.84,.84),"height":.75,"model":"props/cafe_table","top":[.75,.6,.6],"knees":true},
	"nightstand": {"title":"Walnut nightstand","price":140,"kind":"table","stack":true,"footprint":Vector2(.5,.46),"height":.48,"model":"home/nightstand","top":[.481,.46,.42]},
	"desk_gaming": {"title":"Gaming desk","price":740,"level":4,"kind":"table","set":"studio","stack":true,"footprint":Vector2(1.6,.8),"height":1.2,"model":"props/gaming_desk","knees":true,"use":"screen","screen":[.83,.38,Vector3(-.13,1.1175,-.147),.055]},
	"vanity": {"title":"Dressing table","price":480,"level":3,"kind":"table","stack":true,"footprint":Vector2(1.06,.52),"height":1.4,"model":"props/vanity","knees":true},
	"kitchen_island": {"title":"Marble kitchen island","price":720,"level":4,"kind":"table","stack":true,"footprint":Vector2(1.8,.8),"height":.905,"model":"home/kitchen_island","top":[.905,1.7,.7]},
	"table_trolley": {"title":"Factory trolley table","price":280,"level":2,"kind":"table","set":"industrial","stack":true,"footprint":Vector2(1.2,.76),"height":.36,"model":"home/table_trolley","top":[.366,.8,.6]},
	"bar_cart": {"title":"Brass bar cart","price":340,"level":3,"kind":"table","set":"glam","stack":true,"footprint":Vector2(.88,.44),"height":1.02,"model":"home/bar_cart","food":3},
	"table_lounge": {"title":"Round lounge table","price":170,"kind":"table","set":"terrace","stack":true,"footprint":Vector2(.84,.84),"height":.52,"model":"props/lounge_table"},
	# Storage
	"console_record": {"title":"Record console","price":440,"kind":"storage","stack":true,"starter":true,"footprint":Vector2(2,.6),"height":.85,"model":"props/record_console","use":"tune"},
	"media_tv": {"title":"Media console and TV","price":690,"level":2,"kind":"storage","stack":true,"footprint":Vector2(2,.5),"height":1.3,"boards":[[.465,.28,.34,0.0,.81],[.465,.28,.34,0.0,-.81]],"model":"home/media_tv","use":"screen","screen":[1.27,.712,Vector3(0,.927,-.0175)]},
	"bookshelf": {"title":"Library shelf","price":380,"kind":"storage","stack":true,"footprint":Vector2(1.22,.48),"height":2,"boards":[[1.995,1.14,.40,0.0]],"model":"props/bookshelf"},
	"wardrobe_oak": {"title":"Sliding wardrobe","price":520,"level":2,"kind":"storage","stack":true,"footprint":Vector2(1.5,.6),"height":2.1,"boards":[[2.10,1.46,.52,0.0]],"model":"home/wardrobe"},
	"shelf_pipe": {"title":"Pipe shelf","price":460,"level":3,"kind":"storage","set":"industrial","stack":true,"footprint":Vector2(1.55,.55),"height":2,"boards":[[1.98,1.5,.48,0.0]],"model":"props/ladder_shelf"},
	"sideboard_cane": {"title":"Cane sideboard","price":410,"level":2,"kind":"storage","set":"boho","stack":true,"footprint":Vector2(1.6,.46),"height":.76,"model":"home/sideboard_cane","top":[.762,1.5,.38]},
	"rack_vinyl": {"title":"Vinyl rack","price":300,"level":2,"kind":"storage","set":"studio","stack":true,"footprint":Vector2(.86,.38),"height":1.0,"boards":[[.957,.82,.34,0.0]],"model":"home/rack_vinyl"},
	"clothes_rail": {"title":"Clothes rail","price":250,"level":2,"kind":"storage","set":"glam","stack":true,"footprint":Vector2(1.6,.74),"height":2.1,"model":"props/clothes_rail"},
	"screen_paper": {"title":"Folding screen","price":220,"level":2,"kind":"storage","set":"japandi","stack":true,"footprint":Vector2(1.66,.3),"height":1.72,"model":"home/screen_paper"},
	# Lights
	"lamp_reading": {"title":"Reading lamp","price":160,"kind":"light","stack":true,"starter":true,"footprint":Vector2(.5,.6),"height":1.56,"model":"home/lamp_reading","light":[0,1.36,.16]},
	"lamp_arc": {"title":"Brass arc lamp","price":330,"level":2,"kind":"light","stack":true,"footprint":Vector2(1.2,.45),"height":1.85,"model":"home/lamp_arc","light":[.39,1.35,0]},
	"lamp_table": {"title":"Ceramic table lamp","price":90,"kind":"small","stack":true,"footprint":Vector2(.28,.28),"height":.4,"model":"home/lamp_table","light":[0,.33,0]},
	"neon_moon": {"title":"Moon neon","price":260,"level":3,"kind":"wallart","stack":true,"footprint":Vector2(.75,.08),"height":.74,"mount":2.05,"model":"home/neon_moon","light":[0,0,.3],"glow":"e6ffa8"},
	"lamp_paper": {"title":"Paper lantern lamp","price":190,"level":2,"kind":"light","set":"japandi","stack":true,"footprint":Vector2(.38,.38),"height":1.24,"model":"home/lamp_paper","light":[0,.7,.25]},
	"lamp_mushroom": {"title":"Mushroom lamp","price":110,"kind":"small","set":"seventies","stack":true,"footprint":Vector2(.32,.32),"height":.35,"model":"home/lamp_mushroom","light":[0,.16,.2]},
	"candles": {"title":"Three candles","price":40,"kind":"small","set":"boho","stack":true,"footprint":Vector2(.3,.3),"height":.24,"model":"home/candles","light":[0,.32,.0],"glow":"ffb066"},
	"fireplace": {"title":"Open fireplace","price":890,"level":5,"kind":"light","set":"lodge","stack":true,"footprint":Vector2(1.5,.75),"height":1.6,"boards":[[1.13,1.4,.22,.18]],"model":"props/fireplace","use":"fire","flame":[.62,.58,Vector3(0,.22,.06)],"light":[0,.5,.6]},
	"fire_bowl": {"title":"Fire bowl","price":350,"level":3,"kind":"light","set":"terrace","stack":true,"footprint":Vector2(.8,.8),"height":.42,"model":"home/fire_bowl","use":"fire","flame":[.62,.62,Vector3(0,.32,0),0],"light":[0,.75,0]},
	"lantern": {"title":"Storm lantern","price":70,"kind":"light","set":"terrace","stack":true,"footprint":Vector2(.28,.28),"height":.72,"model":"props/lantern","light":[0,.34,.2]},
	# Plants
	"plant_paradise": {"title":"Bird of paradise","price":180,"kind":"plant","stack":true,"starter":true,"footprint":Vector2(.76,.76),"height":1.5,"model":"props/paradise"},
	"plant_shrub": {"title":"Potted camellia","price":150,"kind":"plant","stack":true,"footprint":Vector2(.8,.8),"height":.8,"model":"props/shrub","scale":.48,"base":"home/planter","lift":.24},
	"plant_palm": {"title":"Indoor palm","price":290,"level":3,"kind":"plant","stack":true,"footprint":Vector2(.8,.8),"height":2.2,"model":"home/palm_pot"},
	"plant_pot": {"title":"Little paradise","price":60,"kind":"small","stack":true,"footprint":Vector2(.3,.3),"height":.6,"model":"props/paradise","scale":.4},
	"plant_grass": {"title":"Grass planter","price":160,"kind":"plant","set":"terrace","stack":true,"footprint":Vector2(1.9,.86),"height":1.35,"model":"props/grass_planter"},
	"plant_monstera": {"title":"Big monstera","price":220,"level":2,"kind":"plant","set":"boho","stack":true,"footprint":Vector2(.95,.9),"height":1.28,"model":"props/monstera"},
	# Fun
	"arcade_machine": {"title":"Arcade machine","price":900,"level":5,"kind":"fun","stack":true,"footprint":Vector2(.8,.95),"height":1.82,"model":"props/arcade_machine"},
	"dj_console": {"title":"DJ booth","price":1100,"level":6,"kind":"fun","stack":true,"footprint":Vector2(1.65,.8),"height":1.0,"model":"props/dj_console","base":"home/dj_stand","lift":.765,"use":"tune"},
	"bar_counter": {"title":"Café bar","price":980,"level":5,"kind":"fun","stack":true,"footprint":Vector2(4.1,1),"height":1.3,"boards":[[1.10,1.9,.7,0.0,1.05]],"model":"props/bar_counter"},
	"mannequin": {"title":"Dress form","price":210,"level":2,"kind":"fun","stack":true,"footprint":Vector2(.6,.5),"height":1.78,"model":"props/mannequin"},
	"drum_kit": {"title":"Red drum kit","price":820,"level":5,"kind":"fun","set":"studio","stack":true,"footprint":Vector2(1.6,1.4),"height":1.25,"model":"props/drum_kit"},
	"club_speaker": {"title":"Club speaker","price":480,"level":4,"kind":"fun","set":"studio","stack":true,"footprint":Vector2(.66,.58),"height":1.91,"model":"props/club_speaker","use":"tune"},
	"guitar": {"title":"Acoustic guitar","price":270,"level":2,"kind":"fun","set":"boho","stack":true,"footprint":Vector2(.46,.42),"height":1.12,"model":"props/guitar"},
	"piano": {"title":"Walnut piano","price":1250,"level":6,"kind":"fun","set":"studio","stack":true,"footprint":Vector2(1.42,.73),"height":1.39,"boards":[[1.39,1.36,.32,-.18]],"model":"props/piano","use":"piano"},
	"football_table": {"title":"Table football","price":620,"level":4,"kind":"fun","set":"studio","stack":true,"footprint":Vector2(1.4,1.14),"height":.97,"model":"home/table_football"},
	"telescope": {"title":"Brass telescope","price":330,"level":3,"kind":"fun","set":"lodge","stack":true,"footprint":Vector2(.68,.9),"height":1.46,"model":"home/telescope"},
	"cat_tree": {"title":"Cat tree","price":180,"kind":"fun","set":"pets","stack":true,"footprint":Vector2(.75,.58),"height":1.45,"model":"home/cat_tree"},
	"dog_bed": {"title":"Dog bed","price":70,"kind":"fun","set":"pets","stack":true,"footprint":Vector2(.92,.74),"height":.2,"model":"home/dog_bed"},
	"dog_sleeping": {"title":"Sleepy dog","price":650,"level":4,"kind":"fun","set":"pets","stack":true,"footprint":Vector2(.62,.6),"height":.32,"model":"props/sleeping_dog","use":"pet","breath":3.4,"words":["The dog sighs happily","A paw twitches. A good dream","The tail thumps twice"]},
	"cat_sleeping": {"title":"Sleepy cat","price":600,"level":3,"kind":"small","set":"pets","stack":true,"footprint":Vector2(.42,.42),"height":.26,"model":"props/sleeping_cat","use":"pet","breath":2.6,"words":["The cat purrs","One ear turns towards you","The cat pretends to be asleep"]},
	"tree_festive": {"title":"Festive tree","price":380,"level":2,"kind":"fun","set":"festive","stack":true,"footprint":Vector2(1.15,1.15),"height":2.1,"model":"props/xmas_tree","light":[0,1.2,.75]},
	"gifts": {"title":"Wrapped gifts","price":60,"kind":"fun","set":"festive","stack":true,"footprint":Vector2(.88,.64),"height":.42,"model":"home/gifts"},
	"parasol": {"title":"Parasol","price":190,"level":2,"kind":"fun","set":"terrace","stack":true,"footprint":Vector2(.7,.7),"height":2.77,"model":"props/parasol","wide":true},
	"surfboard": {"title":"Surfboard","price":210,"level":2,"kind":"fun","set":"lodge","stack":true,"footprint":Vector2(.56,.3),"height":2.1,"model":"props/surfboard"},
	"cocktail_bar": {"title":"Cocktail bar","price":1150,"level":7,"kind":"fun","set":"glam","stack":true,"footprint":Vector2(3,.82),"height":1.35,"model":"props/cocktail_bar","food":6},
	"scooter": {"title":"City scooter","price":1400,"level":8,"kind":"fun","set":"industrial","stack":true,"footprint":Vector2(.92,1.86),"height":1.31,"model":"props/scooter"},
	# Kitchen and bathroom
	"fridge_mint": {"title":"Mint fridge","price":560,"level":3,"kind":"kitchen","set":"kitchen","stack":true,"footprint":Vector2(.8,.8),"height":1.82,"boards":[[1.815,.6,.62,-.03]],"model":"props/fridge"},
	"stove_cream": {"title":"Country range cooker","price":640,"level":4,"kind":"kitchen","set":"kitchen","stack":true,"footprint":Vector2(1.0,.65),"height":.95,"model":"props/stove"},
	"bathtub": {"title":"Stone bathtub","price":760,"level":4,"kind":"bath","set":"bathroom","stack":true,"footprint":Vector2(1.72,.89),"height":.66,"model":"props/bathtub","use":"water","water":[1.42,.60,.50]},
	"sink_unit": {"title":"Marble sink unit","price":430,"level":3,"kind":"kitchen","set":"kitchen","stack":true,"footprint":Vector2(1.24,.64),"height":.9,"model":"home/sink_unit"},
	"washstand": {"title":"Oak washstand","price":390,"level":3,"kind":"bath","set":"bathroom","stack":true,"footprint":Vector2(1.1,.56),"height":1.48,"model":"props/washstand"},
	"towel_rack": {"title":"Towel ladder","price":90,"kind":"bath","set":"bathroom","stack":true,"footprint":Vector2(.58,.3),"height":1.75,"model":"home/towel_rack"},
	# Rugs
	"rug_loom": {"title":"Loom rug","price":190,"kind":"rug","stack":true,"starter":true,"footprint":Vector2(4.7,3.8),"height":.015,"rug":"rug_loom"},
	"rug_berber": {"title":"Berber rug","price":260,"kind":"rug","stack":true,"footprint":Vector2(2.6,2.9),"height":.015,"rug":"rug_berber"},
	"rug_arcs": {"title":"Arcs rug","price":300,"level":2,"kind":"rug","stack":true,"footprint":Vector2(2.6,2.9),"height":.015,"rug":"rug_arcs"},
	# Walls
	"art_cafe": {"title":"Café Sol print","price":70,"kind":"wallart","stack":true,"starter":true,"footprint":Vector2(1.03,.04),"height":1.66,"mount":1.95,"model":"home/frame","picture":"surfaces/poster_cafe"},
	"art_luma": {"title":"Luma print","price":70,"kind":"wallart","stack":true,"starter":true,"footprint":Vector2(1.03,.04),"height":1.66,"mount":1.95,"model":"home/frame","picture":"surfaces/poster_luma"},
	"art_club": {"title":"After Dark print","price":70,"kind":"wallart","stack":true,"starter":true,"footprint":Vector2(1.03,.04),"height":1.66,"mount":1.95,"model":"home/frame","picture":"surfaces/poster_club"},
	"art_bay": {"title":"Bay at dusk, oil","price":220,"kind":"wallart","stack":true,"footprint":Vector2(1.03,.04),"height":1.66,"mount":1.95,"model":"home/frame","picture":"home/art_bay"},
	"art_citrus": {"title":"Citrus and jug","price":180,"kind":"wallart","stack":true,"footprint":Vector2(1.03,.04),"height":1.66,"mount":1.95,"model":"home/frame","picture":"home/art_citrus"},
	"art_paper": {"title":"Torn paper no. 4","price":200,"level":2,"kind":"wallart","stack":true,"footprint":Vector2(1.03,.04),"height":1.66,"mount":1.95,"model":"home/frame","picture":"home/art_paper"},
	"shelf_wall": {"title":"Wall shelves","price":170,"kind":"wallart","stack":true,"footprint":Vector2(1.2,.24),"height":.75,"boards":[[.385,.52,.19,.105,.31]],"mount":1.6,"model":"home/shelf_wall"},
	# Small things, for any free table top
	"books_stack": {"title":"Books and cup","price":30,"kind":"small","stack":true,"starter":true,"footprint":Vector2(.3,.24),"height":.18,"model":"home/books_stack"},
	"vase_olive": {"title":"Olive branches","price":50,"kind":"small","stack":true,"footprint":Vector2(.28,.28),"height":.6,"model":"home/vase_olive"},
	"coffee_machine": {"title":"Espresso machine","price":360,"level":3,"kind":"small","stack":true,"footprint":Vector2(.5,.58),"height":.54,"model":"props/coffee_machine","scale":.75,"food":2},
	# Nordic
	"sofa_nordic": {"title":"Nordic sofa","price":480,"level":2,"kind":"seat","set":"nordic","stack":true,"footprint":Vector2(1.62,.86),"height":.8,"model":"props/nordic_sofa","seats":[[-.38,.47,.12],[.38,.47,.12]]},
	"stove_wood": {"title":"Cast iron stove","price":620,"level":3,"kind":"light","set":"nordic","stack":true,"footprint":Vector2(.78,.82),"height":2.25,"model":"props/wood_stove","use":"fire","flame":[.30,.34,Vector3(0,.70,.33)],"light":[0,.85,.75]},
	"chair_rocking": {"title":"Rocking chair, sheepskin","price":290,"level":2,"kind":"seat","set":"nordic","stack":true,"footprint":Vector2(.68,.82),"height":1.1,"model":"props/rocking_chair","seats":[[0,.47,.06]]},
	# Winter
	"reindeer": {"title":"Willow reindeer","price":170,"kind":"fun","set":"festive","stack":true,"footprint":Vector2(.62,.84),"height":1.25,"model":"props/reindeer"},
	"wreath_fir": {"title":"Fir and orange wreath","price":70,"kind":"wallart","set":"festive","stack":true,"footprint":Vector2(.6,.16),"height":.62,"mount":1.65,"model":"props/wreath"},
	# Parties and dinners
	"buffet": {"title":"Party buffet","price":520,"level":2,"kind":"table","set":"party","stack":true,"footprint":Vector2(1.9,1.14),"height":1.0,"model":"props/buffet","food":10},
	"party_cake": {"title":"Celebration cake","price":80,"kind":"small","set":"party","stack":true,"footprint":Vector2(.32,.32),"height":.34,"model":"props/party_cake","food":3,"use":"act","words":["A slice for you, a big one","Strawberry first, always","There is enough for everybody"],"sound":"crunch"},
	"dance_floor": {"title":"Light-up dance floor","price":680,"level":3,"kind":"rug","set":"party","stack":true,"footprint":Vector2(2.4,2.4),"height":.03,"tiles":6,"dance":true},
	"string_lights": {"title":"String of lights","price":120,"kind":"wallart","set":"party","stack":true,"footprint":Vector2(3.0,.05),"height":.32,"mount":2.55,"model":"home/string_lights","light":[0,-.05,.25],"glow":"ffd9a0"},
	"dinner_two": {"title":"Dinner for two","price":390,"level":2,"kind":"table","set":"romantic","stack":true,"footprint":Vector2(.92,.92),"height":.95,"model":"props/dinner_two","knees":true,"food":3},
	"roses": {"title":"Crimson roses","price":85,"kind":"small","set":"romantic","stack":true,"footprint":Vector2(.34,.34),"height":.38,"model":"props/roses"},
	"candelabra": {"title":"Brass candelabra","price":110,"level":2,"kind":"small","set":"romantic","stack":true,"footprint":Vector2(.32,.2),"height":.46,"model":"props/candelabra","light":[0,.55,.0],"glow":"ffb066"},
	"champagne": {"title":"Sparkling wine on ice","price":95,"level":2,"kind":"small","set":"romantic","stack":true,"footprint":Vector2(.4,.3),"height":.34,"model":"props/champagne","food":2,"use":"act","words":["The cork hits the ceiling, nobody minds","A small glass for you","To whoever is here"],"sound":"cork"},
	"gramophone": {"title":"Walnut gramophone","price":420,"level":3,"kind":"small","set":"romantic","stack":true,"footprint":Vector2(.44,.43),"height":.58,"model":"props/gramophone","use":"tune"},
	# Garden and balcony
	"bench_garden": {"title":"Teak garden bench","price":310,"kind":"seat","set":"garden","stack":true,"footprint":Vector2(1.36,.74),"height":1.05,"model":"props/garden_bench","seats":[[-.30,.565,.12],[.30,.565,.12]]},
	"raised_bed": {"title":"Raised garden bed","price":260,"kind":"plant","set":"garden","stack":true,"footprint":Vector2(1.5,.9),"height":.7,"model":"props/raised_bed","use":"plant","soil":[.60,Vector3(-.46,0,0),Vector3(0,0,0),Vector3(.46,0,0)]},
	"potting_bench": {"title":"Potting bench","price":320,"level":2,"kind":"storage","set":"garden","stack":true,"footprint":Vector2(1.64,.84),"height":1.45,"model":"props/potting_bench","use":"act","words":["You press a seed into dark soil","Labels first. You always forget the labels","It smells of rain and basil"],"sound":"water_can"},
	"barbecue": {"title":"Kettle barbecue","price":290,"level":2,"kind":"fun","set":"garden","stack":true,"footprint":Vector2(.66,.92),"height":1.12,"model":"props/barbecue","food":5,"use":"act","words":["The corn is nearly there","You turn the peppers","Smoke and rosemary. It smells like August"],"sound":"crunch"},
	"bird_bath": {"title":"Stone bird bath","price":180,"kind":"fun","set":"garden","stack":true,"footprint":Vector2(.94,.94),"height":.92,"model":"props/bird_bath","use":"act","words":["Two sparrows, not impressed by you","Fresh water. They noticed","One of them takes a bath"],"sound":"water_can"},
	# Sport
	"treadmill": {"title":"Treadmill","price":560,"level":3,"kind":"fun","set":"sport","stack":true,"footprint":Vector2(.82,1.64),"height":1.32,"model":"props/treadmill","use":"act","words":["Two easy kilometres","The view does not move, you do","A brisk walk counts"],"sound":"step_wood_1"},
	"punching_bag": {"title":"Standing punch bag","price":240,"level":2,"kind":"fun","set":"sport","stack":true,"footprint":Vector2(.73,.73),"height":1.76,"model":"props/punching_bag","use":"act","words":["Left, right, breathe","It had that coming","Good form, softer shoulders"],"sound":"punch"},
	"dumbbell_rack": {"title":"Dumbbell rack","price":320,"level":2,"kind":"fun","set":"sport","stack":true,"footprint":Vector2(1.12,.62),"height":1.01,"model":"props/dumbbell_rack","use":"act","words":["Ten slow ones","The green ones today","Back where it belongs"],"sound":"tap"},
	"yoga_set": {"title":"Yoga mat and cushion","price":110,"kind":"rug","set":"sport","stack":true,"footprint":Vector2(.86,1.74),"height":.19,"model":"props/yoga_set","use":"act","words":["A long breath in, a longer one out","Child's pose is a real exercise","Your shoulders come down"],"sound":"cloth"},
	# Hobbies
	"sewing_table": {"title":"Sewing table","price":360,"level":2,"kind":"fun","set":"hobby","stack":true,"footprint":Vector2(1.0,.72),"height":1.23,"model":"props/sewing_table","use":"act","words":["One straight seam, then another","The hem of something new","Blue thread, cream cloth, good light"],"sound":"sewing"},
	"workbench": {"title":"Model maker's bench","price":440,"level":3,"kind":"fun","set":"hobby","stack":true,"footprint":Vector2(1.52,.76),"height":1.16,"boards":[[.782,1.3,.36,.10],[1.153,.75,.22,-.235,-.33]],"model":"props/workbench","use":"act","words":["The mast stands straight at last","A little sanding, a little glue","This one will never touch water"],"sound":"tap"},
	"easel": {"title":"Painter's easel","price":280,"level":2,"kind":"fun","set":"hobby","stack":true,"footprint":Vector2(.64,.68),"height":1.78,"model":"props/easel","use":"act","words":["You add a little more sky","One brushstroke, then a step back","The sea needed that blue"],"sound":"cloth"},
	# Aquarium
	"aquarium": {"title":"Planted aquarium","price":980,"level":4,"kind":"fun","set":"aquarium","stack":true,"footprint":Vector2(1.28,.54),"height":1.32,"model":"home/aquarium","tank":[1.20,.475,.56,.705],"use":"act","words":["The fish come up for a flake","A small orange one follows your finger","Bubbles rise. Nothing else has to happen"],"sound":"water_can"},
	"terrarium": {"title":"Moss garden","price":120,"kind":"small","set":"plants","stack":true,"footprint":Vector2(.42,.31),"height":.24,"model":"props/terrarium"},
	"plant_fig": {"title":"Fiddle leaf fig","price":240,"level":2,"kind":"plant","set":"plants","stack":true,"footprint":Vector2(.8,.8),"height":1.75,"model":"props/fiddle_leaf"},
	"plant_cacti": {"title":"Three cacti","price":65,"kind":"small","set":"plants","stack":true,"footprint":Vector2(.49,.18),"height":.36,"model":"props/cactus_trio"},
	"plant_orchid": {"title":"White orchid","price":75,"kind":"small","set":"plants","stack":true,"footprint":Vector2(.46,.2),"height":.52,"model":"props/orchid"},
	# Room for things, and the player's own pictures
	"ledge_oak": {"title":"Open wall shelf","price":90,"kind":"wallart","stack":true,"footprint":Vector2(1.2,.22),"height":.16,"mount":1.45,"model":"home/ledge","boards":[[.016,1.16,.20,.11]]},
	"photo_wide": {"title":"Photo frame","price":60,"kind":"wallart","stack":true,"footprint":Vector2(1.24,.04),"height":.75,"mount":1.75,"model":"home/frame_wide","picture":"home/art_bay","shows":Vector2(1.13,.636)},
	"photo_small": {"title":"Little photo frame","price":25,"kind":"small","stack":true,"footprint":Vector2(.24,.09),"height":.155,"model":"home/frame_stand","picture":"home/art_bay","shows":Vector2(.206,.116),"shows_at":Vector3(0,.078,.0035)},
	# Room finishes: texture, metres per repeat, roughness, colour
	"wall_sand": {"title":"Sand plaster","price":0,"kind":"wall","finish":["plaster",Vector2(3,3),.9,"f7eadc"]},
	"wall_chalk": {"title":"Chalk plaster","price":0,"kind":"wall","finish":["plaster",Vector2(3,3),.9,"f4efe6"]},
	"wall_sage": {"title":"Sage plaster","price":120,"kind":"wall","finish":["plaster",Vector2(3,3),.9,"d3dbcb"]},
	"wall_clay": {"title":"Clay plaster","price":120,"kind":"wall","finish":["plaster",Vector2(3,3),.9,"e3b49c"]},
	"wall_night": {"title":"Night blue plaster","price":160,"kind":"wall","finish":["plaster",Vector2(3,3),.85,"9aa6c2"]},
	"wall_brick": {"title":"Loft brick","price":240,"level":2,"kind":"wall","finish":["brick",Vector2(1.9,1.0),.92,"ffffff"]},
	"wall_panel": {"title":"Oak panelling","price":320,"level":3,"kind":"wall","finish":["panel",Vector2(1.2,2.4),.6,"f2dcc8"]},
	"wall_botanic": {"title":"Olive grove paper","price":360,"level":4,"kind":"wall","finish":["paper",Vector2(2.4,1.35),.9,"ffffff"]},
	"wall_log": {"title":"Honey pine boards","price":300,"level":3,"kind":"wall","finish":["wood",Vector2(1.6,2.4),.7,"fdf3ea"]},
	"wall_grass": {"title":"Grasscloth","price":180,"kind":"wall","finish":["grasscloth",Vector2(1.6,1.6),.95,"ffffff"]},
	"wall_stripe": {"title":"Linen stripe paper","price":220,"kind":"wall","finish":["stripe",Vector2(1.4,1.4),.9,"ffffff"]},
	"wall_meadow": {"title":"Meadow paper","price":320,"level":2,"kind":"wall","finish":["meadow",Vector2(2.4,2.4),.9,"ffffff"]},
	"wall_fans": {"title":"Golden fans paper","price":380,"level":3,"kind":"wall","finish":["fans",Vector2(2.2,2.2),.55,"ffffff"]},
	"wall_hills": {"title":"Misty hills mural","price":450,"level":3,"kind":"wall","finish":["mural",Vector2(8,4),.92,"ffffff"]},
	"wall_tiles": {"title":"Cream wall tiles","price":300,"level":2,"kind":"wall","finish":["subway",Vector2(.44,.44),.18,"ffffff"]},
	"floor_concrete": {"title":"Polished concrete","price":260,"level":3,"kind":"floor","finish":["plaster",Vector2(4,4),.42,"a9a7a4"]},
	"floor_oak": {"title":"Oak boards","price":0,"kind":"floor","finish":["wood",Vector2(1.6,2.4),.55,"ebe2da"]},
	"floor_walnut": {"title":"Dark walnut boards","price":180,"kind":"floor","finish":["wood",Vector2(1.6,2.4),.5,"bdaea0"]},
	"floor_herringbone": {"title":"Oak herringbone","price":320,"level":2,"kind":"floor","finish":["herringbone",Vector2(1.6,1.6),.5,"ffeedd"]},
	"floor_terrazzo": {"title":"Terrazzo","price":280,"level":2,"kind":"floor","finish":["terrazzo",Vector2(1.6,1.6),.35,"ffffff"]},
	"floor_marble": {"title":"Carrara tiles","price":420,"level":4,"kind":"floor","finish":["marble",Vector2(2.4,2.4),.22,"ffffff"]},
	"floor_stone": {"title":"Bleached boards","price":160,"kind":"floor","finish":["wood",Vector2(1.6,2.4),.65,"ffffff"]},
	"floor_carpet": {"title":"Wool carpet","price":240,"kind":"floor","finish":["carpet",Vector2(1.1,1.1),1.0,"ffffff"]},
	"floor_hexes": {"title":"Hexagon tiles","price":300,"level":2,"kind":"floor","finish":["hexes",Vector2(1.5,1.5),.35,"ffffff"]},
	"floor_terracotta": {"title":"Terracotta tiles","price":280,"level":2,"kind":"floor","finish":["terracotta",Vector2(1.7,1.7),.65,"ffffff"]},
	"floor_checker": {"title":"Chequered marble","price":460,"level":4,"kind":"floor","finish":["checker",Vector2(2.0,2.0),.22,"ffffff"]},
	"floor_slate": {"title":"Slate flags","price":340,"level":3,"kind":"floor","finish":["slate",Vector2(2.4,2.4),.6,"ffffff"]},
	# Panels, ceilings, curtains and what is outside the window
	"panel_none": {"title":"Plain wall","price":0,"kind":"panel"},
	"panel_low": {"title":"Painted wainscot","price":260,"kind":"panel"},
	"panel_oak": {"title":"Oak wainscot","price":340,"level":2,"kind":"panel"},
	"panel_frames": {"title":"Classic mouldings","price":380,"level":3,"kind":"panel"},
	"panel_slat": {"title":"Oak slats","price":480,"level":4,"kind":"panel"},
	"ceiling_plain": {"title":"As it was built","price":0,"kind":"ceiling"},
	"ceiling_wood": {"title":"Pine board ceiling","price":240,"kind":"ceiling","finish":["wood",Vector2(1.6,2.4),.7,"fdf3ea"]},
	"ceiling_beams": {"title":"Old oak beams","price":320,"level":2,"kind":"ceiling"},
	"ceiling_coffer": {"title":"Coffered ceiling","price":420,"level":4,"kind":"ceiling"},
	"curtain_linen": {"title":"Linen curtains","price":0,"kind":"curtain"},
	"curtain_none": {"title":"No curtains","price":0,"kind":"curtain"},
	"curtain_sheer": {"title":"Sheer curtains","price":140,"kind":"curtain"},
	"curtain_velvet": {"title":"Velvet curtains","price":240,"level":2,"kind":"curtain"},
	"blind_wood": {"title":"Wooden blinds","price":200,"kind":"curtain"},
	"view_own": {"title":"The view of this home","price":0,"kind":"view"},
	"view_city": {"title":"Downtown skyline","price":500,"level":2,"kind":"view"},
	"view_canal": {"title":"Brick canal","price":600,"level":3,"kind":"view"},
	"view_sea": {"title":"Open sea","price":750,"level":4,"kind":"view"},
	"view_peaks": {"title":"Mountain valley","price":750,"level":4,"kind":"view"},
	"view_garden": {"title":"Orchard garden","price":650,"level":3,"kind":"view"},
	# Homes
	"home_atelier": {"title":"Atelier 06","price":0,"kind":"home","home":"atelier"},
	"home_beach": {"title":"Tide House","price":4500,"level":6,"kind":"home","home":"beach"},
	"home_lodge": {"title":"Pine Lodge","price":6500,"level":8,"kind":"home","home":"lodge"},
	"home_garden": {"title":"Orchard House","price":8000,"level":9,"kind":"home","home":"garden"},
	"home_foundry": {"title":"Foundry Loft","price":9500,"level":10,"kind":"home","home":"foundry"},
}

## Catalog order of the first six pieces, as stored by builds up to 0.4.
const LEGACY := ["sofa_cloud","table_coffee","bed_platform","plant_paradise","lamp_reading","console_record"]
const MAX_COPIES := 12
## Finishes that come with a home, so its first look can always be put back.
const GIFTS := {"wall_log":"home_lodge","floor_walnut":"home_lodge","wall_brick":"home_foundry","floor_concrete":"home_foundry"}
const PICTURE := Vector2(.93,1.57)
const SofaVisual := preload("res://world/sofa_visual.gd")
const SOFA_ASSET := "res://assets/furniture/cloud-sofa-mobile.glb"

static var _materials := {}

## A sleeping animal: the flanks rise slowly, fall a little faster, and rest.
class Breath extends Node:
	var seconds := 3.0
	var _time := randf()*3.0
	func _process(delta: float) -> void:
		_time = fmod(_time+delta/seconds,1.0)
		var full := smoothstep(0.0,.42,_time)*(1.0-smoothstep(.48,.86,_time))
		(get_parent() as Node3D).scale = Vector3(1.0+.012*full,1.0+.035*full,1.0+.012*full)

static func item(id: String) -> Dictionary:
	return ITEMS.get(id,{})

## Pieces owned in total, wherever they stand. `life` may be null (starter set only).
static func stock(life: RefCounted, id: String) -> int:
	if not ITEMS.has(id):
		return 0
	var entry: Dictionary = ITEMS[id]
	if not entry.has("stack"):
		return 1 if (life.owns(id) or GIFTS.has(id) and life.owns(GIFTS[id]) if life else int(entry.price) == 0) else 0
	var count := 1 if entry.has("starter") else 0
	if life:
		count += maxi(int(life.stats.get("have_"+id,0)),1 if life.owned.has(id) else 0)
	return count

## Smallest and largest size of a piece in percent. Seats stay close to life size.
static func sizes(id: String) -> Vector2i:
	var entry := item(id)
	if entry.has("seats") or entry.has("knees"):
		return Vector2i(92,108)
	return {"small":Vector2i(60,160),"plant":Vector2i(60,150),"rug":Vector2i(50,150),"wallart":Vector2i(50,160),"light":Vector2i(75,130)}.get(entry.get("kind",""),Vector2i(80,125))

## Colours a piece can take, "" when there are none.
static func parts(id: String) -> String:
	return load("res://world/paint.gd").parts(id)

static var _photos := {}

## One of the player's own pictures in a frame, cut to its shape; "" is the print it came with.
static func show_photo(piece: Node3D, id: String, file: String) -> void:
	var entry := item(id)
	var art := piece.find_child("Picture",true,false) as MeshInstance3D
	if not entry.has("picture") or not art:
		return
	var paint := (art.mesh as QuadMesh).material as StandardMaterial3D
	var texture: Texture2D = null
	if file:
		if not _photos.has(file):
			if _photos.size() > 24:
				_photos.clear()
			var path := "user://"+file
			var image := Image.load_from_file(path) if FileAccess.file_exists(path) else null
			if image:
				var high := 512
				image.resize(maxi(int(float(image.get_width())*high/image.get_height()),1),high,Image.INTERPOLATE_BILINEAR)
				image.generate_mipmaps()
			_photos[file] = ImageTexture.create_from_image(image) if image else null
		texture = _photos[file]
	paint.uv1_scale = Vector3.ONE
	paint.uv1_offset = Vector3.ZERO
	if texture:
		var frame: Vector2 = (art.mesh as QuadMesh).size
		var wide := float(texture.get_width())/texture.get_height()/(frame.x/frame.y)
		var part := Vector2(minf(1.0/wide,1.0),minf(wide,1.0))
		paint.uv1_scale = Vector3(part.x,part.y,1)
		paint.uv1_offset = Vector3((1.0-part.x)*.5,(1.0-part.y)*.5,0)
	paint.albedo_texture = texture if texture else load("res://assets/%s.jpg"%entry.picture)

static func icon(id: String) -> Texture2D:
	var path := "res://assets/home/icons/%s.png"%id
	return load(path) if ResourceLoader.exists(path) else null

static func finish(id: String) -> ShaderMaterial:
	var data: Array = ITEMS[id].finish
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/surface.gdshader")
	mat.set_shader_parameter("surface",load("res://assets/surfaces/%s.jpg"%data[0]))
	mat.set_shader_parameter("relief",load("res://assets/surfaces/%s_n.png"%data[0]))
	mat.set_shader_parameter("metres",data[1])
	mat.set_shader_parameter("rough",data[2])
	mat.set_shader_parameter("paint",Color(data[3]))
	return mat

## The one material of every Blender-made piece (tools/model_home.py).
static func atlas() -> StandardMaterial3D:
	if not _materials.has("atlas"):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/home/atlas.jpg")
		mat.normal_enabled = true
		mat.normal_texture = load("res://assets/home/atlas_n.png")
		mat.roughness_texture = load("res://assets/home/atlas_rm.png")
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.metallic = 1.0
		mat.metallic_texture = mat.roughness_texture
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		mat.emission_enabled = true
		mat.emission = Color.BLACK
		mat.emission_texture = load("res://assets/home/atlas_glow.png")
		mat.emission_energy_multiplier = 1.15
		_materials.atlas = mat
	return _materials.atlas

static func _mesh_of(path: String) -> MeshInstance3D:
	var scene := (load("res://assets/%s.glb"%path) as PackedScene).instantiate()
	var source := scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var node := MeshInstance3D.new()
	node.mesh = source.mesh
	if path.begins_with("home/"):
		node.material_override = atlas()
	scene.free()
	return node

static func _variant(id: String, base: Material) -> Material:
	if not _materials.has(id):
		var entry: Dictionary = ITEMS[id]
		if entry.has("tint"):
			var mat := base.duplicate() as StandardMaterial3D
			mat.albedo_color = Color(entry.tint)
			_materials[id] = mat
		else:
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://world/upholstery.gdshader")
			var source := base as StandardMaterial3D
			mat.set_shader_parameter("surface",source.albedo_texture)
			mat.set_shader_parameter("relief",source.normal_texture)
			mat.set_shader_parameter("rm",source.roughness_texture)
			mat.set_shader_parameter("level",.169 if entry.shift == "ink" else .032)
			mat.set_shader_parameter("dye",Color("3d4a6b") if entry.shift == "ink" else Color("7a3d5a"))
			mat.set_shader_parameter("warm",1.0 if entry.shift == "ink" else 0.0)
			_materials[id] = mat
	return _materials[id]

static func _quad(size: Vector2, texture: Texture2D, lit: bool) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = texture
	paint.roughness = .7
	if not lit:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = paint
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

static func _rug(entry: Dictionary) -> MeshInstance3D:
	var size: Vector2 = entry.footprint
	var h: float = entry.height
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Top, then a rounded lip; the picture runs over the edge.
	var rings := [[0.0,0.0],[.004,h*.55],[.016,h]]
	var corners := [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	var spots := []
	for ring: Array in rings:
		var line := []
		for c: Vector2 in corners:
			var p: Vector2 = c*(size*.5-Vector2.ONE*ring[0])
			line.append([Vector3(p.x,ring[1],p.y),p/size+Vector2(.5,.5)])
		spots.append(line)
	var add := func(corner: Array, normal: Vector3) -> void:
		tool.set_normal(normal)
		tool.set_uv(corner[1])
		tool.add_vertex(corner[0])
	for k in 2:
		for i in 4:
			var j := (i+1)%4
			var out := Vector3(corners[i].x+corners[j].x,1.2,corners[i].y+corners[j].y).normalized()
			for corner: Array in [spots[k][i],spots[k][j],spots[k+1][j],spots[k][i],spots[k+1][j],spots[k+1][i]]:
				add.call(corner,out)
	for corner: Array in [spots[2][0],spots[2][1],spots[2][2],spots[2][0],spots[2][2],spots[2][3]]:
		add.call(corner,Vector3.UP)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/home/%s.jpg"%entry.rug)
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(mat)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## A picture area; a curved monitor comes forward by `curve` at both ends.
static func _screen(size: Vector2, curve: float) -> Mesh:
	var flat := PlaneMesh.new()
	flat.orientation = PlaneMesh.FACE_Z
	flat.size = size
	if curve == 0.0:
		return flat
	flat.subdivide_width = 9
	var parts := flat.get_mesh_arrays()
	for i in parts[Mesh.ARRAY_VERTEX].size():
		parts[Mesh.ARRAY_VERTEX][i].z += curve*pow(parts[Mesh.ARRAY_VERTEX][i].x*2.0/size.x,2.0)
	var bent := ArrayMesh.new()
	bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,parts)
	return bent

## Three crossed sheets of fire on the logs.
static func _flames(data: Array) -> Node3D:
	var fire := Node3D.new()
	fire.name = "Fire"
	for i in 3:
		var quad := QuadMesh.new()
		quad.size = Vector2(data[0],data[1])
		var sheet := MeshInstance3D.new()
		sheet.mesh = quad
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://world/flame.gdshader")
		sheet.material_override = mat
		# In a fireplace the sheets stand one behind the other, in a bowl they cross.
		sheet.rotation.y = i*PI/3 if data.size() > 3 else 0.0
		sheet.position = data[2]+Vector3(0,data[1]*.5,0 if data.size() > 3 else (i-1)*.05)
		fire.add_child(sheet)
	return fire

## A box of coloured light under glass; the tiles change with the beat.
static func _dance_floor(entry: Dictionary) -> MeshInstance3D:
	var slab := BoxMesh.new()
	slab.size = Vector3(entry.footprint.x,entry.height,entry.footprint.y)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/dance_floor.gdshader")
	mat.set_shader_parameter("tiles",float(entry.tiles))
	mat.set_shader_parameter("size",entry.footprint)
	slab.material = mat
	var node := MeshInstance3D.new()
	node.mesh = slab
	node.position.y = entry.height*.5
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_to_group("dance_floor")
	return node

## Glass, water, plants and a small shoal; data: [width, depth, height, foot].
static func _tank(data: Array) -> Node3D:
	var tank := Node3D.new()
	tank.name = "Tank"
	tank.position.y = data[3]
	var scape := _mesh_of("props/aquascape")
	scape.scale = Vector3(1.02,.68,1.10)
	scape.position.y = .012
	tank.add_child(scape)
	# One fish is a body, a tail and two fins; the shader lets all of them swim.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[-.5,.0,.0],[-.36,.13,.07],[-.10,.20,.10],[.16,.15,.075],[.34,.05,.03]]
	for r in rings.size()-1:
		for k in 8:
			var q := []
			for c: Array in [[r,k],[r+1,k],[r+1,k+1],[r,k+1]]:
				var ring: Array = rings[c[0]]
				q.append(Vector3(sin(TAU*c[1]/8)*ring[2],cos(TAU*c[1]/8)*ring[1],ring[0]))
			for n in [0,1,2,0,2,3]:
				tool.add_vertex(q[n])
	for flat: Array in [[Vector3(0,.0,.30),Vector3(0,.17,.56),Vector3(0,-.17,.56)],[Vector3(0,.18,-.12),Vector3(0,.30,.14),Vector3(0,.15,.18)]]:
		for v: Vector3 in flat:
			tool.add_vertex(v)
		for v: Vector3 in [flat[0],flat[2],flat[1]]:
			tool.add_vertex(v)
	tool.generate_normals()
	var swim := ShaderMaterial.new()
	swim.shader = preload("res://world/fish.gdshader")
	swim.set_shader_parameter("room",Vector3(data[0]-.16,data[2]-.20,data[1]-.14))
	tool.set_material(swim)
	var shoal := MultiMesh.new()
	shoal.transform_format = MultiMesh.TRANSFORM_3D
	shoal.use_colors = true
	shoal.use_custom_data = true
	shoal.mesh = tool.commit()
	shoal.instance_count = 11
	shoal.custom_aabb = AABB(Vector3(-data[0]*.5,0,-data[1]*.5),Vector3(data[0],data[2],data[1]))
	for i in 11:
		var size: float = [.085,.045,.045,.05,.07,.045,.045,.045,.075,.045,.05][i]
		shoal.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*size),Vector3.ZERO))
		shoal.set_instance_color(i,Color(["ff8a3c","5ad0ff","5ad0ff","f4d14b","e9e4da","5ad0ff","5ad0ff","5ad0ff","ff7a4a","5ad0ff","f4d14b"][i]))
		shoal.set_instance_custom_data(i,Color(fmod(i*.381,1.0),.25+.6*fmod(i*.618,1.0),fmod(i*.755,1.0),.6+.6*fmod(i*.27,1.0)))
	var fish := MultiMeshInstance3D.new()
	fish.multimesh = shoal
	fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tank.add_child(fish)
	var pane := BoxMesh.new()
	pane.size = Vector3(data[0]-.01,data[2]-.03,data[1]-.01)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://world/tank.gdshader")
	pane.material = glass
	var water := MeshInstance3D.new()
	water.mesh = pane
	water.position.y = (data[2]-.03)*.5+.012
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tank.add_child(water)
	return tank

## The surface of a filled bath: [width, depth, height].
static func _water(data: Array) -> MeshInstance3D:
	var disc := CylinderMesh.new()
	disc.top_radius = .5
	disc.bottom_radius = .5
	disc.height = .004
	disc.rings = 1
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("9fd3d6d8")
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.roughness = .06
	paint.metallic_specular = .8
	disc.material = paint
	var node := MeshInstance3D.new()
	node.name = "Water"
	node.mesh = disc
	node.scale = Vector3(data[0],1,data[1])
	node.position.y = data[2]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## Records and channels to choose from, in order; the first is what a home starts with.
const TUNES := [["home","Home"],["coast","Coastline"],["night","City night"],["downtown","Downtown"],["club","After Dark"],["","Music off"]]
const CHANNELS := ["Bay at dusk","Fireplace","Coral reef","Sound waves","Screen off"]

## What a tap on this piece does, or "".
static func use_of(id: String) -> String:
	var entry := item(id)
	return entry.get("use","light" if entry.has("light") else "")

## How many states a piece has.
static func states(use: String) -> int:
	return CHANNELS.size() if use == "screen" else 1 if use in ["","tune","piano","pet","act","plant"] else 2

## Shows a piece in the given state. 0 is on.
static func show_state(piece: Node3D, use: String, state: int) -> void:
	match use:
		"screen":
			var show := piece.find_child("Screen",true,false) as MeshInstance3D
			if show:
				(show.material_override as ShaderMaterial).set_shader_parameter("channel",state)
		"fire":
			var fire := piece.find_child("Fire",true,false) as Node3D
			if fire:
				fire.visible = state == 0
		"water":
			var water := piece.find_child("Water",true,false) as Node3D
			if water:
				water.visible = state == 1
	var bulb := piece.find_child("Bulb",true,false) as OmniLight3D
	if bulb:
		bulb.visible = state == 0

## A standalone visual, pivot on the floor (wall pieces: centre of the back).
## Use it for shop previews; the home adds collision and placement.
static func build(id: String) -> Node3D:
	var entry := item(id)
	var root := Node3D.new()
	root.name = "Item"
	if entry.is_empty():
		return root
	if entry.has("finish") and entry.kind != "ceiling":
		var panel := MeshInstance3D.new()
		var slab := BoxMesh.new()
		slab.size = Vector3(1.6,1.6,.04) if entry.kind == "wall" else Vector3(1.6,.04,1.6)
		slab.material = finish(id)
		panel.mesh = slab
		panel.position.y = .8 if entry.kind == "wall" else .02
		root.add_child(panel)
		return root
	if entry.kind == "panel":
		var bars := load("res://world/style.gd").panel(id,2.4,2.4,false) as Array
		var tone := Color(load("res://world/style.gd").PANEL_COLOURS.get(id,"f4efe6"))
		bars.append([0.0,1.2,-.05,2.4,2.4,.1])
		for bar: Array in bars:
			var box := BoxMesh.new()
			box.size = Vector3(bar[3],bar[4],bar[5])
			var paint := StandardMaterial3D.new()
			paint.albedo_color = Color("e4d9c8") if bar == bars.back() else tone.darkened(bar[6]) if bar.size() > 6 else tone
			box.material = paint
			var part := MeshInstance3D.new()
			part.mesh = box
			part.position = Vector3(bar[0],bar[1],bar[2])
			root.add_child(part)
		return root
	if entry.kind in ["home","view","curtain","ceiling"]:
		var picture := icon(id)
		if picture:
			var card := _quad(Vector2(1.6,1.6),picture,false)
			card.position.y = .8
			root.add_child(card)
		return root
	if entry.has("rug"):
		root.add_child(_rug(entry))
		return root
	if entry.has("tiles"):
		root.add_child(_dance_floor(entry))
		return root
	if entry.model == "sofa":
		var fitted := SofaVisual.load_visual(SOFA_ASSET)
		if not fitted.is_empty():
			root.add_child(fitted.visual)
			if entry.has("tint"):
				var cover := (fitted.visual as Node3D).find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
				cover.material_override = _variant(id,cover.mesh.surface_get_material(0))
		return root
	var node := _mesh_of(entry.model)
	node.scale = Vector3.ONE*float(entry.get("scale",1.0))
	if entry.has("tint") or entry.has("shift"):
		node.material_override = _variant(id,node.mesh.surface_get_material(0))
	root.add_child(node)
	if entry.has("breath"):
		var breath := Breath.new()
		breath.seconds = entry.breath
		node.add_child(breath)
	if entry.has("base"):
		node.position.y = entry.lift
		root.add_child(_mesh_of(entry.base))
	if entry.has("picture"):
		var art := _quad(entry.get("shows",PICTURE),load("res://assets/%s.jpg"%entry.picture),true)
		art.name = "Picture"
		art.position = entry.get("shows_at",Vector3(0,0,.014))
		root.add_child(art)
	if entry.has("screen"):
		var show := MeshInstance3D.new()
		show.name = "Screen"
		show.mesh = _screen(Vector2(entry.screen[0],entry.screen[1]),entry.screen[3] if entry.screen.size() > 3 else 0.0)
		show.position = entry.screen[2]
		show.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://world/screen.gdshader")
		mat.set_shader_parameter("picture",load("res://assets/home/art_bay.jpg"))
		mat.set_shader_parameter("shape",entry.screen[0]/entry.screen[1])
		show.material_override = mat
		root.add_child(show)
	if entry.has("tank"):
		root.add_child(_tank(entry.tank))
	if entry.has("flame"):
		root.add_child(_flames(entry.flame))
	if entry.has("water"):
		root.add_child(_water(entry.water))
	if entry.has("light"):
		var bulb := OmniLight3D.new()
		bulb.name = "Bulb"
		bulb.position = Vector3(entry.light[0],entry.light[1],entry.light[2])
		bulb.omni_range = 2.0 if entry.has("glow") else 3.4
		bulb.light_energy = 1.1
		bulb.light_color = Color(entry.get("glow","ffb470"))
		root.add_child(bulb)
	return root
