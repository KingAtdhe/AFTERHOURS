extends SceneTree
# the real game at home: tray with new tabs, homes list, a tap on a lamp
func _initialize(): go.call_deferred()
func snap(n):
	for i in 25: await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image(); im.resize(860,484); im.save_png("/tmp/heads/%s.png"%n)
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 30: await process_frame
	var p=g.profile; p.life.credits=99999; p.life.xp=100000
	for id in ["home_lodge","fireplace","sofa_cognac","table_trolley","telescope","dog_sleeping","bathtub","piano","tree_festive","gifts","media_tv","rug_berber","hammock"]: print(id," ",p.life.buy(id))
	p.homes={"now":"lodge","lodge":{"items":[["fireplace",11,-2,3],["sofa_cognac",3,-2,1],["table_trolley",7,-2,1],["rug_berber",7,-2,1],["tree_festive",10,-8,0],["gifts",7,-8,0],["dog_sleeping",8,2,3],["media_tv",-3,-8,0],["piano",-11,7,1]],"wall":"wall_log","floor":"floor_walnut"}}
	g._travel("home"); g._play()
	for i in 60: await process_frame
	g.player.position=Vector3(-1.5,0,4.0); await snap("g1")
	g.command("edit"); await snap("g2")
	if g.decorator: g.decorator.show_tab("fun"); await snap("g3")
	g._play(); g._homes(); await snap("g4")
	quit()
