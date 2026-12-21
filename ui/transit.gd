extends RefCounted

# A short passage through the docking collar. The drawing sits behind the
# ship. Flight, aiming, collisions and the chart all use the new sector from
# the first frame. It can be interrupted by any menu or by another jump.
const Map = preload("res://world/rogue_map.gd")
const DURATION = .58
const GLIDE = .32
const LIGHTS = [Color("5aeebb"),Color("6cdaff"),Color("ffac56"),
	Color("61ffdb"),Color("96a2ff"),Color("ff6452"),Color("80fce1")]
const STEEL = Color("233f5e")
var elapsed = DURATION
var area = -1
var collar = false
var reverse = false
var climbing = false

func begin(origin,destination):
	elapsed = 0.0 if origin!=destination else DURATION
	area = destination
	collar = destination in [Map.CINDER,Map.MERCY,Map.COURT]
	reverse = destination==Map.PORT
	climbing = origin==Map.SALT and destination==Map.DRIFT

func finish():
	elapsed = DURATION

func advance(dt):
	elapsed = minf(DURATION,elapsed+dt)

func active(a):
	return elapsed<DURATION and a.hud.panel=="" and a.visible

func scale_for(a):
	if not active(a) or a.options.values.reduced_motion or a.options.values.low_flash:
		return 1.0
	if area==Map.SALT:
		return 1.0+.47*(1.0-smoothstep(0,.51,elapsed))
	var reach = 1.0-smoothstep(0,GLIDE,elapsed)
	return 1.0+(.16 if reverse else -.25)*reach

func paint(a):
	if not active(a):
		return
	var t = elapsed/DURATION
	var p = a.hero.position
	var ink = LIGHTS[area]
	var fade = pow(1.0-t,2)
	# Use a short dark dissolve on quiet graphics presets.
	if a.options.values.reduced_motion or a.options.values.low_flash:
		a.box(0,81,1440,725,Color("030c18",.54*fade))
		return
	a.box(0,81,1440,725,Color("030c18",.67*fade))
	var amount = 1-smoothstep(.18,.95,t)
	if area==Map.SALT or climbing:
		atmosphere(a,p,ink,t,amount)
	elif collar:
		airlock(a,p,ink,t,amount)
	elif reverse:
		dock(a,p,ink,t,amount)
	else:
		launch(a,p,ink,t,amount)

func atmosphere(c,p,ink,t,amount):
	# Fly through two loose layers of mist. The first layer clears the
	# entry lane before the second, giving depth during the short drop.
	var sky = Color("a8ddf1")
	var flight = Vector2.UP if climbing else Vector2.RIGHT
	var side = flight.orthogonal()
	var cleared = smoothstep(.04,.82,t)
	for i in 46:
		var band = -1 if i%2 else 1
		var layer = float((i/2)%2)
		var scale = 1+.64*layer
		var depth = sin(i*49.71)
		var x = 688*depth-136*t*scale
		var y = (146+78*cos(i*8.17)+449*t*t*scale)*band
		var cloud = p+flight*x+side*y
		c.halo(cloud,366*scale,Color(sky,.33*(1-cleared)))
		c.halo(cloud-side*52*band,156*scale,Color(ink,.11*(1-cleared)))
	for i in 51:
		var speed = .73+fposmod(i*.853,.51)
		var x = 510-fposmod(i*72.33+1680*t*speed,1580.0)
		var y = (53+fposmod(i*97.97,485.0))*(-1 if i%2 else 1)
		var start = p+flight*x+side*y
		var tint = Color(c.ICE,.53*amount*smoothstep(0,.12,t))
		c.draw_line(start,start-flight*74*speed,tint,1.5,true)
	# The compressed air peels back from the bow as the wake widens.
	var edge = 54+136*t*t
	var angle = flight.angle()
	for j in 3:
		var radius = edge+j*8
		c.draw_arc(p,radius,angle-1.78,angle+1.78,46,Color(ink,(.41-.1*j)*amount),6-j,true)
		for sign_y in [-1,1]:
			var at = p+side*sign_y*radius
			var line = PackedVector2Array([at,at-flight*62+side*sign_y*8,at-flight*222+side*sign_y*69])
			c.draw_polyline_colors(line,PackedColorArray([Color(c.ICE,.7*amount),Color(ink,.52*amount),Color(ink,0)]),4,true)

static func airlock(a,p,ink,t,amount):
	# Move past several lit ribs of an octagonal steel hull. The details
	# recede at the same rate as their support ring.
	for i in 3:
		var k = clampf((t+i*.17)*1.47,0,1.2)
		var radius = 95+870*k*k
		var tilt = PI*.125
		if radius>1000:
			continue
		var width = minf(113,radius*.17)
		var shade = Color("040d1c",.86*amount)
		for side in 8:
			var n = Vector2.from_angle(side*PI*.25)
			var v = n.orthogonal()
			var pos = p+n*radius
			var edge = v*(radius*tan(tilt))
			if not Rect2(-182,-182,1804,1264).has_point(pos):
				continue
			a.draw_line(pos-edge,pos+edge,shade,width,true)
			a.draw_line(pos-edge,pos+edge,Color(STEEL,amount*.84),width*.7,true)
			for layer in [-.25,-.1,.14,.25]:
				var strip = pos+n*width*layer
				a.draw_line(strip-edge,strip+edge,Color(a.ICE,.13*amount),.8,true)
			var rim = pos-n*(width*.34)
			a.draw_line(rim-edge,rim+edge,Color(ink,.67*amount),3,true)
			for offset in [-.76,-.64,.64,.76]:
				var bolt = pos+edge*offset
				a.draw_line(bolt-n*width*.32,bolt+n*width*.32,shade,width*.11,true)
			a.halo(pos,width*.8,Color(ink,.43*amount))
			a.draw_line(pos-edge*.17,pos+edge*.17,Color(ink,amount),6,true)
			a.draw_line(pos-edge*.14,pos+edge*.14,Color(a.ICE,amount),2,true)

static func dock(a,p,ink,t,amount):
	for i in 16:
		var theta = TAU*i/16
		var radius = 72+465*pow(1.0-t,3)
		var v = Vector2.from_angle(theta)
		a.draw_arc(p,radius,theta+.035,theta+.31,16,Color(ink,.5*amount),2.2,true)
		if i%2==0:
			a.draw_line(p+v*(radius+6),p+v*(radius+34),Color(ink,.91*amount),2.1,true)
			a.halo(p+v*radius,23,Color(ink,amount*.57))
	a.halo(p,140,Color(ink,.22*amount))

static func launch(a,p,ink,t,amount):
	var wave = 63+890*pow(t,1.43)
	for i in 3:
		var r = wave*(1+.13*i)
		a.draw_arc(p,r,0,TAU,112,Color(ink,(.51-.11*i)*amount),3,true)
	# Use a fixed sequence so a jump cannot change the next enemy or reward.
	for i in 94:
		var v = Vector2.from_angle(i*2.4)
		var distance = fposmod(t*.87+i*.373,1.0)
		var r = 67+distance*distance*860
		var brightness = smoothstep(0.0,.41,distance)*amount
		var extent = distance*(32+(.5-t)*120)
		a.draw_line(p+v*r,p+v*(r+maxf(3,extent)),Color(ink,.65*brightness),1.4,true)
	a.halo(p,wave*.71,Color(ink,.21*amount))
