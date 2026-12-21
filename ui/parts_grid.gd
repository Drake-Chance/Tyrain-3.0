extends RefCounted

const Gear = preload("res://gear.gd")
const COUNT = Gear.CAPACITY
const START = Vector2(535,542)
const BAY = Vector2(434,258)
const SPAN = 449
const STEP = Vector2(52,50)
const SIZE = Vector2(48,46)
const GOLD = Color("ffcf73")
const POCKET = Color("081324")
const RAIL = Color("1c3046")

# Addresses in saves contain the eight hull mounts between the two holds.
# Keep grid coordinates contiguous instead, and never compare rolled values.
static func cell(i):
	var base = START+Vector2(SPAN*(i/COUNT),0)
	var offset = Vector2(i%8,(i%COUNT)/8)*STEP
	return Rect2(base+Vector2(13,42)+offset,SIZE)

static func hit(p):
	for side in 2:
		var local = p-cell(side*COUNT).position
		if local.x<0 or local.y<0:
			continue
		var grid = (local/STEP).floor()
		if grid.x<8 and grid.y<4:
			var i = int(grid.x+8*grid.y)+COUNT*side
			if cell(i).has_point(p):
				return i
	return -1

static func pin(h,p):
	h.draw_circle(p,8,h.INK)
	h.draw_arc(p+Vector2.UP,3.1,PI,TAU,10,GOLD,1.7,true)
	h.box(p.x-4.5,p.y-1,9,6,GOLD)
	h.box(p.x-1,p.y+1,2,3,h.INK)

static func bracket(h,r,tint):
	for x in [-1,1]:
		for y in [-1,1]:
			var p = r.get_center()+r.size*.5*Vector2(x,y)
			h.draw_line(p,p-Vector2(10*x,0),tint,2.6)
			h.draw_line(p,p-Vector2(0,9*y),tint,2.6)

static func tile(h,r,part,active,hot,match_port,is_new,dim_other=true):
	var p = r.get_center()
	h.draw_rect(r,POCKET)
	if not part:
		h.draw_rect(r,RAIL,false,1)
		h.box(p.x-3,p.y,6,1,Color("253e56"))
		return
	var rarity = Color(Gear.COLORS[part.tier])
	var lit = active or hot or match_port
	if lit:
		h.draw_rect(r,Color(h.AQUA,.24 if active else .15 if hot else .09))
	else:
		h.draw_rect(r,Color(rarity,.07))
	if active:
		h.halo(p,35,Color(h.AQUA,.53))
	h.icon(part,p-Vector2(0,1),44)
	if part.has("chip"):
		Gear.Loadouts.icon(h,part.chip,p+Vector2(-15,11),19)
	h.box(r.position.x+5,r.end.y-5,r.size.x-10,3,rarity)
	if not lit and dim_other:
		h.draw_rect(r,Color("040e1b77"))
	h.draw_rect(r,h.AQUA if match_port else h.STEEL,false,1)
	if is_new:
		var point = r.position+Vector2(7,7)
		h.draw_circle(point,5.8,h.INK)
		h.draw_circle(point,3.6,GOLD)
	if h.gear.protected_item(part):
		pin(h,p+Vector2(15,-14))
	if active:
		h.draw_rect(r.grow(-1.5),h.AQUA,false,2)
		bracket(h,r,h.ICE)
	elif hot:
		bracket(h,r,h.ICE)
	elif match_port:
		h.box(r.position.x+13,r.position.y,22,3,h.AQUA)

static func heading(h,base,side,count,matches,part):
	var x = base.x+14
	var y = base.y+28
	var title = "Stash" if side else "Cargo"
	var full = count==COUNT
	h.label(x,y,title,21,h.ICE,true)
	h.label(x+77,y-1,"%d / %d"%[count,COUNT],17,GOLD if full else h.SILVER)
	if part:
		var label = h.gear.title(part)+"   /   Lv "+str(part.level)
		h.fit_text(x+166,y-1,label,236,17,h.ICE,true)
	elif matches>0:
		h.right(base.x+BAY.x-16,y-1,str(matches)+" matching",17,h.AQUA,true)
	elif count==0:
		h.right(base.x+BAY.x-16,y-1,"Empty",16,h.DIM)
	else:
		h.right(base.x+BAY.x-16,y-1,"No matches",16,h.DIM)

static func recent(gear,part):
	for item in gear.recent:
		if is_same(item,part):
			return true
	return false

static func draw(h,hover):
	var current = h.gear.mount_type(h.port)
	for side in 2:
		var count = 0
		var matches = 0
		var hovered
		var base = START+Vector2(SPAN*side,0)
		h.corner(Rect2(base,BAY))
		for j in COUNT:
			var i = side*COUNT+j
			var address = h.address(i)
			var item = h.gear.at(address)
			if item:
				count += 1
			var valid = item!=null and item.slot==current
			if valid:
				matches += 1
			if i==hover:
				hovered = item
			tile(h,cell(i),item,address==h.source,i==hover,valid,item!=null and recent(h.gear,item))
		heading(h,base,side,count,matches,hovered)
