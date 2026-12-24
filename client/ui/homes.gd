extends RefCounted
## The list of homes: move in, or buy with Credits. Each keeps its own layout.
const Furniture := preload("res://world/furniture.gd")
const ABOUT := {"atelier":"City loft, sunset over Downtown","beach":"Beach house with two glass walls",
	"garden":"Cottage with a walled garden and two beds to plant",
	"lodge":"Warm wood above a snowy valley","foundry":"The biggest home, brick walls by the canal"}

static func list(game: Node, sheet: CanvasLayer, profile: RefCounted) -> void:
	sheet.open("My homes")
	sheet.label("%d Credits   ·   Level %d"%[profile.life.credits,profile.life.level()],18)
	for id: String in Furniture.ITEMS:
		var entry: Dictionary = Furniture.ITEMS[id]
		if entry.kind != "home":
			continue
		var row: HBoxContainer = sheet.row()
		var picture := TextureRect.new()
		picture.texture = Furniture.icon(id)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.custom_minimum_size = Vector2(150,112)
		row.add_child(picture)
		var words := Label.new()
		words.text = entry.title+"\n"+ABOUT[entry.home]
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size = Vector2(250,0)
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_theme_font_size_override("font_size",18)
		row.add_child(words)
		if game.room.home_id == entry.home:
			sheet.button(sheet.column,"You live here",func() -> void: sheet.flash("You are at home already"))
		elif Furniture.stock(profile.life,id) > 0:
			sheet.button(sheet.column,"Move in",game._move_home.bind(entry.home),true)
		elif profile.life.level() < int(entry.level):
			sheet.button(sheet.column,"Opens at level %d   ·   %d Credits"%[entry.level,entry.price],func() -> void: sheet.flash("Reach level %d first"%entry.level))
		else:
			sheet.button(sheet.column,"Buy   ·   %d Credits"%entry.price,_confirm.bind(game,sheet,profile,id),true)
	sheet.button(sheet.column,"Back",game._journal)

static func _confirm(game: Node, sheet: CanvasLayer, profile: RefCounted, id: String) -> void:
	var entry: Dictionary = Furniture.ITEMS[id]
	sheet.open("Buy "+entry.title+"?")
	sheet.label("%d Credits. You keep your other home and its furniture."%entry.price)
	sheet.button(sheet.column,"Buy and move in",func() -> void:
		var problem: String = profile.life.buy(id)
		if problem:
			sheet.flash(problem)
		else:
			game._move_home(entry.home),true)
	sheet.button(sheet.column,"Cancel",list.bind(game,sheet,profile))
