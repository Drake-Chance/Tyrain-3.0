extends RefCounted

const Burns = preload("res://world/impact.gd")
const Craft = preload("res://ui/pursuit_craft.gd")
const Flagship = preload("res://ui/bridge_craft.gd")
const Freight = preload("res://ui/convoy_signals.gd")
const Debris = preload("res://ui/tide_debris.gd")
const Wing = preload("res://ui/wing_flight.gd")
const Support = preload("res://ui/wing_actions.gd")
const Bellwire = preload("res://ui/bellwire_art.gd")
const Foundry = preload("res://ui/foundry_art.gd")
const Chips = preload("res://world/loadouts.gd")
const SIGHT = Rect2(-190,-190,1820,1280)

static func fireball(c,p,s,f,still,quiet):
	var atlas = c.Textures.fetch(Burns.ATLAS)
	var cell = atlas.get_size()/Vector2(4,3)
	var index = mini(11,floori(pow(1.0-f,.72)*12))
	if still:
		index = 5 if f>.6 else 8
	var src = Rect2(Vector2(index%4,floori(index/4.0))*cell+Vector2.ONE*3,cell-Vector2.ONE*6)
	var size = Vector2.ONE*s.r*(1.48 if still else 2.32-.63*f)
	var alpha = smoothstep(0,.42,f)*(.46 if quiet else .96)
	c.halo(p,s.r*1.77,Color(s.color,alpha*f*.73))
	c.draw_texture_rect_region(atlas,Rect2(p-size*.5,size),src,Color(Color.WHITE,alpha))
	if quiet or still:
		return
	var seed_angle = s.pos.x+s.pos.y*.67
	var angle = fposmod(seed_angle,TAU)
	var radius = s.r*sqrt(1-f)
	for j in 9:
		var axis = Vector2.from_angle(angle+j*2.39)
		var q = p+axis*radius*(.94+fposmod(angle+j*.43,.74))
		c.draw_line(q,q+axis*6,Color(s.color,f),2,true)
		c.draw_line(q,q+axis*2,Color(c.ICE,f),1,true)

static func ace(c,p,s,f,still,quiet):
	if still:
		fireball(c,p,s,f,still,quiet)
		return
	Craft.breakup(c,p,s,f,quiet)
	var elapsed = 1.0-f
	for side in [-1,1]:
		var life = 1.0-(elapsed-(.04 if side<0 else .15))/.49
		if life<=0 or life>1:
			continue
		var socket = Vector2(side*43,-18).rotated(Vector2.DOWN.angle_to(s.axis))
		var flame = {"pos":s.pos+socket,"color":s.color,"r":42}
		fireball(c,p+socket,flame,life,false,true)
	if elapsed>.19:
		fireball(c,p,s,f/.81,false,quiet)

static func flagship(c,p,s,f,still,quiet):
	if still:
		fireball(c,p,s,f,true,quiet)
		return
	Flagship.breakup(c,p,s,f,quiet)
	var elapsed = 1.0-f
	for i in 4:
		var life = 1.0-(elapsed-i*.068)/.39
		if life>1 or life<=0:
			continue
		var offset = Vector2(50 if i%2 else -50,-34 if i in [1,2] else 39)
		offset = offset.rotated(Vector2.DOWN.angle_to(s.axis))
		var flame = {"color":s.color,"pos":s.pos+offset,"r":47}
		fireball(c,p+offset,flame,life,false,true)
	if elapsed>.23:
		fireball(c,p,s,f/.77,false,quiet)
	if not quiet:
		var radius = 56+elapsed*173
		c.draw_arc(p,radius,0,TAU,96,Color(Flagship.Art.GLOW[s.ace],f*.61),2.8,true)

