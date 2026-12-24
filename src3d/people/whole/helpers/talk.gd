extends SceneTree
func _init():
	var M=load("res://world/mind.gd"); var T=load("res://world/talk.gd"); var C=load("res://world/resident_cast.gd"); M._loaded=true
	var w={"hour":18.6,"place":"downtown","where":{"kofi":"pier"},"doing":""}
	for who in ["mara","theo","bea"]:
		var m=M.new(); m.setup(C.find(who),7); print("== ",who)
		for t in ["Hi!","how are you?","I'm a bit tired today","my boss was mean to me all week","my name is Saba","I love cats","I hate mushrooms","where is Kofi?","what do you think of Rafael","tell me about the regulars","do you like music?","tell me a joke","come with me","do you remember me?","xylophone banana","what is the meaning of life?","you look great","are you real?","you are stupid","sorry","I have a dog","bye"]:
			var r=T.answer(m,t,w); m.know().talks+=1; print("  > ",t,"\n     ",r.say," [",r.act," ",r.do,"]")
		print("  thinks: ",T.think(m,w),"  says: ",T.remark(m,w)); m.asked=""
	var a=M.new(); a.setup(C.find("lena"),3); var b=M.new(); b.setup(C.find("kofi"),4)
	for i in 5: print(T.exchange(a,b,w))
	quit()
