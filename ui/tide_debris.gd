extends RefCounted

const Rigs = preload("res://ui/tide_rigs.gd")
const SHADOW = Color("090b18")
const RUST = Color("856054")
const WATER = Color("68a2beb9")
const HEAT = Color("ff8035")

static func smoke(c,p,t,size,quiet):
	c.draw_set_transform(p,0,Vector2.ONE*size)
	for j in 7:
		var k = fposmod(t*.44+j/7.0,1.0)
		var point = Vector2(k*(-35+11*sin(t*1.6+j*.73)),-k*75)
		var color = SHADOW.lerp(Color("889499"),k*.9)
		c.halo(point,17+37*k,Color(color,.77*(1-k)))
	var flicker = .6 if quiet else .69+.2*sin(t*8.3)
	c.halo(Vector2.ZERO,21,Color(HEAT,flicker))
	for j in 4:
		var k = fposmod(t*.66+j*.25,1.)
		var point = Vector2(11*cos(j*2.4)-k*12,-k*34)
		c.draw_line(point,point+Vector2(2,4),Color(HEAT.lightened(.4),flicker*(1-k)),2,true)
	c.draw_set_transform(Vector2.ZERO)

static func sunk(c,p,t):
	var keel = Transform2D(1.04,p)
	c.halo(p,163,Color(SHADOW,.86))
	Rigs.piece(c,keel,Rigs.KEEL,Vector2(122,181),WATER)
	Rigs.piece(c,keel.translated_local(Vector2(9,42)).rotated_local(PI+.28),Rigs.RAM,Vector2(129,142),WATER)
	for side in [-1,1]:
		var aft = keel.translated_local(Vector2(side*66,-62)).rotated_local(PI-.48*side)
		var claw = keel.translated_local(Vector2(side*97,9+side*46)).rotated_local(1.7*side)
		Rigs.piece(c,aft,Rigs.DRIVE,Vector2(86,104),WATER)
		Rigs.piece(c,claw,Rigs.GRIP,Vector2(76,97),WATER)
	c.draw_set_transform(Vector2.ZERO)
	c.halo(p,114,Color(SHADOW,.92))
	for j in 5:
		var k = fposmod(t*.21+j/5.,1.0)
		var point = p+Vector2.from_angle(j*2.39)*82
		c.draw_arc(point,11+k*34,j*2,j*2+4.7,33,Color("82f6df",.52*(1-k)),2,true)
		c.draw_circle(point,5*(1-k),Color("c0fff8",.66*(1-k)),true,-1,true)

static func wreck(c,p,index,t,quiet):
	if index==3:
		sunk(c,p,t)
		return
	var small = index==4
	var size = .43 if small else 1.0
	var basis = Transform2D(index*.58,p).scaled_local(Vector2.ONE*size)
	c.halo(p,size*132,Color(SHADOW,.91))
	Rigs.piece(c,basis,Rigs.KEEL,Vector2(157,150),RUST)
	if small:
		Rigs.piece(c,basis.rotated_local(.65),Rigs.GUN,Vector2(99,129),RUST)
	else:
		for socket in Rigs.sockets(index,0,0):
			var scrap = basis.translated_local(socket.origin*1.15).rotated_local(.82+socket.get_rotation())
			Rigs.arm(c,scrap,index,RUST)
		Rigs.piece(c,basis.translated_local(Vector2(-47,-12)),Rigs.GRIP,Vector2(57,69),RUST)
	c.draw_set_transform_matrix(basis)
	c.halo(Vector2.ZERO,74,Color(SHADOW,.94))
	for j in 5:
		var dir = Vector2.from_angle(j*2.43)
		var kink = dir.orthogonal()*(11+7*cos(1.23*j))
		var crack = PackedVector2Array([dir*14,dir*32+kink,dir*45+kink*.4,dir*(69+15*sin(j))+kink])
		c.draw_polyline(crack,Color(SHADOW,.94),8,true)
		c.draw_polyline(crack,Color(HEAT,.62),1.5,true)
		c.halo(crack[2],18,Color(HEAT,.56))
	c.draw_set_transform(Vector2.ZERO)
	smoke(c,p,t,size,quiet)
	if not small:
		smoke(c,p+Vector2(40,22),t+1,.64,quiet)

static func breakup(c,p,s,f):
	# The base is already a wreck on the ground pass. Only the pieces that
	# were above it are thrown free. They cool and settle before fading.
	var i = 4 if s.kind=="battery" else s.ace
	var movement = 1.0-f*f
	var tint = Color("ffdfaa").lerp(RUST,movement)
	tint.a = smoothstep(.05,.54,f)
	var basis = Transform2D(Vector2.DOWN.angle_to(s.axis),p)
	if s.kind=="battery":
		Rigs.battery(c,basis.translated_local(Vector2(-21,47)*movement).rotated_local(5*movement),tint)
	elif i==3:
		for side in [-1,1]:
			var spread = Vector2(side*93,-67)*movement
			var raft = basis.translated_local(spread).rotated_local(side*.83*movement)
			Rigs.pontoon(c,raft,side,0,1,tint)
		Rigs.piece(c,basis.rotated_local(-2.2*movement),Rigs.RAM,Vector2(96,123),tint)
	else:
		for socket in Rigs.sockets(i,0,0):
			var offset = socket.origin*(1+1.53*movement)
			var tumble = socket.get_rotation()+movement*signf(offset.x)*3
			Rigs.arm(c,Transform2D(tumble,p+offset),i,tint)
		basis = Transform2D(0,p)
	if s.kind!="battery":
		var core = basis.translated_local(Vector2(23,-70)*movement).rotated_local(4*movement)
		Rigs.piece(c,core,[Rigs.RIM,Rigs.LENS,Rigs.SPORE,Rigs.EYE][i],Vector2.ONE*69,tint)
	c.draw_set_transform(Vector2.ZERO)
