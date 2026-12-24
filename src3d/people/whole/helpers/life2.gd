extends SceneTree
func _initialize(): go.call_deferred()
func go():
	load("res://world/mind.gd")._loaded=true
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 30: await process_frame
	g._be("w_dante")
	for i in 30: await process_frame
	g._play()
	for i in 300: await process_frame
	var r=g.locals.residents
	var said={}
	var walked={}
	var log=[]
	for i in 60*150:
		await process_frame
		for one in r.people:
			if one.state=="walk": walked[one.person.id]=true
			if one.speaking() and said.get(one.person.id,"")!=one.words.text:
				said[one.person.id]=one.words.text
				log.append("%3ds %s: %s"%[i/60,one.person.name,one.words.text])
	print("\n".join(log.slice(0,30)))
	print(walked.keys()," walked, ",log.size()," lines")
	quit()
