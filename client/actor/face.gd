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
	var lip:=skin.lerp(Color("a22e48"),0.58)
	var depth:=skin.darkened(0.39)
	var drop:float=shape[3]
	actor._loft([
		[0.014-drop,0.014,0.023,-0.058],
		[0.021-drop,shape[0],0.044,-0.049],
		[0.043-drop*0.5,shape[1],0.077,-0.021],
		[0.060,lerpf(shape[1],shape[2],0.62),0.089,-0.012],
		[0.084,shape[2],0.099,-0.004],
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
	_mouth(actor,lip,face)
	for side:int in [-1,1]:
		actor._oval(side*0.099,0.098,0,0.015,0.027,0.013,skin)
		actor._oval(side*0.105,0.100,-0.010,0.006,0.014,0.003,skin.darkened(0.22),8)
		actor._oval(side*0.107,0.072,-0.009,0.007,0.010,0.007,actor.GOLD,8)
		actor._oval(side*0.010,0.084,-0.106,0.007,0.006,0.008,skin,8)
		actor._oval(side*0.008,0.081,-0.113,0.003,0.0016,0.002,depth,6)
		_eye(actor,side,IRIS[eyes],face)

static func _mouth(actor,lip:Color,face:int) -> void:
	var width:float=[0.024,0.022,0.025,0.027][face]
	var first:int=actor._points.size()
	actor._oval(0,0.054,-0.100,width*0.92,0.0055,0.005,lip.lightened(0.12),16)
	for side:int in [-1,1]:
		actor._oval(side*width*0.36,0.061,-0.101,width*0.60,0.0045,0.005,lip,12,-side*0.003)
	actor._oval(0,0.058,-0.104,width,0.0013,0.0025,lip.darkened(0.52),16)
	# Lift both corners and follow the jaw back toward the cheeks.
	for i in range(first,actor._points.size()):
		var p:Vector3=actor._points[i]
		var t:=p.x/width
		p.y+=0.0035*t*t
		p.z+=0.004*t*t
		actor._points[i]=p
		var n:Vector3=actor._normals[i]
		n.x-=(0.007*n.y+0.008*n.z)*t/width
		actor._normals[i]=n.normalized()

static func _eye(actor,side:int,iris:Color,face:int) -> void:
	var ink:Color=actor.INK
	var brow:Color=actor._hair.lerp(ink,0.52)
	var center:float=[0.040,0.039,0.042,0.041][face]
	var slope:float=[0.08,0.135,0.045,0.095][face]
	var x:=center*side
	var h:float=[0.011,0.0105,0.0125,0.010][face]
	var first:int=actor._points.size()
	actor._oval(x,0.125,-0.096,0.026,h+0.002,0.0075,ink,16)
	actor._oval(x,0.123,-0.097,0.0235,h,0.0075,actor.PEARL,16)
	var iris_start:int=actor._points.size()
	var gaze:=x*0.94
	actor._oval(gaze,0.124,-0.103,0.010,h*0.94,0.003,iris.darkened(0.45),12)
	actor._oval(gaze,0.123,-0.104,0.0086,h*0.81,0.003,iris,12)
	actor._oval(gaze,0.125,-0.106,0.0055,0.0065,0.002,ink,10)
	actor._oval(gaze+0.003,0.129,-0.108,0.0023,0.0023,0.0015,Color.WHITE,8)
	var brow_start:int=actor._points.size()
	actor._oval(x,0.153,-0.100,0.026,0.004,0.004,brow,16)
	# Shape lids and brows separately so the irises stay round.
	for i in range(first,actor._points.size()):
		var p:Vector3=actor._points[i]
		var n:Vector3=actor._normals[i]
		var dx:=absf(p.x)-center
		var rise:=slope
		if i>=brow_start:
			var taper:=1.0-14.0*dx
			var offset:=p.y-0.153
			p.y=0.155+offset*taper-9.0*dx*dx+0.12*dx
			rise=0.12-18.0*dx-14.0*offset
			n.y/=taper
		else:
			if i<iris_start:
				var taper:=1.0-660.0*dx*dx
				var offset:=p.y-0.124
				p.y=0.124+offset*taper
				rise-=1320.0*dx*offset
				n.y/=taper
			p.y+=slope*dx
		p.z+=0.43*dx+5.8*dx*dx
		actor._points[i]=p
		n.x-=side*(rise*n.y+(0.43+11.6*dx)*n.z)
		actor._normals[i]=n.normalized()