static func surface(c,p,s,f,still,quiet):
	if still:
		fireball(c,p,s,f,true,quiet)
		return
	Debris.breakup(c,p,s,f)
	if s.kind=="battery":
		fireball(c,p,s,f,false,quiet)
		return
	var elapsed = 1-f
	for i in 3:
		var life = 1-(elapsed-.064*i)/.39
		if life<=0 or life>1:
			continue
		var offset = Vector2.UP.rotated(i*TAU/3.0)*s.r*.35
		var vent = {"pos":s.pos+offset,"color":s.color,"r":s.r*.32}
		fireball(c,p+offset,vent,life,false,true)
	if elapsed>.19:
		fireball(c,p,s,f/.81,false,quiet)
	if not quiet:
		var radius = s.r*(.42+elapsed*1.12)
		c.draw_arc(p,radius,0,TAU,86,Color(Debris.Rigs.COLORS[s.ace],f*.72),3.1,true)

static func contact(c,p,s,f,still,quiet):
	var strength = f*(.38 if quiet else 1.0)
	c.halo(p,24+s.r,Color(s.color,.83*strength))
	if not still:
		# Struck metal sheds a forward streak and two sprays of spall.
		for i in 7:
			var axis = s.axis.rotated([0.0,.92,-.95,1.62,-1.7,2.46,-2.36][i])
			var radius = (19.0+3*(i%3))*sqrt(1-f)
			var from = p+axis*radius*.61
			c.draw_line(from,p+axis*radius,Color(s.color,strength),2,true)
	c.draw_circle(p,2+s.r*.27*f,Color(c.ICE,strength),true,-1,true)

static func spray(c,p,s,f,still,quiet):
	var strength = f*(.38 if quiet else .78)
	var radius = s.r*(.86 if still else 1.28-.92*f)
	c.draw_arc(p,radius,0,TAU,22,Color(s.color,strength),1.7,true)
	if still:
		return
	for i in 5:
		var dir = s.axis.rotated((i-2)*.52)
		var drop = p+dir*radius*(1.18 if i%2 else 1.55)
		c.draw_line(drop,drop+dir*4,Color(c.ICE,strength),2,true)

static func feedback(c,p,s,f,still,quiet):
	var pulse = s.kind=="pulse"
	var strength = f*(.42 if quiet else .95)
	var radius = s.r*(1.0 if still else sqrt(1-.96*f) if pulse else 1.18-.54*f)
	c.draw_arc(p,radius,0,TAU,110 if pulse else 44,Color(s.color,strength),3,true)
	if pulse:
		c.draw_arc(p,radius*.97,0,TAU,110,Color(s.color,.24*strength),13,true)
		return
	c.halo(p,radius*1.42,Color(s.color,.42*strength))
	if not still:
		for j in 5:
			var angle = j*TAU*.2+f*.66
			c.draw_arc(p,radius*.84,angle,angle+.59,8,Color(s.color,strength*.83),2,true)

static func conduit(c,p,q,s,f,still):
	var points = PackedVector2Array([p])
	var normal = p.direction_to(q).orthogonal()
	for i in 6:
		var offset = 0 if still else sin(i*1.78+f*16)*9
		points.append(p.lerp(q,(i+1)/7.0)+normal*offset)
	points.append(q)
	c.draw_polyline(points,Color(s.color,.55*f),7,true)
	c.draw_polyline(points,Color(c.ICE,.95*f),2,true)

static func label_rect(p,width,placed,below=false):
	var plate = Rect2(p-Vector2(width*.5+11,21),Vector2(width+22,29))
	var original = plate.position.y
	for side in [1,-1] if below else [-1,1]:
		plate.position.y = original
		for _row in placed.size():
			var before = plate.position.y
			for other in placed:
				if other.intersects(plate.grow(1)):
					plate.position.y = other.position.y-33 if side<0 else other.end.y+4
			if plate.position.y==before:
				break
		if plate.position.y>86 and plate.end.y<798:
			break
	placed.append(plate)
	return plate

