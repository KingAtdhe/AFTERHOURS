extends RefCounted
## The page of one raised bed: sow, water, harvest.
const Kit := preload("res://ui/kit.gd")

static func open(game: Node, piece: int) -> void:
	var garden = game.room.garden
	bed(game,garden.rows().find(piece))

static func bed(game: Node, number: int) -> void:
	var garden = game.room.garden
	var sheet = game.sheet
	if number < 0:
		return
	if game.screen != "garden":
		game._pause("garden")
	sheet.open("Garden bed")
	for place in garden.PLACES:
		var one: Dictionary = garden.at(number,place)
		if one.is_empty():
			sheet.button(sheet.column,"Free place   ·   sow something",seeds.bind(game,number,place))
			continue
		var title: String = garden.CROPS[one.crop].title
		if garden.grown(one) >= 1.0:
			sheet.button(sheet.column,"%s   ·   ripe, harvest them"%title,func() -> void:
				var paid: int = garden.harvest(number,place,game.profile.life)
				game.audio.play("pick")
				game._save()
				bed(game,number)
				sheet.flash("%s harvested   /   +%d Credits"%[title,paid]),true)
		else:
			sheet.label("%s   ·   %s"%[title,garden.words(one)],18)
			var bar := Kit.Bar.new(8)
			bar.ratio = maxf(garden.grown(one),.02)
			sheet.column.add_child(bar)
	if garden.thirsty(number):
		sheet.button(sheet.column,"Water the bed",func() -> void:
			garden.water(number)
			game.audio.play("water_can")
			game._save()
			bed(game,number)
			sheet.flash("Everything grows a little faster"),true)
	sheet.button(sheet.column,"Done",game._play)

static func seeds(game: Node, number: int, place: int) -> void:
	var garden = game.room.garden
	var sheet = game.sheet
	sheet.open("What shall grow here?")
	sheet.label("%d Credits"%game.profile.life.credits,17,Kit.MUTED)
	for id: String in garden.CROPS:
		var data: Dictionary = garden.CROPS[id]
		sheet.button(sheet.column,"%s   ·   %s   ·   %d Credits"%[data.title,"1 day" if data.days == 1.0 else "%d days"%int(data.days),data.price],func() -> void:
			var problem: String = garden.sow(number,place,id,game.profile.life)
			if problem:
				sheet.flash(problem)
				return
			game.audio.play("pick")
			game._save()
			bed(game,number)
			sheet.flash(data.line))
	sheet.button(sheet.column,"Back",bed.bind(game,number))
