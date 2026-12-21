extends RefCounted

# The cargo elevator arrives behind a massive bank of extraction fans.
# Cyan inspection lanes peel off above and below the warm service bridge.
const Steel = preload("res://ui/forge_steel.gd")
const Heat = Steel.Heat
const Ash = Steel.Ash
const HALO = Color("96503d")

static func outside(c,d,t,quiet):
	var x = d.x-2186
	if x< -312:
		return
	var drift = Vector2.ZERO if quiet else (c.CENTER-d-Ash.START)*.14
	var p = Vector2(x,d.y)+drift
	c.draw_set_transform(p)
	c.box(-280,-769,498,1538,Color("080d1b62"))
	for side in [-1,1]:
		var y = 315*side
		Steel.tile(c,Steel.DUCT,Rect2(-108,y-170,210,340),Color("5c5a6c"),Heat.PLANT)
		Steel.tile(c,Steel.BRACE,Rect2(-214,y-32,449,64),Color("737080"),Heat.ROCK)
	c.draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		Steel.cooler(c,p+Vector2(77,side*508),143,side*t*.31,Steel.AMBER,Color("525069"))
	Steel.cooler(c,p,227,t*.18,Steel.AMBER,Color("756978"))
	for side in [-1,1]:
		var post = p+Vector2(106,side*161)
		if Steel.SCREEN.has_point(post):
			c.halo(post,166,Color(HALO,.5))
			c.halo(post,69,Color(Steel.AMBER,.57))
			c.draw_circle(post,4,Steel.AMBER,true,-1,true)

static func platform(c,p,t,won):
	var ink = Color("52687e")
	var warm = Steel.READY if won else Steel.AMBER
	for side in [-1,1]:
		if p.x> -117 and absf(p.y+side*312-450)<681:
			c.draw_set_transform(p+Vector2(0,side*232),side*PI*.5)
			c.box(-148,-115,456,230,Color("030e1976"))
			Steel.tile(c,Steel.TREAD,Rect2(-148,-97,456,194),Color("8792a7c9"))
			for rail in [-1,1]:
				var y = rail*91
				Steel.tile(c,Steel.BRACE,Rect2(-142,y-15,234,30),Color("5f738a"),Heat.ROCK)
				c.box(-94,y-19*rail,177,2,ink)
				c.box(-79,y-19*rail,51,2,Color("689da8"))
			c.draw_set_transform(Vector2.ZERO)
			var dir = Vector2.DOWN*side
			Steel.chevrons(c,p+dir*164,-dir if won else dir,Steel.COLD,t)
			Steel.stencil(c,p+dir*223,"GALLERY  /  "+("N" if side<0 else "S"),Steel.COLD,20)
		var q = p+Vector2(206,side*209)
		Steel.cooler(c,q,69,-side*t*.53,Steel.AMBER,Color("8e7b7a"))
		c.halo(q,89,Color(HALO,.23))
		var station = p+Vector2(-250,side*206)
		Steel.cooler(c,station,62,side*t*.39,Steel.COLD,Color("6d899b"))
	if p.y< -132 or p.y>1032:
		return
	Steel.stencil(c,p+Vector2(187,-34),"SMELTER",warm)
	if not won:
		Steel.chevrons(c,p+Vector2(239,0),Vector2.RIGHT,warm,t+.25)
	if p.x< -138:
		return
	c.draw_set_transform(p)
	c.poly([-134,-53,-53,-126,53,-126,134,-53,134,53,53,126,-53,126,-134,53],Color("030918bc"))
	c.poly([-123,-51,-50,-117,50,-117,123,-51,123,51,50,117,-50,117,-123,51],Color("636960"))
	c.poly([-121,-49,-48,-115,48,-115,121,-49,121,49,48,115,-48,115,-121,49],Color("161e28"))
	Steel.tile(c,Steel.TREAD,Rect2(-85,-74,170,148),Color("6b7789"))
	c.draw_circle(Vector2.ZERO,72,Color("0b172692"),true,-1,true)
	for i in 8:
		var a = TAU*i/8.
		c.draw_arc(Vector2.ZERO,89,a-.31,a+.31,11,ink,3.0,true)
		c.draw_arc(Vector2.ZERO,71,a-.33,a+.32,11,Color(ink,.64),1.6,true)
		var light = Vector2.from_angle(a)*106
		var col = warm if not i else Steel.COLD if i==2 or i==6 else ink
		c.halo(light,32,Color(col,.39))
		c.draw_circle(light,3.2,col,true,-1,true)
	c.draw_set_transform(Vector2.ZERO)

static func paint(c,d,t):
	var p = Ash.START+d
	if p.x< -468:
		return
	outside(c,d,t,c.options.values.reduced_motion)
	if p.y> -544 and p.y<1444:
		platform(c,p,t,Ash.won(c.run.record))
