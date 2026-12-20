extends RefCounted
## Local head geometry in metres. All details share the avatar's material.
const IRIS := [Color("81432c"),Color("28937e"),Color("509bd7"),Color("d59437")]
# Chin, jaw, cheek radii and chin drop. Temples and hairline stay registered.
const PROFILE := [
	[0.040,0.071,0.094,0.001],
	[0.031,0.062,0.098,0.003],
	[0.045,0.081,0.100,-0.005],
	[0.053,0.087,0.096,0.004]
]

static func build(actor, eyes:int, face:int) -> void:
	var shape:Array=PROFILE[face]
	var skin:Color=actor._skin
	var lip:=skin.lerp(Color("9e364a"),0.63)
	var depth:=skin.darkened(0.39)
	var drop:float=shape[3]
	actor._loft([
		[0.014-drop,0.014,0.023,-0.058],
		[0.021-drop,shape[0],0.044,-0.049],
		[0.043-drop*0.5,shape[1],0.077,-0.021],
		[0.080,shape[2],0.098,-0.004],
		[0.106,0.101,0.105],
		[0.126,0.102,0.104],
		[0.149,0.104,0.108],[0.19,0.104,0.106],
		[0.22,0.089,0.097],[0.25,0.061,0.067],[0.267,0.001,0.001]
	],skin,32)
	# Bridge and tip share a continuous contour.
	actor._loft([
		[0.077,0.003,0.005,-0.104],
		[0.083,0.011,0.012,-0.110],
		[0.089,0.012,0.014,-0.110],
		[0.096,0.009,0.012,-0.107],
		[0.125,0.008,0.008,-0.101],
		[0.141,0.012,0.006,-0.100]
	],skin,12)
	actor._oval(0,0.054,-0.098,0.021,0.006,0.0055,lip.lightened(0.10),12)
	for side:int in [-1,1]:
		actor._oval(side*0.099,0.098,0,0.015,0.027,0.013,skin)
		actor._oval(side*0.107,0.072,-0.009,0.007,0.010,0.007,actor.GOLD,8)
		actor._oval(side*0.010,0.084,-0.106,0.007,0.006,0.008,skin,8)
		actor._oval(side*0.008,0.081,-0.113,0.003,0.0016,0.002,depth,6)
		actor._oval(side*0.009,0.062,-0.099,0.013,0.0045,0.005,lip,10,-side*0.003)
		actor._oval(side*0.012,0.059,-0.102,0.013,0.0015,0.002,lip.darkened(0.41),8,side*0.006)
		_eye(actor,side,IRIS[eyes],face)

static func _eye(actor,side:int,iris:Color,face:int) -> void:
	var ink:Color=actor.INK
	var brow:Color=actor._hair.lerp(ink,0.52)
	var x:=0.041*side
	var h:=0.0115 + (0.001 if face==2 else 0.0)
	var first:int=actor._points.size()
	actor._oval(x,0.126,-0.096,0.025,h+0.002,0.0075,ink,12,side*0.006)
	actor._oval(x,0.123,-0.097,0.023,h,0.0075,actor.PEARL,12,side*0.004)
	actor._oval(x*0.94,0.124,-0.103,0.0105,h,0.004,iris,12)
	actor._oval(x*0.94,0.125,-0.106,0.0058,0.007,0.002,ink,8)
	actor._oval(x*0.94+0.003,0.129,-0.108,0.0024,0.0024,0.0015,Color.WHITE,6)
	actor._oval(x,0.151,-0.100,0.025,0.004,0.004,brow,14)
	# Wrap eyes around the head, tapering at each outer corner.
	for i in range(first,actor._points.size()):
		var p:Vector3=actor._points[i]
		var dx:=absf(p.x)-0.041
		p.z+=0.43*dx+5.8*dx*dx
		if p.y>0.145:
			p.y+=0.004-10.0*dx*dx+0.07*dx
		else:
			p.y+=0.085*dx
		actor._points[i]=p
		var n:Vector3=actor._normals[i]
		n.x-=side*(0.43+11.6*dx)*n.z
		actor._normals[i]=n.normalized()