static func paint(c,d):
	Support.paint(c,d)
	var labels = []
	var still = c.options.values.reduced_motion
	var quiet = c.options.values.low_flash
	for s in c.run.sparks:
		var p = s.pos+d
		if s.kind=="bellwire" and s.end!=null:
			Bellwire.arc(c,p,s.end+d,s.life-s.time,quiet,still)
			continue
		if not SIGHT.has_point(p) and s.kind!="pulse":
			continue
		var f = clampf(s.time/s.life,0,1)
		if s.end!=null:
			conduit(c,p,s.end+d,s,f,still)
			continue
		match s.kind:
			"hunt":
				Craft.reveal(c,p,s,f,still)
			"ace":
				ace(c,p,s,f,still,quiet)
			"flagship":
				flagship(c,p,s,f,still,quiet)
			"tide","battery":
				surface(c,p,s,f,still,quiet)
			"press":
				fireball(c,p,s,f,still,quiet)
				if not still:
					Foundry.breakup(c,p,s,f)
			"convoy":
				Freight.found(c,p,s,f,still)
			"drive":
				fireball(c,p,s,f,still,quiet)
				feedback(c,p,s,f,still,quiet)
			"freight":
				Freight.captured(c,p,s,f,still,quiet)
			"blast":
				fireball(c,p,s,f,still,quiet)
				if s.has("wingmate") and not still:
					Wing.breakup(c,p,s,f,quiet)
			"service":
				Wing.promotion(c,s,f,still,quiet,d)
			"impact":
				# Critical text can linger after its sparks have faded.
				var k = 1-(s.life-s.time)/.14
				if k>0:
					contact(c,p,s,k,still,quiet)
			"spray":
				spray(c,p,s,f,still,quiet)
			"chip":
				var age = s.life-s.time
				var phase = smoothstep(.23,.79,age)
				if phase<1:
					var q = p if still else p.lerp(c.run.pos+d,phase)-Vector2(0,sin(phase*PI)*52)
					var scale = 1.0-smoothstep(.67,1.0,phase)
					c.halo(q,67*scale,Color(s.color,.56))
					c.draw_circle(q,17*scale,c.INK)
					Chips.icon(c,s.chip,q,38*scale)
			"loot":
				c.halo(p,45,Color(s.color,.58*f))
				c.draw_line(p,p-Vector2(0,47),Color(s.color,.87*f),2,true)
				c.draw_circle(p,4,Color(s.color,f))
			"breach","serum","guard","pulse","dodge","hull","shield","dash":
				feedback(c,p,s,f,still,quiet)
		if s.words:
			labels.append(s)
	# The light column of one drop should never obscure a neighboring name.
	var placed = [Rect2(c.run.pos+d-Vector2(56,56),Vector2(112,112))]
	if not labels.is_empty() and c.run.record.enlisted():
		var wing = c.run.wing+d
		var hull = Rect2(wing-Vector2(40,40),Vector2(80,80))
		placed.append(hull.merge(Wing.bar_at(wing,c.run.pos+d).grow(3)))
	for s in labels:
		var p = s.pos+d
		var f = clampf(s.time/s.life,0,1)
		var type_size = 17 if s.kind=="loot" else 19
		var text_y = 55 if s.kind in ["loot","dodge","patch","chip"] else 12
		p.y -= text_y+(0 if still else 42*(1-f))
		var alpha = smoothstep(0,.24,f)
		var width = c.bold.get_string_size(s.words,HORIZONTAL_ALIGNMENT_LEFT,-1,type_size).x
		if s.kind in ["loot","dodge","bounty","patch","chip"]:
			var plate = label_rect(p,width,placed,s.kind=="bounty")
			p.y = plate.position.y+21
			c.cut_panel(plate,Color(c.INK,alpha*.94),5)
			c.draw_line(plate.position,plate.position+Vector2(width+12,0),Color(s.color,alpha),1.6,true)
		c.draw_string_outline(c.bold,Vector2(round(p.x-width*.5),p.y),s.words,HORIZONTAL_ALIGNMENT_LEFT,-1,type_size,4,Color(c.INK,alpha))
		c.middle(p.x,p.y,s.words,type_size,Color(s.color,alpha),true)
